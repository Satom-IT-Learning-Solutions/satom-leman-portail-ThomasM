"""Tests de scripts/dora.py : définitions DORA du journal, sur un historique fabriqué (sans appel réseau)."""
import io
import json
import urllib.request

import pytest

from conftest import charger

dora = charger("scripts/dora.py", "dora")


def ex(run, conclusion, debut, fin, prod_fin=None, pr=None):
    return {"run": run, "pr": pr, "conclusion": conclusion, "debut": debut, "fin": fin,
            "prod_ok": prod_fin is not None, "prod_fin": prod_fin}


# Jour 1 : un succès (délai 30 min), un échec réparé par le succès suivant (MTTR 60 min).
# Jour 2 : un succès (délai 10 min) et une exécution annulée, exclue du calcul.
HISTORIQUE = [
    ex(1, "success", "2026-11-23T10:00:00Z", "2026-11-23T10:31:00Z", "2026-11-23T10:30:00Z"),
    ex(2, "failure", "2026-11-23T11:00:00Z", "2026-11-23T11:20:00Z"),
    ex(3, "success", "2026-11-23T12:00:00Z", "2026-11-23T12:21:00Z", "2026-11-23T12:20:00Z"),
    ex(4, "success", "2026-11-24T09:00:00Z", "2026-11-24T09:11:00Z", "2026-11-24T09:10:00Z"),
    ex(5, "cancelled", "2026-11-24T10:00:00Z", "2026-11-24T10:05:00Z"),
]


def test_date_accepte_le_suffixe_z():
    assert dora.date("2026-11-23T10:00:00Z").utcoffset().total_seconds() == 0


@pytest.mark.parametrize("secondes, attendu", [(None, "—"), (600, "10 min"), (3600, "1 h 00 min"), (5000, "1 h 23 min")])
def test_duree_lisible(secondes, attendu):
    assert dora.duree(secondes) == attendu


def test_calculer_applique_les_definitions_du_journal():
    r = dora.calculer(HISTORIQUE)
    assert r["executions"] == 4                       # l'exécution annulée ne compte pas
    assert r["echecs"] == 1 and r["taux_echec"] == 25.0
    assert r["deploiements_prod"] == 3 and r["jours_actifs"] == 2 and r["frequence_par_jour_actif"] == 1.5
    assert r["delai_median_s"] == 20 * 60             # médiane de 30, 20 et 10 min
    assert r["mttr_median_s"] == 60 * 60              # échec fini à 11:20, prod suivante à 12:20


def test_calculer_sans_reparation_ni_production():
    r = dora.calculer([ex(1, "failure", "2026-11-23T10:00:00Z", "2026-11-23T10:10:00Z")])
    assert r["deploiements_prod"] == 0 and r["delai_median_s"] is None and r["mttr_median_s"] is None
    assert r["taux_echec"] == 100.0 and r["frequence_par_jour_actif"] == 0
    assert dora.calculer([])["taux_echec"] == 0


def faux_appel(chemin):
    """Réponses de l'API GitHub pour deux exécutions : une fusion de PR réussie, une relance manuelle en échec."""
    if chemin.startswith("/repos/o/d/actions/workflows/pipeline.yml/runs"):
        return {"workflow_runs": [
            {"id": 2, "run_number": 8, "event": "workflow_dispatch", "status": "completed", "conclusion": "failure",
             "created_at": "2026-11-23T12:00:00Z", "updated_at": "2026-11-23T12:30:00Z", "head_sha": "b"},
            {"id": 1, "run_number": 7, "event": "push", "status": "completed", "conclusion": "success",
             "created_at": "2026-11-23T10:00:00Z", "updated_at": "2026-11-23T10:40:00Z", "head_sha": "a",
             "head_commit": {"timestamp": "2026-11-23T09:59:00Z"}},
            {"id": 3, "run_number": 9, "event": "pull_request", "status": "completed", "conclusion": "success",
             "created_at": "2026-11-23T13:00:00Z", "updated_at": "2026-11-23T13:10:00Z", "head_sha": "c"},
        ]}
    if chemin == "/repos/o/d/actions/runs/1/jobs?per_page=50":
        return {"jobs": [{"name": "6 · Validation manuelle puis prod", "conclusion": "success", "completed_at": "2026-11-23T10:35:00Z"}]}
    if chemin == "/repos/o/d/actions/runs/2/jobs?per_page=50":
        return {"jobs": [{"name": "4 · Déploiement dev", "conclusion": "failure", "completed_at": "2026-11-23T12:20:00Z"}]}
    if chemin == "/repos/o/d/commits/a/pulls":
        return [{"number": 12, "created_at": "2026-11-23T09:00:00Z"}]
    if chemin == "/repos/o/d/commits/b/pulls":
        return []
    if chemin == "/repos/o/d/pulls/12/commits?per_page=100":
        return [{"commit": {"author": {"date": "2026-11-23T09:30:00Z"}}}, {"commit": {"author": {"date": "2026-11-23T09:10:00Z"}}}]
    raise AssertionError(f"appel inattendu : {chemin}")


def test_collecter_ignore_les_pr_et_date_le_changement_au_premier_commit(monkeypatch):
    monkeypatch.setattr(dora, "appel", faux_appel)
    execs = dora.collecter("o/d")
    assert [e["run"] for e in execs] == [7, 8]                       # tri chronologique, exécution de PR exclue
    assert execs[0] == {"run": 7, "pr": 12, "conclusion": "success", "debut": "2026-11-23T09:10:00Z",
                        "fin": "2026-11-23T10:40:00Z", "prod_ok": True, "prod_fin": "2026-11-23T10:35:00Z"}
    assert execs[1]["pr"] is None and execs[1]["prod_ok"] is False   # relance sans PR : début = création


def test_main_tableau_et_json(monkeypatch, capsys):
    monkeypatch.setenv("GITHUB_REPOSITORY", "o/d")
    monkeypatch.setattr(dora, "appel", faux_appel)
    monkeypatch.setattr("sys.argv", ["dora.py"])
    dora.main()
    tableau = capsys.readouterr().out
    assert "| Taux d'échec des changements | 50.0 % (1 sur 2 exécutions sur main) |" in tableau
    assert "| Délai de mise en production (médiane, 1er commit → prod) | 1 h 25 min |" in tableau
    monkeypatch.setattr("sys.argv", ["dora.py", "--json"])
    dora.main()
    brut = json.loads(capsys.readouterr().out)
    assert brut["indicateurs"]["executions"] == 2 and len(brut["executions"]) == 2


def test_appel_envoie_le_jeton(monkeypatch):
    vu = {}

    def faux_urlopen(req, timeout):
        vu["auth"], vu["url"], vu["timeout"] = req.get_header("Authorization"), req.full_url, timeout
        return io.BytesIO(b'{"ok": true}')

    monkeypatch.setenv("GITHUB_TOKEN", "jeton")
    monkeypatch.setattr(urllib.request, "urlopen", faux_urlopen)
    assert dora.appel("/x") == {"ok": True}
    assert vu == {"auth": "Bearer jeton", "url": "https://api.github.com/x", "timeout": 30}
