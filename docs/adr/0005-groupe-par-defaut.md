# ADR 0005 — Groupe de sécurité par défaut du VPC

- **Statut** : accepté
- **Contexte** : Checkov (CKV2_AWS_12) demande que le groupe par défaut n'autorise aucun trafic. CloudFormation ne peut pas modifier ses règles sans ressource personnalisée (Lambda).
- **Décision** : contrôle ignoré dans le template, avec justification ; le test T03.5 vérifie qu'**aucune interface** n'utilise ce groupe.
- **Conséquences** : risque nul tant que le test passe ; une ressource personnalisée pourra vider le groupe plus tard.
