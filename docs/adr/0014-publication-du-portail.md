# ADR 0014 — Publication du portail : CloudFront, WAF régional, ALB en HTTP fermé

- **Statut** : accepté (sprints 09 et 11, décidé avec l'équipe le 23.11 : « HTTP sur l'ALB, HTTPS par CloudFront »)
- **Contexte** :
  - Les conseillers accèdent au portail depuis Internet, en HTTPS.
  - Un certificat pour un nom propre exige ACM, et un WAF de CloudFront exige l'objet WAF global. Les deux se trouvent en us-east-1, région exclue par l'ADR 0002.
  - Le portail est dynamique : il ne doit rien mettre en cache.
- **Décision** :
  - **CloudFront** :
    - HTTPS avec le certificat `*.cloudfront.net` ; HTTP redirigé vers HTTPS.
    - Politiques gérées : CachingDisabled, AllViewerExceptHostHeader et SecurityHeadersPolicy (HSTS, nosniff, X-Frame-Options).
    - HTTP/2 et HTTP/3, PriceClass_100 (Europe et Amérique du Nord).
  - **ALB public en HTTP**, sans chemin direct depuis Internet. Deux verrous :
    1. Son groupe de sécurité n'accepte que la liste de préfixes gérée `com.amazonaws.global.cloudfront.origin-facing`. L'ID de cette liste est lu par `scripts/deployer.sh`, jamais écrit en dur.
    2. Sans l'en-tête `X-Origin-Verify`, dont la valeur est générée dans Secrets Manager et ajoutée par CloudFront, l'écouteur répond 403.
  - **WAF régional** sur l'ALB, seul chemin vers les serveurs. Il contient :
    - une limite de débit par adresse cliente, lue dans `X-Forwarded-For` (sinon toutes les requêtes viendraient des adresses de CloudFront) ;
    - les règles gérées Common, KnownBadInputs (Log4j) et SQLi.

    Ses journaux vont dans CloudWatch Logs (chiffrés, 365 jours), avec l'en-tête secret masqué.
  - **Serveurs** : `web-01` et `web-02`, dans des sous-réseaux privés, dans deux zones. Contrôle de santé `/sante` toutes les 10 s.
- **Conséquences** :
  - **Trafic en clair :** entre CloudFront et l'ALB, le trafic circule en HTTP sur le réseau d'AWS. C'est le risque accepté de ce choix. En production réelle, avec un domaine du client : certificat ACM régional sur l'ALB et HTTPS de bout en bout.
  - **Rotation du secret :** il change à chaque reconstruction de la stack.
  - **Journaux d'accès vers S3 :** non retenus, faute de compartiment dans le périmètre. Les requêtes sont journalisées par le WAF.
  - **Coût :** environ 0,03 USD/h par ALB, plus le WAF (5 USD/mois pour l'ACL et 1 USD par règle, au prorata) et CloudFront (à l'usage).
  - **Durée :** la création et surtout la suppression de CloudFront prennent 5 à 15 minutes, ce qui pèse sur le RTO mesuré.
