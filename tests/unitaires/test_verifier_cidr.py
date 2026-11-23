"""Contrôle des chevauchements de plages (scripts/verifier-cidr.sh) sur des jeux de paramètres fabriqués."""
import json
import shutil
import subprocess

from conftest import RACINE


def lancer(tmp_path, fichiers):
    (tmp_path / "scripts").mkdir()
    (tmp_path / "parameters").mkdir()
    shutil.copy(RACINE / "scripts/verifier-cidr.sh", tmp_path / "scripts")
    for nom, contenu in fichiers.items():
        (tmp_path / "parameters" / f"{nom}.json").write_text(json.dumps(contenu))
    return subprocess.run(["bash", str(tmp_path / "scripts/verifier-cidr.sh")], capture_output=True, text=True)


def test_plages_distinctes(tmp_path):
    r = lancer(tmp_path, {"dev": {"CidrVpc": "10.1.0.0/16"}, "prod": {"CidrVpc": "10.0.0.0/16"}})
    assert r.returncode == 0 and "Chevauchements : 0" in r.stdout


def test_meme_reseau_dans_deux_fichiers_compte_une_fois(tmp_path):
    r = lancer(tmp_path, {"dev": {"CidrCornavin": "192.168.10.0/24"}, "prod": {"CidrCornavin": "192.168.10.0/24"}})
    assert r.returncode == 0 and "(1 plages)" in r.stdout


def test_chevauchement_detecte(tmp_path):
    r = lancer(tmp_path, {"dev": {"CidrVpc": "10.1.0.0/16"}, "commun": {"CidrSite": "10.1.4.0/24"}})
    assert r.returncode == 1 and "CHEVAUCHEMENT" in r.stdout


def test_depot_actuel_sans_chevauchement():
    r = subprocess.run(["bash", str(RACINE / "scripts/verifier-cidr.sh")], capture_output=True, text=True)
    assert r.returncode == 0
