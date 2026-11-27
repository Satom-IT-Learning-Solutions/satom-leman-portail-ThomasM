#!/usr/bin/env bash
# Preuves mesurées des sprints 07 à 13 (workflow manuel « preuves », environnement prod : validation requise).
# Usage : scripts/preuves.sh <charge|dast|lighthouse|cache|panne-cible|panne-prod|coupure-vpn|conformite|disponibilite>
# Chaque scénario écrit preuves/<scénario>.md (tableau Markdown, repris dans docs/mesures/) ; code retour 0 si l'objectif est atteint.
set -uo pipefail
SCENARIO=${1:?usage : preuves.sh <scénario>}
cd "$(dirname "$0")/.." || exit 1
export ENV=prod RAPPORT=/dev/null
# shellcheck source=tests/lib.sh
source tests/lib.sh
mkdir -p preuves; SORTIE="preuves/${SCENARIO}.md"
CF="https://$(sortie_de prod portail CloudFrontDomaine)"
maintenant() { date +%s; }
horodatage() { date -u +'%H:%M:%S UTC'; }
ligne() { printf '| %s | %s |\n' "$1" "$2" >> "$SORTIE"; }
entete() { { echo "## Preuve : $1 — $(date -u +'%Y-%m-%d %H:%M UTC') — ${GITHUB_SHA:-local}"; echo; echo "| Mesure | Valeur |"; echo "|---|---|"; } > "$SORTIE"; }
verdict() { { echo; echo "**Objectif : $1 — $([ "$2" = 0 ] && echo atteint || echo 'NON atteint')**"; } >> "$SORTIE"; return "$2"; }

k6_resume() {  # fichier de résumé k6 → lignes du tableau
  local f=$1
  ligne "Requêtes" "$(jq -r '.metrics.http_reqs.count' "$f")"
  ligne "Latence médiane / p95 / p99 / max" "$(jq -r '.metrics.http_req_duration | "\(.med|round) / \(.["p(95)"]|round) / \(.["p(99)"]|round) / \(.max|round) ms"' "$f")"
  ligne "Taux d'erreur" "$(jq -r '.metrics.http_req_failed.value * 10000 | round / 100 | tostring + " %"' "$f")"
}

case "$SCENARIO" in
charge)   # sprint 09 / G3 : SLO sous charge, côté client (CloudFront) et côté serveur (ALB)
  entete "charge k6 sur le portail de production (SLO p95 < 500 ms, p99 < 1 s, erreurs < 0,5 %)"
  DEBUT=$(maintenant)
  k6 run -q --summary-export preuves/charge-k6.json -e CIBLE="$CF" -e DUREE=2m -e VUS=3 tests/charge/portail.js > preuves/charge-k6.txt 2>&1; RC=$?
  ligne "Durée / utilisateurs virtuels" "2 min / 3"
  k6_resume preuves/charge-k6.json
  sleep 60   # métriques de l'ALB publiées à la minute
  ligne "ALB : TargetResponseTime p95 / p99 (CloudWatch, pendant le test)" "$(aws cloudwatch get-metric-statistics --namespace AWS/ApplicationELB --metric-name TargetResponseTime \
      --dimensions Name=LoadBalancer,Value="$(sortie_de prod portail AlbFullName)" --start-time "$(date -u -d "@$DEBUT" +%FT%TZ)" --end-time "$(date -u +%FT%TZ)" \
      --period 300 --extended-statistics p95 p99 --output json | jq -r '[.Datapoints[].ExtendedStatistics] | if length == 0 then "pas encore publié" else "\(map(.p95) | max * 1000 | round) / \(map(.p99) | max * 1000 | round) ms" end')"
  verdict "seuils k6 respectés" "$RC" ;;

dast)     # sprint 09 / G3 : ZAP en mode baseline, 0 alerte haute
  entete "DAST ZAP baseline sur le portail de production"
  docker run --rm -u root -v "$PWD/preuves:/zap/wrk:rw" ghcr.io/zaproxy/zaproxy:stable \
    zap-baseline.py -t "$CF/" -r zap.html -J zap.json -I -m 2 > preuves/zap.txt 2>&1
  for r in 3 2 1 0; do ligne "Alertes de risque $r ($(case $r in 3) echo haut;; 2) echo moyen;; 1) echo faible;; 0) echo info;; esac))" \
    "$(jq --arg r "$r" '[.site[].alerts[] | select(.riskcode == $r)] | length' preuves/zap.json)"; done
  jq -r '.site[].alerts[] | select((.riskcode | tonumber) >= 2) | "| détail | \(.name) (risque \(.riskcode)) |"' preuves/zap.json >> "$SORTIE"
  HAUTES=$(jq '[.site[].alerts[] | select(.riskcode == "3")] | length' preuves/zap.json)
  verdict "0 alerte haute" "$([ "$HAUTES" = 0 ] && echo 0 || echo 1)" ;;

lighthouse)  # sprint 11 : Performance ≥ 85, Accessibilité ≥ 90 sur la page d'accueil
  entete "Lighthouse sur la page d'accueil (Performance ≥ 85, Accessibilité ≥ 90)"
  npx -y lighthouse@12 "$CF/" --only-categories=performance,accessibility,best-practices --output=json --output-path=preuves/lighthouse.json \
    --chrome-flags="--headless=new --no-sandbox" --quiet > preuves/lighthouse.txt 2>&1
  P=$(jq '.categories.performance.score * 100 | round' preuves/lighthouse.json); A=$(jq '.categories.accessibility.score * 100 | round' preuves/lighthouse.json)
  ligne "Performance" "$P"; ligne "Accessibilité" "$A"; ligne "Bonnes pratiques" "$(jq '.categories["best-practices"].score * 100 | round' preuves/lighthouse.json)"
  ligne "LCP / TBT / CLS" "$(jq -r '.audits | "\(.["largest-contentful-paint"].displayValue) / \(.["total-blocking-time"].displayValue) / \(.["cumulative-layout-shift"].displayValue)"' preuves/lighthouse.json)"
  verdict "Performance ≥ 85 et Accessibilité ≥ 90" "$([ "$P" -ge 85 ] && [ "$A" -ge 90 ] && echo 0 || echo 1)" ;;

cache)    # sprint 11 : x-cache et CacheHitRate (> 80 %)
  entete "taux de cache CloudFront des ressources statiques"
  HIT=0; for _ in $(seq 1 50); do curl -sI -m 10 "$CF/static/style.css" | grep -qi '^x-cache: Hit from cloudfront' && HIT=$((HIT + 1)); done
  ligne "x-cache « Hit from cloudfront » (50 requêtes sur /static/style.css)" "${HIT}/50 ($((HIT * 2)) %)"
  ligne "Exemple d'en-têtes" "$(curl -sI -m 10 "$CF/static/style.css" | grep -iE '^(x-cache|age|cache-control):' | tr -d '\r' | tr '\n' ' ')"
  ligne "CacheHitRate CloudFront (us-east-1, dernière heure)" "$(aws cloudwatch get-metric-statistics --region us-east-1 --namespace AWS/CloudFront --metric-name CacheHitRate \
      --dimensions Name=DistributionId,Value="$(sortie_de prod portail CloudFrontId)" Name=Region,Value=Global --start-time "$(date -u -d '-1 hour' +%FT%TZ)" \
      --end-time "$(date -u +%FT%TZ)" --period 3600 --statistics Average --output json | jq -r '[.Datapoints[].Average] | if length == 0 then "pas encore publié" else "\(max | round) %" end')"
  ligne "Note" "le portail lui-même n'est pas mis en cache (dynamique) ; seul /static/* l'est"
  verdict "> 80 % sur les ressources statiques" "$([ $((HIT * 2)) -gt 80 ] && echo 0 || echo 1)" ;;

panne-cible)  # sprint 09 : panne simulée d'une cible pendant la charge ; délai de bascule et erreurs côté client
  entete "panne de web-01 (prod) pendant une charge k6"
  TG=$(sortie_de prod portail GroupeWebArn); W1=$(sortie_de prod calcul Web01)
  k6 run -q --summary-export preuves/panne-cible-k6.json -e CIBLE="$CF" -e DUREE=3m -e VUS=3 tests/charge/portail.js > preuves/panne-cible-k6.txt 2>&1 &
  K6=$!; sleep 30
  T0=$(maintenant); sur_instance "$W1" "systemctl stop nginx" >/dev/null; ligne "nginx arrêté sur web-01" "$(horodatage)"
  T1=""; for _ in $(seq 1 60); do
    [ "$(aws elbv2 describe-target-health --target-group-arn "$TG" --targets Id="$W1" --query 'TargetHealthDescriptions[0].TargetHealth.State' --output text)" = unhealthy ] && { T1=$(maintenant); break; }; sleep 2; done
  ligne "web-01 retiré par l'ALB (unhealthy) après" "${T1:+$((T1 - T0)) s}"
  sleep 60; sur_instance "$W1" "systemctl start nginx" >/dev/null; T2=$(maintenant); ligne "nginx redémarré" "$(horodatage)"
  T3=""; for _ in $(seq 1 60); do
    [ "$(aws elbv2 describe-target-health --target-group-arn "$TG" --targets Id="$W1" --query 'TargetHealthDescriptions[0].TargetHealth.State' --output text)" = healthy ] && { T3=$(maintenant); break; }; sleep 2; done
  ligne "web-01 réintégré après" "${T3:+$((T3 - T2)) s}"
  wait "$K6"; ligne "Durée / utilisateurs virtuels" "3 min / 3"; k6_resume preuves/panne-cible-k6.json
  ERR=$(jq '.metrics.http_req_failed.passes' preuves/panne-cible-k6.json); ligne "Requêtes en erreur pendant la panne" "$ERR"
  # l'ALB ne rejoue pas une requête échouée : les erreurs se limitent à la fenêtre de détection (intervalle × 2 échecs)
  ligne "Fenêtre de détection configurée (intervalle × échecs)" "$(aws elbv2 describe-target-groups --target-group-arns "$TG" --query 'TargetGroups[0].[HealthCheckIntervalSeconds, UnhealthyThresholdCount]' --output text | awk '{print $1 " s × " $2 " = " $1 * $2 " s"}')"
  ligne "Note" "seuil 0,5 % d'erreurs = SLO sous charge nominale (scénario charge) ; pour une panne simulée, l'énoncé fixe le temps de bascule < 60 s"
  # objectif de l'énoncé (section 3.3) : temps de bascule après panne simulée < 60 s, et retour de la cible mesuré
  verdict "temps de bascule après panne simulée < 60 s, cible réintégrée" "$([ -n "$T1" ] && [ $((T1 - T0)) -lt 60 ] && [ -n "$T3" ] && echo 0 || echo 1)" ;;

panne-prod)   # sprints 10 et 12 : panne totale du portail de prod → bascule DNS (< 60 s) et alerte 5xx (< 5 min)
  entete "panne du portail de production (nginx arrêté sur web-01 et web-02)"
  ZP=$(sortie_de commun dns ZonePubliqueId); NS=$(aws route53 get-hosted-zone --id "$ZP" --query 'DelegationSet.NameServers[0]' --output text)
  NOM="etat.portail.$(jq -r .ZonePublique parameters/commun.json)"; W1=$(sortie_de prod calcul Web01); W2=$(sortie_de prod calcul Web02)
  etat() { dig +short TXT "$NOM" "@$NS" | tr -d '"'; }
  ALARME=satom-prod-alb-5xx-TM; SUJET=satom-alertes-prod-TM
  etat_alarme() { aws cloudwatch describe-alarms --alarm-names "$ALARME" --query 'MetricAlarms[0].StateValue' --output text; }
  # une preuve précédente (panne-cible) peut avoir laissé l'alarme en ALARM : sans retour à OK, aucune transition à mesurer
  for _ in $(seq 1 60); do [ "$(etat_alarme)" = OK ] && break; sleep 10; done
  ligne "Alarme $ALARME avant la panne" "$(etat_alarme)"
  ligne "Réponse DNS avant la panne" "$(etat)"
  T0=$(maintenant); sur_instance "$W1" "systemctl stop nginx" >/dev/null; sur_instance "$W2" "systemctl stop nginx" >/dev/null
  ligne "Panne provoquée" "$(horodatage)"
  TD=""; TA=""
  for _ in $(seq 1 180); do   # 6 minutes au plus ; des requêtes entretiennent les 5xx de l'ALB
    curl -s -o /dev/null -m 5 "$CF/sante"
    [ -z "$TD" ] && [ "$(etat)" = secours-dev ] && TD=$(maintenant)
    [ -z "$TA" ] && [ "$(etat_alarme)" = ALARM ] && TA=$(maintenant)
    [ -n "$TD" ] && [ -n "$TA" ] && break; sleep 2; done
  ligne "Bascule DNS vers le secours (etat.portail = secours-dev) après" "${TD:+$((TD - T0)) s}"
  ligne "Alarme satom-prod-alb-5xx-TM en ALARM après" "${TA:+$((TA - T0)) s (publication sur le sujet SNS à cet instant)}"
  sur_instance "$W1" "systemctl start nginx" >/dev/null; sur_instance "$W2" "systemctl start nginx" >/dev/null; T2=$(maintenant)
  ligne "Service rétabli" "$(horodatage)"
  TR=""; for _ in $(seq 1 90); do [ "$(etat)" = prod ] && { TR=$(maintenant); break; }; sleep 2; done
  ligne "Retour DNS sur la production après" "${TR:+$((TR - T2)) s}"
  # preuve d'envoi : notifications remises par SNS à l'abonnement e-mail dans les 2 minutes qui suivent l'alarme
  # (métrique publiée par SNS avec 1 à 2 minutes de retard : jusqu'à 5 minutes d'attente)
  NE=0
  if [ -n "$TA" ]; then
    for _ in $(seq 1 30); do
      NE=$(aws cloudwatch get-metric-statistics --namespace AWS/SNS --metric-name NumberOfNotificationsDelivered \
        --dimensions Name=TopicName,Value="$SUJET" --start-time "$(date -u -d "@$((TA / 60 * 60))" +%FT%TZ)" \
        --end-time "$(date -u -d "@$((TA / 60 * 60 + 180))" +%FT%TZ)" --period 60 --statistics Sum \
        --query 'sum(Datapoints[].Sum)' --output text)
      [ "${NE%.*}" -ge 1 ] 2>/dev/null && break; NE=0; sleep 10; done
  fi
  ligne "Notifications remises par SNS à l'abonnement e-mail (minute de l'alarme et 2 suivantes)" "${NE%.*}"
  ligne "Réception dans la boîte" "à relever (objectif < 5 min après $(date -u -d "@$T0" +'%H:%M:%S UTC'))"
  OK=1; [ -n "$TD" ] && [ $((TD - T0)) -lt 60 ] && [ -n "$TA" ] && [ $((TA - T0)) -lt 300 ] && [ "${NE%.*}" -ge 1 ] 2>/dev/null && OK=0
  verdict "bascule DNS < 60 s, alarme < 5 min et notification e-mail remise par SNS" "$OK" ;;

coupure-vpn)  # sprints 07 et 08 : coupure du tunnel principal du siège ; bascule BGP, interruption, alarme TunnelState
  entete "coupure du tunnel 1 (voie principale) du siège"
  RS=$(sortie_de commun vpn RouteurSiege); VS=$(sortie_de commun vpn VpnSiege); IPA=$(sortie_de prod calcul App01IpPrivee)
  attendre_ssm "$RS"
  # sonde côté site : une requête par seconde vers app-01 depuis le réseau du siège, pendant 15 minutes
  # setsid : la sonde survit à la fin de la commande SSM qui la lance
  sur_instance "$RS" "rm -f /tmp/sonde.txt; setsid nohup /bin/bash -c 'for i in \$(seq 1 900); do if curl -sf -m 2 -o /dev/null --interface 192.168.10.10 http://${IPA}:8080/sante; then c=200; else c=000; fi; echo \"\$(date +%s) \$c\" >> /tmp/sonde.txt; sleep 1; done' > /dev/null 2>&1 < /dev/null &" >/dev/null
  sleep 20
  T1IP=$(sur_instance "$RS" "awk '/remote_addrs/ {print \$3; exit}' /etc/swanctl/conf.d/aws.conf")
  T0=$(maintenant); sur_instance "$RS" "iptables -I INPUT -s ${T1IP} -j DROP; iptables -I OUTPUT -d ${T1IP} -j DROP" >/dev/null
  ligne "Tunnel 1 coupé (IKE/NAT-T bloqués vers ${T1IP%.*}.x)" "$(horodatage)"
  TB=""; TA=""
  for _ in $(seq 1 120); do   # 12 minutes au plus (l'alarme évalue des périodes de 5 minutes)
    [ -z "$TB" ] && [ "$(sur_instance "$RS" "vtysh -c 'show bgp ipv4 unicast $(sortie_de prod vpc CidrVpc) json' | jq -r '.paths[] | select(.bestpath.overall) | .nexthops[0].ip'")" = 169.254.10.5 ] && TB=$(maintenant)
    [ -z "$TA" ] && [ "$(aws cloudwatch describe-alarms --alarm-names satom-vpn-siege-tunnels-TM --query 'MetricAlarms[0].StateValue' --output text)" = ALARM ] && TA=$(maintenant)
    [ -n "$TB" ] && [ -n "$TA" ] && break; sleep 6; done
  ligne "Route vers la prod basculée sur le secours (169.254.10.5) après" "${TB:+$((TB - T0)) s}"
  ligne "Tunnels côté AWS" "$(aws ec2 describe-vpn-connections --vpn-connection-ids "$VS" --output json | jq -r '[.VpnConnections[0].VgwTelemetry[].Status] | join(" / ")')"
  ligne "Alarme satom-vpn-siege-tunnels-TM en ALARM après" "${TA:+$((TA - T0)) s}"
  sur_instance "$RS" "iptables -D INPUT -s ${T1IP} -j DROP; iptables -D OUTPUT -d ${T1IP} -j DROP; swanctl --initiate --child aws1 >/dev/null 2>&1 || true" >/dev/null
  T2=$(maintenant); ligne "Tunnel 1 rétabli" "$(horodatage)"
  TU=""; for _ in $(seq 1 60); do
    [ "$(aws ec2 describe-vpn-connections --vpn-connection-ids "$VS" --output json | jq '[.VpnConnections[0].VgwTelemetry[] | select(.Status == "UP")] | length')" = 2 ] && { TU=$(maintenant); break; }; sleep 10; done
  ligne "Retour à 2 tunnels sur 2 après" "${TU:+$((TU - T2)) s}"
  # interruption vue du site : plus longue suite de secondes sans réponse 200 pendant la coupure
  sur_instance "$RS" "cat /tmp/sonde.txt" > preuves/coupure-vpn-sonde.txt
  ligne "Interruption maximale vue du siège (requêtes 1/s vers app-01)" "$(awk -v t0="$T0" '$1 >= t0 { if ($2 != 200) { n++; if (n > m) m = n } else n = 0 } END { print m + 0 " s" }' preuves/coupure-vpn-sonde.txt)"
  ligne "Requêtes en échec / total pendant la mesure" "$(awk -v t0="$T0" '$1 >= t0 { t++; if ($2 != 200) e++ } END { print e + 0 " / " t + 0 }' preuves/coupure-vpn-sonde.txt)"
  verdict "bascule sur le secours et alarme TunnelState déclenchée" "$([ -n "$TB" ] && [ -n "$TA" ] && echo 0 || echo 1)" ;;

disponibilite)   # SLO de l'énoncé : disponibilité ≥ 99,5 % et budget d'erreur < 100 %, sur l'historique CloudWatch de la prod
  entete "disponibilité et budget d'erreur de la prod (SLO 99,5 %), sur l'historique CloudWatch"
  HC=$(sortie_de commun dns SanteProd); ALBN=$(sortie_de prod portail AlbFullName)
  FIN=$(( $(maintenant) / 60 * 60 ))
  CREA=$(date -d "$(aws cloudformation describe-stacks --stack-name satom-commun-dns-TM --query 'Stacks[0].CreationTime' --output text)" +%s)
  DEBUT=$(( (CREA / 60 + 10) * 60 ))   # 10 min après la création du contrôle de santé
  [ $((FIN - DEBUT)) -gt $((14 * 86400)) ] && DEBUT=$((FIN - 14 * 86400))   # points à la minute conservés 15 jours
  iso() { date -u -d "@$1" +%FT%TZ; }
  # 1) disponibilité vue de l'extérieur : statut du contrôle de santé Route 53 (métriques en us-east-1), minute par minute
  : > preuves/sante.txt
  for ((t = DEBUT; t < FIN; t += 86400)); do   # 1 440 points au plus par appel
    f=$(( t + 86400 < FIN ? t + 86400 : FIN ))
    aws cloudwatch get-metric-statistics --region us-east-1 --namespace AWS/Route53 --metric-name HealthCheckStatus \
      --dimensions Name=HealthCheckId,Value="$HC" --start-time "$(iso "$t")" --end-time "$(iso "$f")" \
      --period 60 --statistics Minimum --output json | jq -r '.Datapoints[] | "\(.Timestamp) \(.Minimum)"' >> preuves/sante.txt
  done
  sort -o preuves/sante.txt preuves/sante.txt
  TOT=$(( (FIN - DEBUT) / 60 )); MES=$(wc -l < preuves/sante.txt); KO=$(awk '$2 < 1' preuves/sante.txt | wc -l)
  ligne "Fenêtre mesurée" "$(iso "$DEBUT") → $(iso "$FIN") ($((TOT / 60)) h $((TOT % 60)) min)"
  ligne "Minutes mesurées / minutes indisponibles" "$MES / $KO"
  ligne "Périodes indisponibles (UTC)" "$(awk '$2 < 1 {print substr($1, 1, 16)}' preuves/sante.txt | awk -F'[T:]' '
      { m = $2 * 60 + $3; d = $1 } NR > 1 && (d != pd || m != pm + 1) { printf "%s %s → %02d:%02d (%d min) ; ", pd, deb, int(pm / 60), pm % 60, n; n = 0 }
      { if (n == 0) deb = sprintf("%02d:%02d", int(m / 60), m % 60); n++; pd = d; pm = m }
      END { if (n) printf "%s %s → %02d:%02d (%d min)", pd, deb, int(pm / 60), pm % 60, n }')"
  DISPO=$(awk -v m="$MES" -v k="$KO" 'BEGIN { printf "%.3f", (m > 0 ? 100 * (m - k) / m : 0) }')
  CONSO=$(awk -v m="$MES" -v k="$KO" 'BEGIN { printf "%.0f", (m > 0 ? 100 * k / (0.005 * m) : 0) }')
  ligne "**Disponibilité** (objectif ≥ 99,5 %)" "**${DISPO/./,} %**"
  ligne "**Budget d'erreur consommé** (0,5 % de la fenêtre = $(awk -v m="$MES" 'BEGIN { printf "%.0f", 0.005 * m }') min)" "**${CONSO} %**"
  # 2) budget d'erreur en requêtes : 5xx de l'ALB et des cibles rapportés au nombre de requêtes
  somme() { aws cloudwatch get-metric-statistics --namespace AWS/ApplicationELB --metric-name "$1" \
      --dimensions Name=LoadBalancer,Value="$ALBN" --start-time "$(iso "$DEBUT")" --end-time "$(iso "$FIN")" \
      --period 3600 --statistics Sum --output json | jq '[.Datapoints[].Sum] | add // 0 | floor'; }
  REQ=$(somme RequestCount); E5=$(( $(somme HTTPCode_ELB_5XX_Count) + $(somme HTTPCode_Target_5XX_Count) ))
  ligne "Requêtes / réponses 5xx (ALB et cibles)" "$REQ / $E5"
  ligne "Taux d'erreur 5xx sur la fenêtre (objectif < 0,5 %)" "$(awk -v r="$REQ" -v e="$E5" 'BEGIN { printf "%.3f %%", (r > 0 ? 100 * e / r : 0) }' | tr . ,)"
  ligne "Note" "les pannes provoquées par les preuves (panne-prod, panne-cible) sont comptées comme de vraies pannes ; la fenêtre est plus courte que le mois du SLO, car l'environnement est reconstruit puis détruit pendant la formation"
  verdict "disponibilité ≥ 99,5 % et budget d'erreur consommé < 100 %" "$(awk -v d="$DISPO" -v c="$CONSO" -v m="$MES" 'BEGIN { print (m > 0 && d >= 99.5 && c < 100) ? 0 : 1 }')" ;;

conformite)   # sprint 12 / G4 : services de conformité du compte (lecture seule) et score de nos ressources
  entete "conformité (GuardDuty, Security Hub CIS, Config)"
  ligne "GuardDuty (détecteurs dans la région)" "$(aws guardduty list-detectors --query 'length(DetectorIds)' --output text 2>&1 | head -1)"
  ligne "Config (enregistreurs actifs)" "$(aws configservice describe-configuration-recorder-status --query 'length(ConfigurationRecordersStatus[?recording])' --output text 2>&1 | head -1)"
  if aws securityhub describe-hub >/dev/null 2>&1; then
    ligne "Security Hub" "activé ; normes : $(aws securityhub get-enabled-standards --query 'StandardsSubscriptions[].StandardsArn' --output text | tr '\t' '\n' | sed -E 's#.*standards/##' | tr '\n' ' ')"
    aws securityhub get-findings --max-items 2000 --output json --filters '{"ResourceTags":[{"Key":"Equipe","Value":"TM","Comparison":"EQUALS"}],"RecordState":[{"Value":"ACTIVE","Comparison":"EQUALS"}],"ComplianceStatus":[{"Value":"PASSED","Comparison":"EQUALS"},{"Value":"FAILED","Comparison":"EQUALS"}]}' > preuves/securityhub.json
    P=$(jq '[.Findings[] | select(.Compliance.Status == "PASSED")] | length' preuves/securityhub.json); F=$(jq '[.Findings[] | select(.Compliance.Status == "FAILED")] | length' preuves/securityhub.json)
    S=$(( (P + F) > 0 ? P * 100 / (P + F) : 0 ))
    ligne "Contrôles sur les ressources Equipe=TM : réussis / échoués" "$P / $F (score ${S} %)"
    jq -r '[.Findings[] | select(.Compliance.Status == "FAILED") | .Compliance.SecurityControlId // .GeneratorId] | group_by(.) | map("| contrôle en échec | \(.[0]) (\(length)) |") | .[]' preuves/securityhub.json >> "$SORTIE"
    verdict "score ≥ 90 %" "$([ "$S" -ge 90 ] && echo 0 || echo 1)"
  else
    ligne "Security Hub" "non activé dans le compte partagé (activation réservée au propriétaire du compte, ADR 0017) : score du compte non mesurable"
    # mesure de remplacement (ADR 0017) : conformité de nos ressources, mesurée sur les templates déployés par Checkov
    checkov -d templates --framework cloudformation --skip-download -o json > preuves/checkov.json 2>/dev/null
    jq 'if type == "array" then .[0] else . end' preuves/checkov.json > preuves/checkov-cfn.json
    P=$(jq '.summary.passed' preuves/checkov-cfn.json); F=$(jq '.summary.failed' preuves/checkov-cfn.json); X=$(jq '.summary.skipped' preuves/checkov-cfn.json)
    if [ "$P" = null ] || [ $((P + F)) -eq 0 ]; then
      ligne "Checkov (mesure de remplacement)" "échec de l'analyse, voir preuves/checkov.json"
      verdict "score ≥ 90 % (aucune mesure obtenue)" 1
    else
      S=$(( P * 100 / (P + F) )); SX=$(( P * 1000 / (P + F + X) ))
      DECL=$(grep -rh "^ *- id: CKV" templates | wc -l); COMM=$(grep -rh -A1 "^ *- id: CKV" templates | grep -c "comment:")
      ligne "Checkov $(jq -r '.summary.checkov_version' preuves/checkov-cfn.json) sur templates/ (commit déployé) : réussis / échoués / exemptés" "$P / $F / $X"
      ligne "Score sur les contrôles appliqués" "${S} %"
      ligne "Score en comptant les exemptions comme des échecs" "$((SX / 10)),$((SX % 10)) %"
      ligne "Exemptions déclarées dans les templates avec une justification" "$COMM sur $DECL"
      jq -r '[(.results.skipped_checks // [])[] | "\(.check_id) · \(.check_name)"] | group_by(.) | map("| exemption | \(.[0]) (\(length)) |") | .[]' preuves/checkov-cfn.json >> "$SORTIE"
      jq -r '[(.results.failed_checks // [])[] | "\(.check_id) · \(.resource)"] | map("| contrôle en échec | \(.) |") | .[]' preuves/checkov-cfn.json >> "$SORTIE"
      # objectif tenu sur la mesure la plus stricte (exemptions comptées comme des échecs)
      verdict "score ≥ 90 %, exemptions comptées comme des échecs (mesure de remplacement, Security Hub absent)" "$([ "$SX" -ge 900 ] && [ "$COMM" -eq "$DECL" ] && echo 0 || echo 1)"
    fi
  fi ;;

*) echo "scénario inconnu : $SCENARIO" >&2; exit 2 ;;
esac
RC=$?
cat "$SORTIE"; [ -n "${GITHUB_STEP_SUMMARY:-}" ] && cat "$SORTIE" >> "$GITHUB_STEP_SUMMARY"
exit "$RC"
