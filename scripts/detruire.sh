#!/usr/bin/env bash
# Supprime les stacks dans l'ordre inverse des dépendances (fin de séance, démonstration, mesure du PRA).
# Usage : scripts/detruire.sh <dev|prod|commun|tout>
#   Les stacks communes importent des valeurs des deux environnements : elles partent avant dev ou prod.
set -euo pipefail
CIBLE=${1:?usage : detruire.sh dev|prod|commun|tout}
case "$CIBLE" in dev) LISTE=(commun dev) ;; prod) LISTE=(commun prod) ;; commun) LISTE=(commun) ;; tout) LISTE=(commun prod dev) ;;
  *) echo "cible inconnue : $CIBLE" >&2; exit 2 ;; esac
cd "$(dirname "$0")/.." || exit 1
DEBUT_TOTAL=$(date +%s)
for ENV in "${LISTE[@]}"; do
  TEMPLATES=()
  if [ "$ENV" = commun ]; then for t in templates/commun/[0-9][0-9]-*.yaml; do [ -f "$t" ] && TEMPLATES=("$t" "${TEMPLATES[@]}"); done
  else for t in templates/[0-9][0-9]-*.yaml; do [[ $t == *00-bootstrap* ]] || TEMPLATES=("$t" "${TEMPLATES[@]}"); done; fi
  # sondes de test éventuellement restées : elles bloqueraient la suppression des sous-réseaux et des groupes
  for e in $(aws ec2 describe-network-interfaces --filters "Name=tag:Name,Values=sonde-*-${ENV}-TM" \
               --query 'NetworkInterfaces[].NetworkInterfaceId' --output text); do
    aws ec2 delete-network-interface --network-interface-id "$e" && echo "· sonde $e supprimée"
  done
  for T in "${TEMPLATES[@]}"; do
    N=$(basename "$T" .yaml); STACK="satom-${ENV}-${N#*-}-TM"
    aws cloudformation describe-stacks --stack-name "$STACK" >/dev/null 2>&1 || { echo "· ${STACK} absente"; continue; }
    DEBUT=$(date +%s)
    aws cloudformation delete-stack --stack-name "$STACK"
    if ! aws cloudformation wait stack-delete-complete --stack-name "$STACK"; then
      echo "✗ ${STACK} : suppression en échec, premiers événements en erreur" >&2
      aws cloudformation describe-stack-events --stack-name "$STACK" \
        --query "reverse(StackEvents[?ResourceStatus=='DELETE_FAILED'])[:5].[LogicalResourceId,ResourceStatusReason]" --output text \
        | sed -E 's/[0-9]{12}/<compte>/g' >&2
      exit 1
    fi
    echo "✓ ${STACK} supprimée en $(( $(date +%s) - DEBUT )) s"
  done
done
echo "Durée totale : $(( $(date +%s) - DEBUT_TOTAL )) s"
