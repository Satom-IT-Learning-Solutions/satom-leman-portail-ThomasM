#!/usr/bin/env bash
# Sprint 12 : alarmes critiques avec action SNS et procédure, tableau de bord, sujet d'alertes chiffré
source "$(dirname "$0")/lib.sh"
SUJET=$(sortie alertes SujetAlertes)
ALARMES=$(aws cloudwatch describe-alarms --alarm-name-prefix "satom-${ENV}-" --output json)
verifie T08.1 "4 alarmes du portail, chacune avec actions SNS (alarme et retour) vers le sujet de l'environnement" "4 4" \
  "$(jq -r --arg s "$SUJET" '"\(.MetricAlarms | length) \([.MetricAlarms[] | select((.AlarmActions | index($s)) and (.OKActions | index($s)))] | length)"' <<<"$ALARMES")"
# chaque alarme cite sa procédure, et la procédure existe dans le dépôt
MANQUE=$(jq -r '.MetricAlarms[].AlarmDescription | capture("(?<r>docs/runbooks/[a-z0-9-]+\\.md)").r' <<<"$ALARMES" | sort -u | while read -r f; do [ -f "$f" ] || echo "$f"; done)
verifie T08.2 "Une procédure (runbook) existante pour chaque alarme" "aucune manquante" "${MANQUE:-aucune manquante}"
verifie T08.3 "Seuils = SLO : p95 > 0,5 s, taux d'erreur > 0,5 %" "0.5 0.5" \
  "$(jq -r '"\(.MetricAlarms[] | select(.AlarmName | endswith("slo-latence-TM")) | .Threshold) \(.MetricAlarms[] | select(.AlarmName | endswith("slo-erreurs-TM")) | .Threshold)"' <<<"$ALARMES")"
verifie T08.4 "Tableau de bord du portail publié (8 widgets)" "8" \
  "$(aws cloudwatch get-dashboard --dashboard-name "satom-portail-${ENV}-TM" --query DashboardBody --output text | jq '.widgets | length')"
verifie T08.5 "Sujet d'alertes chiffré par la clé KMS de l'environnement" "True" \
  "$(aws sns get-topic-attributes --topic-arn "$SUJET" --query 'Attributes.KmsMasterKeyId != null' --output text)"
# abonnement e-mail : présent si le secret ALERTE_EMAIL est défini ; à confirmer une fois par le lien reçu
aws sns list-subscriptions-by-topic --topic-arn "$SUJET" --output json \
  | jq -r '"abonnements e-mail : \([.Subscriptions[] | select(.Protocol == "email")] | length), dont en attente de confirmation : \([.Subscriptions[] | select(.SubscriptionArn == "PendingConfirmation")] | length)"' > "$RAISON_FICHIER"
# un abonnement « PendingConfirmation » ne reçoit rien (25.11 : alertes de prod de 15:10 à 15:30 publiées, aucune remise).
# Exigé en prod ; en dev, l'abonnement est recréé à chaque reprise (rto-dev) et reste en attente jusqu'au clic.
if [ "$ENV" = prod ]; then FILTRE='.SubscriptionArn != "PendingConfirmation"'; LIB="Abonnement e-mail CONFIRMÉ au sujet d'alertes"
else FILTRE='true'; LIB="Abonnement e-mail au sujet d'alertes (confirmation exigée en prod seulement)"; fi
verifie T08.6 "$LIB" "≥ 1" \
  "$([ "$(aws sns list-subscriptions-by-topic --topic-arn "$SUJET" --output json \
        | jq "[.Subscriptions[] | select(.Protocol == \"email\" and ($FILTRE))] | length")" -ge 1 ] && echo '≥ 1' || echo 0)"
