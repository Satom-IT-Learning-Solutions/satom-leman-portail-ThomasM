# Démonstration — 15 minutes

**But** : montrer que tout part du dépôt, et prouver en direct, sur la prod, la bascule, l'alerte et la tenue des SLO. La reprise de `dev` (RTO) est présentée avec sa mesure de référence.

**Choix (26.11) : pas de `rto-dev` en direct.** Une reconstruction complète demande 1 h 30, alors que la démonstration dure 15 min. Surtout, la première étape de `rto-dev` supprime aussi les stacks communes, **dont la zone DNS** : `panne-prod` et `dig` échoueraient ensuite. Enfin, les workflows qui écrivent dans AWS passent un par un (groupe `aws-TM`) : `charge` et `panne-prod` attendraient la fin de `rto-dev`. La reprise est donc présentée par le run #12 (`docs/mesures/rto-dev.md`). La variante en direct est décrite en fin de document.

## Avant la séance (J-1 ou le matin)

1. Pipeline verte sur `main`, prod approuvée. Les stacks dev, prod et communes sont en place.
2. RTO de référence : `rto-dev`, run #12 (`docs/mesures/rto-dev.md`) ; onglet du run ouvert. Ne lancer **aucun** `rto-dev` ni `detruire` avant la séance : dev, prod et stacks communes doivent être en place.
3. Onglets ouverts :
   - GitHub Actions : `pipeline`, `preuves`, `detruire` ;
   - tableau de bord CloudWatch `satom-portail-prod-TM` ;
   - boîte mail des alertes ;
   - CloudShell.
4. Abonnements SNS **confirmés**, en prod et en dev. Le secret `ALERTE_EMAIL` est défini. Après toute reconstruction de la prod (`detruire tout` puis pipeline), un **nouvel** abonnement est créé : cliquer le lien de l'e-mail « AWS Notification - Subscription Confirmation » **pendant le déploiement**, sinon T08.6 bloque le job 6 avant les stacks communes (26.11, run #77).
5. Alarme `satom-prod-alb-5xx-TM` à OK (CloudWatch), et aucun run en cours ou en attente dans Actions (sinon `panne-prod` attend son tour).

## Déroulé

| Minute | Action | Ce qu'on montre |
|---|---|---|
| 0–1 | **Lancer** *preuves* → `panne-prod`, puis tout de suite *preuves* → `charge` ; **approuver** `panne-prod` | la file `aws-TM` exécutera `charge` après `panne-prod` |
| 1–3 | Architecture (schéma du rapport), dépôt : `templates/`, `parameters/`, `tests/`, ADR | une seule source de vérité ; dev et prod issus des mêmes templates |
| 3–5 | Pipeline d'une PR : qualité, sécurité statique (Checkov, cfn-guard, **contrôle des droits IAM**), SBOM et Grype, SonarQube et son tri | DevSecOps : une erreur de droits est arrêtée en PR, pas en production |
| 5–8 | Retour sur `panne-prod` : bascule DNS chronométrée (référence : 35 s), alarme 5xx, puis **e-mail reçu en direct** (environ 4 min après la panne, référence 3 min 40 s) ; **approuver** `charge` dès qu'il démarre | détection, bascule et alerte mesurées de bout en bout |
| 8–10 | Connectivité (dernière exécution du pipeline) : peering, TGW (Reachability Analyzer), VPN 2 sur 2 (C03.3), maquette Direct Connect (C04), `dig @ns` → `"prod"` | chemins prouvés par des mesures, pas par la configuration |
| 10–12 | Résultat de `charge` : p95, p99, erreurs | SLO tenus sous charge |
| 12–14 | Reprise : `rto-dev` run #12, destruction 30 min 52 s, **RTO de 23 min 54 s** (objectif < 60 min) ; preuves qui ont trouvé des défauts (alarme VPN, abonnement e-mail) | RTO et RPO consignés et atteints ; les preuves corrigent aussi les tests |
| 14–15 | Bilan : DORA (étape 7), écarts assumés (us-east-1, DNSSEC, Security Hub), risques | rapport de 3 pages |

## Plan B

- **E-mail lent (au-delà de 5 min)** : montrer l'historique de l'alarme dans CloudWatch, avec l'horodatage de l'action SNS, et la ligne « Notifications remises par SNS » du résumé de `panne-prod`. Puis l'e-mail du run #13 (22:44 UTC).
- **`panne-prod` ou `charge` reste en attente** : un autre run occupe la file `aws-TM` ; montrer les résultats des runs #13 (`panne-prod`) et #5 (`charge`).
- **Pas de réseau** : captures de `docs/mesures/`.

## Variante non retenue : `rto-dev` en direct

À n'utiliser que si le jury demande une reprise en direct, en fin de séance :

- lancer `rto-dev` **après** la fin de `panne-prod` et `charge` (même file) ;
- seule la destruction est visible pendant la séance. Dev et les stacks communes (VPN, TGW, DNS) reviennent seuls en 1 h 30 environ. Pendant ce temps, aucune autre preuve n'est possible ;
- les nouveaux abonnements e-mail de dev sont à confirmer (lien reçu), sinon dev ne recevra pas ses alertes.
