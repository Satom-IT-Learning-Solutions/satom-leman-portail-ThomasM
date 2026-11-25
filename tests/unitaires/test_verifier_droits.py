"""Contrôle des droits IAM (scripts/verifier-droits.py)."""
import pytest

from conftest import charger

vd = charger("scripts/verifier-droits.py", "verifier_droits")


@pytest.mark.parametrize("valeur, attendu", [
    ("arn:aws:s3:::x", "arn:aws:s3:::x"),
    ({"Fn::Sub": "arn:${AWS::Partition}:logs:${AWS::Region}:${AWS::AccountId}:log-group:/satom/${Env}/*"},
     "arn:aws:logs:eu-north-1:123456789012:log-group:/satom/*/*"),
    ({"Fn::Sub": ["arn:${AWS::Partition}:x:${V}", {"V": "y"}]}, "arn:aws:x:*"),
    ({"Ref": "Param"}, "*"),
])
def test_chaine_remplace_les_inconnues(valeur, attendu):
    assert vd.chaine(valeur) == attendu


DECL = [("Allow", ["ec2:describe*", "logs:createloggroup"], ["*"], "Lire", False),
        ("Allow", ["iam:createrole"], ["arn:aws:iam::123456789012:role/satom-*-TM"], "Roles", False),
        ("Deny", ["iam:*"], ["arn:aws:iam::123456789012:role/satom-github-deploy-TM"], "Jamais", False),
        ("Deny", ["ec2:terminateinstances"], ["*"], "Interdit", False)]


def test_accorde_avec_joker_et_casse():
    assert vd.accorde(DECL, "ec2:DescribeVpcs") == (True, "Lire")


def test_refuse_ce_qui_n_est_pas_accorde():
    assert vd.accorde(DECL, "ec2:CreateVpc")[0] is False


def test_refus_global_l_emporte():
    assert vd.accorde(DECL, "ec2:TerminateInstances") == (False, "Interdit")


def test_perimetre_des_noms():
    assert vd.accorde(DECL, "iam:CreateRole", "arn:aws:iam::123456789012:role/satom-instances-dev-TM")[0]
    assert not vd.accorde(DECL, "iam:CreateRole", "arn:aws:iam::123456789012:role/autre-equipe")[0]


def test_le_depot_n_a_aucun_ecart(capsys):
    assert vd.main() == 0
    assert "Écarts de droits : 0" in capsys.readouterr().out
