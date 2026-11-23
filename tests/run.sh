#!/usr/bin/env bash
# Lance les tests d'un environnement ; rapport Markdown dans tests/resultats-<env>.md ; code retour = nombre d'échecs.
# Usage : tests/run.sh <dev|prod> [NN ...]     SONDES=0 pour sauter les mesures Reachability Analyzer
set -uo pipefail
cd "$(dirname "$0")/.." || exit 1
export ENV=${1:?usage : run.sh dev|prod}; shift
export RAPPORT="tests/resultats-${ENV}.md" ECHECS; ECHECS=$(mktemp)
{ echo "## Tests ${ENV} — $(date -u +'%Y-%m-%d %H:%M UTC') — ${GITHUB_SHA:-local}"; echo
  echo "| ID | Contrôle | Attendu | Obtenu | Résultat |"; echo "|---|---|---|---|---|"; } > "$RAPPORT"
if [ $# -gt 0 ]; then LISTE=("$@"); else LISTE=(01 02 03); fi
for n in "${LISTE[@]}"; do for f in tests/"$n"-*.sh; do [ -f "$f" ] && bash "$f"; done; done
KO=$(wc -l < "$ECHECS"); rm -f "$ECHECS"
{ echo; echo "**Échecs : $KO**"; } >> "$RAPPORT"; echo "Échecs : $KO" >&2
[ -n "${GITHUB_STEP_SUMMARY:-}" ] && cat "$RAPPORT" >> "$GITHUB_STEP_SUMMARY"
exit "$KO"
