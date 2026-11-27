# Runbook — alarme `satom-<env>-slo-latence-TM` (p95 > 500 ms)

**Déclencheur** : `TargetResponseTime` p95 > 0,5 s sur 5 minutes (SLO). **Gravité** : majeure.

## 1. Symptôme : constater
Tableau de bord : courbes p95 et p99, nombre de requêtes. Une hausse de charge (pic, test k6) ou un serveur seul (l'autre hors service) ?

## 2. Diagnostic
- Une seule cible saine : voir `cible-hors-service.md`.
- CPU des instances (`AWS/EC2 CPUUtilization`) proche de 100 % (t3.micro, crédits CPU épuisés) : passer `TypeInstance` à `t3.small` par PR.
- Appels lents vers `app-01` (`/api/*`) : `curl -w '%{time_total}'` depuis `web-01` par SSM.
- Débit limité par le WAF (403) : ce n'est pas de la latence, voir `alb-5xx.md`.

## 3. Action corrective : rétablir et clore
Corriger par PR (taille d'instance, nombre de serveurs), puis vérifier par un test k6 (workflow `preuves`, scénario `charge`) que le p95 repasse sous 500 ms.
