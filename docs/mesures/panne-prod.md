# Panne totale du portail de prod (sprints 10 et 12 · G4)

Source : workflow `preuves`, résumé du run et artefact `preuves-<scénario>-<run>`. Tableaux copiés tels quels depuis les journaux des runs.

## Run #11

### Preuve : panne du portail de production (nginx arrêté sur web-01 et web-02) — 2026-11-25 15:21 UTC — 8f15e8cfd517ac98d3f699542637201812345250

| Mesure | Valeur |
|---|---|
| Réponse DNS avant la panne | prod |
| Panne provoquée | 15:22:01 UTC |
| Bascule DNS vers le secours (etat.portail = secours-dev) après | 39 s |
| Alarme satom-prod-alb-5xx-TM en ALARM après | 166 s (notification SNS envoyée à cet instant) |
| Réception de l'e-mail | à relever dans la boîte (objectif < 5 min après 15:21:53 UTC) |
| Service rétabli | 15:24:47 UTC |
| Retour DNS sur la production après | 20 s |

**Objectif : bascule DNS < 60 s et alarme < 5 min — atteint**

- Bascule DNS : 39 s (objectif < 60 s).
- Alarme 5xx : 166 s, notification SNS envoyée à cet instant (objectif < 5 min).
- Réception de l'e-mail : **à relever** (heure de réception dans la boîte, à comparer à 15:21:53 UTC).
