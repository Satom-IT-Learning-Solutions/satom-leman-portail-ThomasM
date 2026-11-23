#!/usr/bin/env python3
"""Contrôle des droits IAM avant tout déploiement (étape 2 de la pipeline).

1. Rôle d'exécution CloudFormation (satom-cfn-exec-TM) : pour chaque type de ressource des templates, les
   permissions de ses gestionnaires create/read/update/delete, telles que les publie le registre CloudFormation
   (schémas embarqués dans cfn-lint), doivent être accordées par le socle.
2. Noms des ressources nommées (journaux, rôles, profils, fonctions, secrets) : ils doivent tomber dans le
   périmètre (Resource) des droits de création.
3. Rôle de déploiement (satom-github-deploy-TM) : chaque appel « aws <service> <opération> » des tests et des
   scripts exécutés par la pipeline doit être accordé (politique en ligne + politique gérée Reachability Analyzer).

Les écarts assumés sont listés, avec leur justification, dans policies/droits-exemptions.json.
Code retour : nombre d'écarts non justifiés (0 = tout est couvert).
Ce contrôle ne remplace pas un déploiement réel : il ne voit ni les conditions (tags, région) ni les SCP.
"""
import fnmatch, glob, json, os, re, sys
import cfnlint
from cfnlint.decode import decode

RACINE = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
os.chdir(RACINE)
REGION, COMPTE = "eu-north-1", "123456789012"

# Politique gérée AmazonVPCReachabilityAnalyzerFullAccessPolicy (v4), attachée au rôle de déploiement
RA_GEREE = """directconnect:DescribeConnections directconnect:DescribeDirectConnectGatewayAssociations
directconnect:DescribeDirectConnectGatewayAttachments directconnect:DescribeDirectConnectGateways
directconnect:DescribeVirtualGateways directconnect:DescribeVirtualInterfaces ec2:CreateNetworkInsightsPath ec2:DeleteNetworkInsightsAnalysis ec2:DeleteNetworkInsightsPath
ec2:DescribeAvailabilityZones ec2:DescribeCustomerGateways ec2:DescribeInstances ec2:DescribeInternetGateways
ec2:DescribeManagedPrefixLists ec2:DescribeNatGateways ec2:DescribeNetworkAcls ec2:DescribeNetworkInsightsAnalyses
ec2:DescribeNetworkInsightsPaths ec2:DescribeNetworkInterfaces ec2:DescribePrefixLists ec2:DescribeRegions
ec2:DescribeRouteTables ec2:DescribeSecurityGroups ec2:DescribeSubnets ec2:DescribeTransitGatewayAttachments
ec2:DescribeTransitGatewayConnects ec2:DescribeTransitGatewayPeeringAttachments ec2:DescribeTransitGatewayRouteTables
ec2:DescribeTransitGatewayPolicyTables ec2:GetTransitGatewayPolicyTableEntries ec2:GetTransitGatewayPolicyTableAssociations
ec2:DescribeTransitGateways ec2:DescribeTransitGatewayVpcAttachments ec2:DescribeVpcEndpoints
ec2:DescribeVpcEndpointServiceConfigurations ec2:DescribeAddresses ec2:DescribeVpcPeeringConnections ec2:DescribeVpcs
ec2:DescribeVpnConnections ec2:DescribeVpnGateways ec2:GetManagedPrefixListEntries
ec2:GetTransitGatewayRouteTablePropagations ec2:SearchTransitGatewayRoutes ec2:StartNetworkInsightsAnalysis
ec2:CreateTags ec2:DeleteTags elasticloadbalancing:DescribeListeners elasticloadbalancing:DescribeLoadBalancerAttributes
elasticloadbalancing:DescribeLoadBalancers elasticloadbalancing:DescribeRules elasticloadbalancing:DescribeTags
elasticloadbalancing:DescribeTargetGroupAttributes elasticloadbalancing:DescribeTargetGroups
elasticloadbalancing:DescribeTargetHealth network-firewall:DescribeFirewall network-firewall:DescribeFirewallMetadata
network-firewall:DescribeFirewallPolicy network-firewall:DescribeResourcePolicy network-firewall:DescribeRuleGroup
network-firewall:ListFirewallPolicies network-firewall:ListFirewalls network-firewall:ListRuleGroups""".split()

# service de la CLI -> préfixe IAM
SERVICES = {"elbv2": "elasticloadbalancing", "s3api": "s3", "logs": "logs", "configservice": "config"}
# opérations de la CLI qui n'appellent pas une API du même nom
SANS_DROIT = {("sts", "get-caller-identity"), ("configure", "*")}
ATTENTES = {"cloudformation": "cloudformation:DescribeStacks", "ec2": None, "ssm": None}
# API qui en appellent d'autres avec les droits de l'appelant (constaté le 23.11 : T04.7)
DEPENDANCES = {"network-firewall:DescribeLoggingConfiguration": ["logs:ListLogDeliveries", "logs:GetLogDelivery"],
               "wafv2:GetLoggingConfiguration": [],
               "ssm:SendCommand": ["ssm:GetCommandInvocation"]}


def chaine(v):
    """Valeur de template -> motif glob (les inconnues deviennent *)."""
    if isinstance(v, str):
        return v
    if isinstance(v, dict) and "Fn::Sub" in v:
        s = v["Fn::Sub"] if isinstance(v["Fn::Sub"], str) else v["Fn::Sub"][0]
        s = s.replace("${AWS::Partition}", "aws").replace("${AWS::Region}", REGION).replace("${AWS::AccountId}", COMPTE)
        return re.sub(r"\$\{[^}]+\}", "*", s)
    return "*"


def liste(v):
    return v if isinstance(v, list) else [v]


def declarations(tpl, role):
    """Déclarations (effet, actions, ressources, condition) d'un rôle du socle."""
    p = tpl["Resources"][role]["Properties"]
    out = []
    for pol in p.get("Policies", []):
        for st in liste(pol["PolicyDocument"]["Statement"]):
            out.append((st["Effect"], [a.lower() for a in liste(st.get("Action", []))],
                        [chaine(r) for r in liste(st.get("Resource", "*"))], st.get("Sid", "?"), "Condition" in st))
    if role == "RoleDeploiementGithub":
        out.append(("Allow", [a.lower() for a in RA_GEREE], ["*"], "AmazonVPCReachabilityAnalyzerFullAccessPolicy", False))
    return out


def accorde(decl, action, arn=None):
    """(accordé ?, Sid) : Allow correspondant, et aucun Deny global."""
    a = action.lower()
    for eff, acts, res, sid, _ in decl:
        if eff == "Deny" and any(fnmatch.fnmatchcase(a, x) for x in acts) and "*" in res:
            return False, sid
    for eff, acts, res, sid, _ in decl:
        if eff == "Allow" and any(fnmatch.fnmatchcase(a, x) for x in acts):
            if arn is None or any(fnmatch.fnmatchcase(arn, r) for r in res):
                return True, sid
    return False, None


def schemas():
    d = os.path.join(os.path.dirname(cfnlint.__file__), "data", "schemas", "resources")
    out = {}
    for f in glob.glob(os.path.join(d, "*.json")):
        s = json.load(open(f))
        if "typeName" in s:
            out[s["typeName"]] = s.get("handlers", {})
    return out


def main():
    exemptions = json.load(open("policies/droits-exemptions.json"))
    socle, _ = decode("templates/00-bootstrap.yaml")
    exe, dep = declarations(socle, "RoleExecutionCfn"), declarations(socle, "RoleDeploiementGithub")
    sch = schemas()
    ecarts, lignes = [], []

    templates = [t for t in sorted(glob.glob("templates/*.yaml") + glob.glob("templates/commun/*.yaml")) if "00-bootstrap" not in t]
    types = {}
    for t in templates:
        tpl, err = decode(t)
        if err:
            print(f"lecture impossible : {t}"); return 99
        for nom, r in tpl.get("Resources", {}).items():
            types.setdefault(r["Type"], []).append(f"{os.path.basename(t)}:{nom}")
            # 2. périmètre des noms
            regles = {"AWS::Logs::LogGroup": ("LogGroupName", "logs:CreateLogGroup", "arn:aws:logs:%s:%s:log-group:{}" % (REGION, COMPTE)),
                      "AWS::IAM::Role": ("RoleName", "iam:CreateRole", "arn:aws:iam::%s:role/{}" % COMPTE),
                      "AWS::IAM::InstanceProfile": ("InstanceProfileName", "iam:CreateInstanceProfile", "arn:aws:iam::%s:instance-profile/{}" % COMPTE),
                      "AWS::Lambda::Function": ("FunctionName", "lambda:CreateFunction", "arn:aws:lambda:%s:%s:function:{}" % (REGION, COMPTE)),
                      "AWS::SecretsManager::Secret": ("Name", "secretsmanager:CreateSecret", "arn:aws:secretsmanager:%s:%s:secret:{}-AbCdEf" % (REGION, COMPTE))}
            if r["Type"] in regles:
                prop, act, gabarit = regles[r["Type"]]
                if prop not in r.get("Properties", {}):
                    ecarts.append(f"{t}:{nom} : {prop} absent, nom généré hors du périmètre {act}")
                    continue
                arn = gabarit.format(chaine(r["Properties"][prop]).replace("*", "dev"))
                ok, sid = accorde(exe, act, arn)
                lignes.append(f"| nom | {nom} | `{arn.split(':')[-1] if 'log-group' not in arn else arn.split('log-group:')[1]}` | {'OK (' + sid + ')' if ok else 'HORS PÉRIMÈTRE'} |")
                if not ok:
                    ecarts.append(f"{t}:{nom} : {arn} hors du périmètre de {act}")

    # 1. permissions des gestionnaires
    for typ, ou in sorted(types.items()):
        if typ.startswith("Custom::") or typ == "AWS::CloudFormation::CustomResource":
            continue
        h = sch.get(typ)
        if not h:
            if typ not in exemptions.get("types_sans_schema", {}):
                ecarts.append(f"{typ} : aucun schéma de gestionnaire (à vérifier à la main)")
            continue
        req = sorted({p for k in ("create", "read", "update", "delete") for p in h.get(k, {}).get("permissions", [])})
        manq = [p for p in req if not accorde(exe, p)[0] and p not in exemptions["execution"]]
        lignes.append(f"| type | {typ} | {len(req)} permissions | {'OK' if not manq else 'MANQUE ' + ', '.join(manq)} |")
        ecarts += [f"{typ} ({ou[0]}) : {p} non accordé au rôle d'exécution" for p in manq]

    # 3. appels de la CLI par le rôle de déploiement
    fichiers = sorted(glob.glob("tests/*.sh") + glob.glob("tests/commun/*.sh") + glob.glob("scripts/*.sh"))
    appels = {}
    for f in fichiers:
        for n, l in enumerate(open(f, encoding="utf-8"), 1):
            if l.lstrip().startswith("#"):
                continue
            for svc, op in re.findall(r"\baws\s+([a-z0-9-]+)\s+([a-z][a-z0-9-]+)", l):
                if (svc, op) in SANS_DROIT or (svc, "*") in SANS_DROIT:
                    continue
                if op == "wait":
                    a = ATTENTES.get(svc)
                    if not a:
                        continue
                else:
                    a = f"{SERVICES.get(svc, svc)}:{''.join(w.capitalize() for w in op.split('-'))}"
                appels.setdefault(a, f"{f}:{n}")
                for d in DEPENDANCES.get(a, []):
                    appels.setdefault(d, f"{f}:{n} (appelé par {a})")
    for a, ou in sorted(appels.items()):
        ok, sid = accorde(dep, a)
        if not ok and a not in exemptions["deploiement"]:
            ecarts.append(f"{a} ({ou}) non accordé au rôle de déploiement")
        lignes.append(f"| appel | {a} | {ou} | {'OK (' + sid + ')' if ok else ('exempté' if a in exemptions['deploiement'] else 'MANQUE')} |")

    print("| Contrôle | Objet | Détail | Résultat |\n|---|---|---|---|")
    print("\n".join(lignes))
    print(f"\n**Écarts de droits : {len(ecarts)}** ({len(types)} types de ressources, {len(appels)} appels de la CLI)")
    for e in ecarts:
        print(f"- {e}")
    return len(ecarts)


if __name__ == "__main__":
    sys.exit(min(main(), 99))
