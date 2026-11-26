# Démonstration — 15 minutes

**But** : montrer, depuis le dépôt seul, la suppression puis la recréation de `dev`, et des mesures de connectivité, de performance et d'alerte.

**Contrainte** : une reconstruction complète de `dev` (Network Firewall, CloudFront, puis les stacks communes) prend 30 à 60 minutes (ADR 0018). Elle est donc **lancée au début** et se poursuit pendant la démonstration. Les autres mesures sont faites en direct sur la prod.

## Avant la séance (J-1 ou le matin)

1. Pipeline verte sur `main`, prod approuvée. Les stacks dev, prod et communes sont en place.
2. Run complet du scénario `rto-dev` du workflow `preuves` : c'est le RTO de référence, consigné dans `docs/mesures/rto-dev.md`.
3. Onglets ouverts :
   - GitHub Actions : `pipeline`, `preuves`, `detruire` ;
   - tableau de bord CloudWatch `satom-portail-prod-TM` ;
   - boîte mail des alertes ;
   - CloudShell.
4. Abonnements SNS **confirmés**, en prod et en dev. Le secret `ALERTE_EMAIL` est défini. Après toute reconstruction de la prod (`detruire tout` puis pipeline), un **nouvel** abonnement est créé : cliquer le lien de l'e-mail « AWS Notification - Subscription Confirmation » **pendant le déploiement**, sinon T08.6 bloque le job 6 avant les stacks communes (26.11, run #77).

## Déroulé

| Minute | Action | Ce qu'on montre |
|---|---|---|
| 0–2 | Architecture (schéma du rapport), dépôt : `templates/`, `parameters/`, `tests/`, ADR | une seule source de vérité ; dev et prod issus des mêmes templates |
| 2–3 | **Lancer** *preuves* → `rto-dev` (validation `prod`) | suppression de dev depuis le dépôt ; le chronomètre du RTO démarre |
| 3–5 | Pipeline d'une PR : qualité, sécurité statique (Checkov, cfn-guard, **contrôle des droits IAM**), SBOM et Grype, SonarQube | DevSecOps : une erreur de droits est arrêtée en PR, pas en production |
| 5–7 | Connectivité (résultats de la dernière exécution) : peering, TGW (Reachability Analyzer), VPN 2 sur 2 (C03.3), DNS (`dig @ns` → `"prod"`) | chemins prouvés par des mesures, pas par la configuration |
| 7–9 | **En direct** : *preuves* → `charge` | k6 : p95, p99 et erreurs sous les SLO |
| 9–12 | **En direct** : *preuves* → `panne-prod` | bascule DNS chronométrée (< 60 s), alarme 5xx, **e-mail reçu** (< 5 min) |
| 12–14 | Retour sur `rto-dev` : destruction terminée, reconstruction de dev en cours ou terminée | si elle est finie : tests dev verts, RTO affiché. Sinon : RTO de référence (run de la veille) |
| 14–15 | Bilan : DORA (étape 7), écarts assumés (us-east-1, DNSSEC, Security Hub), risques | rapport de 3 pages |

## Plan B

- **`rto-dev` échoue** : montrer l'étape en erreur (le diagnostic est affiché par `detruire.sh` ou `deployer.sh`), puis le RTO de référence.
- **E-mail lent** : historique de l'alarme dans CloudWatch, avec l'horodatage de l'action SNS.
- **Pas de réseau** : captures de `docs/mesures/`.
