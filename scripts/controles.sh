#!/usr/bin/env bash
# Étape 7 : détection de dérive sur toutes les stacks du projet, puis indicateurs DORA du déploiement.
set -uo pipefail
cd "$(dirname "$0")/.." || exit 1
J=docs/journal-pipeline.md
{ echo "## Exécution ${GITHUB_RUN_NUMBER:-local} — $(date -u +'%Y-%m-%d %H:%M UTC')"; echo
  echo "| Stack | État | Dérive |"; echo "|---|---|---|"; } > "$J"
DERIVE=0
for S in $(aws cloudformation list-stacks --stack-status-filter CREATE_COMPLETE UPDATE_COMPLETE \
             --query "StackSummaries[?starts_with(StackName,'satom-') && ends_with(StackName,'-TM')].StackName" --output text); do
  ID=$(aws cloudformation detect-stack-drift --stack-name "$S" --query StackDriftDetectionId --output text)
  for _ in $(seq 1 30); do
    R=$(aws cloudformation describe-stack-drift-detection-status --stack-drift-detection-id "$ID" --query '[DetectionStatus,StackDriftStatus]' --output text)
    [[ $R == DETECTION_IN_PROGRESS* ]] || break; sleep 5; done
  [[ $R == *DRIFTED* ]] && DERIVE=$((DERIVE+1))
  echo "| $S | $(aws cloudformation describe-stacks --stack-name "$S" --query 'Stacks[0].StackStatus' --output text) | ${R##*[[:space:]]} |" >> "$J"
done
# DORA : calculés sur tout l'historique de la pipeline (scripts/dora.py, définitions dans docs/journal.md)
{ echo; echo "Stacks en dérive : ${DERIVE} · déploiement prod de cette exécution : ${RESULTAT_PROD:-non lancé}"; echo
  if [ -n "${GITHUB_TOKEN:-}" ]; then python3 scripts/dora.py || echo "indicateurs DORA indisponibles"; fi; } >> "$J"
cat "$J" >> "${GITHUB_STEP_SUMMARY:-/dev/null}"; cat "$J"
exit "$DERIVE"
