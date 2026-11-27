# ADR 0004 — Outillage gratuit à la place de SonarQube et Security Hub

- **Statut** : accepté, révisé au sprint 13 (voir en fin de document)
- **Contexte** : aucun serveur SonarQube ni organisation SonarCloud n'est fourni ; Security Hub s'active pour **tout le compte** partagé de la classe et se facture : il ne peut pas être activé par un élève sans accord.
- **Décision** : qualité par cfn-lint, yamllint et shellcheck ; sécurité statique par Checkov, cfn-guard (règles du projet) et Gitleaks ; contrôles de conformité par les tests de la pipeline.
- **Conséquences** : les seuils SonarQube (couverture, dette) et le score Security Hub ne sont pas mesurés ; les contrôles équivalents bloquent la pipeline (zéro échec Checkov, zéro règle cfn-guard en échec, zéro secret).

## Révision du sprint 13

- **SonarQube est ajouté au pipeline** (job 2b) : un serveur SonarQube Community **éphémère**, lancé dans le runner à chaque exécution, avec la couverture des tests unitaires. Il ne bloque pas le pipeline. La gate par défaut ne juge que le nouveau code et passait toujours sur un serveur éphémère : le job crée donc une gate sur tout le code (0 bug, notes A, couverture ≥ 80 %, duplication ≤ 3 %), et compare les vulnérabilités à la liste triée `policies/sonarqube-acceptees.tsv` (ADR 0019). Bloquant en PR.
- **Security Hub reste inactif** (compte partagé). Le scénario `conformite` mesure à la place la conformité de nos ressources avec Checkov (ADR 0017).
- **SCA ajoutée** : SBOM (Syft) et Grype, qui fait échouer le pipeline dès une vulnérabilité haute.
