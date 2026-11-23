#!/usr/bin/env bash
# Fonctions communes des tests (sourcées par tests/NN-*.sh). Aucun ARN ni ID de compte n'est écrit.
set -uo pipefail
ENV=${ENV:?ENV=dev|prod|commun}
RAPPORT=${RAPPORT:-/dev/stdout}
SONDES=${SONDES:-1}          # 0 : saute les analyses Reachability Analyzer (0,10 USD chacune)
P=$(jq -r . "parameters/${ENV}.json")
param() { jq -r --arg k "$1" '.[$k]' <<<"$P"; }
sortie() { aws cloudformation describe-stacks --stack-name "satom-${ENV}-$1-TM" \
             --query "Stacks[0].Outputs[?OutputKey=='$2'].OutputValue | [0]" --output text 2>/dev/null; }
sortie_de() { aws cloudformation describe-stacks --stack-name "satom-$1-$2-TM" \
               --query "Stacks[0].Outputs[?OutputKey=='$3'].OutputValue | [0]" --output text 2>/dev/null; }   # env, couche, clé
instance() { aws ec2 describe-instances --filters "Name=tag:Name,Values=$1" Name=instance-state-name,Values=running \
               --query 'Reservations[0].Instances[0].InstanceId' --output text; }                            # nom → ID
cible_route() {   # table de routage, destination → cible de la route (vpce-, igw-, nat-...) ou None
  aws ec2 describe-route-tables --route-table-ids "$1" --output json \
    | jq -r --arg d "$2" '[.RouteTables[0].Routes[] | select(.DestinationCidrBlock==$d) | (.VpcEndpointId // .GatewayId // .NatGatewayId // .TransitGatewayId // .VpcPeeringConnectionId // .NetworkInterfaceId)][0] // "None"'
}
attendre_ssm() {  # ID d'instance : attend qu'elle soit joignable par SSM (agent en ligne), 5 minutes au plus
  for _ in $(seq 1 30); do
    [ "$(aws ssm describe-instance-information --filters "Key=InstanceIds,Values=$1" --query 'InstanceInformationList[0].PingStatus' --output text 2>/dev/null)" = Online ] && return 0
    sleep 10; done; return 1
}
sur_instance() {  # ID d'instance, commandes shell → sortie standard (SSM Run Command, sans port SSH)
  local c s
  c=$(aws ssm send-command --instance-ids "$1" --document-name AWS-RunShellScript --timeout-seconds 120 \
        --parameters "$(jq -nc --arg s "$2" '{commands:[$s]}')" --query Command.CommandId --output text) || return 1
  for _ in $(seq 1 120); do     # 6 minutes au plus : une commande peut attendre la fin des donnees utilisateur
    s=$(aws ssm get-command-invocation --command-id "$c" --instance-id "$1" --query Status --output text 2>/dev/null)
    case "$s" in Success|Failed|TimedOut|Cancelled) break ;; esac; sleep 3; done
  aws ssm get-command-invocation --command-id "$c" --instance-id "$1" --query StandardOutputContent --output text | tr -d '\r' | sed -e 's/[[:space:]]*$//'
}
charge_k6() {  # instance, URL → résumé JSON de k6 (5 utilisateurs virtuels, 30 s, ~50 req/s) ou « absent »
  sur_instance "$1" "command -v k6 >/dev/null || { echo absent; exit 0; }
cat > /tmp/charge.js <<'FIN'
import http from 'k6/http';
import { sleep } from 'k6';
export const options = { vus: 5, duration: '30s' };
export default function () { http.get('$2'); sleep(0.1); }
FIN
k6 run -q --summary-export /tmp/k6.json /tmp/charge.js >/dev/null 2>&1; cat /tmp/k6.json"
}
resume_k6() {  # JSON k6 → « N requêtes, médiane X ms, p95 Y ms »
  jq -r '"\(.metrics.http_reqs.count) requêtes, médiane \(.metrics.http_req_duration.med*100|round/100) ms, p95 \(.metrics.http_req_duration["p(95)"]*100|round/100) ms"'
}
verifie() {   # id, libellé, attendu, obtenu
  local r=OK raison=""; [ "$3" = "$4" ] || { r=ÉCHEC; echo "ECHEC $1" >> "${ECHECS:-/dev/null}"; }
  [ -s "$RAISON_FICHIER" ] && { raison=$(tr '\n' ' ' < "$RAISON_FICHIER" | sed 's/ *$//'); : > "$RAISON_FICHIER"; }
  printf '| %s | %s | `%s` | `%s` | %s%s |\n' "$1" "$2" "$3" "$4" "$r" "${raison:+ — ${raison}}" >> "$RAPPORT"
  printf '%-7s %-6s %s\n' "$1" "$r" "$2" >&2
  [ "$r" = OK ] || printf '        attendu : %s\n        obtenu  : %s\n' "$3" "$4" >&2
  [ -n "$raison" ] && printf '        raison  : %s\n' "$raison" >&2
  return 0
}
TMPD=$(mktemp -d); SONDES_FICHIER="$TMPD/sondes"; RAISON_FICHIER="$TMPD/raison"; : > "$SONDES_FICHIER"; : > "$RAISON_FICHIER"
sonde() {     # sous-réseau, groupe de sécurité, nom → ID d'une interface réseau de test (gratuite)
  local e; e=$(aws ec2 create-network-interface --subnet-id "$1" --groups "$2" --description "sonde de test $3" \
    --tag-specifications "ResourceType=network-interface,Tags=[{Key=Name,Value=sonde-$3-${ENV}-TM},{Key=Equipe,Value=TM},{Key=Projet,Value=SatomCloudNetwork}]" \
    --query NetworkInterface.NetworkInterfaceId --output text) && echo "$e" >> "$SONDES_FICHIER" && echo "$e"
}
# l'ID est noté dans un fichier : sonde() s'exécute dans un sous-shell, une variable y serait perdue
nettoie_sondes() {
  while read -r e; do [ -n "$e" ] && aws ec2 delete-network-interface --network-interface-id "$e" 2>/dev/null; done < "$SONDES_FICHIER"
  rm -rf "$TMPD"
}
trap nettoie_sondes EXIT
atteignable() {  # source, destination, protocole, [port] → True ou False (Reachability Analyzer)
  local chemin analyse etat=running
  chemin=$(aws ec2 create-network-insights-path --source "$1" --destination "$2" --protocol "$3" ${4:+--destination-port "$4"} \
    --tag-specifications "ResourceType=network-insights-path,Tags=[{Key=Name,Value=test-${ENV}-TM},{Key=Equipe,Value=TM}]" \
    --query NetworkInsightsPath.NetworkInsightsPathId --output text)
  analyse=$(aws ec2 start-network-insights-analysis --network-insights-path-id "$chemin" --query NetworkInsightsAnalysis.NetworkInsightsAnalysisId --output text)
  for _ in $(seq 1 60); do
    etat=$(aws ec2 describe-network-insights-analyses --network-insights-analysis-ids "$analyse" --query 'NetworkInsightsAnalyses[0].[Status,NetworkPathFound]' --output text)
    [[ $etat == running* ]] || break; sleep 5; done
  # raison mesurée (composants qui bloquent, ou message d'échec) : reprise par verifie() à côté du résultat
  if [[ $etat != succeeded*True ]]; then
    aws ec2 describe-network-insights-analyses --network-insights-analysis-ids "$analyse" \
      --query 'NetworkInsightsAnalyses[0].[StatusMessage, join(`, `, Explanations[].ExplanationCode || `[]`)]' --output text \
      | sed -E 's/[0-9]{12}/<compte>/g; s/^None[[:space:]]*//; s/[[:space:]]+/ /g' > "$RAISON_FICHIER"
  fi
  # CHEMIN_FICHIER (facultatif) : liste des composants traversés à l'aller (vpce-, tgw-attach-, tgw-rtb-...)
  [ -n "${CHEMIN_FICHIER:-}" ] && aws ec2 describe-network-insights-analyses --network-insights-analysis-ids "$analyse" \
      --query 'NetworkInsightsAnalyses[0].ForwardPathComponents[].Component.Id' --output text | tr '\t' '\n' | sed '/^None$/d' > "$CHEMIN_FICHIER"
  aws ec2 delete-network-insights-analysis --network-insights-analysis-id "$analyse" >/dev/null 2>&1
  aws ec2 delete-network-insights-path --network-insights-path-id "$chemin" >/dev/null 2>&1
  [[ $etat == succeeded* ]] && echo "${etat##*[[:space:]]}" || echo "analyse-${etat%%[[:space:]]*}"
}
