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
# DORA : délai entre le commit et la fin de cette exécution ; fréquence et échecs se lisent dans l'historique des exécutions
if [ -n "${GITHUB_SHA:-}" ]; then
  T_COMMIT=$(git log -1 --format=%ct "$GITHUB_SHA"); MAINTENANT=$(date +%s)
  { echo; echo "| Indicateur DORA | Valeur |"; echo "|---|---|"
    echo "| Délai de mise en production (commit → fin de pipeline) | $(( (MAINTENANT - T_COMMIT) / 60 )) min |"
    echo "| Déploiement prod de cette exécution | ${RESULTAT_PROD:-non lancé} |"
    echo "| Stacks en dérive | ${DERIVE} |"; } >> "$J"
fi
cat "$J" >> "${GITHUB_STEP_SUMMARY:-/dev/null}"; cat "$J"
exit "$DERIVE"
