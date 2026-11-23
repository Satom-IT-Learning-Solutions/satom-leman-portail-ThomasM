#!/usr/bin/env bash
# Sprint 05 : aucune plage d'adresses ne doit en chevaucher une autre (VPC dev et prod, sites clients, Direct Connect...).
# Lit toutes les clés Cidr* de parameters/*.json. Une même clé avec la même valeur dans plusieurs fichiers (ex. CidrCornavin
# en dev et en prod) désigne le même réseau : elle n'est comptée qu'une fois. Code retour 1 au premier chevauchement.
set -euo pipefail
cd "$(dirname "$0")/.."
python3 - parameters/*.json <<'EOF'
import ipaddress, itertools, json, sys
reseaux = {}                                   # (clé, plage) -> fichiers
for f in sys.argv[1:]:
    for k, v in json.load(open(f)).items():
        if k.startswith("Cidr"):
            for plage in str(v).split(","):    # une clé peut porter une liste
                reseaux.setdefault((k, plage.strip()), []).append(f.split("/")[-1].removesuffix(".json"))
print("| Plage | Clé | Fichiers |\n|---|---|---|")
for (k, p), fs in sorted(reseaux.items(), key=lambda x: ipaddress.ip_network(x[0][1])):
    print(f"| {p} | {k} | {', '.join(fs)} |")
erreurs = 0
for ((k1, p1), f1), ((k2, p2), f2) in itertools.combinations(reseaux.items(), 2):
    if ipaddress.ip_network(p1).overlaps(ipaddress.ip_network(p2)):
        print(f"\nCHEVAUCHEMENT : {p1} ({k1}, {','.join(f1)}) et {p2} ({k2}, {','.join(f2)})"); erreurs += 1
print(f"\n**Chevauchements : {erreurs}** ({len(reseaux)} plages)")
sys.exit(1 if erreurs else 0)
EOF
