# Rapport — Portail des conseillers, Groupe Léman Finance (équipe TM)

*TP final SatomCloudNetwork. Dépôt `satom-leman-portail-thomas`, région eu-north-1. Trois pages au plus.*

> **Brouillon du 23.11 au soir.** Les valeurs marquées « à compléter » viennent des exécutions du 24.11 (`docs/mesures/`).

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
- **18 ADR** dans `docs/adr/`.

## 2. Résultats

| Domaine | Preuve (mesurée, pas déclarée) | Résultat |
|---|---|---|
| Pipeline | lint, actionlint, Checkov, cfn-guard, contrôle des droits IAM, Gitleaks, SBOM et Grype, SonarQube | vert ; SonarQube : à compléter |
| Isolement | groupes de sécurité et NACL : mesures Reachability Analyzer et `curl` par SSM, autorisé et refusé | vert (T03, T05) |
| Sortie filtrée | `google.com` et `example.com` bloqués, dépôt S3 joignable, refus journalisés | vert (T05.8 à T05.10) |
| Peering | dev-01 → app-01:8080 autorisé, → web-01:22 refusé | vert (C01.5, C01.6) |
| TGW | séparation des tables ; chemin par le TGW (Reachability Analyzer) ; k6 : **médiane 2,18 ms contre 1,56 ms** par le peering (+0,6 ms) | vert (C02) |
| VPN | 4 tunnels UP, BGP, trafic site → app-01 ; coupure : bascule et alarme | à compléter (C03, `coupure-vpn`) |
| Direct Connect | passerelle associée, prod seule annoncée ; maquette local-pref 200/100, aucune route par défaut | à compléter (C04) |
| Portail | HTTPS 200, ALB injoignable en direct, répartition web-01/web-02, SQLi et Log4j bloqués (403), HSTS | à compléter (T07) |
| Performance (G3) | k6 p95 / p99 / erreurs ; ZAP 0 alerte haute ; Lighthouse ≥ 85/90 ; cache > 80 % | à compléter |
| DNS | dig extérieur et intérieur, résolution < 100 ms, **bascule < 60 s** | à compléter |
| Supervision (G4) | 5xx provoquées → alarme et e-mail < 5 min ; une procédure par alarme | à compléter |
| Reprise (G5) | **RTO** de dev : à compléter ; **RPO** : 0 pour la configuration (tout est dans Git) | à compléter |
| DORA (23.11) | 8 mises en production en 1 jour, délai médian 22 min, **taux d'échec 46,7 %**, MTTR 1 h | à mettre à jour |

## 3. Écarts par rapport à l'énoncé

| Demandé | Fait | Raison (ADR) |
|---|---|---|
| Certificat ACM et HTTPS 443 sur l'ALB ; certificat CloudFront en us-east-1 | HTTPS terminé par CloudFront (`*.cloudfront.net`) ; ALB en HTTP, fermé à CloudFront et à un en-tête secret | us-east-1 exclu ; domaine `.example` non validable (0002, 0014) |
| DNSSEC sur la zone publique | non activé | clé KMS de signature en us-east-1 (0016) |
| Origine S3 avec OAC | ressources statiques servies par nginx, mises en cache par CloudFront | pas de compartiment dans le périmètre (0014) |
| Journaux d'accès de l'ALB | journaux du WAF (chaque requête vers l'ALB passe par lui) | idem |
| Passerelles client 203.0.113.10 et 198.51.100.20 | deux sites simulés (VPC et routeurs strongSwan + FRR) | adresses de documentation (RFC 5737), aucun tunnel possible (0013) |
| Liaison Direct Connect | passerelle et association déployées ; liaison et VIF en conception | aucun lien physique (0015) |
| GuardDuty, Security Hub et Config activés, score ≥ 90 % | lecture de leur état et score de nos ressources seules | services du compte partagé, réservés à son propriétaire (0017) |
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
- **Résultat attendu le 24.11 :** à compléter (taux d'échec des sprints 07 à 13).

## 5. Risques acceptés

| Risque | Mesure compensatoire |
|---|---|
| HTTP en clair entre CloudFront et l'ALB | réseau d'AWS, liste de préfixes CloudFront, en-tête secret, WAF |
| Une seule zone pour le pare-feu, la NAT et les endpoints SSM (coût) | service web dans deux zones ; en production réelle, un point de terminaison par zone |
| `dev-01` avec une IP publique (téléchargement de k6) | aucune règle d'entrée, administration par SSM |
| Le rôle de déploiement lit les secrets `satom/vpn` et `satom/cdn` | assurance pour les références dynamiques ; à retirer après vérification dans CloudTrail (0013) |
| Journaux de dev perdus à chaque destruction (RPO des journaux) | environnement de développement ; en prod réelle, `Retain` et archivage |
| Compte partagé par la classe | ressources suffixées `-TM`, tag `Equipe=TM`, droits limités à `satom-*` |

## 6. Coûts

Voir `couts.md` (document séparé), avec les données de Cost Explorer filtrées sur `Equipe=TM`.
