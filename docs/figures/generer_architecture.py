#!/usr/bin/env python3
"""Génère docs/architecture.svg (schéma du rapport, section 1). Usage : python3 docs/figures/generer_architecture.py docs/architecture.svg"""
import sys
from html import escape

W, H = 1400, 1000
C = {  # fond, trait
    "user": ("#fff4e5", "#e67e22"), "edge": ("#fdecea", "#c0392b"), "calc": ("#e8f4fd", "#2e86c1"),
    "net": ("#eafaf1", "#27ae60"), "obs": ("#f4ecf7", "#8e44ad"), "site": ("#f2f3f4", "#7f8c8d"),
    "ci": ("#fef9e7", "#b7950b"),
}
out = []


def box(x, y, w, h, kind, lines, bold_first=True, r=8, size=12):
    f, s = C[kind]
    out.append(f'<rect x="{x}" y="{y}" width="{w}" height="{h}" rx="{r}" fill="{f}" stroke="{s}" stroke-width="1.6"/>')
    n = len(lines); lh = size + 3
    y0 = y + h / 2 - (n - 1) * lh / 2 + size / 3
    for i, t in enumerate(lines):
        wgt = "bold" if (i == 0 and bold_first) else "normal"
        sz = size if i == 0 else size - 1
        out.append(f'<text x="{x + w / 2}" y="{y0 + i * lh:.1f}" text-anchor="middle" font-size="{sz}" font-weight="{wgt}">{escape(t)}</text>')


def zone(x, y, w, h, label, stroke="#5d6d7e", fill="none", dash="6 4", size=13, bas=False):
    out.append(f'<rect x="{x}" y="{y}" width="{w}" height="{h}" rx="12" fill="{fill}" stroke="{stroke}" stroke-width="1.4" stroke-dasharray="{dash}"/>')
    ty = y + h - 8 if bas else y + 19
    out.append(f'<text x="{x + 12}" y="{ty}" font-size="{size}" font-weight="bold" fill="{stroke}">{escape(label)}</text>')


def fleche(points, label=None, lx=None, ly=None, style="plein", both=False, color="#34495e", anchor="middle"):
    d = "M " + " L ".join(f"{a},{b}" for a, b in points)
    dash = {"plein": "", "tirets": ' stroke-dasharray="6 4"', "epais": ""}[style]
    wdt = 2.6 if style == "epais" else 1.5
    deb = ' marker-start="url(#fd)"' if both else ""
    out.append(f'<path d="{d}" fill="none" stroke="{color}" stroke-width="{wdt}"{dash} marker-end="url(#f)"{deb}/>')
    if label:
        tw = len(label) * 6.2 + 8
        x0 = lx - tw / 2 if anchor == "middle" else lx - 4
        out.append(f'<rect x="{x0:.0f}" y="{ly - 12}" width="{tw:.0f}" height="16" rx="3" fill="white" fill-opacity="0.92"/>')
        out.append(f'<text x="{lx}" y="{ly}" text-anchor="{anchor}" font-size="11" fill="#2c3e50">{escape(label)}</text>')


def pastille(x, y, n):
    out.append(f'<circle cx="{x}" cy="{y}" r="10" fill="#e67e22"/><text x="{x}" y="{y + 4}" text-anchor="middle" font-size="12" font-weight="bold" fill="white">{n}</text>')


# ---------------- zones ----------------
zone(220, 110, 920, 750, "AWS · eu-north-1 (Stockholm) · compte partagé, ressources suffixées -TM", stroke="#232f3e", dash="0", size=14, bas=True)
zone(240, 230, 670, 365, "VPC prod · 10.0.0.0/16 · zones 1a et 1b", stroke="#2e86c1")
zone(250, 345, 650, 112, "Sous-réseaux privés · sans IP publique · SSM, sans SSH", stroke="#2e86c1", dash="3 3", size=11, bas=True)
zone(240, 615, 335, 135, "VPC dev · 10.1.0.0/16 · mêmes templates", stroke="#2e86c1")
zone(930, 230, 195, 245, "Supervision", stroke="#8e44ad")
zone(1150, 480, 240, 250, "Client simulé · IPsec + BGP", stroke="#7f8c8d")
zone(20, 880, 1370, 105, "Pipeline GitHub Actions · OIDC, aucune clé · CloudFormation par change sets", stroke="#b7950b", dash="0")

# ---------------- hors AWS ----------------
box(20, 25, 180, 60, "user", ["Conseillers", "navigateur, HTTPS"])
box(700, 25, 200, 60, "net", ["Internet", "sorties filtrées seulement"])
box(20, 140, 180, 120, "edge", ["Route 53", "leman-finance.example", "bascule : prod (principal)", "→ dev (secours)", "contrôle HTTPS /sante, 10 s"])
box(1165, 370, 215, 60, "obs", ["Exploitation", "e-mail d'alerte + runbook"])
box(1165, 510, 215, 55, "site", ["Siège Cornavin", "192.168.10.0/24 · strongSwan + FRR"])
box(1165, 580, 215, 55, "site", ["Agence", "192.168.20.0/24 · strongSwan + FRR"])
box(1165, 655, 215, 60, "site", ["Datacenter", "Direct Connect (conception)"])

# légende
lx = 1075
for i, (k, t) in enumerate([("edge", "Entrée et sécurité"), ("calc", "Calcul"), ("net", "Réseau"), ("obs", "Supervision"), ("site", "Client")]):
    f, s = C[k]; yy = 22 + i * 17
    out.append(f'<rect x="{lx}" y="{yy}" width="14" height="12" rx="2" fill="{f}" stroke="{s}"/>')
    out.append(f'<text x="{lx + 20}" y="{yy + 10}" font-size="11">{escape(t)}</text>')
out.append(f'<line x1="{lx + 115}" y1="28" x2="{lx + 145}" y2="28" stroke="#34495e" stroke-width="2.6"/><text x="{lx + 150}" y="32" font-size="11">flux du portail</text>')
out.append(f'<line x1="{lx + 115}" y1="45" x2="{lx + 145}" y2="45" stroke="#34495e" stroke-width="1.5" stroke-dasharray="6 4"/><text x="{lx + 150}" y="49" font-size="11">secours, sortie, mesures</text>')

# ---------------- AWS : entrée ----------------
box(240, 140, 170, 65, "edge", ["CloudFront", "HTTPS + HSTS", "cache /static/*"])
box(450, 140, 190, 65, "edge", ["WAF régional", "SQLi · Log4j · limite de débit"])
box(450, 265, 190, 60, "edge", ["ALB · sous-réseaux publics", "CloudFront seul + en-tête secret"])
box(700, 265, 190, 60, "net", ["NAT + Internet Gateway", "sortie unique"])

# calcul
box(265, 375, 125, 55, "calc", ["web-01", "zone 1a · nginx"])
box(405, 375, 125, 55, "calc", ["web-02", "zone 1b · nginx"])
box(560, 375, 150, 55, "calc", ["app-01", "zone 1a · API 8080"])
box(725, 375, 165, 55, "net", ["Endpoints privés SSM", "ssm · ssmmessages", "ec2messages"])
box(545, 480, 230, 60, "net", ["Network Firewall", "liste blanche de domaines (SNI, Host)"])

# dev
box(255, 650, 185, 75, "calc", ["Portail de secours", "même chaîne que la prod", "CloudFront → ALB → web"])
box(450, 650, 115, 75, "calc", ["dev-01", "poste de test", "(k6, mesures)"])

# réseau
box(600, 640, 250, 85, "net", ["Transit Gateway · tgw-leman", "ASN 64512", "tables séparées : dev · prod · sites"])
box(940, 520, 175, 85, "net", ["VPN site à site", "2 sites × 2 tunnels IKEv2", "BGP : principal / secours"])
box(940, 640, 175, 75, "net", ["dxgw-leman · ASN 64513", "Direct Connect", "prod seule annoncée"])

# supervision
box(945, 265, 165, 85, "obs", ["CloudWatch", "4 alarmes portail + 2 VPN", "seuils = SLO · tableau de bord", "journaux KMS, 365 jours"])
box(945, 375, 165, 75, "obs", ["SNS chiffré KMS", "ALARM et OK", "→ e-mail"])

# pipeline
etapes = [("PR", "lint · Checkov · cfn-guard", "droits IAM · SonarQube · Grype"),
          ("dev", "change sets", "+ tests"),
          ("Validation", "manuelle", "(environnement prod)"),
          ("prod", "change sets", "+ tests"),
          ("Stacks communes", "peering · TGW · VPN", "Direct Connect · DNS"),
          ("Contrôles", "dérive · DORA", "journal")]
px = 40
for i, (a, b, c) in enumerate(etapes):
    w = 230 if i in (0, 4) else 175
    box(px, 910, w, 62, "ci", [a, b, c], size=12)
    if i < len(etapes) - 1:
        fleche([(px + w, 941), (px + w + 28, 941)])
    px += w + 28

# ---------------- flux ----------------
fleche([(110, 85), (110, 140)], "DNS", 132, 116, anchor="start")
pastille(97, 112, 1)
fleche([(200, 50), (325, 50), (325, 140)], "HTTPS", 262, 44, style="epais")
pastille(338, 70, 2)
fleche([(200, 190), (240, 190)])
fleche([(110, 260), (110, 690), (255, 690)], "secours si la prod tombe", 116, 470, style="tirets", anchor="start")
fleche([(410, 172), (450, 172)], style="epais")
fleche([(545, 205), (545, 265)], "HTTP + en-tête secret", 552, 239, style="epais", anchor="start")
pastille(532, 236, 3)
fleche([(500, 325), (330, 375)], style="epais")
fleche([(520, 325), (468, 375)], style="epais")
fleche([(600, 325), (630, 375)], "/api/*", 640, 352, style="epais", anchor="start")
fleche([(530, 402), (560, 402)], "8080", 545, 396)
# sortie filtrée
fleche([(650, 430), (650, 480)], "sortie", 657, 466, style="tirets", anchor="start")
fleche([(775, 510), (900, 510), (900, 312), (890, 312)], style="tirets")
fleche([(795, 265), (795, 85)], "domaines autorisés", 802, 230, style="tirets", anchor="start")
# peering
fleche([(507, 650), (507, 468), (575, 468), (575, 430)], "peering : app-01:8080 seul", 362, 478, anchor="start")
# TGW
fleche([(725, 595), (725, 640)], both=True)
fleche([(575, 682), (600, 682)], both=True)
fleche([(850, 665), (905, 665), (905, 562), (940, 562)], both=True)
fleche([(850, 700), (940, 690)], both=True)
# sites
fleche([(1115, 545), (1165, 537)], both=True)
fleche([(1115, 580), (1165, 607)], both=True)
fleche([(1115, 685), (1165, 685)], "VIF", 1140, 679, style="tirets", both=True)
# supervision
fleche([(910, 300), (945, 300)], "métriques", 912, 290, style="tirets", anchor="start")
fleche([(1027, 350), (1027, 375)])
fleche([(1110, 410), (1165, 400)])
# pipeline → AWS
fleche([(700, 880), (700, 862)], "CloudFormation (rôle d'exécution, sans droit sur les rôles de la pipeline)", 710, 873, anchor="start")

svg = f'''<svg xmlns="http://www.w3.org/2000/svg" width="{W}" height="{H}" viewBox="0 0 {W} {H}" font-family="Helvetica, Arial, sans-serif" fill="#1c2833">
<defs>
<marker id="f" viewBox="0 0 10 10" refX="9" refY="5" markerWidth="7" markerHeight="7" orient="auto-start-reverse"><path d="M0,0 L10,5 L0,10 z" fill="#34495e"/></marker>
<marker id="fd" viewBox="0 0 10 10" refX="9" refY="5" markerWidth="7" markerHeight="7" orient="auto-start-reverse"><path d="M0,0 L10,5 L0,10 z" fill="#34495e"/></marker>
</defs>
<rect width="{W}" height="{H}" fill="white"/>
<text x="{W / 2}" y="18" text-anchor="middle" font-size="15" font-weight="bold">Portail des conseillers — Groupe Léman Finance (équipe TM)</text>
{chr(10).join(out)}
</svg>
'''
open(sys.argv[1], "w").write(svg)
