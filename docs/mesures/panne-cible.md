# Panne simulée d'une cible (sprint 09)

Source : workflow `preuves`, résumé du run et artefact `preuves-<scénario>-<run>`. Tableaux copiés tels quels depuis les journaux des runs.

Objectif de l'énoncé (section 3.3) : temps de bascule après panne simulée < 60 s.

## Conditions du test

| Paramètre | Valeur |
|---|---|
| Outil | k6 (`tests/charge/portail.js`), lancé par le workflow `preuves` depuis un runner GitHub |
| Cible | portail de prod par CloudFront (HTTPS), donc toute la chaîne : CloudFront → WAF → ALB → web-01/web-02 et app-01 |
| Durée | **3 minutes ; web-01 arrêté 30 s après le début, pendant environ 75 s** |
| Utilisateurs virtuels | **3**, chacun enchaîne accueil, `/api/sante` et `/static/style.css`, puis 1 s de pause |
| Seuils (SLO de l'énoncé) | p95 < 500 ms, p99 < 1 s, erreurs < 0,5 % ; pour la panne, l'objectif est la bascule < 60 s |
| Pourquoi 3 utilisateurs | rester sous la limite de débit du WAF (3 000 requêtes / 5 min par adresse) : au-delà, on mesurerait le WAF, pas le portail |

## Comparaison avant / après le passage des contrôles de santé à 5 s (PR #29)

| Mesure | Run #6 (intervalle 10 s) | Run #9 (intervalle 5 s) |
|---|---|---|
| web-01 retiré par l'ALB après | 23 s | **14 s** |
| web-01 réintégré après redémarrage | 16 s | **7 s** |
| Requêtes en erreur | 18 sur 1 164 (1,55 %) | **11 sur 1 146 (0,96 %)** |
| Latence p95 pendant la charge | 316 ms | 337 ms |
| Verdict | bascule < 60 s tenue ; verdict du script erroné (voir ci-dessous) | **atteint** |

Les erreurs se limitent à la fenêtre de détection : l'ALB ne rejoue pas une requête échouée. Elles ne touchent que la page d'accueil (servie par web-01/web-02) ; `/api` (app-01) et `/static` (cache CloudFront) ne sont pas concernés. Le seuil de 0,5 % d'erreurs est le SLO sous charge nominale (scénario `charge`, 0 %).

Le run #6 a d'abord échoué parce que le script appliquait ce seuil à la panne. La PR #29 a corrigé le verdict et réduit la fenêtre de détection.

## Run #9 (après)

### Preuve : panne de web-01 (prod) pendant une charge k6 — 2026-11-25 15:10 UTC — 8f15e8cfd517ac98d3f699542637201812345250

| Mesure | Valeur |
|---|---|
| nginx arrêté sur web-01 | 15:11:13 UTC |
| web-01 retiré par l'ALB (unhealthy) après | 14 s |
| nginx redémarré | 15:12:28 UTC |
| web-01 réintégré après | 7 s |
| Requêtes | 1146 |
| Latence médiane / p95 / p99 / max | 171 / 337 / 341 / 360 ms |
| Taux d'erreur | 0.96 % |
| Requêtes en erreur pendant la panne | 11 |
| Fenêtre de détection configurée (intervalle × échecs) | 5 s × 2 = 10 s |
| Note | seuil 0,5 % d'erreurs = SLO sous charge nominale (scénario charge) ; pour une panne simulée, l'énoncé fixe le temps de bascule < 60 s |

**Objectif : temps de bascule après panne simulée < 60 s, cible réintégrée — atteint**

## Run #6 (avant)

### Preuve : panne de web-01 (prod) pendant une charge k6 — 2026-11-25 13:33 UTC — 3ad3ec5c67e612247cbedec2fb8ce2d31c305e82

| Mesure | Valeur |
|---|---|
| nginx arrêté sur web-01 | 13:33:45 UTC |
| web-01 retiré par l'ALB (unhealthy) après | 23 s |
| nginx redémarré | 13:35:09 UTC |
| web-01 réintégré après | 16 s |
| Requêtes | 1164 |
| Latence médiane / p95 / p99 / max | 162 / 316 / 320 / 343 ms |
| Taux d'erreur | 1.55 % |
| Requêtes en erreur pendant la panne | 18 |

**Objectif : bascule automatique, service maintenu (erreurs < 0,5 %) — NON atteint**
