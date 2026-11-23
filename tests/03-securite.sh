#!/usr/bin/env bash
# Sprint 03 : Security Groups et NACL
source "$(dirname "$0")/lib.sh"
VPC=$(sortie vpc VpcId); WEB=$(sortie securite SgWeb); APP=$(sortie securite SgApp); ADM=$(sortie securite SgAdmin)
verifie T03.1 "Aucun port d'administration (22, 3389) ouvert à 0.0.0.0/0" "0" \
  "$(aws ec2 describe-security-group-rules --filters Name=group-id,Values="$(aws ec2 describe-security-groups --filters Name=vpc-id,Values="$VPC" --query 'join(`,`,SecurityGroups[].GroupId)' --output text)" \
     --query 'length(SecurityGroupRules[?IsEgress==`false` && CidrIpv4==`0.0.0.0/0` && (IpProtocol==`-1` || (FromPort<=`22` && ToPort>=`22`) || (FromPort<=`3389` && ToPort>=`3389`))])' --output text)"
# exceptions par plage d'adresses, en prod, toutes sur 8080 : dev-01/32 (peering, sprint 05, ADR 0010) et les deux
# sites par le VPN (sprint 07, ADR 0013). Toute autre entrée par plage d'adresses est un échec.
EXC=$(jq -c '[(.IpDev01 + "/32"), .CidrCornavin, .CidrAgence]' parameters/commun.json)
verifie T03.2 "sg-app : entrées venant de groupes (web, admin, ALB), sauf les exceptions documentées sur 8080 (dev-01, sites)" "0 4" \
  "$(aws ec2 describe-security-group-rules --filters Name=group-id,Values="$APP" --output json | jq -r --argjson e "$EXC" \
     '[.SecurityGroupRules[] | select(.IsEgress | not)] | "\([.[] | select(.CidrIpv4 != null and ((.CidrIpv4 as $c | $e | index($c)) == null or .FromPort != 8080 or .ToPort != 8080))] | length) \([.[] | select(.ReferencedGroupInfo != null)] | length)"')"
NP=$(sortie securite NaclPublique); NV=$(sortie securite NaclPrivee)
verifie T03.3 "NACL publique sur les 2 sous-réseaux publics, privée sur les 2 privés" "2 2" \
  "$(aws ec2 describe-network-acls --network-acl-ids "$NP" "$NV" --query 'NetworkAcls[].[length(Associations)][]' --output text | tr '\t' ' ')"
verifie T03.4 "NACL : aucune entrée autorisée depuis 0.0.0.0/0 sur 22 ou 3389" "0" \
  "$(aws ec2 describe-network-acls --network-acl-ids "$NP" "$NV" --query 'length(NetworkAcls[].Entries[] | [?Egress==`false` && RuleAction==`allow` && CidrBlock==`0.0.0.0/0` && (Protocol==`-1` || (PortRange.From<=`22` && PortRange.To>=`22`) || (PortRange.From<=`3389` && PortRange.To>=`3389`))])' --output text)"
DEF=$(aws ec2 describe-security-groups --filters Name=vpc-id,Values="$VPC" Name=group-name,Values=default --query 'SecurityGroups[0].GroupId' --output text)
verifie T03.5 "Groupe par défaut attaché à aucune interface" "0" "$(aws ec2 describe-network-interfaces --filters Name=group-id,Values="$DEF" --query 'length(NetworkInterfaces)' --output text)"
if [ "$SONDES" = 1 ]; then
  SW=$(sonde "$(sortie vpc SubPublic1a)" "$WEB" web); SA=$(sonde "$(sortie vpc SubPrive1a)" "$APP" app); SD=$(sonde "$(sortie vpc SubPrive1b)" "$ADM" admin)
  verifie T03.6 "Mesure : web → app sur 8080 autorisé" "True" "$(atteignable "$SW" "$SA" tcp 8080)"
  verifie T03.7 "Mesure : app → web sur 8080 refusé" "False" "$(atteignable "$SA" "$SW" tcp 8080)"
  verifie T03.8 "Mesure : administration → app sur 22 autorisé" "True" "$(atteignable "$SD" "$SA" tcp 22)"
fi
