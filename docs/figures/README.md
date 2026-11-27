# Figures

Schémas et graphiques en SVG : leur texte est lisible tel quel, et chaque graphique a ses données en tableau dans le document qui l'affiche. Ils sont produits par deux générateurs, à relancer après une nouvelle mesure :

```bash
python3 docs/figures/generer.py docs/figures                      # schémas et graphiques ci-dessous
python3 docs/figures/generer_architecture.py docs/architecture.svg # schéma d'architecture du rapport
```

| Figure | Contenu | Affichée dans | Données |
|---|---|---|---|
| [`../architecture.svg`](../architecture.svg) | architecture complète : flux, VPC, interconnexions, supervision, pipeline | rapport, README | templates |
| [`pipeline.svg`](pipeline.svg) | contrôles par PR, déploiement, validation, workflows manuels, rôles OIDC | README | `.github/workflows/` |
| [`tgw-tables.svg`](tgw-tables.svg) | les trois tables du Transit Gateway, associations et routes | ADR 0011 | `templates/commun/02-tgw.yaml`, `03-vpn.yaml`, `04-dx.yaml` |
| [`vpn-bgp.svg`](vpn-bgp.svg) | tunnels principal et de secours, politique BGP, mesure de la coupure | ADR 0013, `mesures/coupure-vpn.md` | `templates/commun/03-vpn.yaml`, preuves #10 |
| [`chronologie-panne-prod.svg`](chronologie-panne-prod.svg) | panne totale de la prod : bascule, alarme, e-mail, retour | `mesures/panne-prod.md` | preuves #13 |
| [`rto-dev.svg`](rto-dev.svg) | phases de la reprise de dev et objectif de RTO | `mesures/rto-dev.md` | preuves #12 |
| [`latences-portail.svg`](latences-portail.svg) | latences du portail sous charge et SLO | `mesures/charge.md` | preuves #5 |
| [`latences-reseau.svg`](latences-reseau.svg) | peering et Transit Gateway comparés | `mesures/README.md` | runs #25 et #33 |
| [`dora-par-sprint.svg`](dora-par-sprint.svg) | exécutions réussies et en échec par sprint | `journal.md` | `scripts/dora.py` |
