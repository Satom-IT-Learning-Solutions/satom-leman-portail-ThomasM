# Runbook — alarme `satom-<env>-cible-hs-TM` (un serveur web hors service)

**Déclencheur** : `UnHealthyHostCount` ≥ 1 sur `tg-web` pendant 2 minutes. **Gravité** : critique, car la redondance est perdue. Le service continue sur l'autre serveur, puisque l'ALB ne lui envoie plus de trafic.

## 1. Symptôme : identifier le serveur
```bash
aws elbv2 describe-target-health --target-group-arn "$TG" --query 'TargetHealthDescriptions[?TargetHealth.State!=`healthy`].[Target.Id,TargetHealth.Reason,TargetHealth.Description]' --output table
```

## 2. Diagnostic par SSM (sans SSH)
```bash
aws ssm start-session --target <id>
sudo systemctl status nginx --no-pager; curl -s -o /dev/null -w '%{http_code}\n' http://localhost/sante
```

## 3. Action corrective : rétablir
- `sudo systemctl restart nginx`. La cible redevient saine après 2 contrôles réussis, soit environ 20 s.
- Instance défaillante : la terminer. La pipeline suivante la recrée, mais la stack signalera une dérive (étape 7) d'ici là.

## 4. Clore
Noter l'heure de la panne, sa cause et l'heure du retour à 2/2 cibles saines.
