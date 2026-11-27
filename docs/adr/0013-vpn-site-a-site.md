# ADR 0013 — VPN site à site : sites simulés, clés dans Secrets Manager, BGP sur le TGW

- **Statut** : accepté (sprint 07)
- **Contexte** :
  - L'énoncé demande deux connexions VPN redondantes vers les passerelles 203.0.113.10 et 198.51.100.20. Ce sont des adresses de documentation (RFC 5737) : aucun tunnel ne peut monter vers elles, alors que les preuves exigées sont « tunnels UP » et une coupure volontaire.
  - Les clés partagées ne doivent jamais apparaître dans le template ni dans le dépôt.
- **Décision** :
  - **Deux sites simulés :**

    | Site | VPC | ASN | Remplace |
    |---|---|---|---|
    | Siège (Cornavin) | 192.168.10.0/24 | 65010 | 203.0.113.10 |
    | Agence | 192.168.20.0/24 | 65020 | 198.51.100.20 |

    Chacun a un routeur Ubuntu 24.04 (strongSwan IKEv2 avec des interfaces XFRM, et FRR pour BGP). L'IP élastique du routeur est l'adresse de la passerelle client.
  - **Deux tunnels par site**, IKEv2 seul, AES-256, SHA2-256 et DH 14 aux deux phases. Les adresses internes sont fixées (169.254.x.0/30 et .4/30), et le routage est dynamique (BGP, ASN AWS 64512).
  - **Clés partagées :**
    - Quatre secrets `satom/vpn/<site>-tunnelN-TM-<id de stack>`, générés par Secrets Manager.
    - Le VPN les reçoit par référence dynamique `{{resolve:secretsmanager}}` : la valeur n'apparaît ni dans le template, ni dans les paramètres, ni dans les événements.
    - Chaque routeur lit ses deux clés au démarrage, avec son propre rôle (`GetSecretValue` sur ces 4 secrets seulement). Il les écrit dans un fichier en mode 600, hors du journal de démarrage.
    - Rotation : par PR. Changer une clé impose de reconfigurer le tunnel, d'où l'exemption de CKV2_AWS_57.
  - **Routage du TGW :**
    - Les deux attachements VPN sont associés à une table `tgw-rtb-sites-TM`, qui n'apprend que la prod.
    - La table prod apprend les préfixes des sites par propagation BGP.
    - La table dev ne voit aucun site.
    - Les sites n'atteignent que `app-01:8080` (groupe de sécurité et NACL de prod), comme `dev-01`.
  - **Supervision :** une alarme `TunnelState` par site (Maximum < 1 sur 5 minutes, données manquantes = alarme), avec des actions vers le sujet SNS de prod.
  - **Journaux IKE et BGP** des tunnels dans CloudWatch Logs (chiffrés, 365 jours). Runbook : `docs/runbooks/vpn-tunnel.md`.
  - **Coupure volontaire d'un tunnel :** elle se fait dans le workflow manuel `preuves` (sprint 13), pas à chaque déploiement.
  - **Lecture des secrets par le rôle de déploiement :** il a reçu `GetSecretValue` sur `satom/vpn/*`. C'est une assurance, au cas où CloudFormation résoudrait les références dynamiques avec l'identité de l'appelant, comme il le fait pour les paramètres SSM. Ce droit est à retirer si CloudTrail montre que seul le rôle d'exécution lit ces secrets.
- **Conséquences** :
  - **Coût :** environ 0,05 USD/h par connexion VPN et par attachement, plus 2 t3.micro et 2 IP élastiques, soit environ 0,25 USD/h. Tout est détruit chaque soir.
  - **Délai :** les tunnels montent 5 à 10 minutes après le déploiement, le temps que les routeurs installent strongSwan et FRR. Le test C03.3 attend jusqu'à 15 minutes.
  - **En production réelle :** les passerelles du client (équipements du siège et de l'agence) remplacent les routeurs simulés. Le template ne change que par les adresses et les ASN.

## Schéma

![VPN du siège : deux tunnels IKEv2, BGP principal (local-pref 200) et secours (local-pref 100, AS-path allongé), filtres de préfixes](../figures/vpn-bgp.svg)
