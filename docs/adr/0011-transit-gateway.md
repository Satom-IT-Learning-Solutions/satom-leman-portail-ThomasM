# ADR 0011 — Transit Gateway avec une table de routage par environnement

- **Statut** : accepté (sprint 06)
- **Contexte** :
  - Le peering ne passe pas à l'échelle : il n'est pas transitif, et il faut une connexion par paire de VPC.
  - Les sites clients (VPN, sprint 07) et Direct Connect (sprint 08) doivent rejoindre les VPC par un point central.
  - Les environnements dev et prod doivent rester séparés.
- **Décision** :
  - **`tgw-leman-TM`** (ASN 64512), dans la stack commune `satom-commun-tgw-TM`. L'association et la propagation par défaut sont **désactivées**.
  - **Une table par environnement** : `tgw-rtb-dev-TM` et `tgw-rtb-prod-TM`. Chaque attachement de VPC est associé à la table de son environnement, et à elle seule.
  - **Aucune propagation entre environnements.** Chaque table ne contient qu'une route statique, vers le seul sous-réseau autorisé de l'autre environnement : celui d'`app-01` pour dev, celui de `dev-01` pour prod.
  - Les tests C02.2 à C02.4 vérifient ces associations et ces routes, ainsi que l'absence de propagation.
  - **Routes des VPC en /24**, plus précises que celles du peering en /16 : le chemin `dev-01` ↔ `app-01` passe par le TGW, et le peering reste en place pour le reste. Les deux chemins peuvent ainsi être comparés.
  - **Attachements** :
    - En dev, ils sont dans les sous-réseaux publics, ceux de `dev-01`.
    - En prod, ils sont dans les sous-réseaux privés, ceux d'`app-01`.
    - En production réelle, il faudrait des sous-réseaux /28 dédiés aux attachements, avec leurs propres NACL.
- **Preuves** :
  - **Reachability Analyzer (C02.5)** : le chemin passe par les composants `tgw-`, sans aucun composant `pcx-`.
  - **Traceroute TCP sur le port 8080 (C02.6).**
    - ⚠️ Le TGW et le routeur du VPC ne décrémentent pas le TTL de façon visible. Il faut donc s'attendre à un seul saut : la destination elle-même.
    - C'est pour cette raison que la preuve du chemin vient de l'analyse de Reachability Analyzer, et non du traceroute.
  - **k6 (C02.7)** : la latence par le TGW est comparée à la référence mesurée par le peering (`tests/commun/reference-k6.json`, run #25).
- **Conséquences** :
  - **Coût :** environ 0,05 USD/h par attachement, plus 0,02 USD/Go traité. Le TGW est détruit après chaque séance.
  - **Le TGW ajoute un saut de routage.** L'écart de latence avec le peering, attendu à moins d'une milliseconde, est mesuré et non supposé.

## Schéma

![Tables du Transit Gateway : dev (route vers app-01), prod (routes vers dev-01 et les sites), sites (route vers la prod seule)](../figures/tgw-tables.svg)
