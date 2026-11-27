# Portail des conseillers — Groupe Léman Finance (équipe TM)

Portail de **Groupe Léman Finance SA** reconstruit en *infrastructure as code* (AWS CloudFormation), déployé uniquement par la pipeline GitHub Actions. TP final de la formation SatomCloudNetwork (Satom IT & Learning Solutions). Dépôt `satom-leman-portail-ThomasM`, région eu-north-1, suffixe des ressources `-TM`.

![Architecture : flux du portail, VPC prod et dev, interconnexions, supervision et pipeline](docs/architecture.svg)

## En bref

| | Résultat mesuré | Détail |
|---|---|---|
| Disponibilité | panne totale de la prod : bascule DNS en **35 s**, e-mail d'alerte reçu en **3 min 40 s** | `docs/mesures/panne-prod.md` |
| Performance | p95 **348 ms**, p99 353 ms, 0 % d'erreur ; Lighthouse 100/100 ; cache 100 % | `docs/mesures/charge.md` |
| Réseau | 4 tunnels VPN UP avec BGP ; coupure du tunnel principal : bascule en **32 s** | `docs/mesures/coupure-vpn.md` |
| Reprise | **RTO de dev 23 min 54 s** (objectif < 60 min), RPO de la configuration 0 | `docs/mesures/rto-dev.md` |
| Sécurité et qualité | 0 alerte haute (ZAP), en-tête CSP ; Checkov 199/0/18 ; SonarQube : gate sur tout le code, couverture 94 %, 21 vulnérabilités triées et contrôlées | `docs/mesures/`, ADR 0019 |
| DORA | 24 mises en prod, délai médian 29 min, taux d'échec 35,1 %, MTTR 1 h 00 | `docs/journal.md` |

## Documentation

| Document | Contenu |
|---|---|
| [`docs/rapport.md`](docs/rapport.md) ([PDF](docs/rapport.pdf)) | rapport de 3 pages : architecture, résultats, écarts, actions correctives, risques ; PDF produit par `docs/rapport-pdf.sh` |
| [`docs/journal.md`](docs/journal.md) | journal par sprint et par jour, indicateurs DORA par sprint, incidents |
| [`docs/adr/`](docs/adr/) | 19 décisions d'architecture, dont le registre des dérogations de sécurité (0019) |
| [`docs/mesures/`](docs/mesures/README.md) | preuves mesurées : charge, DAST, Lighthouse, cache, pannes, VPN, conformité, SonarQube, RTO |
| [`docs/runbooks/`](docs/runbooks/README.md) | une procédure par alarme (symptôme, diagnostic, action corrective), et la reprise d'une stack bloquée |
| [`docs/figures/`](docs/figures/README.md) | schémas et graphiques (SVG), avec leurs générateurs |
| [`docs/direct-connect.md`](docs/direct-connect.md) | conception Direct Connect et maquette principale/secours |
| [`docs/demo.md`](docs/demo.md) | déroulé de la démonstration de 15 minutes |

## Contenu par sprint

| Sprint | Contenu | Template | Tests |
|---|---|---|---|
| 00 | Socle : fédération OIDC GitHub, rôles de déploiement et d'exécution | `templates/00-bootstrap.yaml` (déployé une fois depuis CloudShell) | — |
| 01 | VPC, 4 sous-réseaux sur 2 zones, journaux de flux chiffrés (KMS, 1 an) | `templates/01-vpc.yaml` | `tests/01-vpc.sh` |
| 02 | Internet Gateway, NAT Gateway, tables de routage | `templates/02-routage.yaml` | `tests/02-routage.sh` |
| 03 | Security Groups (web, app, administration), NACL publique et privée | `templates/03-securite.yaml` | `tests/03-securite.sh` |
| 04 | Network Firewall (liste blanche de domaines, alertes journalisées), NAT dédiée, routage symétrique ; instances web-01, web-02, app-01 administrées par SSM (sans SSH), endpoints SSM privés | `templates/04-parefeu.yaml`, `templates/05-calcul.yaml` | `tests/04-parefeu.sh`, `tests/05-calcul.sh` |
| 05 | Peering dev → prod, routes vers le seul VPC pair, dev-01 limité à app-01:8080, contrôle des chevauchements de plages | `templates/commun/01-peering.yaml`, `scripts/verifier-cidr.sh` | `tests/commun/01-peering.sh` |
| 06 | Transit Gateway tgw-leman (ASN 64512), une table par environnement sans propagation croisée, comparaison k6 avec le peering | `templates/commun/02-tgw.yaml` | `tests/commun/02-tgw.sh` |
| 07 | VPN site à site : siège et agence (2 tunnels IKEv2 chacun, BGP sur le TGW), clés dans Secrets Manager, alarmes TunnelState | `templates/commun/03-vpn.yaml`, `templates/06-alertes.yaml` | `tests/commun/03-vpn.sh` |
| 09, 11 | Portail : CloudFront (HTTPS) → WAF régional → ALB HTTP (CloudFront seul, en-tête secret) → web-01/web-02 | `templates/07-portail.yaml` | `tests/07-portail.sh` |
| 08 | Direct Connect : dxgw-leman (ASN 64513) associée au TGW, prod seule annoncée ; maquette principale/secours (local-pref, filtres) sur le VPN | `templates/commun/04-dx.yaml`, `docs/direct-connect.md` | `tests/commun/04-dx.sh` |
| 10 | Route 53 : zone publique leman-finance.example (bascule prod → dev sur contrôle de santé HTTPS toutes les 10 s), zone privée prod.leman.internal | `templates/commun/05-dns.yaml` | `tests/commun/05-dns.sh` |
| 12 | Supervision : alarmes sur les SLO (5xx, taux d'erreur, p95, cible HS) avec runbooks, tableau de bord, sujet SNS chiffré | `templates/06-alertes.yaml`, `templates/08-supervision.yaml`, `docs/runbooks/` | `tests/08-supervision.sh` |
| 13 | Reprise de dev mesurée (RTO/RPO), preuves (k6, ZAP, Lighthouse, cache, pannes, VPN, conformité), DORA, SonarQube, Grype | `.github/workflows/preuves.yml`, `scripts/preuves.sh`, `scripts/dora.py` | `tests/unitaires/`, `docs/mesures/` |

## Plan d'adressage

| Environnement | VPC | Public 1a | Privé 1a | Réservé (BDD) | Public 1b | Privé 1b |
|---|---|---|---|---|---|---|
| prod | 10.0.0.0/16 | 10.0.1.0/24 | 10.0.2.0/24 | 10.0.3.0/24 | 10.0.5.0/24 | 10.0.6.0/24 |
| dev | 10.1.0.0/16 | 10.1.1.0/24 | 10.1.2.0/24 | 10.1.3.0/24 | 10.1.5.0/24 | 10.1.6.0/24 |

10.x.4.0/24 (sprint 04) : 10.x.4.0/28 pare-feu, 10.x.4.16/28 NAT dédiée. Les numéros des templates suivent l'ordre de déploiement, pas celui des sprints.

Région **eu-north-1** (ADR 0001). Stacks : `satom-<env>-<couche>-TM` (par exemple `satom-dev-vpc-TM`), reliées par exports (ADR 0003). Tags posés sur chaque stack et propagés : `Projet=SatomCloudNetwork`, `Equipe=TM`, `Environnement`, `Module`.

## Pipeline

![Pipeline : contrôles sur chaque PR, déploiement après fusion avec validation manuelle, workflows manuels, identité OIDC](docs/figures/pipeline.svg)

| Étape | Outils | Quand |
|---|---|---|
| 1 · Qualité | cfn-lint, yamllint, actionlint, shellcheck, tests unitaires (pytest), chevauchement des plages | chaque PR et chaque fusion |
| 2 · Sécurité statique | Checkov (IaC), cfn-guard (`policies/guard`), **contrôle des droits IAM** (`scripts/verifier-droits.py`), Gitleaks | chaque PR et chaque fusion |
| 2b · Qualité de code | SonarQube Community éphémère : quality gate sur tout le code (couverture ≥ 80 %), vulnérabilités comparées à la liste triée | chaque PR (bloquant) et chaque fusion |
| 3 · SBOM et SCA | Syft (SPDX), Grype (échec dès une vulnérabilité haute) | chaque PR et chaque fusion |
| 4 · Déploiement dev | change sets, rôle d'exécution dédié (`scripts/deployer.sh`) | fusion dans `main` |
| 5 · Tests dev | contrôles de configuration et mesures (`tests/run.sh`) | après le déploiement dev |
| 6 · Prod | **validation manuelle** (environnement GitHub `prod`), même chaîne, mêmes tests, puis stacks communes | après les tests dev |
| 7 · Contrôles | dérive des stacks, indicateurs DORA (`scripts/controles.sh`, `scripts/dora.py`) | en fin d'exécution |
| Preuves | workflow manuel `preuves` : charge, DAST, Lighthouse, cache, pannes, VPN, conformité, RTO | à la demande (validation `prod`) |
| Destruction | workflow manuel `detruire` : dev, prod, stacks communes ou tout | fin de séance (validation `prod`) |

Une fusion qui ne touche que la documentation ne lance pas le pipeline sur `main` (rien à déployer). Le pipeline sur `main`, `preuves` et `detruire` partagent le groupe de concurrence `aws-TM` : un seul écrit dans AWS à la fois, les autres attendent dans une file (`queue: max`).

Écarts à l'outillage du brief : ADR 0004 (SonarQube, Security Hub), ADR 0008 (runner dans le VPC).

## Démarrer de zéro

1. **Socle**, une fois, depuis CloudShell. Il crée la fédération OIDC et les deux rôles de la pipeline (stack `socle-satom-TM`, hors du périmètre de la pipeline) :
   ```bash
   aws cloudformation deploy --region eu-north-1 --stack-name socle-satom-TM \
     --template-file templates/00-bootstrap.yaml --capabilities CAPABILITY_NAMED_IAM
   aws cloudformation describe-stacks --region eu-north-1 --stack-name socle-satom-TM \
     --query "Stacks[0].Outputs[?OutputKey=='RoleDeploiementGithub'].OutputValue" --output text
   ```
   `CreerFournisseurOidc=true` seulement si le compte n'a pas encore de fournisseur OIDC GitHub.
2. **Secrets GitHub** (Settings → Secrets and variables → Actions) : `AWS_ROLE_DEPLOY` (l'ARN affiché ci-dessus, à ne pas publier) et `ALERTE_EMAIL` (adresse des alertes).
3. **Environnement GitHub `prod`** avec un relecteur obligatoire : c'est la validation manuelle avant la prod.
4. **Pipeline** : fusionner une PR dans `main`, ou lancer *pipeline* → *Run workflow*. Depuis un compte vide, compter environ **1 h 20** (mesuré le 26.11 : dev 25 min, prod 22 min, stacks communes une vingtaine de minutes, tests compris).
5. **Pendant le déploiement**, confirmer les abonnements e-mail (« AWS Notification - Subscription Confirmation ») : sans cela, aucune alerte n'arrive, et le test T08.6 bloque la prod.
6. **Preuves** : *preuves* → *Run workflow* → scénario. Les résultats vont dans `docs/mesures/`.
7. **Fin de séance** : *detruire* → `tout`, de 30 à 45 min selon les stacks présentes (28 min le 24.11, 44 min 33 s le 25.11 ; `docs/mesures/destruction.md`).

## Règles de travail

- Aucune modification directe de `main` : une branche et une PR par sprint, relue avant fusion ; messages au format *Conventional Commits* (`feat(sprint-01): …`).
- Toute décision structurante fait l'objet d'un ADR (`docs/adr/`).
- Aucun secret, aucun ID de compte dans le dépôt : l'ARN du rôle de déploiement est dans le secret GitHub `AWS_ROLE_DEPLOY`.
- Fin de séance : workflow **detruire** (ou `scripts/detruire.sh dev`) pour arrêter la facturation horaire (NAT Gateway).

## Commandes utiles (CloudShell)

```bash
scripts/deployer.sh dev                    # déployer tout dev (ou un template : scripts/deployer.sh dev templates/01-vpc.yaml)
tests/run.sh dev                           # tester dev (SONDES=0 pour sauter les mesures payantes)
scripts/detruire.sh dev                    # détruire dev
```
