# ADR 0009 — Sortie filtrée par Network Firewall, instances administrées par SSM

- **Statut** : accepté (sprint 04)
- **Contexte** : les serveurs du portail traitent des données de clients (nLPD). Leur sortie vers Internet doit se limiter à ce qui est nécessaire et être journalisée. L'administration doit se faire sans exposer de port SSH. Le budget reste de 150 CHF par équipe, sur un compte partagé par toute la classe.
- **Décision** :
  - **Chemin sortant** : privé → point de terminaison Network Firewall (10.x.4.0/28) → NAT dédiée (10.x.4.16/28) → Internet Gateway. La NAT du sprint 02 est retirée (`ActiverNat=false`). Le retour vers les sous-réseaux privés repasse par le pare-feu, dans la table de la NAT, pour que le trafic reste symétrique (indispensable au moteur avec état).
  - **Règles** : une liste blanche de domaines (SNI TLS et Host HTTP), limitée à `.eu-north-1.amazonaws.com` : les dépôts Amazon Linux 2023 sont des compartiments S3 régionaux. Tout autre domaine HTTP ou HTTPS est refusé, et chaque refus est journalisé (alertes dans CloudWatch Logs, chiffrées par la clé KMS de l'environnement, conservées 365 jours).
  - **Journaux** : le groupe est préfixé `/aws/vendedlogs/` pour ne pas faire grossir la politique de ressource CloudWatch Logs du compte, partagée par toute la classe et limitée à 5 120 caractères.
  - **Instances** : `web-01` (privé 1a), `web-02` (privé 1b) et `app-01` (privé 1a), sur Amazon Linux 2023. Elles n'ont ni IP publique ni clé SSH, et IMDSv2 est obligatoire. Elles sont administrées par SSM Session Manager et Run Command, à travers trois endpoints d'interface privés (ssm, ssmmessages, ec2messages) : le trafic d'administration ne passe ni par Internet ni par le pare-feu.
  - **Une seule zone** pour le pare-feu, la NAT et les endpoints, comme au sprint 02 (ADR 0006).
  - **Chiffrement par clé gérée par AWS** pour le pare-feu, sa politique et ses règles : elles ne contiennent aucune donnée personnelle.
  - **Protection contre la suppression désactivée** : l'environnement est détruit chaque soir et reconstruit, et c'est ainsi que le RTO est mesuré.
- **Conséquences** :
  - Coût : environ 0,40 USD/h par point de terminaison du pare-feu, plus 0,011 USD/h par endpoint et environ 0,046 USD/h pour la NAT, soit environ 0,48 USD/h par environnement.
  - La perte de la zone 1a coupe la sortie filtrée et l'administration par SSM, mais pas le service web de `web-02`.
  - En production réelle : un point de terminaison par zone, avec des tables de routage par zone.
  - Un nouveau besoin de sortie (une API d'un partenaire, par exemple) passe par une PR sur `DomainesAutorises` : il est relu, testé et tracé.
