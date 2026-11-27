# SonarQube : mesures et tri des problèmes (pipeline, job 2b)

Source : runs #69 et #71 du pipeline, job « 2b · Qualité de code (SonarQube, rapport) », serveur SonarQube Community éphémère, profils « Sonar way ».

## Quality gate et contrôle du tri (depuis le 27.11)

- **Quality gate sur tout le code.** La gate par défaut « Sonar way » ne juge que le nouveau code ; sur notre serveur éphémère (première analyse à chaque run), elle passait toujours. Le job 2b crée maintenant la gate « Portail TM - tout le code » et en fait la gate par défaut : **0 bug, fiabilité A, maintenabilité A, couverture ≥ 80 %, duplication ≤ 3 %**.
- **Vulnérabilités triées.** Les vulnérabilités ouvertes sont comparées à `policies/sonarqube-acceptees.tsv` (règle, fichier, nombre maximal, dérogation de l'ADR 0019) par `scripts/verifier-sonar.py`. Toute vulnérabilité en plus est « non triée ».
- **Verdict.** Le job échoue si la gate n'est pas OK ou si une vulnérabilité n'est pas triée. C'est bloquant en PR, et non bloquant sur `main`, pour qu'un incident du serveur éphémère ne compte pas comme un changement en échec.
- **Couverture** des scripts Python : 60,5 % → **94 %** (tests de `dora.py` et `verifier-sonar.py`).

## Mesures

| Mesure | Valeur |
|---|---|
| Quality gate | OK, **sans portée** : la gate « Sonar way » ne juge que le nouveau code, et le serveur éphémère fait une première analyse à chaque run |
| Lignes de code (`ncloc`) | 4 377 |
| Bugs | 0 (fiabilité A) |
| Points sensibles de sécurité (*security hotspots*) | 0 |
| *Code smells* | 1 (maintenabilité A, dette 2 min) → corrigé (voir ci-dessous) |
| Couverture des tests unitaires (`scripts/`) | 60,1 % |
| Duplication | 0 % |
| Vulnérabilités | **21 (sécurité E)**, toutes triées ci-dessous |

## Tri des 21 vulnérabilités

Aucune n'est un défaut non connu. Toutes correspondent à un choix déjà documenté (ADR, risque accepté) ou à une limite d'IAM. Une seule demande une amélioration, prévue au plan (S6304, rôle d'exécution).

| Règle | Nb | Fichiers | Décision | Justification et preuve |
|---|---|---|---|---|
| `cloudformation:S6329` (IP publique non désactivée explicitement) | 5 | `05-calcul.yaml` : web-01, web-02, app-01 et leurs 2 modèles de lancement | **accepté, prouvé** | Sous-réseaux privés sans IP publique automatique (`MapPublicIpOnLaunch: false`, test T01.4). Absence d'IP publique mesurée sur les instances (test T05.3). Ajouter `AssociatePublicIpAddress: false` impose de passer par `NetworkInterfaces`, ce qui **remplace** les instances. Or leurs ID sont des exports utilisés par le portail : la mise à jour serait refusée. |
| `cloudformation:S6329` | 2 | `commun/01-peering.yaml` : dev-01 et son modèle | **accepté** | IP publique voulue pour télécharger k6, aucune règle d'entrée, administration par SSM (rapport, risques acceptés). |
| `cloudformation:S6329` | 4 | `commun/03-vpn.yaml` : routeurs siège et agence et leurs modèles | **accepté, par conception** | Les routeurs simulent les passerelles client : ils ont besoin d'une adresse publique (EIP) pour IKE et NAT-T (ADR 0013). Depuis Internet, leurs groupes de sécurité n'acceptent qu'IKE (UDP 500) et NAT-T (UDP 4500), et seulement depuis les adresses des tunnels AWS (/32). |
| `cloudformation:S5332` (trafic en clair) | 1 | `07-portail.yaml` : écouteur HTTP de l'ALB | **accepté** | HTTPS terminé par CloudFront. L'ALB n'accepte que la liste de préfixes CloudFront et l'en-tête secret (test T07.4 : accès direct refusé). ACM est impossible sans domaine validable (ADR 0014). |
| `cloudformation:S6258` (journalisation désactivée) | 2 | `07-portail.yaml` : journaux d'accès de l'ALB et de CloudFront | **accepté** | Aucun compartiment S3 dans le périmètre (ADR 0014). Compensé par les journaux du WAF, qui voient chaque requête vers l'ALB (chiffrés, 365 jours). |
| `cloudformation:S6304` (accès à toutes les ressources) | 7 | `00-bootstrap.yaml` (socle, rôles de la pipeline) | **6 acceptées, 1 risque réel (ligne 302)** | Voir le détail ci-dessous. |

### Détail S6304 (socle)

Lignes signalées (run #73) : 158, 186, 207, 293, 302, 316 et 463. Elles correspondent à 7 des 11 déclarations en `Resource: "*"` du socle. SonarQube ne tient pas compte des conditions : 4 des 7 en ont une. Il ne signale pas les 4 autres. ⚠️ La raison exacte n'est pas vérifiée ; il s'agit probablement d'actions qu'il sait sans ressource ciblable.

| Déclaration (rôle) | Ligne | Actions | Pourquoi `*` |
|---|---|---|---|
| `LectureGlobale` (déploiement) | non signalée | `cloudformation:ValidateTemplate`, `ListStacks`, `ListExports` | actions de lecture sans ressource ciblable |
| `LectureServices` (déploiement) | 158 | `Describe*`, `List*`, `Get*` en lecture seule | lecture pour les tests ; la plupart sans ressource ciblable |
| `JournauxDuProjet` (déploiement) | 207 | `logs:FilterLogEvents`, `StartQuery`, `GetQueryResults` | lecture seule ; les deux premières pourraient être limitées à `/satom/*` (amélioration mineure) |
| `AleaDesSecrets` (exécution) | non signalée | `secretsmanager:GetRandomPassword` | action sans ressource |
| `LivraisonDesJournauxDeService` (exécution) | non signalée | livraison des journaux (Network Firewall, WAF) | API de livraison sans ressource ciblable |
| `ServicesGlobaux` (exécution) | 302 | `route53:*`, `cloudfront:*` | **risque réel** : dans le compte partagé, le rôle d'exécution peut modifier les zones et distributions des autres équipes. Atténuation : seul CloudFormation peut endosser ce rôle, pour des stacks `satom-*` déployées par la pipeline après revue. Amélioration prévue : limiter par étiquette `Equipe=TM` là où le service le permet, avec une nouvelle version du socle (déploiement manuel, à tester hors démonstration). |
| `SondesReachabilityAnalyzer` (186), `Ec2EtReseauDansLaRegion` (293), `SupervisionDuProjet` (316), `RolesLiesAuxServices` (463) ; `ClesKmsCreation` (non signalée) | entre parenthèses | — | déjà restreintes par une condition (région, étiquette, service appelant) |

⚠️ Les mentions « sans ressource ciblable » viennent de ma connaissance de l'IAM. Elles restent à confirmer dans la *Service Authorization Reference* d'AWS avant une éventuelle révision du socle.

## Code smell

| Règle | Fichier | Décision |
|---|---|---|
| `python:S3516` (méthode qui renvoie toujours la même valeur) | `scripts/dora.py` | **corrigé** : `main()` ne renvoie plus de code constant |
