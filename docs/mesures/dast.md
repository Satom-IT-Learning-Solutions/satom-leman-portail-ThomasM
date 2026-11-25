# DAST ZAP baseline (sprint 09 · G3)

Source : workflow `preuves`, résumé du run et artefact `preuves-<scénario>-<run>`. Tableaux copiés tels quels depuis les journaux des runs.

## Run #4

### Preuve : DAST ZAP baseline sur le portail de production — 2026-11-25 13:27 UTC — 3ad3ec5c67e612247cbedec2fb8ce2d31c305e82

| Mesure | Valeur |
|---|---|
| Alertes de risque 3 (haut) | 0 |
| Alertes de risque 2 (moyen) | 1 |
| Alertes de risque 1 (faible) | 5 |
| Alertes de risque 0 (info) | 3 |
| détail | Content Security Policy (CSP) Header Not Set (risque 2) |

**Objectif : 0 alerte haute — atteint**

**Suite :** l'alerte de risque moyen (en-tête CSP absent) est acceptée pour le portail de démonstration : sa page ne contient aucun script et ne charge que des ressources de sa propre origine. L'ajout de l'en-tête par la politique d'en-têtes de CloudFront reste au plan d'amélioration du rapport.
