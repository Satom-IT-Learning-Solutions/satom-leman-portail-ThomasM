# ADR 0004 — Outillage gratuit à la place de SonarQube et Security Hub

- **Statut** : accepté, à réviser si l'école fournit les outils
- **Contexte** : aucun serveur SonarQube ni organisation SonarCloud n'est fourni ; Security Hub s'active pour **tout le compte** partagé de la classe et se facture : il ne peut pas être activé par un élève sans accord.
- **Décision** : qualité par cfn-lint, yamllint et shellcheck ; sécurité statique par Checkov, cfn-guard (règles du projet) et Gitleaks ; contrôles de conformité par les tests de la pipeline.
- **Conséquences** : les seuils SonarQube (couverture, dette) et le score Security Hub ne sont pas mesurés ; les contrôles équivalents bloquent la pipeline (zéro échec Checkov, zéro règle cfn-guard en échec, zéro secret).
