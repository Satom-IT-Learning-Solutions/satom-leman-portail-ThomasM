# Reprise de dev depuis le dépôt : RTO et RPO (sprint 13 · G5)

Source : workflow `preuves`, scénario `rto-dev`, **run #12** du 25.11 (commit `8f15e8c`), 4 jobs verts. Le tableau du job « Bilan » n'est écrit que dans le résumé du run ; les durées ci-dessous sont recalculées à partir des horodatages des étapes (API GitHub), avec les mêmes bornes que le workflow (`t0` à `t3`).

| Mesure | Bornes (UTC) | Valeur |
|---|---|---|
| Destruction de dev et des stacks communes (13 stacks) | 15:34:43 → 16:05:35 | 30 min 52 s (1 852 s) |
| **RTO de dev** : reconstruction depuis le dépôt jusqu'aux stacks dev déployées (définition de l'ADR 0018) | 16:05:35 → 16:29:29 | **23 min 54 s** |
| Tests de dev après reconstruction | 16:29:29 → 16:34:54 | 5 min 25 s, verts |
| RTO jusqu'au service **vérifié** (reconstruction + tests verts) | 16:05:35 → 16:34:54 | 29 min 19 s |
| Reconstruction des stacks communes (peering, TGW, VPN, Direct Connect, DNS), tests de dev compris | 16:29:29 → 16:58:18 | 28 min 49 s |
| Tests des stacks communes | 16:58:18 → 17:01:26 | 3 min 08 s, verts |
| Total, de la destruction au retour complet vérifié | 15:34:43 → 17:01:26 | 1 h 26 min 43 s |
| **RPO** de la configuration et de l'infrastructure | — | **0** : tout l'état est dans Git (templates, paramètres) ; aucune donnée applicative persistée |
| RPO des journaux de dev | — | perdus à la destruction volontaire (flux, pare-feu, WAF) : risque accepté, ADR 0018 |

Détail de la destruction (résumé du job 1/4) : `calcul` 430 s, `portail` 246 s, `parefeu` 246 s, `vpn` 186 s, `dx` 185 s, `tgw` 155 s, `dns` 124 s, les autres ≤ 64 s.

**Réserve sur la reconstruction des stacks communes :** pendant cette phase, la fusion de la PR #31 a lancé le pipeline (run #67), qui a déployé les mêmes stacks en parallèle. Les deux ont créé un change set sur `satom-commun-dns-TM` ; celui de `rto-dev` a été exécuté, ce qui a supprimé celui du pipeline (run #67 en échec : `ChangeSetNotFound`). La mesure de `rto-dev` n'a pas échoué, mais la durée des stacks communes peut en avoir été légèrement allongée. Correctif : groupe de concurrence commun aux workflows qui écrivent dans AWS (journal du 25.11).

**Alertes reçues pendant la reconstruction** (e-mails SNS, sujet `satom-alertes-prod-TM`) : les alarmes VPN recréées passent de `INSUFFICIENT_DATA` à `ALARM` faute de mesure (`TreatMissingData: breaching`), puis reviennent à `OK` quand les tunnels sont UP.

| Alarme | ALARM (UTC) | OK (UTC) | Durée |
|---|---|---|---|
| `satom-vpn-agence-tunnels-TM` | 16:41:34 | 16:56:34 | 15 min |
| `satom-vpn-siege-tunnels-TM` | 16:42:18 | 16:51:18 | 9 min |

Ces alertes sont attendues : pendant la reconstruction, les tunnels sont réellement absents. Les e-mails confirment aussi la statistique `Minimum` en place (PR #30) et l'envoi des notifications `ALARM` et `OK` de bout en bout.

