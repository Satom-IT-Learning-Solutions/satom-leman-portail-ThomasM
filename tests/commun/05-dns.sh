#!/usr/bin/env bash
# Sprint 10 : zone publique (bascule prod → dev), zone privée de production, temps de résolution, dig intérieur et extérieur
source "$(dirname "$0")/../lib.sh"
ZP=$(sortie dns ZonePubliqueId); ZV=$(sortie dns ZonePriveeId); HC=$(sortie dns SanteProd)
NOM=$(param ZonePublique); PRIV=$(param ZonePrivee)
NS=$(aws route53 get-hosted-zone --id "$ZP" --query 'DelegationSet.NameServers[0]' --output text)
verifie C05.1 "Zone publique ${NOM} servie par 4 serveurs de noms Route 53" "4" \
  "$(aws route53 get-hosted-zone --id "$ZP" --query 'length(DelegationSet.NameServers)' --output text)"
# aucune adresse privée (RFC 1918) ni nom interne publiés par la zone publique
verifie C05.2 "Zone publique : aucun enregistrement vers une adresse privée ou un nom interne" "0" \
  "$(aws route53 list-resource-record-sets --hosted-zone-id "$ZP" --output json | jq '[.ResourceRecordSets[] | (.ResourceRecords // [])[].Value, (.AliasTarget.DNSName // empty)
     | select(test("^(10\\.|172\\.(1[6-9]|2[0-9]|3[01])\\.|192\\.168\\.)|\\.internal\\.?$"))] | length')"
verifie C05.3 "Contrôle de santé rapide : HTTPS /sante, toutes les 10 s, 2 échecs" "HTTPS 443 /sante 10 2" \
  "$(aws route53 get-health-check --health-check-id "$HC" --query 'HealthCheck.HealthCheckConfig.[Type, Port, ResourcePath, RequestInterval, FailureThreshold]' --output text | tr '\t' ' ')"
SAIN=0; for _ in $(seq 1 18); do   # les vérificateurs de Route 53 rendent leur premier avis en 1 à 3 minutes
  SAIN=$(aws route53 get-health-check-status --health-check-id "$HC" --output json | jq '[.HealthCheckObservations[] | select(.StatusReport.Status | startswith("Success"))] | length')
  [ "$SAIN" -gt 0 ] 2>/dev/null && break; sleep 10; done
verifie C05.4 "Origine de production jugée saine par les vérificateurs Route 53" "saine" "$([ "${SAIN:-0}" -gt 0 ] && echo saine || echo "aucun succès")"
verifie C05.5 "Bascule : portail et etat.portail en PRIMARY (prod, contrôlé) / SECONDARY (dev)" "A:PRIMARY:prod:1 A:SECONDARY:secours-dev:0 TXT:PRIMARY:prod:1 TXT:SECONDARY:secours-dev:0" \
  "$(aws route53 list-resource-record-sets --hosted-zone-id "$ZP" --output json | jq -r '[.ResourceRecordSets[] | select(.Failover)
     | "\(.Type):\(.Failover):\(.SetIdentifier):\(if .HealthCheckId then 1 else 0 end)"] | sort | join(" ")')"
command -v dig >/dev/null || sudo apt-get install -y -q dnsutils >/dev/null 2>&1
verifie C05.6 "dig extérieur : etat.portail répond « prod » (origine principale saine)" '"prod"' "$(dig +short TXT "etat.portail.${NOM}" "@${NS}")"
MS=$(dig "portail.${NOM}" A "@${NS}" | awk '/Query time:/ {print $4}')
echo "temps de résolution : ${MS} ms depuis le runner GitHub" > "$RAISON_FICHIER"
verifie C05.7 "Temps de résolution du portail < 100 ms (serveur de noms de la zone)" "< 100 ms" "$([ "${MS:-999}" -lt 100 ] && echo '< 100 ms' || echo "${MS} ms")"
verifie C05.8 "Zone privée ${PRIV} associée au seul VPC de production" "$(sortie_de prod vpc VpcId)" \
  "$(aws route53 get-hosted-zone --id "$ZV" --output json | jq -r '[.VPCs[].VPCId] | join(" ")')"
# dig intérieur : résolution par le résolveur du VPC, depuis web-01 de production (python3, sans paquet à installer)
W1=$(sortie_de prod calcul Web01); IPA=$(sortie_de prod calcul App01IpPrivee)
R=$(sur_instance "$W1" "python3 -c \"import socket, time; t = time.perf_counter(); ip = socket.gethostbyname('app.${PRIV}'); print(ip, round((time.perf_counter() - t) * 1000, 1))\"")
echo "app.${PRIV} → ${R% *} en ${R#* } ms (depuis web-01, résolveur du VPC)" > "$RAISON_FICHIER"
verifie C05.9 "dig intérieur : app.${PRIV} → app-01 depuis le VPC de production" "$IPA" "${R% *}"
