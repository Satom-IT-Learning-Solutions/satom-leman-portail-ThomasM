# Charge k6 (sprint 09 · G3)

Source : workflow `preuves`, résumé du run et artefact `preuves-<scénario>-<run>`. Tableaux copiés tels quels depuis les journaux des runs.

## Conditions du test

| Paramètre | Valeur |
|---|---|
| Outil | k6 (`tests/charge/portail.js`), lancé par le workflow `preuves` depuis un runner GitHub |
| Cible | portail de prod par CloudFront (HTTPS), donc toute la chaîne : CloudFront → WAF → ALB → web-01/web-02 et app-01 |
| Durée | **2 minutes** |
| Utilisateurs virtuels | **3**, chacun enchaîne accueil, `/api/sante` et `/static/style.css`, puis 1 s de pause |
| Seuils (SLO de l'énoncé) | p95 < 500 ms, p99 < 1 s, erreurs < 0,5 % |
| Pourquoi 3 utilisateurs | rester sous la limite de débit du WAF (3 000 requêtes / 5 min par adresse) : au-delà, on mesurerait le WAF, pas le portail |

![Latences du portail sous charge : médiane 175 ms, p95 348 ms, p99 353 ms, max 362 ms, sous les SLO de 500 ms et 1 s](../figures/latences-portail.svg)

## Run #5

### Preuve : charge k6 sur le portail de production (SLO p95 < 500 ms, p99 < 1 s, erreurs < 0,5 %) — 2026-11-25 13:29 UTC — 3ad3ec5c67e612247cbedec2fb8ce2d31c305e82

| Mesure | Valeur |
|---|---|
| Requêtes | 759 |
| Latence médiane / p95 / p99 / max | 175 / 348 / 353 / 362 ms |
| Taux d'erreur | 0 % |
| ALB : TargetResponseTime p95 / p99 (CloudWatch, pendant le test) | 2 / 3 ms |

**Objectif : seuils k6 respectés — atteint**
