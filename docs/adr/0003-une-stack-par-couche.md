# ADR 0003 — Une stack par couche et par environnement

- **Statut** : accepté
- **Contexte** : le brief demande un template par sprint, des environnements dev puis prod séparés, et une démonstration « détruire puis reconstruire ».
- **Décision** : un template par couche (`NN-nom.yaml`), une stack `satom-<env>-<nom>-TM` par template et par environnement. Les identifiants passent par des **exports** (`satom-<env>-vpc-TM-VpcId`…). Les paramètres de chaque environnement sont dans `parameters/<env>.json`.
- **Conséquences** : déploiement dans l'ordre des numéros, destruction dans l'ordre inverse (`scripts/detruire.sh`). Une stack exportatrice ne peut pas être supprimée tant qu'une autre importe ses valeurs : c'est voulu.
