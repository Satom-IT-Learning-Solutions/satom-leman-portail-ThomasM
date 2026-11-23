# ADR 0006 — Une seule NAT Gateway, désactivable

- **Statut** : accepté
- **Contexte** : une NAT Gateway par zone est la règle de haute disponibilité, mais chacune coûte environ 0,046 USD/h, et le budget est de 150 CHF par équipe.
- **Décision** : une seule NAT, dans le public 1a, partagée par les deux sous-réseaux privés ; paramètre `ActiverNat` pour s'en passer. Destruction en fin de séance.
- **Conséquences** : la perte de la zone 1a coupe la sortie Internet des serveurs privés (pas leur service). En production réelle : une NAT par zone.
