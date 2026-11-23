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
# Référence « avant » du sprint 06, tant que le TGW n'existe pas. Ensuite, app-01 est joint par le TGW (mesure C02.7)
# et la référence peering reste dans tests/commun/reference-k6.json.
if [ -z "$(sortie tgw TgwId | sed '/^None$/d')" ]; then
  K6=$(charge_k6 "$D" "http://${IPA}:8080/sante")
  if jq -e .metrics >/dev/null 2>&1 <<<"$K6"; then
    R=$(jq -r '"échecs \(.metrics.http_req_failed.value * 100 | floor) %"' <<<"$K6")
    echo "chemin peering : $(resume_k6 <<<"$K6")" > "$RAISON_FICHIER"
  else R="k6 indisponible"; fi
  verifie C01.7 "Charge k6 dev-01 → app-01 par le peering (référence avant TGW)" "échecs 0 %" "$R"
fi
