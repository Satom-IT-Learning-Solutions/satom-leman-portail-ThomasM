# Rapport — Portail des conseillers, Groupe Léman Finance (équipe TM)

*TP final SatomCloudNetwork. Dépôt `satom-leman-portail-ThomasM`, région eu-north-1. Trois pages au plus.*

> **Version du 27.11.** Chaque chiffre renvoie à une mesure détaillée dans `docs/mesures/`, et chaque écart à un ADR.

## 1. Architecture

![Architecture du portail des conseillers : flux, réseaux, supervision et pipeline](architecture.svg)

*Lecture :* ① le nom du portail est résolu par Route 53, qui bascule vers dev si la prod tombe ; ② les conseillers arrivent en HTTPS sur CloudFront ; ③ CloudFront transmet à l'ALB, qui n'accepte que CloudFront et l'en-tête secret, après le WAF. Les flèches pleines suivent le flux du portail ; les pointillés montrent le secours, la sortie filtrée par le pare-feu et les mesures envoyées à la supervision.

- **13 sprints, 13 stacks CloudFormation**, sans compter le socle :
  - 8 par environnement (dev et prod, mêmes templates, paramètres séparés) ;
  - 5 communes : peering, TGW, VPN, Direct Connect, DNS.
- **Pipeline GitHub Actions avec OIDC**, sans clé :
  - deux rôles : déploiement, et exécution CloudFormation ;
  - **le rôle d'exécution ne peut pas modifier les rôles de la pipeline** (refus explicite) ;
  - change sets, validation manuelle avant la prod.
- **19 ADR** dans `docs/adr/`, dont le registre des dérogations de sécurité (0019 : risque, propriétaire, date de revue).

## 2. Résultats

| Domaine | Preuve (mesurée, pas déclarée) | Résultat |
|---|---|---|
| Pipeline | lint, Checkov, cfn-guard, contrôle des droits IAM, Gitleaks, SBOM et Grype, SonarQube | vert ; quality gate **sur tout le code** (0 bug, notes A, couverture **94 %**, duplication 0 %) ; **21 vulnérabilités, toutes triées** et contrôlées à chaque run (ADR 0019) |
| Isolement et sortie | Reachability Analyzer et `curl` par SSM, autorisé et refusé ; domaines hors liste | vert (T03, T05) : `google.com` et `example.com` bloqués, refus journalisés |
| Peering et TGW | dev-01 → app-01:8080 seul ; tables séparées ; k6 (30 s, 5 utilisateurs) | vert (C01, C02) ; médiane **1,56 ms** par le peering, **2,18 ms** par le TGW |
| VPN | 4 tunnels IKEv2, BGP ; coupure du tunnel principal du siège | vert (C03) ; bascule BGP en **32 s**, 13 s d'interruption vue du siège, alarme en **118 s** |
| Direct Connect | passerelle associée, prod seule annoncée ; maquette principale/secours | vert (C04) : local-pref 200/100, aucune route par défaut |
| Portail | ALB injoignable en direct, SQLi et Log4j bloqués, HSTS ; panne d'une cible | vert (T07) ; cible retirée en **14 s** (objectif < 60 s), 0,96 % d'erreurs pendant la panne |
| Performance (G3) | k6 2 min, 3 utilisateurs ; ZAP ; Lighthouse ; cache | p95 **348 ms**, p99 353 ms, 0 % d'erreur ; ZAP 0 alerte haute ; Lighthouse 100/100 ; cache **100 %** |
| DNS et supervision (G4) | panne totale de la prod (`panne-prod`) | bascule DNS en **35 s** (< 60 s), alarme en 220 s, **e-mail reçu en 3 min 40 s** (< 5 min) ; résolution < 100 ms (C05) |
| Reprise (G5) | destruction puis reconstruction de dev depuis le dépôt | **RTO de 23 min 54 s** (29 min 19 s avec les tests) : **objectif < 60 min atteint** ; RPO de la configuration : 0 |
| DORA (27.11) | 37 exécutions sur `main`, `scripts/dora.py` | 24 mises en prod, délai médian 29 min, taux d'échec 35,1 %, MTTR 1 h 00 ; détail par sprint au journal |

## 3. Écarts par rapport à l'énoncé

| Demandé | Fait | Raison (ADR) |
|---|---|---|
| ACM et HTTPS sur l'ALB ; certificat en us-east-1 | HTTPS terminé par CloudFront ; ALB en HTTP, fermé à CloudFront et à un en-tête secret | us-east-1 exclu, domaine `.example` non validable (0002, 0014) |
| DNSSEC ; origine S3 avec OAC ; journaux d'accès de l'ALB | non retenus ; statique servi par nginx et mis en cache ; journaux du WAF | us-east-1 exclu ; aucun compartiment S3 dans le périmètre (0014, 0016) |
| Passerelles client 203.0.113.10 et 198.51.100.20 | deux sites simulés (VPC, strongSwan et FRR) | adresses de documentation, aucun tunnel possible (0013) |
| Liaison Direct Connect | passerelle et association déployées ; liaison et VIF en conception | aucun lien physique (0015) |
| Security Hub, GuardDuty, Config ; score ≥ 90 % | état lu (inactifs) ; score Checkov de nos ressources : **91,7 %**, exemptions comptées comme des échecs | services du compte partagé (0017) |
| X-Ray | non retenu | aucun code applicatif à instrumenter (0017) |

Toutes les dérogations de sécurité, avec risque, propriétaire et date de revue : **ADR 0019**.

## 4. Incidents et actions correctives

- **23.11 : 7 échecs sur 15**, dont 4 dus à des droits IAM découverts au premier déploiement. **Action :** contrôle des droits en PR, qui confronte chaque ressource et chaque appel des tests aux deux rôles (ADR 0012). Depuis, aucun échec ne vient d'un droit manquant.
- **Sprint 07 : 4 échecs venus de l'environnement** : runtime Lambda sans `cfnresponse`, limite de 32 vCPU du compte partagé, groupe de journaux recréé par Lambda. **Actions :** réponse en bibliothèque standard avec délai de 5 min, sessions de 3 h, moindre privilège, runbook `stack-bloquee`.
- **Collision entre workflows** (#67) : une fusion a déployé les stacks communes pendant une reprise. **Action :** un seul groupe de concurrence, avec file d'attente, pour tout ce qui écrit dans AWS.
- **Les preuves ont trouvé quatre défauts** que les tests ne voyaient pas : alarme VPN sur `Maximum` (elle ne réagissait qu'à la perte des deux tunnels) ; verdict de panne de cible sur le mauvais SLO ; score Security Hub non mesurable ; e-mail non remis (abonnement non confirmé, que T08.6 acceptait). **Action :** chaque correctif ajoute un test (C03.7, T07.13, T08.6) ; les contrôles de santé de l'ALB passent à 5 s (retrait en 14 s au lieu de 23 s).

## 5. Risques acceptés

| Risque | Mesure compensatoire |
|---|---|
| **Rôle d'exécution : `route53:*` et `cloudfront:*` sur toutes les ressources**, dans un compte partagé | seul CloudFormation l'endosse, pour des stacks revues en PR ; limitation par étiquette prévue (ADR 0019, D13) |
| Une seule zone pour le pare-feu, la NAT et les endpoints SSM (coût) | serveurs web dans deux zones ; en production réelle, un point de terminaison par zone |
| HTTP entre CloudFront et l'ALB ; IP publique de dev-01 | en-tête secret, préfixes CloudFront, WAF ; aucune règle d'entrée sur dev-01 (ADR 0019) |
| Lecture des secrets `satom/vpn` et `satom/cdn` par le rôle de déploiement | à retirer après vérification dans CloudTrail (0013) |
| Journaux de dev perdus à chaque destruction | environnement de développement ; en production, `Retain` et archivage |

## 6. Coûts

Suivi dans `docs/couts.md`, avec les données de Cost Explorer filtrées sur `Equipe=TM`, établi après la destruction finale.
