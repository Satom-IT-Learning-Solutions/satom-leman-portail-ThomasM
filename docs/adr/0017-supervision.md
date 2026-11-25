# ADR 0017 — Supervision : alarmes sur les SLO, une procédure par alarme

- **Statut** : accepté (sprint 12)
- **Décision** :
  - **Alarmes**, par environnement :

    | Alarme | Seuil | Gravité |
    |---|---|---|
    | 5xx de l'ALB | ≥ 5 par minute | critique |
    | Taux d'erreur des cibles (SLO) | > 0,5 % sur 5 min | critique |
    | Latence p95 (SLO) | > 500 ms sur 5 min | majeure |
    | Cible hors service | ≥ 1 sur 2 min | critique |

    Alarmes des stacks communes : tunnels VPN, `TunnelState` < 1 par site.
  - **Notifications :** chaque alarme a des actions ALARM et OK vers le sujet SNS chiffré de l'environnement, avec un abonnement e-mail (secret GitHub).
  - **Procédures :** chaque alarme cite sa procédure dans `docs/runbooks/`. Le test T08.2 vérifie qu'elle existe.
  - **Tableau de bord** `satom-portail-<env>-TM` : ALB, latence p95/p99 avec le seuil du SLO, cibles, CloudFront (taux de cache, us-east-1), WAF, pare-feu, tunnels VPN (somme, objectif 4).
  - **Journaux, tous chiffrés par KMS et conservés 365 jours :** flux du VPC (sprint 01), pare-feu, WAF, VPN (IKE et BGP), Lambda.
  - **Preuve de bout en bout :** une erreur 5xx est provoquée en arrêtant nginx sur les deux serveurs de prod (workflow `preuves`, scénario `panne-prod`). Le workflow mesure le délai entre la panne et l'alarme, puis la réception de l'e-mail (objectif < 5 min).
- **Écarts assumés** :
  - **X-Ray :** non retenu. Le portail de démonstration (nginx statique et `http.server`) n'a pas de code à instrumenter. Les latences viennent de l'ALB et de k6.
  - **GuardDuty, Security Hub (CIS) et Config :** ce sont des services du compte entier, partagé par la classe. Une équipe ne doit pas les activer ni les configurer. Le workflow `preuves` (scénario `conformite`) lit leur état et calcule le score de nos seules ressources (`Equipe=TM`) s'ils sont actifs. Sinon, l'écart est consigné dans le rapport.
    - **Mesure de remplacement (révision du 25.11) :** le premier run du scénario a confirmé que les trois services sont inactifs dans le compte (0 détecteur GuardDuty, 0 enregistreur Config, Security Hub non activé). Le scénario mesure alors la conformité de nos ressources avec Checkov 3.4.6 sur les templates du commit déployé. L'objectif de 90 % est évalué sur la mesure la plus stricte, où chaque exemption compte comme un échec. Il exige aussi que chaque exemption déclarée dans les templates porte une justification. Cette mesure est statique : elle ne voit pas les modifications faites hors CloudFormation. Le contrôle de dérive (étape 7 du pipeline) couvre cet angle.
