# ADR 0001 — Région eu-north-1 au lieu de eu-central-2

- **Statut** : accepté
- **Contexte** : le brief impose eu-central-2 (Zurich). La politique de l'organisation de l'école (SCP) refuse cette région, comme eu-central-1, pour le compte de la classe (constaté au module 8 du cours).
- **Décision** : tout est déployé en **eu-north-1** (Stockholm), région utilisée pendant toute la formation.
- **Conséquences** : écart de localisation des données à documenter pour un client suisse soumis à la nLPD (transfert vers l'UE, pays reconnu adéquat). En production réelle, eu-central-2 serait retenue ; les templates n'ont aucune dépendance à la région (zones par `Fn::GetAZs`, ARN par `AWS::Region`).
