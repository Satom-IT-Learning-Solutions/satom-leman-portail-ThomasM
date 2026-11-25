## Mesure : destruction complète (`detruire tout`) — 24.11.2026, 16:22, workflow `detruire` #1

| Stack | Durée de suppression |
|---|---|
| satom-commun-vpn-TM (en ROLLBACK_COMPLETE) | 33 s |
| satom-commun-tgw-TM | 155 s |
| satom-commun-peering-TM | 32 s |
| satom-prod-alertes-TM | 63 s |
| satom-prod-calcul-TM | 246 s |
| satom-prod-parefeu-TM | 367 s |
| satom-prod-securite-TM, -routage-TM, -vpc-TM | 33 s chacune |
| satom-dev-alertes-TM | 63 s |
| satom-dev-calcul-TM | 215 s |
| satom-dev-parefeu-TM | 276 s |
| satom-dev-securite-TM, -routage-TM, -vpc-TM | 33 s chacune |
| **Total** | **1 670 s (27 min 50 s)** |

Le pare-feu (Network Firewall, 4 à 6 min) et les instances (3,5 à 4 min) représentent à eux seuls 66 % du temps de suppression. À ce stade, ni CloudFront ni le VPN déployé n'étaient en place : ils allongeront la destruction finale.
