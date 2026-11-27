# ADR 0004 — Outillage gratuit à la place de SonarQube et Security Hub

- **Statut** : accepté, révisé au sprint 13 (voir en fin de document)
- **Contexte** : aucun serveur SonarQube ni organisation SonarCloud n'est fourni ; Security Hub s'active pour **tout le compte** partagé de la classe et se facture : il ne peut pas être activé par un élève sans accord.
- **Décision** : qualité par cfn-lint, yamllint et shellcheck ; sécurité statique par Checkov, cfn-guard (règles du projet) et Gitleaks ; contrôles de conformité par les tests de la pipeline.
- **Conséquences** : les seuils SonarQube (couverture, dette) et le score Security Hub ne sont pas mesurés ; les contrôles équivalents bloquent la pipeline (zéro échec Checkov, zéro règle cfn-guard en échec, zéro secret).

## Révision du sprint 13

- **SonarQube est ajouté au pipeline** (job 2b) : un serveur SonarQube Community **éphémère**, lancé dans le runner à chaque exécution, avec la couverture des tests unitaires. Il ne bloque pas le pipeline. Sa quality gate ne juge que le nouveau code, donc elle passe toujours sur un serveur éphémère : le résumé du job détaille les problèmes sur tout le code, et ils sont triés (`docs/mesures/sonarqube.md`, ADR 0019).
- **Security Hub reste inactif** (compte partagé). Le scénario `conformite` mesure à la place la conformité de nos ressources avec Checkov (ADR 0017).
- **SCA ajoutée** : SBOM (Syft) et Grype, qui fait échouer le pipeline dès une vulnérabilité haute.
