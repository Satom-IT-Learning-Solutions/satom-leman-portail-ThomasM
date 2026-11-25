#!/usr/bin/env bash
# Sprint 08 : passerelle Direct Connect associée au TGW ; maquette de la voie principale et du secours (BGP, sur le VPN)
source "$(dirname "$0")/../lib.sh"
DX=$(sortie dx PasserelleDx); CP=$(sortie_de prod vpc CidrVpc)
verifie C04.1 "Passerelle dxgw-leman, ASN 64513, disponible" "dxgw-leman-TM 64513 available" \
  "$(aws directconnect describe-direct-connect-gateways --direct-connect-gateway-id "$DX" --query 'directConnectGateways[0].[directConnectGatewayName, amazonSideAsn, directConnectGatewayState]' --output text | tr '\t' ' ')"
verifie C04.2 "Association au TGW : seule la production est annoncée au datacenter" "associated $CP" \
  "$(aws directconnect describe-direct-connect-gateway-associations --direct-connect-gateway-id "$DX" --output json \
     | jq -r '.directConnectGatewayAssociations[0] | "\(.associationState) \([.allowedPrefixesToDirectConnectGateway[].cidr] | sort | join(" "))"')"
verifie C04.3 "Attachement Direct Connect du TGW associé à la table des sites" "$(sortie vpn TableSites)" \
  "$(aws ec2 describe-transit-gateway-attachments --filters Name=resource-id,Values="$DX" Name=resource-type,Values=direct-connect-gateway \
     --query 'TransitGatewayAttachments[0].Association.TransitGatewayRouteTableId' --output text)"
# maquette sur le routeur du siège : tunnel 1 = voie principale (local-pref 200), tunnel 2 = secours (100, AS-path allongé)
RS=$(sortie vpn RouteurSiege); attendre_ssm "$RS"
verifie C04.4 "Maquette : la production est jointe par la voie principale (local-pref 200), le secours reste prêt" "169.254.10.1 200 2" \
  "$(sur_instance "$RS" "vtysh -c 'show bgp ipv4 unicast ${CP} json' | jq -r '\"\(.paths[] | select(.bestpath.overall) | \"\(.nexthops[0].ip) \(.locPrf)\") \(.paths | length)\"'")"
verifie C04.5 "Maquette : préfixes filtrés, aucune route par défaut acceptée" "${CP} $(param CidrCornavin)" \
  "$(sur_instance "$RS" "vtysh -c 'show bgp ipv4 unicast json' | jq -r '.routes | keys | sort | join(\" \")'")"
