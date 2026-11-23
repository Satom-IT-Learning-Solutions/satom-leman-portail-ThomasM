# ADR 0010 — Peering développement → production, routage étroit

- **Statut** : accepté (sprint 05)
- **Contexte** : les développeurs doivent appeler l'API de production (`app-01:8080`) depuis le poste `dev-01` (10.1.1.10), et rien d'autre : la production héberge des données de clients (nLPD).
- **Décision** :
  - **Peering** `pcx-dev-prod-leman-TM`, dans une stack commune (`satom-commun-peering-TM`), déployée après la prod.
  - **Routes** limitées au CIDR du VPC pair, sans route par défaut. Dev : table publique (celle de `dev-01`). Prod : table privée (celle d'`app-01`).
  - **Ouvertures aux deux bouts, réduites à `dev-01/32` et au port 8080** : la règle d'entrée du groupe `sg-app` de prod, la NACL privée de prod (entrée 8080, sortie éphémère) et la NACL publique de dev (sortie 8080 vers la prod). Le port 22 reste fermé par le groupe de `web-01` et par les deux NACL.
  - **Plages** lues dans les exports des stacks VPC, jamais recopiées en paramètre. `scripts/verifier-cidr.sh` refuse en pipeline tout chevauchement entre les plages de `parameters/*.json` (VPC, sites clients, et bientôt Direct Connect).
  - **`dev-01` a une IP publique**, sans aucune règle d'entrée : le sous-réseau public dev n'a pas de NAT, et le poste doit télécharger k6. Il est administré par SSM, comme les serveurs.
- **Conséquences** :
  - Le peering est gratuit à l'heure, mais il n'est pas transitif. Le Transit Gateway du sprint 06 prend le relais avec des routes plus spécifiques. Le peering reste comme chemin de référence (mesure k6 « avant »).
  - La route retour de prod vers dev passe directement par le peering, sans repasser par le pare-feu du sprint 04. Ce trafic est interne et limité par les groupes de sécurité et les NACL.
