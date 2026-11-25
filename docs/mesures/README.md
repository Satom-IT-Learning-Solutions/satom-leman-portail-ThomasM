# Mesures (preuves)

Chaque fichier reprend le tableau produit par un scénario du workflow `preuves` (artefact `preuves-<scénario>-<run>`, et résumé du run). Le numéro de run et le commit figurent dans le titre de chaque tableau.

| Fichier | Scénario | Sprint / gate |
|---|---|---|
| `charge.md` | `charge` | 09 · G3 |
| `dast.md` (+ `zap.html`) | `dast` | 09 · G3 |
| `lighthouse.md` | `lighthouse` | 11 · G3 |
| `cache.md` | `cache` | 11 · G3 |
| `panne-cible.md` | `panne-cible` | 09 |
| `panne-prod.md` | `panne-prod` | 10, 12 · G4 |
| `coupure-vpn.md` | `coupure-vpn` | 07, 08 · G2 |
| `conformite.md` | `conformite` | 12 · G4 |
| `rto-dev.md` | `rto-dev` | 13 · G5 |
| `sonarqube.md` | pipeline, job 2b | qualité de code |

Mesures déjà relevées par la pipeline (tests C01.7 et C02.7, run #25 et run #33) :

| Chemin dev-01 → app-01:8080 | Requêtes | Médiane | p95 |
|---|---|---|---|
| Peering | 1 464 | 1,56 ms | 2,66 ms |
| Transit Gateway | 1 455 | 2,18 ms | 3,41 ms |
