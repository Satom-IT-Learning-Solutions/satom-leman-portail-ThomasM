#!/usr/bin/env bash
# Supprime les stacks d'un environnement dans l'ordre inverse des dépendances (fin de séance, démonstration).
# Usage : scripts/detruire.sh <dev|prod>
set -euo pipefail
ENV=${1:?usage : detruire.sh dev|prod}
[[ $ENV == dev || $ENV == prod ]] || { echo "environnement inconnu : $ENV" >&2; exit 2; }
cd "$(dirname "$0")/.."
TEMPLATES=(); for t in templates/[0-9][0-9]-*.yaml; do [[ $t == *00-bootstrap* ]] || TEMPLATES=("$t" "${TEMPLATES[@]}"); done   # ordre inverse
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
  aws cloudformation wait stack-delete-complete --stack-name "$STACK"
  echo "✓ ${STACK} supprimée en $(( $(date +%s) - DEBUT )) s"
done
