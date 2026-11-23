#!/usr/bin/env bash
# Sprint 02 : Internet Gateway, NAT, tables de routage
source "$(dirname "$0")/lib.sh"
VPC=$(sortie vpc VpcId); IGW=$(sortie routage InternetGatewayId); NAT=$(param ActiverNat)
PF=$(sortie parefeu PointParefeu); [ "$PF" = None ] && PF=""
verifie T02.1 "Internet Gateway attachée au VPC" "available" "$(aws ec2 describe-internet-gateways --internet-gateway-ids "$IGW" --query "InternetGateways[0].Attachments[?VpcId=='$VPC'].State | [0]" --output text)"
RP=$(sortie routage RtPublic); RV=$(sortie routage RtPrive)
verifie T02.2 "Table publique : 0.0.0.0/0 → IGW, 2 sous-réseaux" "$IGW 2" "$(aws ec2 describe-route-tables --route-table-ids "$RP" --query "RouteTables[0].[Routes[?DestinationCidrBlock=='0.0.0.0/0'].GatewayId | [0], length(Associations[?SubnetId])]" --output text | tr '\t' ' ')"
if [ "$NAT" = true ]; then
  NG=$(sortie routage NatGatewayId)
  verifie T02.3 "Table privée : 0.0.0.0/0 → NAT, 2 sous-réseaux" "$NG 2" "$(aws ec2 describe-route-tables --route-table-ids "$RV" --query "RouteTables[0].[Routes[?DestinationCidrBlock=='0.0.0.0/0'].NatGatewayId | [0], length(Associations[?SubnetId])]" --output text | tr '\t' ' ')"
  verifie T02.4 "NAT disponible, dans le public 1a" "available $(sortie vpc SubPublic1a)" "$(aws ec2 describe-nat-gateways --nat-gateway-ids "$NG" --query 'NatGateways[0].[State,SubnetId]' --output text | tr '\t' ' ')"
elif [ -n "$PF" ]; then   # sprint 04 : la sortie privée passe par le pare-feu (contrôles détaillés : T04)
  verifie T02.3 "Table privée : 0.0.0.0/0 → pare-feu (NAT du sprint 02 retirée)" "$PF 2" "$(cible_route "$RV" 0.0.0.0/0) $(aws ec2 describe-route-tables --route-table-ids "$RV" --query 'length(RouteTables[0].Associations[?SubnetId])' --output text)"
else
  verifie T02.3 "Table privée sans route par défaut (NAT désactivée)" "None" "$(aws ec2 describe-route-tables --route-table-ids "$RV" --query "RouteTables[0].Routes[?DestinationCidrBlock=='0.0.0.0/0'] | [0]" --output text)"
fi
if [ "$SONDES" = 1 ] && [ -z "$PF" ]; then   # avec le pare-feu, la mesure réelle est faite par T05 (curl depuis les instances)
  DEF=$(aws ec2 describe-security-groups --filters Name=vpc-id,Values="$VPC" Name=group-name,Values=default --query 'SecurityGroups[0].GroupId' --output text)
  S=$(sonde "$(sortie vpc SubPrive1a)" "$DEF" prive)
  [ "$NAT" = true ] && A=True || A=False
  verifie T02.5 "Mesure : un hôte privé atteint Internet (443) par la NAT" "$A" "$(atteignable "$S" "$IGW" tcp 443)"
fi
