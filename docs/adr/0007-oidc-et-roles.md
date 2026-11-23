# ADR 0007 — Fédération OIDC et séparation des rôles

- **Statut** : accepté
- **Contexte** : aucune clé d'accès AWS ne doit être stockée dans GitHub ; le compte est partagé par la classe.
- **Décision** : GitHub Actions s'authentifie par **OIDC**. Le fournisseur `token.actions.githubusercontent.com`, unique par compte, est réutilisé s'il existe déjà (sinon créé et conservé à la suppression). Deux rôles : `satom-github-deploy-TM` (limité à ce dépôt ; pilote les change sets des stacks `satom-*-TM`, lecture pour les tests) et `satom-cfn-exec-TM` (pris par CloudFormation seul ; crée les ressources).
- **Conséquences** : la pipeline ne crée rien elle-même. Le socle est déployé dans la stack `socle-satom-TM`, hors du périmètre `satom-*-TM` de la pipeline, et le rôle d'exécution ne peut gérer que les rôles `satom-flowlogs-*-TM` : la pipeline ne peut pas modifier ses propres droits. Limite connue : les actions EC2 du rôle d'exécution sont limitées à la région, pas encore aux ressources du projet (conditions par tag à ajouter) ; il sera étendu sprint après sprint.
