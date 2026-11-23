"""Ressource personnalisée satom-vpn-infos-TM : le code testé est extrait du template déployé (aucune copie)."""
import sys
import types
from unittest import mock

import pytest
from cfnlint.decode import decode

from conftest import RACINE

ENVOIS = []


@pytest.fixture()
def lambda_vpn(tmp_path, monkeypatch):
    tpl, _ = decode(str(RACINE / "templates/commun/03-vpn.yaml"))
    (tmp_path / "index.py").write_text(tpl["Resources"]["FonctionInfosVpn"]["Properties"]["Code"]["ZipFile"])
    cfn = types.ModuleType("cfnresponse")
    cfn.SUCCESS, cfn.FAILED = "SUCCESS", "FAILED"
    cfn.send = lambda ev, ctx, st, data, pid=None, noEcho=False, reason=None: ENVOIS.append((st, data, pid, reason))
    ec2 = mock.MagicMock()
    boto3 = types.ModuleType("boto3")
    boto3.client = lambda *a, **k: ec2
    monkeypatch.setitem(sys.modules, "cfnresponse", cfn)
    monkeypatch.setitem(sys.modules, "boto3", boto3)
    monkeypatch.syspath_prepend(str(tmp_path))
    sys.modules.pop("index", None)
    import index
    monkeypatch.setattr(index.time, "sleep", lambda s: None)
    ENVOIS.clear()
    return index, ec2


def test_tunnels_ordonnes_par_plage_interne(lambda_vpn):
    index, ec2 = lambda_vpn
    ec2.describe_vpn_connections.return_value = {"VpnConnections": [{"Options": {"TunnelOptions": [
        {"TunnelInsideCidr": "169.254.10.4/30", "OutsideIpAddress": "2.2.2.2"},
        {"TunnelInsideCidr": "169.254.10.0/30", "OutsideIpAddress": "1.1.1.1"}]}}]}
    ec2.describe_transit_gateway_attachments.side_effect = [
        {"TransitGatewayAttachments": []},
        {"TransitGatewayAttachments": [{"TransitGatewayAttachmentId": "tgw-attach-1"}]}]
    index.handler({"RequestType": "Create", "ResourceProperties": {
        "VpnConnectionId": "vpn-1", "Tunnel1InsideCidr": "169.254.10.0/30", "Tunnel2InsideCidr": "169.254.10.4/30"}}, None)
    assert ENVOIS[0][:3] == ("SUCCESS", {"AttachementId": "tgw-attach-1", "Tunnel1Ip": "1.1.1.1", "Tunnel2Ip": "2.2.2.2"}, "vpn-1")


def test_attachement_direct_connect(lambda_vpn):
    index, ec2 = lambda_vpn
    ec2.describe_transit_gateway_attachments.return_value = {"TransitGatewayAttachments": [{"TransitGatewayAttachmentId": "tgw-attach-dx"}]}
    index.handler({"RequestType": "Create", "ResourceProperties": {"DxGatewayId": "dxgw-1"}}, None)
    assert ENVOIS[0][:3] == ("SUCCESS", {"AttachementId": "tgw-attach-dx"}, "dxgw-1-tgw")


def test_suppression_sans_appel_aws(lambda_vpn):
    index, ec2 = lambda_vpn
    index.handler({"RequestType": "Delete", "PhysicalResourceId": "vpn-1", "ResourceProperties": {}}, None)
    assert ENVOIS[0][0] == "SUCCESS"
    ec2.describe_vpn_connections.assert_not_called()


def test_attachement_absent_signale_un_echec(lambda_vpn):
    index, ec2 = lambda_vpn
    ec2.describe_vpn_connections.return_value = {"VpnConnections": [{"Options": {"TunnelOptions": []}}]}
    ec2.describe_transit_gateway_attachments.return_value = {"TransitGatewayAttachments": []}
    index.handler({"RequestType": "Create", "ResourceProperties": {
        "VpnConnectionId": "vpn-x", "Tunnel1InsideCidr": "a", "Tunnel2InsideCidr": "b"}}, None)
    assert ENVOIS[0][0] == "FAILED" and "introuvable" in ENVOIS[0][3]
