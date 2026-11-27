# Runbook — alarmes `satom-<env>-alb-5xx-TM` et `satom-<env>-slo-erreurs-TM`

**Déclencheurs :**
- `alb-5xx` : au moins 5 erreurs 5xx produites par l'ALB en 1 minute. Ce sont des 502 ou 503, typiquement quand aucune cible n'est saine.
- `slo-erreurs` : taux de 5xx des cibles supérieur à 0,5 % sur 5 minutes. C'est l'objectif de service (SLO).

**Gravité :** critique. Les conseillers voient des erreurs.

## 1. Symptôme : constater (2 min)
- Tableau de bord `satom-portail-<env>-TM` : requêtes, erreurs, cibles saines.
- Cibles :
  ```bash
  TG=$(aws cloudformation describe-stacks --stack-name satom-<env>-portail-TM --query "Stacks[0].Outputs[?OutputKey=='GroupeWebArn'].OutputValue" --output text)
  aws elbv2 describe-target-health --target-group-arn "$TG" --query 'TargetHealthDescriptions[].[Target.Id,TargetHealth.State,TargetHealth.Reason]' --output table
  ```

## 2. Diagnostic
| Constat | Cause probable | Suite |
|---|---|---|
| 0 cible saine, ELB 503 | nginx arrêté sur les deux serveurs, ou instances arrêtées | §3 |
| 5xx des cibles seulement | erreur applicative | journaux nginx par SSM : `sudo tail -50 /var/log/nginx/error.log` |
| 403 en masse (pas 5xx) | WAF : vérifier `BlockedRequests` et les journaux `aws-waf-logs-satom-<env>-portail-TM` | faux positif : exclure la règle par PR |

## 3. Action corrective : rétablir
- Service arrêté : `aws ssm send-command --document-name AWS-RunShellScript --instance-ids <id> --parameters 'commands=["sudo systemctl restart nginx"]'`
- Instance perdue : relancer la pipeline. CloudFormation recrée l'instance à l'identique, depuis le dépôt.
- En prod, la bascule DNS vers le secours (dev) est automatique après environ 20 à 30 s d'échec du contrôle de santé (`etat.portail` répond alors `"secours-dev"`).

## 4. Clore
L'alarme repasse OK d'elle-même, et l'action OK notifie le même sujet. Noter dans le journal : heure de l'alarme, cause, heure du retour, durée d'impact.
