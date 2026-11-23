# ADR 0008 — Mesures de connectivité par Reachability Analyzer

- **Statut** : accepté pour les sprints 1 à 3
- **Contexte** : le brief prévoit des tests sur un runner auto-hébergé dans le VPC ; aux sprints 1 à 3, il n'y a encore aucune instance.
- **Décision** : les tests créent des **sondes** (interfaces réseau gratuites, supprimées après le test) dans les sous-réseaux, avec les groupes du projet, et mesurent les chemins avec **VPC Reachability Analyzer** (routes, NACL, Security Groups évalués par AWS). Le rôle de la pipeline reçoit pour cela la politique gérée `AmazonVPCReachabilityAnalyzerFullAccessPolicy` : Reachability Analyzer lit les composants du chemin dans EC2, Elastic Load Balancing et Network Firewall.
- **Conséquences** : 0,10 USD par analyse, soit 0,40 USD par exécution des tests de dev ; en prod, mêmes contrôles de configuration, sans mesures (`SONDES=0`), les templates étant identiques. Le runner dans le VPC viendra avec les instances (sprint 9).
