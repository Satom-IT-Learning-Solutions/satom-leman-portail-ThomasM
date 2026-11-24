#!/usr/bin/env bash
# Sprint 06 : Transit Gateway, tables séparées par environnement, chemin dev-01 → app-01 par le TGW
source "$(dirname "$0")/../lib.sh"
TGW=$(sortie tgw TgwId); TD=$(sortie tgw TableDev); TP=$(sortie tgw TableProd); AD=$(sortie tgw AttachementDev); AP=$(sortie tgw AttachementProd)
verifie C02.1 "TGW disponible, ASN 64512, ni association ni propagation par défaut" "available 64512 disable disable" \
  "$(aws ec2 describe-transit-gateways --transit-gateway-ids "$TGW" --query 'TransitGateways[0].[State, Options.AmazonSideAsn, Options.DefaultRouteTableAssociation, Options.DefaultRouteTablePropagation]' --output text | tr '\t' ' ')"
# table associée, lue sur l'attachement (ec2:Describe*) : un attachement n'a qu'une association
assoc() { aws ec2 describe-transit-gateway-attachments --transit-gateway-attachment-ids "$1" \
            --query 'TransitGatewayAttachments[0].[Association.TransitGatewayRouteTableId, Association.State]' --output text | tr '\t' ' '; }
verifie C02.2 "Chaque attachement est associé à la table de son environnement" "dev:$TD associated prod:$TP associated" "dev:$(assoc "$AD") prod:$(assoc "$AP")"
routes() { aws ec2 search-transit-gateway-routes --transit-gateway-route-table-id "$1" --filters Name=state,Values=active,blackhole Name=type,Values=static --output json \
             | jq -r '[.Routes[] | "\(.DestinationCidrBlock) \(.Type) \(.TransitGatewayAttachments[0].TransitGatewayAttachmentId // "aucun")"] | sort | join(" ; ")'; }
verifie C02.3 "Séparation : la table dev ne mène qu'au sous-réseau d'app-01, la table prod qu'à celui de dev-01" \
  "dev:$(sortie_de prod vpc CidrPrive1a) static $AP prod:$(sortie_de dev vpc CidrPublic1a) static $AD" "dev:$(routes "$TD") prod:$(routes "$TP")"
# propagations venant d'un VPC : aucune (les attachements VPN du sprint 07 propagent les sites dans la table prod)
propag() { aws ec2 get-transit-gateway-route-table-propagations --transit-gateway-route-table-id "$1" --output json \
             | jq '[.TransitGatewayRouteTablePropagations[] | select(.ResourceType == "vpc")] | length'; }
verifie C02.4 "Aucune propagation d'un VPC entre environnements" "0 0" "$(propag "$TD") $(propag "$TP")"
D=$(sortie peering Dev01); A1=$(sortie_de prod calcul App01); IPA=$(sortie_de prod calcul App01IpPrivee)
# Reachability Analyzer (0,10 USD) : chemin à l'aller, composant par composant
CHEMIN_FICHIER=$(mktemp); export CHEMIN_FICHIER
OK=$(atteignable "$D" "$A1" tcp 8080)
VIA=$(grep -c '^tgw-' "$CHEMIN_FICHIER"); PCX=$(grep -c '^pcx-' "$CHEMIN_FICHIER")
echo "composants : $(tr '\n' ' ' < "$CHEMIN_FICHIER" | sed -E 's/[0-9a-f]{17}/…/g')" >> "$RAISON_FICHIER"
verifie C02.5 "Mesure (Reachability Analyzer) : dev-01 → app-01:8080 passe par le TGW, pas par le peering" "True tgw:1 pcx:0" "$OK tgw:$((VIA > 0 ? 1 : 0)) pcx:$PCX"
rm -f "$CHEMIN_FICHIER"; unset CHEMIN_FICHIER
# traceroute TCP vers le port ouvert (ICMP et UDP sont fermés par les groupes de sécurité)
TR=$(sur_instance "$D" "traceroute -n -T -p 8080 -q 1 -w 2 -m 8 ${IPA} 2>&1 | tail -n +2")
echo "traceroute : $(tr -s ' ' <<<"$TR" | tr '\n' '|' | sed 's/|$//')" > "$RAISON_FICHIER"
verifie C02.6 "Mesure (traceroute TCP 8080) : app-01 atteint depuis dev-01" "atteint" \
  "$(tail -1 <<<"$TR" | grep -qw "$IPA" && echo atteint || echo "non atteint")"
K6=$(charge_k6 "$D" "http://${IPA}:8080/sante")
if jq -e .metrics >/dev/null 2>&1 <<<"$K6"; then
  R=$(jq -r '"échecs \(.metrics.http_req_failed.value * 100 | floor) %"' <<<"$K6")
  echo "TGW : $(resume_k6 <<<"$K6") — peering (référence) : $(jq -r '"\(.requetes) requêtes, médiane \(.mediane_ms) ms, p95 \(.p95_ms) ms"' tests/commun/reference-k6.json)" > "$RAISON_FICHIER"
else R="k6 indisponible"; fi
verifie C02.7 "Charge k6 dev-01 → app-01 par le TGW, comparée au peering" "échecs 0 %" "$R"
