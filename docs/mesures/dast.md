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

**Suite (27.11) :** l'en-tête CSP manquant a été ajouté par une politique d'en-têtes de CloudFront (PR #42 : `default-src 'none'`, ressources de la même origine, aucun cadre). Sa présence est vérifiée à chaque déploiement par le test T07.14, vert en prod (runs #95, #96, #98). Le scan ZAP n'a pas été relancé avant la destruction finale : l'alerte de risque moyen est corrigée, mais sa disparition n'a pas été mesurée par ZAP.
