# ADR 0002 — Aucune ressource dans us-east-1

- **Statut** : accepté
- **Contexte** : us-east-1 est refusée par la politique du compte (module 11 du cours). Le brief y place le certificat de CloudFront ; le WAF de CloudFront et la clé KMS de DNSSEC y sont aussi obligatoires.
- **Décision** : CloudFront garde son certificat par défaut ; le WAF sera régional, sur l'ALB ; DNSSEC sera documenté sans être activé. À reprendre aux sprints 10 et 11.
- **Conséquences** : critères correspondants partiellement atteints, justifiés dans le rapport.
