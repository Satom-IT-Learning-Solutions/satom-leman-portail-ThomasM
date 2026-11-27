#!/usr/bin/env python3
"""Compare les vulnérabilités ouvertes de SonarQube à la liste des vulnérabilités triées (policies/sonarqube-acceptees.tsv).

Usage : verifier-sonar.py <problemes.json> <acceptees.tsv>
- problemes.json : réponse de api/issues/search (champ « issues ») ;
- acceptees.tsv : règle, fichier, nombre maximal accepté, dérogation (ADR 0019).
Sortie : tableau Markdown par règle et par fichier. Code retour 1 si une vulnérabilité n'est pas triée.
"""
import collections
import json
import sys


def lire_acceptees(lignes):
    acceptees = {}
    for ligne in lignes:
        if not ligne.strip() or ligne.startswith("#"):
            continue
        regle, fichier, maximum, derogation = ligne.rstrip("\n").split("\t")
        acceptees[(regle, fichier)] = (int(maximum), derogation)
    return acceptees


def compter(problemes):
    """Vulnérabilités ouvertes, par (règle, fichier) ; la clé de composant SonarQube est « projet:chemin »."""
    return collections.Counter((p["rule"], p["component"].split(":", 1)[1]) for p in problemes
                               if p.get("type") == "VULNERABILITY")


def comparer(comptes, acceptees):
    """Lignes (règle, fichier, trouvées, acceptées, dérogation, non triées), et total des non triées."""
    lignes = []
    for cle in sorted(set(comptes) | set(acceptees)):
        maximum, derogation = acceptees.get(cle, (0, "—"))
        trouvees = comptes.get(cle, 0)
        lignes.append((*cle, trouvees, maximum, derogation, max(0, trouvees - maximum)))
    return lignes, sum(ligne[-1] for ligne in lignes)


def main(argv):
    with open(argv[1], encoding="utf-8") as f:
        problemes = json.load(f).get("issues", [])
    with open(argv[2], encoding="utf-8") as f:
        acceptees = lire_acceptees(f)
    lignes, non_triees = comparer(compter(problemes), acceptees)
    print("| Règle | Fichier | Trouvées | Acceptées | Dérogation | Non triées |\n|---|---|---|---|---|---|")
    for regle, fichier, trouvees, maximum, derogation, reste in lignes:
        print(f"| {regle} | `{fichier}` | {trouvees} | {maximum} | {derogation} | {'**' + str(reste) + '**' if reste else 0} |")
    print(f"\n**Vulnérabilités non triées : {non_triees}**")
    return 1 if non_triees else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
