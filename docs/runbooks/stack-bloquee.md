# Runbook — stack CloudFormation bloquée (`*_IN_PROGRESS` prolongé, `ROLLBACK_FAILED`, `DELETE_FAILED`)

**Symptôme :** le déployeur attend 30 min une stack « en cours », puis abandonne. Ou il s'arrête sur `… en ROLLBACK_FAILED : intervention manuelle`.

## 1. Diagnostic : constater
```bash
S=satom-<env>-<couche>-TM
aws cloudformation describe-stacks --stack-name $S --query 'Stacks[0].StackStatus' --output text
aws cloudformation describe-stack-resources --stack-name $S --query "StackResources[?!contains(ResourceStatus,'COMPLETE')].[LogicalResourceId,ResourceStatus]" --output text
aws cloudformation describe-stack-events --stack-name $S --query "StackEvents[?contains(ResourceStatus,'FAILED')]|[:5].[LogicalResourceId,ResourceStatusReason]" --output text | sed -E 's/[0-9]{12}/<compte>/g'
```

## 2. Cas connus : cause et action corrective
| Constat | Cause | Action |
|---|---|---|
| ressource `Custom::…` en `CREATE_IN_PROGRESS` ou `DELETE_IN_PROGRESS` depuis longtemps | la Lambda ne répond pas (journal `/satom/prod/lambda-vpn-TM`) ; délai borné à 5 min depuis le 24.11 (`ServiceTimeout`) | attendre le délai, puis la suite |
| `ROLLBACK_FAILED` avec des `Custom::…` en `DELETE_FAILED` | la Lambda ne répondait pas à la suppression | remplacer le code de la Lambda par une réponse « succès » (procédure du 24.11, ci-dessous), puis `delete-stack` |
| `DELETE_FAILED` | une ressource refuse la suppression (dépendance hors stack) | lire la cause ; si la ressource n'existe plus vraiment : `delete-stack --retain-resources <id>` (accepté **seulement** en `DELETE_FAILED`) |

**Procédure du 24.11 (ressource personnalisée sans réponse) :** déposer dans la Lambda un `index.py` de quelques lignes qui envoie `{"Status": "SUCCESS", …}` sur `event["ResponseURL"]` (méthode PUT, `Content-Type` vide), puis `aws cloudformation delete-stack` et `wait stack-delete-complete`. La pipeline suivante recrée la stack depuis le dépôt, avec le vrai code.

## 3. Clore
Relancer le run (*Re-run failed jobs*). Le déployeur supprime une stack en `ROLLBACK_COMPLETE` avant de la recréer. Noter l'incident dans `docs/journal.md`.
