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

Mesures déjà relevées par la pipeline (tests C01.7 et C02.7, run #25 et run #33). Conditions : k6 sur dev-01, **5 utilisateurs virtuels pendant 30 s** (environ 50 requêtes par seconde), cible `http://app-01:8080/sante`.

| Chemin dev-01 → app-01:8080 | Durée / utilisateurs | Requêtes | Médiane | p95 | p99 | Erreurs |
|---|---|---|---|---|---|---|
| Peering | 30 s / 5 | 1 464 | 1,56 ms | 2,66 ms | non relevé | 0 % |
| Transit Gateway | 30 s / 5 | 1 455 | 2,18 ms | 3,41 ms | non relevé | 0 % |

Le p99 n'était pas extrait par ces deux tests ; il l'est pour les mesures du portail (`charge.md`, `panne-cible.md`).
