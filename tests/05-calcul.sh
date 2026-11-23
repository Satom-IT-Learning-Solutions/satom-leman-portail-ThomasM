#!/usr/bin/env bash
# Sprint 04 (2/2) : instances administrées par SSM (sans SSH), filtrage sortant mesuré depuis les instances
source "$(dirname "$0")/lib.sh"
W1=$(sortie calcul Web01); W2=$(sortie calcul Web02); A1=$(sortie calcul App01); IPA=$(sortie calcul App01IpPrivee)
P1=$(sortie vpc SubPrive1a); P2=$(sortie vpc SubPrive1b)
INST=$(aws ec2 describe-instances --instance-ids "$W1" "$W2" "$A1" --output json)
verifie T05.1 "3 instances en marche" "3" "$(jq '[.Reservations[].Instances[] | select(.State.Name=="running")] | length' <<<"$INST")"
verifie T05.2 "Placement : web-01 et app-01 en privé 1a, web-02 en privé 1b" \
  "app-01-${ENV}-TM=$P1 web-01-${ENV}-TM=$P1 web-02-${ENV}-TM=$P2" \
  "$(jq -r '[.Reservations[].Instances[] | "\(.Tags[] | select(.Key=="Name").Value)=\(.SubnetId)"] | sort | join(" ")' <<<"$INST")"
verifie T05.3 "Aucune IP publique, aucune clé SSH" "0" \
  "$(jq '[.Reservations[].Instances[] | select(.PublicIpAddress != null or .KeyName != null)] | length' <<<"$INST")"
verifie T05.4 "IMDSv2 obligatoire, disques chiffrés" "3 3" \
  "$(jq '[.Reservations[].Instances[] | select(.MetadataOptions.HttpTokens=="required")] | length' <<<"$INST") $(aws ec2 describe-volumes --filters Name=attachment.instance-id,Values="$W1","$W2","$A1" --query 'length(Volumes[?Encrypted])' --output text)"
N=0; for i in "$W1" "$W2" "$A1"; do attendre_ssm "$i" && N=$((N + 1)); done
verifie T05.5 "Agents SSM en ligne par les endpoints privés (administration sans SSH)" "3" "$N"
code() { [ "$1" = 000 ] && echo bloqué || echo joignable; }
# refus mesurés tôt : leurs alertes mettent plusieurs minutes à arriver dans CloudWatch Logs (vérifiées en T05.10)
DEBUT=$(( $(date +%s) * 1000 ))
verifie T05.9 "Mesure : domaines hors liste bloqués (HTTPS google.com, HTTP example.com)" "bloqué bloqué" \
  "$(code "$(sur_instance "$A1" "curl -s -o /dev/null -m 8 -w '%{http_code}' https://www.google.com")") $(code "$(sur_instance "$A1" "curl -s -o /dev/null -m 8 -w '%{http_code}' http://example.com")")"
# cloud-init status --wait : attend la fin des données utilisateur (nginx installé par le chemin filtré)
verifie T05.6 "Portail servi par web-01 et web-02 (/sante)" "200 200" \
  "$(sur_instance "$W1" "cloud-init status --wait >/dev/null 2>&1; curl -s -o /dev/null -w '%{http_code}' http://localhost/sante") $(sur_instance "$W2" "cloud-init status --wait >/dev/null 2>&1; curl -s -o /dev/null -w '%{http_code}' http://localhost/sante")"
verifie T05.7 "Mesure : web-02 (1b) → app-01 (1a) sur 8080" "ok" \
  "$(sur_instance "$W2" "curl -s -m 5 http://${IPA}:8080/sante" | jq -r '.etat // empty' 2>/dev/null)"
verifie T05.8 "Mesure : domaine de la liste blanche joignable (S3 régional, HTTPS)" "joignable" \
  "$(code "$(sur_instance "$A1" "curl -s -o /dev/null -m 10 -w '%{http_code}' https://s3.eu-north-1.amazonaws.com")")"
LG=$(sortie parefeu JournauxAlertes); R=absent
# --output json obligatoire : en texte, la CLI applique --query page par page, et filter-log-events renvoie souvent
# des pages vides (n vaudrait alors « 0 0 1 », que le test numérique rejetait en silence : cause des deux échecs de T05.10)
for _ in $(seq 1 60); do   # les alertes arrivent dans CloudWatch Logs avec quelques minutes de retard
  n=$(aws logs filter-log-events --log-group-name "$LG" --start-time "$DEBUT" \
        --filter-pattern "\"blocked\" \"${IPA}\"" --output json --query 'events[].eventId' | jq length)
  [ "${n:-0}" -gt 0 ] 2>/dev/null && { R=journalisé; break; }; sleep 10; done
verifie T05.10 "Refus journalisés par le pare-feu (alerte, source app-01)" "journalisé" "$R"
