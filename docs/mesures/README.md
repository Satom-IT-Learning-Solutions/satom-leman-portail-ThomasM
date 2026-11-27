# Mesures (preuves)

Chaque fichier reprend le tableau produit par un scénario du workflow `preuves` (artefact `preuves-<scénario>-<run>`, et résumé du run). Le numéro de run et le commit figurent dans le titre de chaque tableau.

| Fichier | Scénario | Sprint / gate | Résultat clé |
|---|---|---|---|
| [`charge.md`](charge.md) | `charge` | 09 · G3 | p95 348 ms, p99 353 ms, 0 % d'erreur |
| [`dast.md`](dast.md) | `dast` | 09 · G3 | ZAP : 0 alerte haute, 1 moyenne (en-tête CSP, corrigé depuis : T07.14) ; rapport HTML complet dans l'artefact du run |
| [`lighthouse.md`](lighthouse.md) | `lighthouse` | 11 · G3 | Performance 100, Accessibilité 100 |
| [`cache.md`](cache.md) | `cache` | 11 · G3 | 50 requêtes sur 50 servies par le cache |
| [`panne-cible.md`](panne-cible.md) | `panne-cible` | 09 | cible retirée en 14 s (23 s avant les contrôles à 5 s) |
| [`panne-prod.md`](panne-prod.md) | `panne-prod` | 10, 12 · G4 | bascule DNS en 35 s, e-mail reçu en 3 min 40 s |
| [`coupure-vpn.md`](coupure-vpn.md) | `coupure-vpn` | 07, 08 · G2 | bascule BGP en 32 s, alarme en 118 s |
| [`conformite.md`](conformite.md) | `conformite` | 12 · G4 | Checkov : 91,7 %, exemptions comptées comme des échecs |
| [`rto-dev.md`](rto-dev.md) | `rto-dev` | 13 · G5 | RTO 23 min 54 s (objectif < 60 min), RPO 0 |
| [`sonarqube.md`](sonarqube.md) | pipeline, job 2b | qualité de code | gate sur tout le code : 0 bug, couverture 94 % ; 21 vulnérabilités triées et contrôlées |
| [`destruction.md`](destruction.md) | workflow `detruire` | 13 | destruction complète, durée par stack |

Mesures déjà relevées par la pipeline (tests C01.7 et C02.7, run #25 et run #33). Conditions : k6 sur dev-01, **5 utilisateurs virtuels pendant 30 s** (environ 50 requêtes par seconde), cible `http://app-01:8080/sante`.

| Chemin dev-01 → app-01:8080 | Durée / utilisateurs | Requêtes | Médiane | p95 | p99 | Erreurs |
|---|---|---|---|---|---|---|
| Peering | 30 s / 5 | 1 464 | 1,56 ms | 2,66 ms | non relevé | 0 % |
| Transit Gateway | 30 s / 5 | 1 455 | 2,18 ms | 3,41 ms | non relevé | 0 % |

![Peering : médiane 1,56 ms, p95 2,66 ms ; Transit Gateway : médiane 2,18 ms, p95 3,41 ms](../figures/latences-reseau.svg)

Le p99 n'était pas extrait par ces deux tests ; il l'est pour les mesures du portail (`charge.md`, `panne-cible.md`).
