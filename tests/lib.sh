#!/usr/bin/env bash
# Fonctions communes des tests (sourcées par tests/NN-*.sh). Aucun ARN ni ID de compte n'est écrit.
set -uo pipefail
ENV=${ENV:?ENV=dev|prod}
RAPPORT=${RAPPORT:-/dev/stdout}
SONDES=${SONDES:-1}          # 0 : saute les analyses Reachability Analyzer (0,10 USD chacune)
P=$(jq -r . "parameters/${ENV}.json")
param() { jq -r --arg k "$1" '.[$k]' <<<"$P"; }
sortie() { aws cloudformation describe-stacks --stack-name "satom-${ENV}-$1-TM" \
             --query "Stacks[0].Outputs[?OutputKey=='$2'].OutputValue | [0]" --output text 2>/dev/null; }
verifie() {   # id, libellé, attendu, obtenu
  local r=OK; [ "$3" = "$4" ] || { r=ÉCHEC; echo "ECHEC $1" >> "${ECHECS:-/dev/null}"; }
  printf '| %s | %s | `%s` | `%s` | %s |\n' "$1" "$2" "$3" "$4" "$r" >> "$RAPPORT"
  printf '%-7s %-6s %s\n' "$1" "$r" "$2" >&2
  [ "$r" = OK ] || printf '        attendu : %s\n        obtenu  : %s\n' "$3" "$4" >&2
}
SONDES_CREEES=()
sonde() {     # sous-réseau, groupe de sécurité, nom → ID d'une interface réseau de test (gratuite)
  local e; e=$(aws ec2 create-network-interface --subnet-id "$1" --groups "$2" --description "sonde de test $3" \
    --tag-specifications "ResourceType=network-interface,Tags=[{Key=Name,Value=sonde-$3-${ENV}-TM},{Key=Equipe,Value=TM},{Key=Projet,Value=SatomCloudNetwork}]" \
    --query NetworkInterface.NetworkInterfaceId --output text) && SONDES_CREEES+=("$e") && echo "$e"
}
nettoie_sondes() { for e in "${SONDES_CREEES[@]:-}"; do [ -n "$e" ] && aws ec2 delete-network-interface --network-interface-id "$e" 2>/dev/null; done; SONDES_CREEES=(); }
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
  # raison détaillée dans le journal (jamais dans la valeur renvoyée) : message d'échec ou composants bloquants
  if [[ $etat != succeeded*True ]]; then
    aws ec2 describe-network-insights-analyses --network-insights-analysis-ids "$analyse" \
      --query 'NetworkInsightsAnalyses[0].[StatusMessage, join(`, `, Explanations[].ExplanationCode || `[]`)]' --output text \
      | sed -E 's/[0-9]{12}/<compte>/g; s/^/        raison  : /' >&2
  fi
  aws ec2 delete-network-insights-analysis --network-insights-analysis-id "$analyse" >/dev/null 2>&1
  aws ec2 delete-network-insights-path --network-insights-path-id "$chemin" >/dev/null 2>&1
  [[ $etat == succeeded* ]] && echo "${etat##*[[:space:]]}" || echo "analyse-${etat%%[[:space:]]*}"
}
