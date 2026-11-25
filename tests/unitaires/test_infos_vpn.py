"""Ressource personnalisée satom-vpn-infos-TM : le code testé est extrait du template déployé (aucune copie).

Leçon du run #38 : les tests simulaient le module cfnresponse, absent du runtime Lambda ; ils ne pouvaient pas voir
la panne. Ici, seul boto3 (fourni par le runtime) est simulé, les imports sont contrôlés, et les réponses à
CloudFormation sont reçues par un vrai serveur HTTP local.
"""
import ast
import json
import sys
import threading
import types
from http.server import BaseHTTPRequestHandler, HTTPServer
from unittest import mock

import pytest
from cfnlint.decode import decode

from conftest import RACINE

MODULES_DU_RUNTIME = {"json", "time", "urllib", "boto3"}   # bibliothèque standard + boto3, fourni par Lambda


def code_de_la_lambda():
    tpl, _ = decode(str(RACINE / "templates/commun/03-vpn.yaml"))
    return tpl["Resources"]["FonctionInfosVpn"]["Properties"]["Code"]["ZipFile"]


def test_n_importe_que_des_modules_du_runtime():
    arbre = ast.parse(code_de_la_lambda())
    importes = {a.name.split(".")[0] for n in ast.walk(arbre) if isinstance(n, ast.Import) for a in n.names}
    importes |= {n.module.split(".")[0] for n in ast.walk(arbre) if isinstance(n, ast.ImportFrom)}
    assert importes <= MODULES_DU_RUNTIME, f"modules absents du runtime : {importes - MODULES_DU_RUNTIME}"


@pytest.fixture()
def lambda_vpn(tmp_path, monkeypatch):
    recu = []

    class Recepteur(BaseHTTPRequestHandler):   # joue le rôle de l'URL présignée de CloudFormation
        def do_PUT(self):
            recu.append((self.headers.get("Content-Type"), json.loads(self.rfile.read(int(self.headers["Content-Length"])))))
            self.send_response(200)
            self.end_headers()

        def log_message(self, *args):
            pass

    serveur = HTTPServer(("127.0.0.1", 0), Recepteur)
    threading.Thread(target=serveur.serve_forever, daemon=True).start()
    (tmp_path / "index.py").write_text(code_de_la_lambda())
    ec2 = mock.MagicMock()
    boto3 = types.ModuleType("boto3")
    boto3.client = lambda *a, **k: ec2
    monkeypatch.setitem(sys.modules, "boto3", boto3)
    monkeypatch.syspath_prepend(str(tmp_path))
    sys.modules.pop("index", None)
    import index
    monkeypatch.setattr(index.time, "sleep", lambda s: None)
    evenement = {"ResponseURL": f"http://127.0.0.1:{serveur.server_port}/reponse?signature=x",
                 "StackId": "pile", "RequestId": "r1", "LogicalResourceId": "InfosSiege"}
    yield index, ec2, evenement, recu
    serveur.shutdown()


CONTEXTE = types.SimpleNamespace(log_stream_name="flux")


def test_tunnels_ordonnes_par_plage_interne(lambda_vpn):
    index, ec2, ev, recu = lambda_vpn
    ec2.describe_vpn_connections.return_value = {"VpnConnections": [{"Options": {"TunnelOptions": [
        {"TunnelInsideCidr": "169.254.10.4/30", "OutsideIpAddress": "2.2.2.2"},
        {"TunnelInsideCidr": "169.254.10.0/30", "OutsideIpAddress": "1.1.1.1"}]}}]}
    ec2.describe_transit_gateway_attachments.side_effect = [
        {"TransitGatewayAttachments": []},
        {"TransitGatewayAttachments": [{"TransitGatewayAttachmentId": "tgw-attach-1"}]}]
    index.handler(dict(ev, RequestType="Create", ResourceProperties={
        "VpnConnectionId": "vpn-1", "Tunnel1InsideCidr": "169.254.10.0/30", "Tunnel2InsideCidr": "169.254.10.4/30"}), CONTEXTE)
    type_contenu, corps = recu[0]
    assert type_contenu == ""      # exigé par la signature de l'URL présignée
    assert (corps["Status"], corps["PhysicalResourceId"]) == ("SUCCESS", "vpn-1")
    assert corps["Data"] == {"AttachementId": "tgw-attach-1", "Tunnel1Ip": "1.1.1.1", "Tunnel2Ip": "2.2.2.2"}
    assert (corps["StackId"], corps["RequestId"], corps["LogicalResourceId"]) == ("pile", "r1", "InfosSiege")


def test_attachement_direct_connect(lambda_vpn):
    index, ec2, ev, recu = lambda_vpn
    ec2.describe_transit_gateway_attachments.return_value = {"TransitGatewayAttachments": [{"TransitGatewayAttachmentId": "tgw-attach-dx"}]}
    index.handler(dict(ev, RequestType="Create", ResourceProperties={"DxGatewayId": "dxgw-1"}), CONTEXTE)
    assert (recu[0][1]["Status"], recu[0][1]["Data"], recu[0][1]["PhysicalResourceId"]) == ("SUCCESS", {"AttachementId": "tgw-attach-dx"}, "dxgw-1-tgw")


def test_suppression_sans_appel_aws(lambda_vpn):
    index, ec2, ev, recu = lambda_vpn
    index.handler(dict(ev, RequestType="Delete", PhysicalResourceId="vpn-1", ResourceProperties={}), CONTEXTE)
    assert recu[0][1]["Status"] == "SUCCESS"
    ec2.describe_vpn_connections.assert_not_called()


def test_erreur_renvoyee_a_cloudformation(lambda_vpn):
    index, ec2, ev, recu = lambda_vpn
    ec2.describe_vpn_connections.side_effect = RuntimeError("boom")
    index.handler(dict(ev, RequestType="Create", ResourceProperties={
        "VpnConnectionId": "vpn-x", "Tunnel1InsideCidr": "a", "Tunnel2InsideCidr": "b"}), CONTEXTE)
    assert recu[0][1]["Status"] == "FAILED" and "boom" in recu[0][1]["Reason"]


def test_delai_de_reponse_borne():
    for fichier, ressource in (("03-vpn.yaml", "InfosSiege"), ("03-vpn.yaml", "InfosAgence"), ("04-dx.yaml", "InfosDx")):
        tpl, _ = decode(str(RACINE / "templates/commun" / fichier))
        assert tpl["Resources"][ressource]["Properties"].get("ServiceTimeout") == 300, ressource
