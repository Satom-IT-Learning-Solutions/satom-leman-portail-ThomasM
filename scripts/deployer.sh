#!/usr/bin/env bash
# Déploie les templates d'un environnement par change set : création, relecture, exécution, attente.
# Usage : scripts/deployer.sh <dev|prod|commun> [template ...]
#   dev, prod : templates/NN-*.yaml (sauf 00-bootstrap) · commun : templates/commun/NN-*.yaml (relient les environnements)
#   PARAMS_SUPP='{"Cle":"valeur"}' ajoute des paramètres venus des secrets GitHub (jamais écrits dans le dépôt)
set -euo pipefail
ENV=${1:?usage : deployer.sh dev|prod|commun [template...]}; shift
[[ $ENV == dev || $ENV == prod || $ENV == commun ]] || { echo "environnement inconnu : $ENV" >&2; exit 2; }
cd "$(dirname "$0")/.."
if [ $# -gt 0 ]; then TEMPLATES=("$@")
elif [ "$ENV" = commun ]; then TEMPLATES=(); for t in templates/commun/[0-9][0-9]-*.yaml; do [ -f "$t" ] && TEMPLATES+=("$t"); done
else TEMPLATES=(); for t in templates/[0-9][0-9]-*.yaml; do [[ $t == *00-bootstrap* ]] || TEMPLATES+=("$t"); done; fi
[ ${#TEMPLATES[@]} -gt 0 ] || { echo "aucun template pour ${ENV}"; exit 0; }
COMPTE=$(aws sts get-caller-identity --query Account --output text)
[ -n "${GITHUB_ACTIONS:-}" ] && echo "::add-mask::$COMPTE"
ROLE_EXEC="arn:aws:iam::${COMPTE}:role/satom-cfn-exec-TM"
REF=${GITHUB_SHA:-local}; REF=${REF:0:7}
RESUME=${GITHUB_STEP_SUMMARY:-/dev/null}
SUPP=${PARAMS_SUPP:-}; [ -n "$SUPP" ] || SUPP='{}'
# liste de préfixes gérée de CloudFront (origine), dont l'ID dépend de la région : lue ici, jamais écrite en dur (sprint 09)
PL_CF=$(aws ec2 describe-managed-prefix-lists --filters Name=prefix-list-name,Values=com.amazonaws.global.cloudfront.origin-facing \
          --query 'PrefixLists[0].PrefixListId' --output text 2>/dev/null || true)
[[ $PL_CF == pl-* ]] && SUPP=$(jq -c --arg p "$PL_CF" '. + {ListePrefixesCloudFront: $p}' <<<"$SUPP")
masque() { sed -E 's/[0-9]{12}/<compte>/g'; }

for T in "${TEMPLATES[@]}"; do
  N=$(basename "$T" .yaml); MODULE=${N%%-*}; STACK="satom-${ENV}-${N#*-}-TM"
  echo "::group::${STACK} (${T})"
  # paramètres : seulement ceux que le template déclare
  aws cloudformation validate-template --template-body "file://$T" >/dev/null
  CLES=$(awk '/^Parameters:/{p=1;next} /^[A-Za-z]/{p=0} p && /^  [A-Za-z0-9]+:[[:space:]]*$/{gsub(/[ :]/,"");print}' "$T" | jq -Rnc '[inputs]')
  PARAMS=$(jq -c --argjson k "$CLES" --argjson s "$SUPP" '. + $s | to_entries | map(select(.key as $c | $k | index($c))) | map({ParameterKey:.key, ParameterValue:(.value|tostring)})' "parameters/${ENV}.json")
  ETAT=$(aws cloudformation describe-stacks --stack-name "$STACK" --query 'Stacks[0].StackStatus' --output text 2>/dev/null || echo ABSENTE)
  # stack en cours (rollback, suppression, mise à jour) : on attend qu'elle se stabilise (30 min au plus) au lieu d'abandonner
  for _ in $(seq 1 60); do
    [[ $ETAT == *_IN_PROGRESS && $ETAT != REVIEW_IN_PROGRESS ]] || break
    echo "${STACK} en ${ETAT} : attente de la fin de l'opération en cours"; sleep 30
    ETAT=$(aws cloudformation describe-stacks --stack-name "$STACK" --query 'Stacks[0].StackStatus' --output text 2>/dev/null || echo ABSENTE)
  done
  case "$ETAT" in
    ABSENTE|REVIEW_IN_PROGRESS) TYPE=CREATE ;;
    ROLLBACK_COMPLETE) echo "stack en ROLLBACK_COMPLETE : suppression avant recréation"; aws cloudformation delete-stack --stack-name "$STACK"
                       aws cloudformation wait stack-delete-complete --stack-name "$STACK"; TYPE=CREATE ;;
    *_IN_PROGRESS) echo "stack toujours occupée après 30 min ($ETAT), abandon" >&2; exit 1 ;;
    *_FAILED) echo "${STACK} en ${ETAT} : intervention manuelle, voir docs/runbooks/stack-bloquee.md" >&2; exit 1 ;;
    *) TYPE=UPDATE ;;
  esac
  CS="cs-$(date -u +%Y%m%d%H%M%S)-${REF}"
  aws cloudformation create-change-set --stack-name "$STACK" --change-set-name "$CS" --change-set-type "$TYPE" \
    --template-body "file://$T" --parameters "$PARAMS" --role-arn "$ROLE_EXEC" --capabilities CAPABILITY_NAMED_IAM \
    --tags Key=Projet,Value=SatomCloudNetwork Key=Equipe,Value=TM Key=Environnement,Value="$ENV" Key=Module,Value="$MODULE" \
    --description "Pipeline ${REF}" >/dev/null
  if ! aws cloudformation wait change-set-create-complete --stack-name "$STACK" --change-set-name "$CS" 2>/dev/null; then
    RAISON=$(aws cloudformation describe-change-set --stack-name "$STACK" --change-set-name "$CS" --query StatusReason --output text)
    if [[ "$RAISON" == *"didn't contain changes"* || "$RAISON" == *"No updates"* ]]; then
      echo "aucun changement"; aws cloudformation delete-change-set --stack-name "$STACK" --change-set-name "$CS"
      echo "| ${STACK} | aucun changement |" >> "$RESUME"; echo "::endgroup::"; continue
    fi
    echo "change set refusé : $(masque <<<"$RAISON")" >&2; exit 1
  fi
  echo "Changements prévus :"
  aws cloudformation describe-change-set --stack-name "$STACK" --change-set-name "$CS" \
    --query 'Changes[].ResourceChange.[Action,LogicalResourceId,ResourceType,Replacement]' --output table
  NB=$(aws cloudformation describe-change-set --stack-name "$STACK" --change-set-name "$CS" --query 'length(Changes)' --output text)
  aws cloudformation execute-change-set --stack-name "$STACK" --change-set-name "$CS"
  if [ "$TYPE" = CREATE ]; then ATTENTE=stack-create-complete; else ATTENTE=stack-update-complete; fi
  if ! aws cloudformation wait "$ATTENTE" --stack-name "$STACK"; then
    echo "Échec de ${STACK} : premiers événements en erreur" >&2
    aws cloudformation describe-stack-events --stack-name "$STACK" \
      --query "reverse(StackEvents[?contains(ResourceStatus,'FAILED')])[:5].[LogicalResourceId,ResourceStatus,ResourceStatusReason]" --output text | masque >&2
    exit 1
  fi
  echo "| ${STACK} | ${TYPE} · ${NB} changement(s) · $(aws cloudformation describe-stacks --stack-name "$STACK" --query 'Stacks[0].StackStatus' --output text) |" >> "$RESUME"
  echo "::endgroup::"
done
