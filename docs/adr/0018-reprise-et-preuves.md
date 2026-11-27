# ADR 0018 — Reprise après sinistre, RTO / RPO et preuves mesurées

- **Statut** : accepté (sprint 13)
- **Contexte** : l'énoncé demande de supprimer `dev` puis de le recréer depuis le dépôt, en consignant le RTO et le RPO dans `docs/`. Il ne fixe aucune valeur cible. Les autres preuves (charge, DAST, Lighthouse, pannes) perturbent la production ou coûtent : elles ne doivent pas tourner à chaque fusion.
- **Décision** :
  - **Workflow manuel `preuves`, sur l'environnement GitHub `prod`, donc avec validation.** Un scénario par preuve :

    | Scénario | Sprint | Objectif mesuré |
    |---|---|---|
    | `charge` | 09 / G3 | k6 : p95 < 500 ms, p99 < 1 s, erreurs < 0,5 % ; p95/p99 de l'ALB côté serveur |
    | `dast` | 09 / G3 | ZAP baseline : 0 alerte haute |
    | `lighthouse` | 11 | Performance ≥ 85, Accessibilité ≥ 90 |
    | `cache` | 11 | `x-cache: Hit` et `CacheHitRate` > 80 % sur `/static/*` |
    | `panne-cible` | 09 | panne de `web-01` sous charge : délai de retrait par l'ALB, erreurs côté client |
    | `panne-prod` | 10, 12 | panne du portail de prod : bascule DNS < 60 s, alarme 5xx et e-mail < 5 min |
    | `coupure-vpn` | 07, 08 | coupure du tunnel principal : bascule BGP sur le secours, interruption vue du site, alarme `TunnelState` |
    | `conformite` | 12 / G4 | GuardDuty, Security Hub CIS, Config ; score de nos ressources ≥ 90 % |
    | `disponibilite` | 10, 12 | disponibilité ≥ 99,5 % (contrôle de santé Route 53, minute par minute) et budget d'erreur consommé < 100 %, sur l'historique CloudWatch (ajout du 27.11) |
    | `rto-dev` | 13 / G5 | destruction puis reconstruction de dev (et des stacks communes qui en dépendent), tests compris |

    Chaque scénario écrit un tableau Markdown, repris dans `docs/mesures/`.
  - **RTO de dev** : le temps entre le début de la reconstruction depuis le dépôt et le service rendu (stacks dev déployées). Les tests sont mesurés à part.
  - **Objectif de RTO de dev : < 60 min** (révision du 25.11, l'énoncé n'en fixe pas). Il reprend la durée estimée ci-dessous avant toute mesure (« 30 à 60 minutes » pour CloudFront, Network Firewall et les stacks communes). Il vaut pour les deux lectures du RTO : jusqu'aux stacks déployées, et jusqu'aux tests verts.
  - **RPO :**
    - **0 pour la configuration et l'infrastructure :** tout est dans Git, et aucune donnée applicative n'est stockée (portail de démonstration sans base).
    - **Journaux de dev :** flux, pare-feu et WAF sont perdus à la destruction volontaire. Ce risque est accepté pour un environnement de développement. En production réelle : `DeletionPolicy: Retain` sur les groupes de journaux, ou un export vers un compte d'archive.
  - **Sessions AWS de 3 h** pour la pipeline (`MaxSessionDuration`). La prod puis les stacks communes, et la destruction complète, dépassent 1 h.
- **Conséquences** :
  - **La démonstration de 15 minutes ne peut pas contenir une reconstruction complète de dev.** CloudFront, Network Firewall et les stacks communes demandent 30 à 60 minutes. La démonstration présente donc le RTO de référence (run #12) et fait en direct les preuves de prod (`panne-prod`, `charge`). `rto-dev` en direct supprimerait la zone DNS dont dépend `panne-prod` (révision du 26.11, `docs/demo.md`).
  - Le RTO mesuré dépend surtout de la création de CloudFront et de Network Firewall. Pour le réduire en production réelle : ne pas détruire ces deux couches, et ne reconstruire que le calcul. Ou bien une région de secours chaude.
