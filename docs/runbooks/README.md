# Runbooks

Une procédure par alarme critique, au format de l'énoncé : **symptôme, diagnostic, action corrective**, puis clôture. Chaque alarme cite son runbook dans sa description ; l'e-mail d'alerte le reprend donc. Le test T08.2 vérifie que chaque runbook cité existe.

| Alarme | Gravité | Déclencheur | Runbook | Preuve du déclenchement |
|---|---|---|---|---|
| `satom-<env>-alb-5xx-TM` | critique | ≥ 5 erreurs 5xx produites par l'ALB en 1 minute | [`alb-5xx.md`](alb-5xx.md) | `panne-prod` #13 : alarme en 220 s, e-mail reçu en 3 min 40 s |
| `satom-<env>-slo-erreurs-TM` | critique | taux d'erreur des cibles > 0,5 % sur 5 minutes (SLO) | [`alb-5xx.md`](alb-5xx.md) | — |
| `satom-<env>-slo-latence-TM` | majeure | latence p95 > 500 ms sur 5 minutes (SLO) | [`latence.md`](latence.md) | — |
| `satom-<env>-cible-hs-TM` | critique | ≥ 1 serveur web hors service pendant 2 minutes | [`cible-hors-service.md`](cible-hors-service.md) | `panne-prod` #13 : e-mail reçu |
| `satom-vpn-siege-tunnels-TM`, `satom-vpn-agence-tunnels-TM` | critique | un des deux tunnels d'un site n'est plus UP pendant 5 minutes | [`vpn-tunnel.md`](vpn-tunnel.md) | `coupure-vpn` #10 : alarme en 118 s |

Procédure d'exploitation sans alarme :

| Situation | Runbook |
|---|---|
| Stack CloudFormation bloquée (`*_IN_PROGRESS` prolongé, `ROLLBACK_FAILED`, ressource personnalisée sans réponse) | [`stack-bloquee.md`](stack-bloquee.md) |

**Traces :** X-Ray n'est pas retenu, faute de code applicatif à instrumenter (ADR 0017). Le diagnostic s'appuie sur les journaux, tous chiffrés par KMS et conservés 365 jours : flux des VPC, alertes du pare-feu, WAF (chaque requête vers l'ALB), VPN (IKE et BGP) et Lambda.
