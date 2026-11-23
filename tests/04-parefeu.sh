#!/usr/bin/env bash
# Sprint 04 (1/2) : Network Firewall, NAT dédiée, routage symétrique
source "$(dirname "$0")/lib.sh"
PF=$(sortie parefeu PointParefeu); NOM="pf-${ENV}-leman-TM"; B=$(param CidrVpc); B=${B%.0.0/16}
verifie T04.1 "Pare-feu prêt, une zone (1a), sous-réseau 10.x.4.0/28" "READY 1 $B.4.0/28" \
  "$(aws network-firewall describe-firewall --firewall-name "$NOM" --query '[FirewallStatus.Status, length(Firewall.SubnetMappings)]' --output text | tr '\t' ' ') $(aws ec2 describe-subnets --subnet-ids "$(sortie parefeu SubParefeu1a)" --query 'Subnets[0].CidrBlock' --output text)"
verifie T04.2 "Liste blanche de domaines (SNI TLS et Host HTTP)" "ALLOWLIST HTTP_HOST,TLS_SNI $(param DomainesAutorises)" \
  "$(aws network-firewall describe-rule-group --rule-group-name "domaines-${ENV}-leman-TM" --type STATEFUL --output json \
     | jq -r '.RuleGroup.RulesSource.RulesSourceList | "\(.GeneratedRulesType) \(.TargetTypes | sort | join(",")) \(.Targets | join(","))"')"
RV=$(sortie routage RtPrive); RN=$(sortie parefeu RtNat); IGW=$(sortie routage InternetGatewayId)
verifie T04.3 "Privé : 0.0.0.0/0 → pare-feu" "$PF" "$(cible_route "$RV" 0.0.0.0/0)"
RF=$(aws ec2 describe-route-tables --filters Name=association.subnet-id,Values="$(sortie parefeu SubParefeu1a)" --query 'RouteTables[0].RouteTableId' --output text)
verifie T04.4 "Pare-feu : 0.0.0.0/0 → NAT dédiée" "$(sortie parefeu NatGatewayId)" "$(cible_route "$RF" 0.0.0.0/0)"
verifie T04.5 "NAT : sortie par l'IGW, retour vers les 2 privés par le pare-feu (symétrie)" "$IGW $PF $PF" \
  "$(cible_route "$RN" 0.0.0.0/0) $(cible_route "$RN" "$(sortie vpc CidrPrive1a)") $(cible_route "$RN" "$(sortie vpc CidrPrive1b)")"
verifie T04.6 "Plus aucune NAT dans les sous-réseaux publics (une seule sortie, filtrée)" "0" \
  "$(aws ec2 describe-nat-gateways --filter Name=subnet-id,Values="$(sortie vpc SubPublic1a)","$(sortie vpc SubPublic1b)" Name=state,Values=available,pending --query 'length(NatGateways)' --output text)"
LG=$(sortie parefeu JournauxAlertes)
verifie T04.7 "Alertes journalisées dans CloudWatch Logs" "ALERT CloudWatchLogs $LG" \
  "$(aws network-firewall describe-logging-configuration --firewall-arn "$(sortie parefeu ParefeuArn)" --output json \
     | jq -r '.LoggingConfiguration.LogDestinationConfigs[0] | "\(.LogType) \(.LogDestinationType) \(.LogDestination.logGroup)"')"
verifie T04.8 "Journaux d'alerte chiffrés KMS, conservés 365 jours" "365 True" \
  "$(aws logs describe-log-groups --log-group-name-prefix "$LG" --query 'logGroups[0].[retentionInDays,kmsKeyId!=`null`]' --output text | tr '\t' ' ')"
