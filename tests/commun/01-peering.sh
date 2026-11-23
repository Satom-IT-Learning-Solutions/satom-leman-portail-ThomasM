#!/usr/bin/env bash
# Sprint 05 : peering dev → prod, routage étroit, dev-01 n'atteint que app-01:8080
source "$(dirname "$0")/../lib.sh"
PCX=$(sortie peering PeeringId); CP=$(sortie_de prod vpc CidrVpc); CD=$(sortie_de dev vpc CidrVpc)
verifie C01.1 "Peering actif entre dev et prod" "active $CD $CP" \
  "$(aws ec2 describe-vpc-peering-connections --vpc-peering-connection-ids "$PCX" --query 'VpcPeeringConnections[0].[Status.Code, RequesterVpcInfo.CidrBlock, AccepterVpcInfo.CidrBlock]' --output text | tr '\t' ' ')"
# toutes les routes de toutes les tables du projet qui passent par le peering : seulement vers le VPC pair
verifie C01.2 "Routes du peering limitées au VPC pair, aucune route par défaut" "$CP $CD" \
  "$(aws ec2 describe-route-tables --filters Name=route.vpc-peering-connection-id,Values="$PCX" --output json \
     | jq -r --arg p "$PCX" '[.RouteTables[].Routes[] | select(.VpcPeeringConnectionId==$p) | .DestinationCidrBlock] | sort | join(" ")')"
verifie C01.3 "Script de chevauchement des plages : aucun chevauchement" "0" "$(scripts/verifier-cidr.sh >/dev/null 2>&1; echo $?)"
D=$(sortie peering Dev01)
verifie C01.4 "dev-01 à l'adresse prévue, sans clé SSH" "$(param IpDev01) None" \
  "$(aws ec2 describe-instances --instance-ids "$D" --query 'Reservations[0].Instances[0].[PrivateIpAddress, KeyName]' --output text | tr '\t' ' ')"
attendre_ssm "$D" || echo "dev-01 injoignable par SSM" > "$RAISON_FICHIER"
IPA=$(sortie_de prod calcul App01IpPrivee); IPW=$(aws ec2 describe-instances --instance-ids "$(sortie_de prod calcul Web01)" --query 'Reservations[0].Instances[0].PrivateIpAddress' --output text)
verifie C01.5 "Mesure : dev-01 → app-01 (prod) sur 8080" "ok" \
  "$(sur_instance "$D" "curl -s -m 5 http://${IPA}:8080/sante" | jq -r '.etat // empty' 2>/dev/null)"
verifie C01.6 "Mesure : dev-01 → web-01 (prod) sur 22 refusé" "refusé" \
  "$(sur_instance "$D" "timeout 5 bash -c '</dev/tcp/${IPW}/22' 2>/dev/null && echo ouvert || echo refusé")"
# Référence « avant » du sprint 06 : charge légère par le peering (5 utilisateurs virtuels, 30 s, environ 50 requêtes/s), latence mesurée par k6
K6=$(sur_instance "$D" "command -v k6 >/dev/null || { echo absent; exit 0; }
cat > /tmp/charge.js <<'FIN'
import http from 'k6/http';
import { sleep } from 'k6';
export const options = { vus: 5, duration: '30s' };
export default function () { http.get('http://${IPA}:8080/sante'); sleep(0.1); }
FIN
k6 run -q --summary-export /tmp/k6.json /tmp/charge.js >/dev/null 2>&1; cat /tmp/k6.json")
if [ "$K6" = absent ] || ! jq -e . >/dev/null 2>&1 <<<"$K6"; then R="k6 indisponible"
else
  R=$(jq -r '"échecs \(.metrics.http_req_failed.value * 100 | floor) %"' <<<"$K6")
  jq -r '"chemin peering : \(.metrics.http_reqs.count) requêtes, médiane \(.metrics.http_req_duration.med*100|round/100) ms, p95 \(.metrics.http_req_duration["p(95)"]*100|round/100) ms"' <<<"$K6" > "$RAISON_FICHIER"
fi
verifie C01.7 "Charge k6 dev-01 → app-01 par le peering (référence avant TGW)" "échecs 0 %" "$R"
