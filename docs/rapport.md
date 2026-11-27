# Rapport — Portail des conseillers, Groupe Léman Finance (équipe TM)

*TP final SatomCloudNetwork. Dépôt `satom-leman-portail-thomas`, région eu-north-1. Trois pages au plus.*

> **Version du 25.11 au soir.** Toutes les mesures sont détaillées dans `docs/mesures/`.

## 1. Architecture

```
Conseillers ─HTTPS→ CloudFront (/static/* en cache) ─HTTP + en-tête secret→ WAF régional → ALB ─┬→ web-01 (1a), web-02 (1b)
                                                                                                 └→ /api/* → app-01 (1a)
Route 53 : portail.leman-finance.example  PRIMARY prod ⇄ SECONDARY dev (contrôle HTTPS 10 s) · zone privée prod.leman.internal

VPC prod 10.0/16 et dev 10.1/16 (2 zones) : privé → Network Firewall (liste blanche) → NAT → IGW ; SSM par endpoints privés
       ├─ peering dev → prod (dev-01 → app-01:8080 seul)
       └─ tgw-leman (64512) : tables dev / prod / sites séparées
             ├─ VPN siège (192.168.10/24) et agence (192.168.20/24) : 2 tunnels IKEv2 chacun, BGP
             └─ dxgw-leman (64513) : Direct Connect, prod seule annoncée (conception, maquette sur le VPN)
```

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
| Pipeline | lint, actionlint, Checkov, cfn-guard, contrôle des droits IAM, Gitleaks, SBOM et Grype, SonarQube | vert ; SonarQube (run #69) : 0 bug, 0 point sensible, couverture 60,1 %, duplication 0 %, maintenabilité A, **21 vulnérabilités (sécurité E), toutes triées** : choix documentés (IP publiques des routeurs et de dev-01, HTTP derrière CloudFront, journaux d'accès sans S3) ou limites d'IAM ; 1 risque réel sur le rôle d'exécution (§5) ; la quality gate « OK » n'a pas de portée sur un serveur éphémère (`docs/mesures/sonarqube.md`) |
| Isolement | groupes de sécurité et NACL : mesures Reachability Analyzer et `curl` par SSM, autorisé et refusé | vert (T03, T05) |
| Sortie filtrée | `google.com` et `example.com` bloqués, dépôt S3 joignable, refus journalisés | vert (T05.8 à T05.10) |
| Peering | dev-01 → app-01:8080 autorisé, → web-01:22 refusé | vert (C01.5, C01.6) |
| TGW | séparation des tables ; chemin par le TGW (Reachability Analyzer) ; k6 : **médiane 2,18 ms contre 1,56 ms** par le peering (+0,6 ms) | vert (C02) |
| VPN | 4 tunnels UP, BGP, trafic site → app-01 ; coupure du tunnel principal du siège | vert (C03) ; bascule BGP en **32 s**, 13 s d'interruption vue du siège, alarme en **118 s** après correction (§4) |
| Direct Connect | passerelle associée, prod seule annoncée ; maquette local-pref 200/100, aucune route par défaut | vert (C04.1 à C04.5) |
| Portail | HTTPS 200, ALB injoignable en direct, répartition web-01/web-02, SQLi et Log4j bloqués (403), HSTS ; panne d'une cible | vert (T07.1 à T07.13) ; cible retirée en **14 s** (objectif < 60 s ; 23 s avant les contrôles à 5 s), 0,96 % d'erreurs pendant la panne |
| Performance (G3) | k6 p95 / p99 / erreurs ; ZAP 0 alerte haute ; Lighthouse ≥ 85/90 ; cache > 80 % | vert : p95 **348 ms**, p99 353 ms, 0 % d'erreur ; ZAP 0 haute (1 moyenne : en-tête CSP) ; Lighthouse 100/100 ; cache **100 %** (50/50) |
| DNS | dig extérieur et intérieur, résolution < 100 ms, **bascule < 60 s** | vert (C05) ; panne totale de la prod : bascule DNS en **35 et 39 s** (#13, #11), retour en 20 à 21 s |
| Supervision (G4) | 5xx provoquées → alarme et e-mail < 5 min ; une procédure par alarme | vert (T08) ; panne totale (#13) : bascule DNS en **35 s**, alarme 5xx en **220 s**, **e-mail reçu ~3 min 40 s après la panne** (objectif < 5 min) ; premier essai (#11) sans e-mail : abonnement non confirmé, que T08.6 acceptait (corrigé) |
| Reprise (G5) | destruction puis reconstruction de dev depuis le dépôt ; **RPO** : 0 pour la configuration (tout est dans Git) | vert (4 jobs) ; **RTO de 23 min 54 s** jusqu'aux stacks déployées, 29 min 19 s jusqu'aux tests verts : **objectif < 60 min atteint** (ADR 0018) ; destruction en 30 min 52 s |
| DORA (25.11, 22 h) | 19 mises en production en 3 jours, délai médian 29 min, **taux d'échec 38,7 %** (12 sur 31 ; 25.11 : 3 sur 13), MTTR 1 h 04 | tous les échecs récupérés par une PR |

## 3. Écarts par rapport à l'énoncé

| Demandé | Fait | Raison (ADR) |
|---|---|---|
| Certificat ACM et HTTPS 443 sur l'ALB ; certificat CloudFront en us-east-1 | HTTPS terminé par CloudFront (`*.cloudfront.net`) ; ALB en HTTP, fermé à CloudFront et à un en-tête secret | us-east-1 exclu ; domaine `.example` non validable (0002, 0014) |
| DNSSEC sur la zone publique | non activé | clé KMS de signature en us-east-1 (0016) |
| Origine S3 avec OAC | ressources statiques servies par nginx, mises en cache par CloudFront | pas de compartiment dans le périmètre (0014) |
| Journaux d'accès de l'ALB | journaux du WAF (chaque requête vers l'ALB passe par lui) | idem |
| Passerelles client 203.0.113.10 et 198.51.100.20 | deux sites simulés (VPC et routeurs strongSwan + FRR) | adresses de documentation (RFC 5737), aucun tunnel possible (0013) |
| Liaison Direct Connect | passerelle et association déployées ; liaison et VIF en conception | aucun lien physique (0015) |
| GuardDuty, Security Hub et Config activés, score ≥ 90 % | état lu (inactifs) ; score de nos ressources par Checkov : **91,7 %** en comptant les 18 exemptions comme des échecs, 40 justifications sur 40 | services du compte partagé, réservés à son propriétaire (0017) |
| X-Ray | non retenu | aucun code applicatif à instrumenter (0017) |

## 4. Incidents et actions correctives

Le 23.11, 7 exécutions sur 15 ont échoué. Les 7 ont été récupérées par une PR de correctif, avec un MTTR médian d'1 h.

- **4 échecs venaient de droits IAM** découverts seulement au premier déploiement réel :
  - `SearchTransitGatewayRoutes` ;
  - `ListLogDeliveries`, appelé en interne par Network Firewall ;
  - la lecture de Reachability Analyzer ;
  - `GetTransitGatewayRouteTableAssociations`.

  **Action :** contrôle automatique des droits en PR (ADR 0012). Il compare les permissions publiées par le registre CloudFormation pour chaque ressource, et chaque appel de la CLI des tests, aux deux rôles. Rejoué sur l'historique, il aurait arrêté deux de ces échecs ; les deux autres sont maintenant dans ses tables. La version de cfn-lint est figée pour que ce contrôle soit reproductible.
- **3 échecs venaient de tests** qui ne prévoyaient pas une évolution d'un sprint suivant (exception du peering) ou qui lisaient mal la CLI (`--query` appliqué page par page). **Action :** exceptions documentées et vérifiées une à une ; résultats lus en JSON.
- **Résultat :** aucun échec des 24 et 25.11 ne vient d'un droit manquant. Les 4 échecs de ces deux jours viennent de l'environnement (runtime Lambda sans `cfnresponse`, limite de 32 vCPU du compte partagé, groupe de journaux recréé par Lambda) et d'une lecture de test. Le 25.11 : 2 échecs sur 10 (#45 et #48, le matin), puis 8 exécutions vertes. Le soir, #67 a échoué parce qu'une fusion a déployé les stacks communes pendant que `rto-dev` les reconstruisait. **Action :** un seul groupe de concurrence pour tous les workflows qui écrivent dans AWS, avec file d'attente.
- **Les preuves mesurées ont trouvé quatre défauts** que les tests de configuration ne voyaient pas :
  - l'alarme VPN utilisait `Maximum`, qui ne réagit qu'à la perte des deux tunnels (corrigé : `Minimum`, alarme en 118 s) ;
  - le verdict de la panne d'une cible appliquait le SLO de charge nominale (corrigé ; contrôles de santé passés à 5 s : retrait en 14 s au lieu de 23 s) ;
  - le score Security Hub n'était pas mesurable dans le compte partagé (mesure de remplacement par Checkov) ;
  - l'e-mail d'alerte n'a pas été remis pendant `panne-prod` : abonnement non confirmé, que T08.6 acceptait (corrigé : confirmation exigée en prod ; le scénario vérifie la remise par SNS).

  **Action :** chaque défaut d'infrastructure ou de test donne lieu à un test de configuration (C03.7, T07.13, T08.6), pour qu'il ne revienne pas.

## 5. Risques acceptés

| Risque | Mesure compensatoire |
|---|---|
| HTTP en clair entre CloudFront et l'ALB | réseau d'AWS, liste de préfixes CloudFront, en-tête secret, WAF |
| Une seule zone pour le pare-feu, la NAT et les endpoints SSM (coût) | service web dans deux zones ; en production réelle, un point de terminaison par zone |
| `dev-01` avec une IP publique (téléchargement de k6) | aucune règle d'entrée, administration par SSM |
| Le rôle de déploiement lit les secrets `satom/vpn` et `satom/cdn` | assurance pour les références dynamiques ; à retirer après vérification dans CloudTrail (0013) |
| Journaux de dev perdus à chaque destruction (RPO des journaux) | environnement de développement ; en prod réelle, `Retain` et archivage |
| Compte partagé par la classe | ressources suffixées `-TM`, tag `Equipe=TM`, droits limités à `satom-*` |
| Rôle d'exécution : `route53:*` et `cloudfront:*` sur toutes les ressources (SonarQube S6304) ; il pourrait toucher les zones et distributions d'autres équipes | seul CloudFormation endosse ce rôle, pour des stacks `satom-*` revues en PR ; limitation par étiquette prévue dans une nouvelle version du socle |

## 6. Coûts

Voir `couts.md` (document séparé), avec les données de Cost Explorer filtrées sur `Equipe=TM`.
