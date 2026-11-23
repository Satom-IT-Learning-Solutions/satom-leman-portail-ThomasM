# ADR 0012 — Contrôle des droits IAM avant le déploiement

- **Statut** : accepté (23.11, après les sprints 04 à 06)
- **Contexte** : le 23.11, trois échecs de déploiement ou de test sur six venaient de droits manquants, que seule l'exécution réelle révélait, et seulement 15 à 25 minutes après la fusion :
  - `ec2:SearchTransitGatewayRoutes`, lu par CloudFormation avant de créer une route du TGW ;
  - `logs:ListLogDeliveries`, appelé en interne par `network-firewall:DescribeLoggingConfiguration` ;
  - `ec2:GetTransitGatewayRouteTableAssociations`, appelé par un test.

  Le lint, Checkov et cfn-guard ne voient pas ces manques. Ils contrôlent ce que le template décrit, pas ce que le rôle a le droit de faire.
- **Décision** : `scripts/verifier-droits.py` s'exécute à l'étape 2 de chaque PR et fait trois contrôles.
  1. **Templates :** les permissions de chaque type de ressource, telles que les publie le registre CloudFormation (schémas embarqués dans cfn-lint), doivent être accordées au rôle d'exécution.
  2. **Noms :** les noms des journaux, rôles, profils, fonctions et secrets doivent tomber dans le périmètre des droits de création.
  3. **Tests et scripts :** chaque appel `aws <service> <opération>`, plus les dépendances cachées connues, doit être accordé au rôle de déploiement, y compris par la politique gérée de Reachability Analyzer.
  - Les permissions qui ne servent qu'à des propriétés inutilisées sont exemptées une à une, avec leur raison (`policies/droits-exemptions.json`).
  - Rejoué sur l'historique, le contrôle aurait arrêté en PR les manques n° 1 et n° 3. Le n° 2 est désormais dans sa table des dépendances.
- **Conséquences** :
  - Un manque de droits coûte quelques secondes en PR, au lieu d'un run de 25 minutes et d'un redéploiement du socle.
  - Le contrôle ne voit ni les conditions (région, tags), ni les SCP, ni les politiques de ressource. Le déploiement réel reste la preuve finale.
