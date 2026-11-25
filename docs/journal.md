# Journal du projet

Une entrée par sprint. Indicateurs DORA calculés par `scripts/dora.py` sur l'historique réel de la pipeline. Le même calcul est refait à l'étape 7 de chaque exécution (artefact `journal`).

**Définitions :**
- **changement :** une exécution de la pipeline sur `main` ;
- **mise en production :** job 6 réussi ;
- **délai de mise en production :** du premier commit de la PR à la fin du job de prod ;
- **taux d'échec :** exécutions sur `main` en échec / exécutions terminées ;
- **MTTR :** de l'échec à la prochaine mise en production réussie.

## Lundi 23.11 — socle et sprints 01 à 06

| Sprint | PR | Résultat |
|---|---|---|
| Socle | #1, #5, #8, #15 | fédération OIDC, rôles de déploiement et d'exécution, droits complétés au fil des sprints |
| 01 VPC | #2 | VPC, 4 sous-réseaux sur 2 zones, journaux de flux chiffrés (KMS, 365 jours) |
| 02 Routage | #3, #6 | IGW, NAT, tables ; mesure Reachability Analyzer |
| 03 Sécurité | #4, #7 | groupes de sécurité, NACL ; mesures autorisé/refusé |
| 04 Pare-feu et calcul | #9, #10, #11 | Network Firewall (liste blanche, refus journalisés), instances SSM sans SSH |
| 05 Peering | #12, #14 | dev-01 → app-01:8080 seul ; contrôle des chevauchements ; k6 de référence |
| 06 Transit Gateway | #13, #15, #16 | une table par environnement ; chemin par le TGW prouvé ; k6 comparé au peering |

**Changements en échec et correctifs, tous récupérés par une PR :**

| Exécution | Cause | Correctif |
|---|---|---|
| #8 (PR #3) | rôle de déploiement sans droit de lecture pour Reachability Analyzer | #6 |
| #12 (PR #4) | T03.5 et T03.8 : sondes non supprimées, sortie SSH manquante dans la NACL privée | #7 |
| #19 (PR #9) | T04.7 : `logs:ListLogDeliveries` manquant ; T05.10 : lecture des journaux page par page | #10, #11 |
| #21 (PR #10) | T05.10 : même cause (`--query` en texte appliqué page par page) | #11 |
| #27 (PR #13) | T03.2 : exception documentée du peering non prévue par le test | #14 |
| #29 (PR #14) | `ec2:SearchTransitGatewayRoutes` manquant au rôle d'exécution | #15 |
| #31 (PR #15) | C02.2 : API non accordée au rôle de déploiement | #16 |

**DORA au soir du 23.11** (15 exécutions sur `main`) :

| Indicateur DORA | Valeur |
|---|---|
| Fréquence de déploiement en production | 8 mises en production sur 1 jour actif |
| Délai de mise en production (médiane) | 22 min |
| Taux d'échec des changements | 46,7 % (7 sur 15) |
| MTTR (médiane) | 1 h 00 min |

**Action corrective :** 4 des 7 échecs venaient de droits IAM découverts au premier déploiement réel. Le contrôle des droits (`scripts/verifier-droits.py`, ADR 0012) les détecte désormais en PR. Les 3 autres venaient de tests qui ne prévoyaient pas une évolution d'un sprint suivant.

## Mardi 24.11 — sprints 07 à 13

**Ordre des sprints :** le sprint 08 (#20) est fusionné après les sprints 09 et 11 (#19). Il a été écrit après une relecture de l'énoncé, qui demandait plus qu'une documentation : une vraie passerelle Direct Connect et une maquette. Il ne dépend que du VPN (sprint 07), et 09-11 ne touchent ni au VPN ni au TGW : l'ordre de fusion ne change rien au résultat déployé.

| Exécution | Résultat | Cause, correctif |
|---|---|---|
| #36 (PR #17) | vert | contrôle des droits IAM |
| #38 (PR #18) | échec | Lambda : module `cfnresponse` absent du runtime ; CloudFormation attendait 1 h, la session GitHub a expiré → #26 (réponse en bibliothèque standard, délai de 5 min, sessions de 3 h) |
| #43 (PR #26) | échec | limite de 32 vCPU du compte partagé atteinte (routeurs VPN) ; demande d'augmentation refusée ; instances d'une autre équipe arrêtées avec son accord |
| #45 (relance complète) | échec | groupe de journaux de la Lambda recréé hors stack par Lambda (`AWSLambdaBasicExecutionRole`) → #27 (moindre privilège) |
| #48 (PR #27) | VPN opérationnel | 4 tunnels UP, BGP, sites → app-01 ; échec de test C03.1 (booléen `false` attendu `False`) → corrigé dans #19 |

*À compléter : sprints 08 à 13, mesures (`docs/mesures/`), DORA du 25.11.*
