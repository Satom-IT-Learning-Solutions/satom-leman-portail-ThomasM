# ADR 0019 — Registre des dérogations de sécurité

- **Statut** : accepté (27.11)
- **Contexte** : l'énoncé demande qu'une dérogation à un contrôle de sécurité soit consignée dans un ADR, avec le risque, le propriétaire et la date de revue. Les dérogations étaient jusqu'ici dispersées : commentaires des exemptions Checkov dans les templates, ADR 0002 à 0018, tri SonarQube (`docs/mesures/sonarqube.md`), risques du rapport. Ce registre les rassemble.
- **Décision** :
  - Toute dérogation figure ci-dessous, avec le contrôle concerné, le risque, la mesure compensatoire, le propriétaire et la date de revue.
  - Une nouvelle exemption Checkov ou un nouveau problème SonarQube accepté exige une ligne ici, dans la même PR. Pour SonarQube, la liste `policies/sonarqube-acceptees.tsv` (règle, fichier, nombre maximal, dérogation) est vérifiée à chaque run par le job 2b : toute vulnérabilité en plus le fait échouer.
  - **Propriétaire** : Thomas M., équipe TM, pour toutes les lignes.
  - **Date de revue par défaut : 31.12.2026** (fin de la formation), et en tout cas **avant toute mise en production réelle**. Les lignes qui ont une échéance plus proche l'indiquent.
- **Conséquences** :
  - Les commentaires des exemptions dans les templates restent la justification locale ; ce registre en est la vue d'ensemble.
  - L'existence d'une justification est déjà contrôlée : le scénario `conformite` vérifie que chaque exemption Checkov porte un commentaire (40 sur 40).

## Registre

| # | Dérogation | Contrôles concernés | Risque | Mesure compensatoire | Revue |
|---|---|---|---|---|---|
| D1 | HTTP entre CloudFront et l'ALB ; pas de certificat ACM | Checkov CKV_AWS_2, CKV_AWS_103, CKV2_AWS_20 ; SonarQube S5332 | lecture ou modification du trafic entre CloudFront et l'ALB | réseau d'AWS ; ALB fermé à tout sauf la liste de préfixes CloudFront et l'en-tête secret (test T07.4 : accès direct refusé) ; HTTPS et HSTS côté client (ADR 0014) | 31.12.2026 |
| D2 | Certificat par défaut `*.cloudfront.net`, TLS minimal imposé par AWS | CKV_AWS_174 | négociation TLS ancienne possible pour un client obsolète | navigateurs récents seulement ; un nom propre exige ACM en us-east-1, région exclue (ADR 0002) | 31.12.2026 |
| D3 | WAF régional sur l'ALB, pas sur la distribution CloudFront | CKV_AWS_68 | attaques filtrées une étape plus tard | l'ALB n'est joignable que par CloudFront : tout passe par le WAF (SQLi et Log4j bloqués, test T07.7) ; WAF de distribution impossible hors us-east-1 | 31.12.2026 |
| D4 | Pas de journaux d'accès de l'ALB ni de CloudFront vers S3 | CKV_AWS_91, CKV_AWS_86 ; SonarQube S6258 | enquête après incident moins détaillée | journaux du WAF (chaque requête vers l'ALB, chiffrés, 365 jours, T07.10) ; aucun compartiment S3 dans le périmètre (ADR 0014) | 31.12.2026 |
| D5 | Secrets Manager chiffré par la clé gérée `aws/secretsmanager` ; rotation manuelle | CKV_AWS_149, CKV2_AWS_57 | pas de contrôle fin des droits sur la clé | secrets lisibles seulement par les rôles du projet ; clés VPN changées par PR (reconfiguration du tunnel), en-tête secret renouvelé à chaque reconstruction (ADR 0013, 0014) | 31.12.2026 |
| D6 | Network Firewall chiffré par clé gérée AWS ; protection contre la suppression désactivée (pare-feu, ALB) | CKV_AWS_344, CKV_AWS_345, CKV_AWS_346, CKV_AWS_150 | suppression accidentelle ; pas de clé client | suppression possible uniquement par le pipeline ou `detruire` (validation `prod`) ; nécessaire pour la destruction quotidienne et la mesure du RTO (ADR 0009, 0018) | 31.12.2026 |
| D7 | IP publique sur dev-01 | CKV_AWS_88 ; SonarQube S6329 | exposition d'un poste de test | aucune règle d'entrée, administration par SSM, sortie limitée (téléchargement de k6) ; environnement dev | 31.12.2026 |
| D8 | IP publiques (EIP) sur les routeurs des sites simulés | SonarQube S6329 | exposition des routeurs | rôle de passerelle client : IKE et NAT-T exigent une adresse publique ; depuis Internet, seuls UDP 500 et 4500 depuis les adresses des tunnels AWS (/32) (ADR 0013) | 31.12.2026 |
| D9 | Lambda d'information VPN : hors VPC, sans file d'erreurs ni concurrence réservée | CKV_AWS_115, CKV_AWS_116, CKV_AWS_117, CKV_AWS_173 | erreur silencieuse ; quota partagé | appelée par CloudFormation, qui gère les erreurs et le délai (5 min) ; n'appelle que l'API EC2 ; aucune variable d'environnement (ADR 0013) | 31.12.2026 |
| D10 | VPC des sites simulés sans journaux de flux ; groupe par défaut non restreint | CKV2_AWS_11, CKV2_AWS_12 | moins de traces sur le réseau simulé | réseau du client simulé, hors périmètre du portail ; journaux IKE et BGP dans CloudWatch ; seul le routeur a une interface, avec son propre groupe | 31.12.2026 |
| D11 | DNSSEC non activé ; pas de journal des requêtes DNS publiques | CKV2_AWS_38, CKV2_AWS_39 | usurpation DNS ; moins de traces | la clé de signature et le journal doivent être en us-east-1, région exclue (ADR 0002, 0016) ; requêtes internes visibles dans les journaux de flux | 31.12.2026 |
| D12 | Droits IAM sur toutes les ressources (`Resource: "*"`) pour des actions de lecture ou sans ressource ciblable | CKV_AWS_109, CKV_AWS_111 ; SonarQube S6304 (lignes 158, 186, 207, 293, 316, 463) | droits plus larges que nécessaire | lecture seule ou conditions (région, étiquette, service appelant) ; rôles de la pipeline inaccessibles au rôle d'exécution (ADR 0007, 0012) | 31.12.2026 |
| D13 | **Rôle d'exécution : `route53:*` et `cloudfront:*` sur toutes les ressources** | SonarQube S6304 (ligne 302) | **dans le compte partagé, ce rôle pourrait modifier les zones et distributions d'autres équipes** | seul CloudFormation endosse ce rôle, pour des stacks `satom-*` revues en PR ; correction préparée, non appliquée (voir ci-dessous) | **prochaine version du socle** |
| D14 | GuardDuty, Security Hub et Config non activés | énoncé (score Security Hub ≥ 90 %) | menaces et dérives non détectées au niveau du compte | services du compte partagé, réservés à son propriétaire ; score de nos ressources par Checkov (91,7 %, exemptions comptées comme des échecs) ; dérive des stacks contrôlée à l'étape 7 (ADR 0017) | 31.12.2026 |
| D15 | Instances privées (web-01, web-02, app-01 et leurs modèles) sans `AssociatePublicIpAddress: false` explicite | SonarQube S6329 (`05-calcul.yaml`, 5) | IP publique si un sous-réseau changeait de réglage | sous-réseaux privés sans IP publique automatique (T01.4) ; absence d'IP publique mesurée (T05.3) ; l'ajouter imposerait de remplacer les instances, dont les ID sont exportés | 31.12.2026 |

## Correction prévue pour D13 (socle v3.2, non appliquée)

Décision du 27.11 : la correction est documentée, mais pas déployée avant la destruction finale. Il faut redéployer le socle à la main et valider le tout (pipeline complet, puis `rto-dev`, qui crée et supprime CloudFront et le DNS) ; une condition trop stricte bloquerait des stacks en pleine création ou suppression.

- **CloudFront** gère les conditions par étiquette :
  - création seulement avec l'étiquette `Equipe=TM` (`aws:RequestTag/Equipe`) ;
  - modification, invalidation et suppression seulement des distributions `Equipe=TM` (`aws:ResourceTag/Equipe`) ;
  - lecture et liste sur toutes les ressources.
- **Route 53** ne gère pas les étiquettes dans IAM :
  - modification des enregistrements limitée à nos noms (`route53:ChangeResourceRecordSetsNormalizedRecordNames` : `*leman-finance.example`, `*prod.leman.internal`) ;
  - la création et la suppression d'une zone restent ouvertes : risque résiduel, à couvrir en production réelle par un compte dédié.
- **Validation** : redéployer le socle ; pipeline complet (mise à jour de CloudFront et du DNS) ; `rto-dev` (création et suppression) ; contrôle des droits (`verifier-droits.py`) mis à jour.

## Hors registre

Deux exemptions Checkov ne touchent pas la sécurité : CKV_AWS_305 (objet racine de CloudFront : toutes les requêtes vont à l'ALB) et CKV_AWS_310 (bascule d'origine dans CloudFront : la bascule entre environnements est faite par Route 53). Avec elles, les 26 identifiants exemptés dans les templates sont tous couverts.

Ces choix ne dérogent à aucun contrôle de sécurité, mais sont des risques acceptés, listés au rapport (section 5) :
- une seule zone pour le pare-feu, la NAT et les endpoints SSM (coût, ADR 0006, 0009) ;
- la lecture des secrets `satom/vpn` et `satom/cdn` par le rôle de déploiement ;
- la perte des journaux de dev à chaque destruction.
