# Coupure du tunnel principal du siège (sprints 07 et 08 · G2)

Source : workflow `preuves`, résumé du run et artefact `preuves-<scénario>-<run>`. Tableaux copiés tels quels depuis les journaux des runs.

![VPN du siège : tunnel principal (local-pref 200) et tunnel de secours (local-pref 100, AS-path allongé), mesure de la coupure](../figures/vpn-bgp.svg)

| Mesure | Run #8 | Run #10 (après PR #30) |
|---|---|---|
| Route vers la prod basculée sur le secours après | 32 s | 32 s |
| Interruption maximale vue du siège | 12 s | 13 s |
| Alarme `satom-vpn-siege-tunnels-TM` en ALARM | **jamais** (15 min) | **118 s** |
| Retour à 2 tunnels sur 2 après rétablissement | 94 s | 35 s |
| Verdict | NON atteint | **atteint** |

Le run #8 a révélé un défaut que les tests de configuration ne voyaient pas : l'alarme utilisait la statistique `Maximum`, qui reste à 1 tant qu'un des deux tunnels est UP. Elle ne réagissait donc qu'à la perte des deux tunnels. La PR #30 l'a passée sur `Minimum`, et C03.7 vérifie désormais la statistique.

## Run #10 (après)

### Preuve : coupure du tunnel 1 (voie principale) du siège — 2026-11-25 15:15 UTC — 8f15e8cfd517ac98d3f699542637201812345250

| Mesure | Valeur |
|---|---|
| Tunnel 1 coupé (IKE/NAT-T bloqués vers 16.192.115.x) | 15:15:44 UTC |
| Route vers la prod basculée sur le secours (169.254.10.5) après | 32 s |
| Tunnels côté AWS | DOWN / UP |
| Alarme satom-vpn-siege-tunnels-TM en ALARM après | 118 s |
| Tunnel 1 rétabli | 15:18:40 UTC |
| Retour à 2 tunnels sur 2 après | 35 s |
| Interruption maximale vue du siège (requêtes 1/s vers app-01) | 13 s |
| Requêtes en échec / total pendant la mesure | 13 / 188 |

**Objectif : bascule sur le secours et alarme TunnelState déclenchée — atteint**

## Run #8 (avant)

### Preuve : coupure du tunnel 1 (voie principale) du siège — 2026-11-25 14:21 UTC — c4d712ba8f7abed5b838b48f80434890fc122356

| Mesure | Valeur |
|---|---|
| Tunnel 1 coupé (IKE/NAT-T bloqués vers 16.192.115.x) | 14:21:41 UTC |
| Route vers la prod basculée sur le secours (169.254.10.5) après | 32 s |
| Tunnels côté AWS | DOWN / UP |
| Alarme satom-vpn-siege-tunnels-TM en ALARM après |  |
| Tunnel 1 rétabli | 14:36:25 UTC |
| Retour à 2 tunnels sur 2 après | 94 s |
| Interruption maximale vue du siège (requêtes 1/s vers app-01) | 12 s |
| Requêtes en échec / total pendant la mesure | 12 / 874 |

**Objectif : bascule sur le secours et alarme TunnelState déclenchée — NON atteint**
