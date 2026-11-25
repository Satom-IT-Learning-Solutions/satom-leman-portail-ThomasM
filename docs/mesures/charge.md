# Charge k6 (sprint 09 · G3)

Source : workflow `preuves`, résumé du run et artefact `preuves-<scénario>-<run>`. Tableaux copiés tels quels depuis les journaux des runs.

## Run #5

### Preuve : charge k6 sur le portail de production (SLO p95 < 500 ms, p99 < 1 s, erreurs < 0,5 %) — 2026-11-25 13:29 UTC — 3ad3ec5c67e612247cbedec2fb8ce2d31c305e82

| Mesure | Valeur |
|---|---|
| Requêtes | 759 |
| Latence médiane / p95 / p99 / max | 175 / 348 / 353 / 362 ms |
| Taux d'erreur | 0 % |
| ALB : TargetResponseTime p95 / p99 (CloudWatch, pendant le test) | 2 / 3 ms |

**Objectif : seuils k6 respectés — atteint**
