"""Outils communs : racine du dépôt et chargement d'un script dont le nom contient un tiret."""
import importlib.util
import pathlib

RACINE = pathlib.Path(__file__).resolve().parents[2]


def charger(chemin, nom):
    spec = importlib.util.spec_from_file_location(nom, RACINE / chemin)
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module
