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
- Réception de l'e-mail : **aucune**. L'objectif « alarme et e-mail < 5 min » n'est pas atteint pour l'e-mail.

### Pourquoi l'e-mail n'est pas arrivé

Historique de l'alarme (`describe-alarm-history`) et métriques SNS du sujet `satom-alertes-prod-TM` :

| Heure (UTC) | Événement |
|---|---|
| 15:20:38 | alarme 5xx ALARM → OK (fin de l'effet de `panne-cible`, run #9), publiée sur le sujet |
| 15:24:38 | alarme 5xx **OK → ALARM**, 157 s après la panne ; « Successfully executed action » vers le sujet |
| 15:33:38 | alarme 5xx ALARM → OK, publiée |
| 15:10 → 15:30 | 8 messages publiés sur le sujet, **0 remis, 0 en échec** : aucun abonnement confirmé |
| 16:40 → 16:55 | 4 messages publiés, **4 remis** (alarmes VPN de la reconstruction, e-mails reçus) |

L'abonnement e-mail de prod était encore en attente de confirmation (`PendingConfirmation`) : les runs #57 à #65 l'indiquent. Il a été confirmé entre 15:07 et 16:40 UTC (#69 : 0 en attente). SNS ne remet rien à un abonnement non confirmé. Le test T08.6 comptait pourtant l'abonnement comme présent : il exige désormais, en prod, un abonnement confirmé.

Après confirmation, la chaîne fonctionne de bout en bout : les alarmes VPN de 16:41:34 et 16:42:18 UTC ont été reçues dans la même minute. Le scénario `panne-prod` vérifie maintenant la remise par SNS (`NumberOfNotificationsDelivered`) et attend que l'alarme soit à OK avant de provoquer la panne. Il est à relancer pour une mesure complète.
