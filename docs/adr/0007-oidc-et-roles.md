# ADR 0007 — Fédération OIDC et séparation des rôles

- **Statut** : accepté
- **Contexte** : aucune clé d'accès AWS ne doit être stockée dans GitHub ; le compte est partagé par la classe.
- **Décision** : GitHub Actions s'authentifie par **OIDC**. Le fournisseur `token.actions.githubusercontent.com`, unique par compte, est réutilisé s'il existe déjà (sinon créé et conservé à la suppression). L'organisation GitHub émet des sujets **immuables**, avec les identifiants numériques de l'organisation et du dépôt (`repo:Satom-IT-Learning-Solutions@155011971/satom-leman-portail-thomas@1468478058:environment:dev`) : la condition du rôle reprend ce format, et n'accepte que la branche `main` et les environnements `dev` et `prod` (jamais une PR). Deux rôles : `satom-github-deploy-TM` (limité à ce dépôt ; pilote les change sets des stacks `satom-*-TM`, lecture pour les tests) et `satom-cfn-exec-TM` (pris par CloudFormation seul ; crée les ressources).
- **Conséquences** : la pipeline ne crée rien elle-même. Le socle est déployé dans la stack `socle-satom-TM`, hors du périmètre `satom-*-TM` de la pipeline, et le rôle d'exécution ne peut gérer que les rôles `satom-flowlogs-*-TM` : la pipeline ne peut pas modifier ses propres droits. Limite connue : les actions EC2 du rôle d'exécution sont limitées à la région, pas encore aux ressources du projet (conditions par tag à ajouter) ; il sera étendu sprint après sprint.

## Révision du sprint 04 — socle v2

Le socle reçoit en une fois les droits des sprints 04 à 13, pour ne redéployer manuellement qu'une seule fois :
- rôle d'exécution : EC2 et réseau, Network Firewall, Elastic Load Balancing, WAF, CloudWatch, SNS (région eu-north-1), Route 53 et CloudFront (services globaux), secrets `satom/*`, fonctions Lambda `satom-*` (ressources personnalisées), rôles et profils `satom-*-TM` avec les seules politiques gérées `AmazonSSMManagedInstanceCore` et `AWSLambdaBasicExecutionRole` ;
- refus explicite de toute action IAM sur les deux rôles de la pipeline ;
- rôle de déploiement : lecture des services et commandes de test SSM sur les seules instances taguées `Equipe=TM`.

Checkov signale les actions de création sans restriction de ressource (CKV_AWS_109, CKV_AWS_111) : ces actions n'acceptent pas de restriction avant que la ressource existe. Contrôle ignoré avec justification ; le risque résiduel est couvert par la relecture des PR et la protection de `main`.

## Révision du 24.11 : renommage du dépôt

Le dépôt a été renommé (`satom-leman-portail-thomas` → `satom-leman-portail-ThomasM`). Le sujet OIDC « immuable » de l'organisation contient les noms **et** les identifiants (`organisation@id/dépôt@id`), et les noms suivent le renommage. La condition de confiance ne vérifie donc plus que les identifiants : `repo:Satom-IT-Learning-Solutions@155011971/*@1468478058:…`. Un nom de dépôt ne peut contenir ni `@` ni `:` ; le joker ne peut donc correspondre qu'à ce dépôt, quel que soit son nom.
