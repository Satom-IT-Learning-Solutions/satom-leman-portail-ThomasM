#!/usr/bin/env bash
# Sprint 07 : VPN site à site redondant (2 sites × 2 tunnels IKEv2, BGP), clés partagées hors dépôt, alarme TunnelState
source "$(dirname "$0")/../lib.sh"
VS=$(sortie vpn VpnSiege); VA=$(sortie vpn VpnAgence)
verifie C03.1 "Deux connexions VPN disponibles, rattachées au TGW, routage BGP" "available false available false" \
  "$(aws ec2 describe-vpn-connections --vpn-connection-ids "$VS" "$VA" --output json \
     | jq -r --arg s "$VS" '[.VpnConnections | sort_by(.VpnConnectionId != $s)[] | "\(.State) \(.Options.StaticRoutesOnly)"] | join(" ")')"
verifie C03.2 "IKEv2 seul, AES-256, SHA2-256, DH 14 sur les 4 tunnels" "4" \
  "$(aws ec2 describe-vpn-connections --vpn-connection-ids "$VS" "$VA" --output json | jq '[.VpnConnections[].Options.TunnelOptions[]
     | select((.IkeVersions | map(.Value)) == ["ikev2"] and (.Phase1EncryptionAlgorithms | map(.Value)) == ["AES256"]
              and (.Phase1IntegrityAlgorithms | map(.Value)) == ["SHA2-256"] and (.Phase1DHGroupNumbers | map(.Value)) == [14])] | length')"
# les routeurs installent strongSwan et FRR au démarrage : jusqu'à 15 minutes pour que les 4 tunnels montent
ETAT=""; for _ in $(seq 1 90); do
  ETAT=$(aws ec2 describe-vpn-connections --vpn-connection-ids "$VS" "$VA" --output json \
           | jq -r '"\([.VpnConnections[].VgwTelemetry[] | select(.Status == "UP")] | length) \([.VpnConnections[].VgwTelemetry[] | .AcceptedRouteCount] | add)"')
  [ "$ETAT" = "4 4" ] && break; sleep 10; done
aws ec2 describe-vpn-connections --vpn-connection-ids "$VS" "$VA" --output json \
  | jq -r '[.VpnConnections[].VgwTelemetry[] | "\(.Status) \(.StatusMessage)"] | join(" | ")' > "$RAISON_FICHIER"
verifie C03.3 "Tunnels UP (2 sur 2 par site) et 1 route BGP acceptée par tunnel" "4 4" "$ETAT"
CS=$(param CidrCornavin); CA=$(param CidrAgence); CP=$(sortie_de prod vpc CidrVpc)
rt() { aws ec2 search-transit-gateway-routes --transit-gateway-route-table-id "$1" --filters Name=state,Values=active --output json \
         | jq -r --arg t "$2" '[.Routes[] | select(.Type == $t) | .DestinationCidrBlock] | sort | join(" ")'; }
verifie C03.4 "BGP : la table prod du TGW a appris les deux sites" "$CS $CA" "$(rt "$(sortie tgw TableProd)" propagated)"
verifie C03.5 "Séparation : la table sites ne connaît que la prod, la table dev aucun site" "sites:$CP dev:" \
  "sites:$(rt "$(sortie vpn TableSites)" propagated) dev:$(rt "$(sortie tgw TableDev)" propagated)"
verifie C03.6 "Clés partagées dans Secrets Manager (4 secrets satom/vpn/*), aucune dans le dépôt" "4" \
  "$(aws secretsmanager list-secrets --filters Key=name,Values=satom/vpn/ --output json | jq '[.SecretList[] | select(.Name | test("^satom/vpn/(siege|agence)-tunnel[12]-TM-"))] | length')"
# Minimum : l'alarme doit réagir à la perte d'UN tunnel (preuves #8 : avec Maximum, elle ne s'est pas déclenchée)
verifie C03.7 "Alarmes TunnelState des deux sites (Minimum < 1 : un tunnel perdu suffit), avec action SNS" "2 2" \
  "$(aws cloudwatch describe-alarms --alarm-names satom-vpn-siege-tunnels-TM satom-vpn-agence-tunnels-TM --output json \
     | jq -r '"\(.MetricAlarms | length) \([.MetricAlarms[] | select(.MetricName == "TunnelState" and .Statistic == "Minimum" and .Threshold == 1 and (.AlarmActions | length) > 0)] | length)"')"
verifie C03.8 "Métrique TunnelState publiée dans CloudWatch pour les deux connexions" "2" \
  "$(aws cloudwatch list-metrics --namespace AWS/VPN --metric-name TunnelState --output json \
     | jq --arg s "$VS" --arg a "$VA" '[.Metrics[] | select(.Dimensions | length == 1) | .Dimensions[0].Value | select(. == $s or . == $a)] | unique | length')"
# trafic réel : depuis l'adresse LAN de chaque routeur, par le tunnel, jusqu'à app-01 en prod
IPA=$(sortie_de prod calcul App01IpPrivee); RS=$(sortie vpn RouteurSiege); RA=$(sortie vpn RouteurAgence)
attendre_ssm "$RS"; attendre_ssm "$RA"
lan() { sur_instance "$1" "curl -s -m 5 --interface $2 http://${IPA}:8080/sante" | jq -r '.etat // empty' 2>/dev/null; }
verifie C03.9 "Mesure : siège et agence → app-01 (prod) sur 8080 par le VPN" "ok ok" "$(lan "$RS" 192.168.10.10) $(lan "$RA" 192.168.20.10)"
