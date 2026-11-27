"""Tests de scripts/verifier-sonar.py, avec la vraie liste policies/sonarqube-acceptees.tsv."""
import json

from conftest import RACINE, charger

vs = charger("scripts/verifier-sonar.py", "verifier_sonar")
LISTE = RACINE / "policies" / "sonarqube-acceptees.tsv"

# Les 21 vulnérabilités du run #75 (règle, fichier, nombre)
RUN_75 = [("cloudformation:S5332", "templates/07-portail.yaml", 1), ("cloudformation:S6258", "templates/07-portail.yaml", 2),
          ("cloudformation:S6304", "templates/00-bootstrap.yaml", 7), ("cloudformation:S6329", "templates/05-calcul.yaml", 5),
          ("cloudformation:S6329", "templates/commun/01-peering.yaml", 2), ("cloudformation:S6329", "templates/commun/03-vpn.yaml", 4)]


def problemes(liste, autres=()):
    p = [{"rule": r, "type": "VULNERABILITY", "component": f"satom-leman-portail-TM:{f}"} for r, f, n in liste for _ in range(n)]
    return p + list(autres)


def ecrire(tmp_path, p):
    chemin = tmp_path / "problemes.json"
    chemin.write_text(json.dumps({"issues": p}), encoding="utf-8")
    return str(chemin)


def test_la_liste_couvre_exactement_le_run_75():
    with open(LISTE, encoding="utf-8") as f:
        acceptees = vs.lire_acceptees(f)
    assert sum(m for m, _ in acceptees.values()) == 21
    lignes, non_triees = vs.comparer(vs.compter(problemes(RUN_75)), acceptees)
    assert non_triees == 0 and len(lignes) == 6
    assert all(derogation.startswith("D") for *_, derogation, _ in lignes)


def test_les_code_smells_ne_comptent_pas(tmp_path, capsys):
    smell = {"rule": "python:S3516", "type": "CODE_SMELL", "component": "satom-leman-portail-TM:scripts/dora.py"}
    assert vs.main(["x", ecrire(tmp_path, problemes(RUN_75, [smell])), str(LISTE)]) == 0
    assert "**Vulnérabilités non triées : 0**" in capsys.readouterr().out


def test_une_vulnerabilite_de_plus_echoue(tmp_path, capsys):
    p = problemes(RUN_75 + [("cloudformation:S6304", "templates/00-bootstrap.yaml", 1)])
    assert vs.main(["x", ecrire(tmp_path, p), str(LISTE)]) == 1
    sortie = capsys.readouterr().out
    assert "| cloudformation:S6304 | `templates/00-bootstrap.yaml` | 8 | 7 | D12, D13 | **1** |" in sortie


def test_une_regle_ou_un_fichier_nouveau_echoue(tmp_path, capsys):
    p = problemes(RUN_75 + [("cloudformation:S6329", "templates/07-portail.yaml", 1), ("python:S5131", "scripts/dora.py", 2)])
    assert vs.main(["x", ecrire(tmp_path, p), str(LISTE)]) == 1
    sortie = capsys.readouterr().out
    assert "| python:S5131 | `scripts/dora.py` | 2 | 0 | — | **2** |" in sortie
    assert "**Vulnérabilités non triées : 3**" in sortie


def test_une_vulnerabilite_corrigee_ne_pose_pas_probleme():
    with open(LISTE, encoding="utf-8") as f:
        acceptees = vs.lire_acceptees(f)
    _, non_triees = vs.comparer(vs.compter(problemes(RUN_75[1:])), acceptees)
    assert non_triees == 0
