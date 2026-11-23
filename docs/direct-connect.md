# Direct Connect — conception (sprint 08)

> Aucune liaison physique n'est commandée : une connexion dédiée suppose un emplacement Direct Connect, un opérateur et plusieurs semaines de délai. Ce qui est déployé :
>
> - la passerelle `dxgw-leman-TM` (ASN 64513) et son association au TGW (`templates/commun/04-dx.yaml`), testées par C04.1 à C04.3 ;
> - la politique de routage principale et secours, appliquée et testée sur la maquette VPN (C04.4, C04.5, bascule dans le workflow `preuves`).
>
> Aucune mesure de débit n'est présentée : il n'y a pas de lien.

## Architecture cible

```
Datacenter Léman (ASN 65000)
  ├─ routeur DC-1 ── connexion 1 Gb/s, emplacement A (Equinix ZH4) ─┐
  └─ routeur DC-2 ── connexion 1 Gb/s, emplacement B (Interxion ZUR1) ┤
                                                                     ├─ VIF de transit (VLAN, BGP + BFD, MACsec)
                                         dxgw-leman (ASN 64513) ─────┘
                                                 │  préfixes autorisés : 10.0.0.0/16 (prod seule)
                                         tgw-leman (ASN 64512) ── table « sites » → VPC prod
  VPN site à site (sprint 07) ── secours, même TGW, même table
```

- **Résilience « maximale » au sens d'AWS :** deux connexions, dans deux emplacements Direct Connect distincts, chacune sur un routeur différent du datacenter. La panne d'un emplacement ne coupe pas le lien.
- **Chiffrement :** MACsec sur les connexions (débit dédié ≥ 10 Gb/s ; sinon, IPsec au-dessus du VIF de transit). La nLPD n'impose pas le chiffrement sur une liaison privée, mais le scénario bancaire le justifie.
- **Détection de panne :** BFD sur les sessions BGP (300 ms × 3), au lieu des temporisateurs BGP par défaut (90 s).

## Politique de routage

| Sens | Voie principale : Direct Connect | Secours : VPN | Mécanisme |
|---|---|---|---|
| Datacenter → AWS | local-pref **200** sur les routes reçues par le VIF | local-pref **100** sur les routes reçues par le VPN | côté client ; le local-pref plus élevé gagne |
| AWS → datacenter | priorité native du TGW : Direct Connect avant VPN pour un même préfixe | AS-path allongé (2 × ASN du site) sur le VPN | côté AWS ; ordre de préférence du TGW, puis longueur d'AS-path |

**Filtres, aux deux bouts :**
- **AWS :** n'annonce au datacenter que les préfixes autorisés de l'association (`10.0.0.0/16`). Le développement n'est jamais annoncé.
- **Client :** n'accepte d'AWS que `10.0.0.0/8 le 24`, et refuse explicitement `0.0.0.0/0`. Aucune route par défaut n'est acceptée dans un sens ou dans l'autre. Le client n'annonce que ses propres préfixes.

## Maquette (déployée, testée)

La maquette reproduit sur le VPN du siège la même politique que celle prévue entre Direct Connect et le VPN. Le tunnel 1 joue la voie principale, le tunnel 2 le secours :

| Élément | Où | Preuve |
|---|---|---|
| Route-maps `PRINCIPALE-ENTREE` (local-pref 200) et `SECOURS-ENTREE` (local-pref 100) | FRR du routeur `routeur-siege-TM` | C04.4 : meilleur chemin vers la prod par 169.254.10.1, local-pref 200, 2 chemins connus |
| Préfixes `AWS-ENTREE` (refus de 0.0.0.0/0) et `SITE-SORTIE` | idem | C04.5 : seuls la prod et le réseau du site figurent dans la table BGP |
| AS-path allongé sur le secours | idem | trafic AWS → site sur le tunnel 1 tant qu'il est UP |
| Bascule | workflow `preuves`, scénario `coupure-vpn` | coupure du tunnel 1 : bascule sur le tunnel 2, interruption mesurée côté client, alarme `TunnelState`, puis retour |

## Coût indicatif (prix publics eu-north-1, à vérifier avant commande)

⚠️ Ordres de grandeur à confirmer auprès d'AWS et de l'opérateur :
- environ 0,30 USD/h par port de 1 Gb/s, soit environ 440 USD/mois pour 2 ports ;
- environ 0,02 USD/Go sortant ;
- le circuit de l'opérateur, facturé séparément.

Le VPN de secours coûte environ 75 USD/mois pour 2 connexions.
