#!/usr/bin/env python3
"""Indicateurs DORA calculés sur l'historique GitHub de la pipeline (étape 7 et journal).

Définitions retenues (docs/journal.md) :
- un changement = une exécution de la pipeline sur main (fusion d'une PR ou relance) ;
- déploiement en production = job « 6 · Validation manuelle puis prod » réussi ;
- délai de mise en production = premier commit de la PR -> fin du job de prod réussi ;
- taux d'échec des changements = exécutions sur main en échec (hors annulations) / exécutions terminées ;
- MTTR = fin d'une exécution en échec -> fin de la prochaine mise en production réussie.
Variables : GITHUB_TOKEN, GITHUB_REPOSITORY. Sortie : tableau Markdown ; --json pour les valeurs brutes.
"""
import datetime as dt
import json
import os
import statistics
import sys
import urllib.request

API = "https://api.github.com"


def appel(chemin):
    req = urllib.request.Request(API + chemin, headers={"Authorization": f"Bearer {os.environ['GITHUB_TOKEN']}",
                                                        "Accept": "application/vnd.github+json"})
    with urllib.request.urlopen(req, timeout=30) as r:
        return json.load(r)


def date(s):
    return dt.datetime.fromisoformat(s.replace("Z", "+00:00"))


def duree(secondes):
    if secondes is None:
        return "—"
    m = round(secondes / 60)
    return f"{m // 60} h {m % 60:02d} min" if m >= 60 else f"{m} min"


def collecter(depot):
    execs = appel(f"/repos/{depot}/actions/workflows/pipeline.yml/runs?branch=main&per_page=100")["workflow_runs"]
    execs = [e for e in execs if e["event"] in ("push", "workflow_dispatch") and e["status"] == "completed"]
    out = []
    for e in sorted(execs, key=lambda e: e["created_at"]):
        jobs = appel(f"/repos/{depot}/actions/runs/{e['id']}/jobs?per_page=50")["jobs"]
        prod = next((j for j in jobs if j["name"].startswith("6")), None)
        debut = e["head_commit"]["timestamp"] if e.get("head_commit") else e["created_at"]
        prs = appel(f"/repos/{depot}/commits/{e['head_sha']}/pulls")
        if prs:   # début du changement : premier commit de la PR fusionnée
            commits = appel(f"/repos/{depot}/pulls/{prs[0]['number']}/commits?per_page=100")
            debut = min(c["commit"]["author"]["date"] for c in commits) if commits else prs[0]["created_at"]
        out.append({"run": e["run_number"], "pr": prs[0]["number"] if prs else None, "conclusion": e["conclusion"],
                    "debut": debut, "fin": e["updated_at"],
                    "prod_ok": bool(prod and prod["conclusion"] == "success"),
                    "prod_fin": prod["completed_at"] if prod and prod["conclusion"] == "success" else None})
    return out


def calculer(execs):
    terminees = [e for e in execs if e["conclusion"] != "cancelled"]
    echecs = [e for e in terminees if e["conclusion"] == "failure"]
    prods = [e for e in terminees if e["prod_ok"]]
    delais = [(date(e["prod_fin"]) - date(e["debut"])).total_seconds() for e in prods]
    retablissements = []
    for f in echecs:
        suivant = next((p for p in prods if date(p["prod_fin"]) > date(f["fin"])), None)
        if suivant:
            retablissements.append((date(suivant["prod_fin"]) - date(f["fin"])).total_seconds())
    jours = {date(e["prod_fin"]).date() for e in prods}
    return {"executions": len(terminees), "deploiements_prod": len(prods), "jours_actifs": len(jours),
            "frequence_par_jour_actif": round(len(prods) / len(jours), 1) if jours else 0,
            "delai_median_s": statistics.median(delais) if delais else None,
            "taux_echec": round(100 * len(echecs) / len(terminees), 1) if terminees else 0,
            "echecs": len(echecs), "mttr_median_s": statistics.median(retablissements) if retablissements else None}


def main():
    execs = collecter(os.environ["GITHUB_REPOSITORY"])
    r = calculer(execs)
    if "--json" in sys.argv:
        print(json.dumps({"indicateurs": r, "executions": execs}, indent=2, ensure_ascii=False))
        return 0
    print("| Indicateur DORA | Valeur |\n|---|---|")
    print(f"| Fréquence de déploiement en production | {r['deploiements_prod']} mises en production sur {r['jours_actifs']} jour(s) actif(s) "
          f"({r['frequence_par_jour_actif']} par jour) |")
    print(f"| Délai de mise en production (médiane, 1er commit → prod) | {duree(r['delai_median_s'])} |")
    print(f"| Taux d'échec des changements | {r['taux_echec']} % ({r['echecs']} sur {r['executions']} exécutions sur main) |")
    print(f"| MTTR (médiane, échec → prochaine prod réussie) | {duree(r['mttr_median_s'])} |")
    return 0


if __name__ == "__main__":
    sys.exit(main())
