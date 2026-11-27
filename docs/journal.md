# Journal du projet

Une entrée par sprint (synthèse ci-dessous), puis le détail jour par jour. Indicateurs DORA calculés par `scripts/dora.py` sur l'historique réel de la pipeline. Le même calcul est refait à l'étape 7 de chaque exécution (artefact `journal`).

**Définitions :**
- **changement :** une exécution de la pipeline sur `main` ;
- **mise en production :** job 6 réussi ;
- **délai de mise en production :** du premier commit de la PR à la fin du job de prod ;
- **taux d'échec :** exécutions sur `main` en échec / exécutions terminées ;
- **MTTR :** de l'échec à la prochaine mise en production réussie.

## Synthèse par sprint

### Contenu et preuves

| Sprint | PR | Livré | Preuve principale (mesurée) |
|---|---|---|---|
| Socle et pipeline | #1, #5, #8, #17 | fédération OIDC sans clé, rôles de déploiement et d'exécution, pipeline DevSecOps, contrôle des droits IAM en PR | le rôle d'exécution ne peut pas modifier les rôles de la pipeline ; droits manquants arrêtés en PR (ADR 0012) |
| 01 VPC | #2 | VPC, 4 sous-réseaux sur 2 zones, journaux de flux chiffrés (KMS, 365 jours) | T01 |
| 02 Routage | #3, #6 | Internet Gateway, NAT, tables de routage | Reachability Analyzer (T02) |
| 03 Sécurité | #4, #7 | groupes de sécurité, NACL | flux autorisés et refusés mesurés (T03) |
| 04 Pare-feu et calcul | #9, #10, #11 | Network Firewall (liste blanche), instances administrées par SSM, sans SSH | domaines hors liste bloqués, refus journalisés (T05.9, T05.10) |
| 05 Peering | #12, #14 | peering dev → prod limité à dev-01 → app-01:8080 | k6 : médiane 1,56 ms |
| 06 Transit Gateway | #13, #15, #16 | tgw-leman, tables séparées dev, prod, sites | chemin par le TGW (Reachability Analyzer) ; k6 : médiane 2,18 ms |
| 07 VPN | #18, #26, #27 | 2 sites × 2 tunnels IKEv2, BGP, clés dans Secrets Manager | 4 tunnels UP (C03) ; coupure : bascule BGP en 32 s, alarme en 118 s |
| 08 Direct Connect | #20 | dxgw-leman associée au TGW, prod seule annoncée ; maquette principale/secours | local-pref 200/100, aucune route par défaut (C04) |
| 09 et 11 Portail | #19 | CloudFront HTTPS, WAF régional, ALB fermé à CloudFront | k6 p95 348 ms, ZAP 0 alerte haute, Lighthouse 100/100, cache 100 % |
| 10 DNS | #21 | Route 53 : bascule prod → dev, zone privée | bascule DNS en 35 s, résolution < 100 ms (C05) |
| 12 Supervision | #22 | alarmes sur les SLO, runbooks, tableau de bord, SNS chiffré | alarme 5xx en 220 s, e-mail reçu en 3 min 40 s (T08, `panne-prod`) |
| 13 Reprise et preuves | #23, #28 à #37 | workflow `preuves`, DORA, SonarQube, Grype ; corrections issues des preuves | RTO de dev 23 min 54 s (objectif < 60 min), RPO 0 |

### Indicateurs DORA par sprint

Calcul : `scripts/dora.py --json` (37 exécutions sur `main`, au 27.11), regroupées par PR selon le tableau ci-dessus.

| Sprint | Mises en prod | Délai médian | Échecs / exécutions | MTTR médian |
|---|---|---|---|---|
| Socle et pipeline | 3 | 20 min | 0 sur 3 | — |
| 01 VPC | 1 | 2 h 27 | 0 sur 1 | — |
| 02 Routage | 1 | 1 h 07 | 1 sur 2 | 1 h 20 |
| 03 Sécurité | 1 | 11 min | 1 sur 2 | 18 min |
| 04 Pare-feu et calcul | 1 | 29 min | 2 sur 3 | 1 h 01 |
| 05 Peering | 1 | 21 min | 1 sur 2 | 1 h 00 |
| 06 Transit Gateway | 1 | 23 min | 2 sur 3 | 1 h 06 |
| 07 VPN | 0 | — | **4 sur 4** | 11 h 40 |
| 08 Direct Connect | 1 | 40 h 20 | 0 sur 1 | — |
| 09 et 11 Portail | 1 | 39 h 41 | 0 sur 1 | — |
| 10 DNS | 1 | 40 h 44 | 0 sur 1 | — |
| 12 Supervision | 1 | 41 h 24 | 0 sur 1 | — |
| 13 Reprise et preuves | 11 | 29 min | 2 sur 13 | 44 min |
| **Total** | **24** | **29 min** | **13 sur 37 (35,1 %)** | **1 h 00** |

![Exécutions sur main par sprint, réussies et en échec ; données dans le tableau ci-dessus](figures/dora-par-sprint.svg)

**Lecture :**
- **Sprints 02 à 06 :** un échec chacun, ou deux, presque tous dus à des droits IAM découverts au premier déploiement. Le contrôle des droits en PR (#17) a supprimé cette cause : aucun échec suivant ne vient d'un droit manquant.
- **Sprint 07 :** 4 échecs, venus de l'environnement et non du code réseau : runtime Lambda sans `cfnresponse`, limite de 32 vCPU du compte partagé, groupe de journaux recréé par Lambda, puis une lecture de test. Le MTTR de 11 h 40 couvre une nuit : la mise en production suivante est celle du 25.11 au matin (#50).
- **Sprints 08 à 12 :** délai d'environ 40 h, parce que les PR, écrites le 24.11, ont été empilées et fusionnées le 25.11, une fois le VPN rétabli. Aucun échec.
- **Sprint 13 :** les deux échecs (#67, #77) sont des incidents d'exploitation (collision entre workflows, abonnement e-mail à confirmer), chacun suivi d'une correction de procédure.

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

## Mercredi 25.11 — fusion des sprints 08 à 13 et preuves mesurées

| Exécution | Résultat | Contenu |
|---|---|---|
| #50 (PR #19) | vert | sprints 09 et 11 : ALB, WAF, CloudFront ; taux de cache 95 % |
| #53 (PR #20) | vert | sprint 08 : Direct Connect, maquette BGP (C04) ; script des routeurs relancé à chaque démarrage |
| #55 (PR #21) | vert | sprint 10 : Route 53, bascule, zone privée (C05) |
| #57 (PR #22) | vert | sprint 12 : alarmes sur les SLO, runbooks, tableau de bord (T08) |
| #59 (PR #23) | vert | sprint 13 : preuves, DORA, SonarQube, Grype |
| #61 (PR #28) | vert | `conformite` : mesure de remplacement par Checkov (Security Hub absent du compte) |
| #63 (PR #29) | vert | contrôles de santé à 5 s ; verdict de `panne-cible` aligné sur l'énoncé |
| #65 (PR #30) | vert | alarme VPN sur `Minimum` |

**Les preuves ont trouvé quatre défauts que les tests de configuration ne voyaient pas :**

| Preuve | Constat | Correctif |
|---|---|---|
| `conformite` #1 | GuardDuty, Config et Security Hub inactifs : score non mesurable | #28 : score Checkov de nos ressources, exemptions comptées comme des échecs (91,7 %) |
| `panne-cible` #6 | verdict sur le mauvais SLO (0,5 % = charge nominale) ; retrait de la cible en 23 s, 18 erreurs | #29 : verdict sur la bascule < 60 s ; contrôles à 5 s → retrait en 14 s, 11 erreurs (#9) |
| `coupure-vpn` #8 | alarme TunnelState jamais déclenchée : `Maximum` reste à 1 tant qu'un tunnel tient | #30 : `Minimum` ; alarme en 118 s (#10) ; C03.7 vérifie la statistique |
| `panne-prod` #11 | alarme en 157 s, mais aucun e-mail : l'abonnement de prod était en attente de confirmation, et T08.6 l'acceptait | #35 : T08.6 exige un abonnement confirmé en prod ; le scénario vérifie la remise par SNS et part d'une alarme à OK |

Résultats détaillés : `docs/mesures/`.

**DORA au soir du 25.11, 22 h** (31 exécutions sur `main`, calcul de `scripts/dora.py`) :

| Indicateur DORA | Valeur |
|---|---|
| Fréquence de déploiement en production | 19 mises en production sur 3 jours actifs (6,3 par jour) |
| Délai de mise en production (médiane) | 29 min |
| Taux d'échec des changements | 38,7 % (12 sur 31) ; par jour : 23.11 7 sur 15, 24.11 2 sur 3, **25.11 3 sur 13** (#45 et #48, dans le tableau du 24.11 ; #67, ci-dessous) |
| MTTR (médiane) | 1 h 04 min |

Les exécutions #50 à #65 sont vertes ; #67 a échoué sur une collision entre workflows (ci-dessous), puis #69 et #71 sont vertes. Le contrôle des droits IAM (ADR 0012) a supprimé la principale cause d'échec du 23.11 : aucun échec du 24 et du 25.11 ne vient d'un droit manquant à un rôle de la pipeline. Les échecs restants viennent de l'environnement (limite de vCPU du compte partagé, runtime Lambda), d'une lecture de test et d'une collision entre workflows.

**Reprise de dev (`rto-dev`, run #12) :** destruction en 30 min 52 s, **RTO de 23 min 54 s** jusqu'aux stacks dev déployées, 29 min 19 s jusqu'aux tests verts ; RPO de la configuration : 0. Détail : `docs/mesures/rto-dev.md`.

| Exécution | Résultat | Cause, correctif |
|---|---|---|
| #67 (PR #31, documentation) | échec | fusion pendant que `rto-dev` reconstruisait les stacks communes : deux change sets concurrents sur `satom-commun-dns-TM`, celui du pipeline supprimé (`ChangeSetNotFound`) → repris par la fusion suivante (#69, PR #32), qui ajoute le groupe de concurrence `aws-TM` commun au pipeline sur `main`, à `preuves` et à `detruire`, avec file d'attente (`queue: max`) |

**SonarQube (run #69, job 2b) :** quality gate « OK », 0 bug, 0 point sensible de sécurité, 1 code smell, couverture 60,1 %, duplication 0 %, 4 377 lignes, notes A en fiabilité et en maintenabilité, mais **21 vulnérabilités et une note E en sécurité**. Le « OK » ne prouve rien : la quality gate « Sonar way » ne juge que le nouveau code, et notre serveur éphémère fait une première analyse à chaque run, sans code « nouveau ». Le résumé du job détaille désormais les problèmes par règle et par fichier, pour les trier (correction ou justification).

**Tri SonarQube (run #71) :** les 21 vulnérabilités sont toutes rattachées à un choix documenté ou à une limite d'IAM (`docs/mesures/sonarqube.md`). Une seule est un risque réel : `route53:*` et `cloudfront:*` sans restriction sur le rôle d'exécution, dans un compte partagé ; risque ajouté au rapport, correction prévue dans le socle. Le code smell de `dora.py` est corrigé.

**`panne-prod` relancé (#13), après la PR #35 :** alarme à OK avant la panne, bascule DNS en 35 s, alarme 5xx en 220 s, remise par SNS vérifiée, **e-mail reçu environ 3 min 40 s après la panne** (objectif < 5 min). L'alarme « cible hors service » a aussi été reçue. Toutes les preuves de l'énoncé sont mesurées et atteintes.

## Jeudi 26.11 — reconstruction complète

Destruction complète le 25.11 au soir (`detruire tout`, run #2 : 44 min 33 s), puis reconstruction par le pipeline le 26.11 au matin.

| Exécution | Résultat | Cause, correctif |
|---|---|---|
| #77 (relance manuelle) | échec | stacks dev et prod recréées, puis T08.6 en échec en prod : le nouvel abonnement e-mail attendait sa confirmation. Le test a joué son rôle (sans clic, aucune alerte n'arrive). Stacks communes non déployées. Correctif de procédure : confirmer l'abonnement pendant le déploiement (`docs/demo.md`). Repris par la fusion de la PR #36 (#79), après confirmation : 91 tests verts, stacks communes recréées. |
