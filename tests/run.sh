#!/usr/bin/env bash
# Lance les tests d'un environnement ; rapport Markdown dans tests/resultats-<env>.md ; code retour = nombre d'échecs.
# Usage : tests/run.sh <dev|prod> [NN ...]     SONDES=0 pour sauter les mesures Reachability Analyzer
set -uo pipefail
cd "$(dirname "$0")/.." || exit 1
export ENV=${1:?usage : run.sh dev|prod}; shift
export RAPPORT="tests/resultats-${ENV}.md" ECHECS; ECHECS=$(mktemp)
{ echo "## Tests ${ENV} — $(date -u +'%Y-%m-%d %H:%M UTC') — ${GITHUB_SHA:-local}"; echo
  echo "| ID | Contrôle | Attendu | Obtenu | Résultat |"; echo "|---|---|---|---|---|"; } > "$RAPPORT"
# sondes laissées par une exécution interrompue : supprimées avant de tester
for e in $(aws ec2 describe-network-interfaces --filters "Name=tag:Name,Values=sonde-*-${ENV}-TM" Name=status,Values=available \
             --query 'NetworkInterfaces[].NetworkInterfaceId' --output text); do
  aws ec2 delete-network-interface --network-interface-id "$e" && echo "sonde orpheline supprimée : $e" >&2
done
if [ "$ENV" = commun ]; then DOSSIER=tests/commun; else DOSSIER=tests; fi
if [ $# -gt 0 ]; then LISTE=("$@"); else LISTE=(); for f in "$DOSSIER"/[0-9][0-9]-*.sh; do [ -f "$f" ] && LISTE+=("$(basename "$f" | cut -c1-2)"); done; fi
for n in "${LISTE[@]}"; do for f in "$DOSSIER"/"$n"-*.sh; do [ -f "$f" ] && bash "$f"; done; done
KO=$(wc -l < "$ECHECS"); rm -f "$ECHECS"
{ echo; echo "**Échecs : $KO**"; } >> "$RAPPORT"; echo "Échecs : $KO" >&2
[ -n "${GITHUB_STEP_SUMMARY:-}" ] && cat "$RAPPORT" >> "$GITHUB_STEP_SUMMARY"
exit "$KO"
