#!/usr/bin/env python3
"""Génère les schémas et graphiques de docs/figures/ (SVG statiques, texte lisible, données en tableau dans les docs).
Usage : python3 docs/figures/generer.py docs/figures   (les valeurs viennent de docs/mesures/ et docs/journal.md)
"""
import os
import sys
from html import escape

OUT = sys.argv[1] if len(sys.argv) > 1 else "docs/figures"
os.makedirs(OUT, exist_ok=True)

C = {"user": ("#fff4e5", "#e67e22"), "edge": ("#fdecea", "#c0392b"), "calc": ("#e8f4fd", "#2e86c1"),
     "net": ("#eafaf1", "#27ae60"), "obs": ("#f4ecf7", "#8e44ad"), "site": ("#f2f3f4", "#7f8c8d"),
     "ci": ("#fef9e7", "#b7950b"), "neutre": ("#f8f9f9", "#5d6d7e")}
S1, S2, S3, S4 = "#257de0", "#f47230", "#00b894", "#6a4ce2"   # palette catégorielle validée (ordre fixe)
TXT, TXT2, GRILLE = "#1c2833", "#566573", "#e5e8e8"


class Svg:
    def __init__(self, w, h, titre):
        self.w, self.h, self.o = w, h, []
        self.o.append(f'<rect width="{w}" height="{h}" fill="white"/>')
        self.o.append(f'<text x="{w / 2}" y="22" text-anchor="middle" font-size="15" font-weight="bold">{escape(titre)}</text>')

    def etiquette(self, x, y, t, size=11, anchor="start", weight="normal"):
        tw = len(t) * size * 0.56 + 6
        x0 = x - 3 if anchor == "start" else (x - tw + 3 if anchor == "end" else x - tw / 2)
        self.o.append(f'<rect x="{x0:.0f}" y="{y - size}" width="{tw:.0f}" height="{size + 5}" rx="3" fill="white" fill-opacity="0.95"/>')
        self.texte(x, y, t, size, anchor, weight)

    def texte(self, x, y, t, size=12, anchor="middle", weight="normal", color=TXT):
        self.o.append(f'<text x="{x}" y="{y}" text-anchor="{anchor}" font-size="{size}" font-weight="{weight}" fill="{color}">{escape(t)}</text>')

    def box(self, x, y, w, h, kind, lines, size=12, r=8):
        f, s = C[kind]
        self.o.append(f'<rect x="{x}" y="{y}" width="{w}" height="{h}" rx="{r}" fill="{f}" stroke="{s}" stroke-width="1.6"/>')
        lh = size + 3
        y0 = y + h / 2 - (len(lines) - 1) * lh / 2 + size / 3
        for i, t in enumerate(lines):
            self.texte(x + w / 2, round(y0 + i * lh, 1), t, size if i == 0 else size - 1, weight="bold" if i == 0 else "normal")

    def zone(self, x, y, w, h, label, stroke="#5d6d7e", dash="6 4"):
        self.o.append(f'<rect x="{x}" y="{y}" width="{w}" height="{h}" rx="12" fill="none" stroke="{stroke}" stroke-width="1.4" stroke-dasharray="{dash}"/>')
        self.texte(x + 12, y + 19, label, 13, "start", "bold", stroke)

    def fleche(self, pts, label=None, lx=None, ly=None, tirets=False, epais=False, both=False, anchor="middle", color="#34495e"):
        d = "M " + " L ".join(f"{a},{b}" for a, b in pts)
        da = ' stroke-dasharray="6 4"' if tirets else ""
        deb = ' marker-start="url(#f)"' if both else ""
        self.o.append(f'<path d="{d}" fill="none" stroke="{color}" stroke-width="{2.6 if epais else 1.5}"{da} marker-end="url(#f)"{deb}/>')
        if label:
            tw = len(label) * 6.2 + 8
            x0 = lx - tw / 2 if anchor == "middle" else lx - 4
            self.o.append(f'<rect x="{x0:.0f}" y="{ly - 12}" width="{tw:.0f}" height="16" rx="3" fill="white" fill-opacity="0.92"/>')
            self.texte(lx, ly, label, 11, anchor, color="#2c3e50")

    def rect(self, x, y, w, h, fill, r=0, stroke="none"):
        self.o.append(f'<rect x="{x:.1f}" y="{y:.1f}" width="{max(w, 0):.1f}" height="{h:.1f}" rx="{r}" fill="{fill}" stroke="{stroke}"/>')

    def ligne(self, x1, y1, x2, y2, color=GRILLE, w=1, dash=None):
        da = f' stroke-dasharray="{dash}"' if dash else ""
        self.o.append(f'<line x1="{x1:.1f}" y1="{y1:.1f}" x2="{x2:.1f}" y2="{y2:.1f}" stroke="{color}" stroke-width="{w}"{da}/>')

    def ecrire(self, nom):
        svg = (f'<svg xmlns="http://www.w3.org/2000/svg" width="{self.w}" height="{self.h}" viewBox="0 0 {self.w} {self.h}" '
               f'font-family="Helvetica, Arial, sans-serif" fill="{TXT}">\n<defs><marker id="f" viewBox="0 0 10 10" refX="9" refY="5" '
               f'markerWidth="7" markerHeight="7" orient="auto-start-reverse"><path d="M0,0 L10,5 L0,10 z" fill="#34495e"/></marker></defs>\n'
               + "\n".join(self.o) + "\n</svg>\n")
        open(os.path.join(OUT, nom), "w").write(svg)


def barre_arrondie(s, x, y, w, h, fill):
    """Barre horizontale : extrémité de donnée arrondie (4 px), base carrée."""
    if w <= 0:
        return
    r = min(4, w / 2)
    s.o.append(f'<path d="M{x:.1f},{y:.1f} h{w - r:.1f} a{r},{r} 0 0 1 {r},{r} v{h - 2 * r:.1f} a{r},{r} 0 0 1 -{r},{r} h-{w - r:.1f} z" fill="{fill}"/>')


def legende(s, x, y, items):
    for c, t in items:
        s.rect(x, y - 10, 12, 12, c, 2)
        s.texte(x + 18, y, t, 12, "start")
        x += 26 + len(t) * 6.6


# ---------------------------------------------------------------- 1. chronologie de panne-prod (run #13)
def chronologie():
    s = Svg(1100, 360, "Panne totale de la prod (preuves #13, 25.11) : chronologie mesurée")
    X0, X1, T = 190, 1060, 300.0
    x = lambda t: X0 + (X1 - X0) * t / T
    # axe et grille (toutes les 30 s)
    for t in range(0, 301, 30):
        s.ligne(x(t), 70, x(t), 285)
        s.texte(x(t), 302, f"{t} s" if t < 60 else f"{t // 60} min{' ' + str(t % 60) + ' s' if t % 60 else ''}", 11, color=TXT2)
    s.texte(X0 - 10, 322, "temps depuis le début de la panne (22:40:59 UTC)", 11, "start", color=TXT2)
    lanes = [(95, "Portail de prod (nginx)"), (155, "DNS etat.portail"), (215, "Supervision")]
    for y, t in lanes:
        s.texte(X0 - 12, y + 16, t, 12, "end", "bold")
    # bandes d'état
    barre_arrondie(s, x(6), 95, x(226) - x(6), 24, S2)
    s.texte((x(6) + x(226)) / 2, 112, "arrêté : 502/503 renvoyés par l'ALB", 11, color="white", weight="bold")
    barre_arrondie(s, x(35), 155, x(247) - x(35), 24, S1)
    s.texte((x(35) + x(247)) / 2, 172, "répond « secours-dev »", 11, color="white", weight="bold")
    # objectifs
    for t, lab in [(60, "objectif bascule < 60 s"), (300, "objectif alerte < 5 min")]:
        s.ligne(x(t), 60, x(t), 285, "#c0392b", 1.5, "5 4")
        s.texte(x(t) - 4, 56, lab, 11, "end", color="#c0392b")
    # événements (marqueurs + étiquettes)
    ev = [(6, 95, "nginx arrêté (22:41:05)"), (35, 155, "bascule DNS : 35 s"), (220, 215, "alarme 5xx : 220 s"),
          (226, 95, "service rétabli : 226 s"), (247, 155, "retour sur la prod : 247 s")]
    for t, y, lab in ev:
        s.o.append(f'<circle cx="{x(t):.1f}" cy="{y + 12}" r="5" fill="white" stroke="{TXT}" stroke-width="2"/>')
    s.etiquette(x(6) + 8, 90, "nginx arrêté (22:41:05)")
    s.etiquette(x(35) + 8, 150, "bascule DNS en 35 s", weight="bold")
    s.etiquette(x(226) + 8, 90, "service rétabli (226 s)")
    s.etiquette(x(247) + 8, 150, "retour sur la prod (247 s)")
    # supervision : alarme et e-mail
    s.o.append(f'<circle cx="{x(220):.1f}" cy="227" r="6" fill="{S4}"/>')
    s.texte(x(220) - 10, 231, "alarme 5xx et publication SNS : 220 s", 11, "end", "bold")
    s.o.append(f'<rect x="{x(220) + 8:.1f}" y="219" width="16" height="12" rx="2" fill="white" stroke="{S4}" stroke-width="1.6"/>'
               f'<path d="M{x(220) + 8:.1f},219 l8,7 l8,-7" fill="none" stroke="{S4}" stroke-width="1.4"/>')
    s.texte(x(220) + 30, 231, "e-mail reçu : ~3 min 40 s", 11, "start", "bold")
    s.texte(X0, 268, "Un point de 22:41 (108 erreurs 5xx, seuil 5) n'est évalué qu'à 22:44:38 : le délai vient de la publication des métriques de l'ALB.", 11, "start", color=TXT2)
    s.ecrire("chronologie-panne-prod.svg")


# ---------------------------------------------------------------- 2. VPN et BGP (siège ; agence identique)
def vpn():
    s = Svg(1150, 470, "VPN site à site : deux tunnels par site, BGP principal / secours (siège ; l'agence est identique)")
    s.zone(20, 45, 300, 330, "Site siège (simulé)", "#7f8c8d")
    s.box(40, 80, 260, 60, "site", ["Réseau du siège", "192.168.10.0/24 · ASN 65010"])
    s.box(40, 175, 260, 110, "site", ["Routeur strongSwan + FRR", "IKEv2 · AES-256 · SHA2-256 · DH 14", "entrée : refuse 0.0.0.0/0,", "accepte 10.0.0.0/8 jusqu'à /24", "sortie : 192.168.10.0/24 seul"], size=12)
    s.box(40, 305, 260, 55, "site", ["Démarrage", "script relancé à chaque démarrage"])
    s.fleche([(170, 140), (170, 175)], both=True)
    # tunnels
    s.box(370, 95, 360, 95, "net", ["Tunnel 1 · principal", "169.254.10.0/30 · voisin BGP 169.254.10.1", "entrée : local-pref 200", "sortie : sans allongement"])
    s.box(370, 230, 360, 95, "net", ["Tunnel 2 · secours", "169.254.10.4/30 · voisin BGP 169.254.10.5", "entrée : local-pref 100", "sortie : AS-path allongé (2 × 65010)"])
    s.fleche([(300, 215), (335, 215), (335, 142), (370, 142)], epais=True, both=True)
    s.fleche([(335, 215), (335, 277), (370, 277)], tirets=True, both=True)
    # AWS
    s.zone(780, 45, 350, 330, "AWS · eu-north-1", "#232f3e")
    s.box(800, 80, 310, 60, "net", ["Connexion VPN du siège", "2 tunnels, alarme TunnelState (Minimum < 1)"])
    s.box(800, 175, 310, 70, "net", ["Transit Gateway · ASN 64512", "table « sites » : ne voit que la prod", "table « prod » : apprend 192.168.10.0/24"])
    s.box(800, 280, 310, 60, "calc", ["app-01 · VPC prod", "10.0.2.0/24 · port 8080"])
    s.fleche([(730, 142), (765, 142), (765, 110), (800, 110)], epais=True)
    s.fleche([(730, 277), (765, 277), (765, 120), (800, 120)], tirets=True)
    s.fleche([(955, 140), (955, 175)], both=True)
    s.fleche([(955, 245), (955, 280)], both=True)
    # mesure
    s.box(370, 395, 760, 60, "obs", ["Mesure : coupure du tunnel 1 (preuves #10)", "bascule BGP sur le secours en 32 s · 13 s sans réponse vue du siège · alarme en 118 s · retour à 2 tunnels sur 2 en 35 s"])
    s.texte(40, 420, "Agence : 192.168.20.0/24, ASN 65020,", 11, "start", color=TXT2)
    s.texte(40, 436, "tunnels 169.254.20.0/30 et .4/30.", 11, "start", color=TXT2)
    s.ecrire("vpn-bgp.svg")


# ---------------------------------------------------------------- 3. tables du Transit Gateway
def tgw():
    s = Svg(1150, 420, "Transit Gateway tgw-leman : trois tables, une par périmètre")
    s.box(430, 45, 290, 55, "net", ["Transit Gateway · ASN 64512", "sans association ni propagation par défaut"])
    cols = [(30, "Table « dev »", ["associée : VPC dev"], ["10.0.2.0/24 (privé 1a prod, app-01)", "  → attachement prod · statique"], "aucun site, rien d'autre de la prod"),
            (405, "Table « prod »", ["associée : VPC prod"], ["10.1.1.0/24 (public 1a dev, dev-01)", "  → attachement dev · statique", "192.168.10.0/24 → VPN siège · BGP", "192.168.20.0/24 → VPN agence · BGP", "datacenter → Direct Connect · BGP"], "seul lien entre les sites et le portail"),
            (780, "Table « sites »", ["associées : VPN siège, VPN agence,", "Direct Connect"], ["10.0.0.0/16 (VPC prod)", "  → attachement prod · propagée"], "dev invisible pour les sites")]
    for x, titre, assoc, routes, note in cols:
        f, st = C["net"]
        s.o.append(f'<rect x="{x}" y="140" width="340" height="205" rx="10" fill="{f}" stroke="{st}" stroke-width="1.6"/>')
        s.texte(x + 170, 165, titre, 14, weight="bold")
        y = 190
        for a in assoc:
            s.texte(x + 15, y, a, 12, "start", color=TXT2); y += 16
        s.ligne(x + 10, y - 4, x + 330, y - 4, "#a9dfbf")
        s.texte(x + 15, y + 14, "routes", 12, "start", "bold"); y += 32
        for r in routes:
            s.texte(x + 15, y, r, 12, "start"); y += 17
        s.texte(x + 170, 333, note, 11, color=st, weight="bold")
        s.fleche([(575, 100), (x + 170, 140)])
    s.texte(575, 375, "Preuves : C02 (tables séparées, chemin dev-01 → app-01 par le TGW, Reachability Analyzer),", 12, color=TXT2)
    s.texte(575, 393, "C03.4 (la table prod a appris les deux sites), C03.5 (la table sites ne connaît que la prod ; la table dev aucun site).", 12, color=TXT2)
    s.ecrire("tgw-tables.svg")


# ---------------------------------------------------------------- 4. pipeline détaillé
def pipeline():
    s = Svg(1200, 520, "Pipeline DevSecOps : ce qui bloque, à quel moment")
    s.zone(20, 45, 1160, 150, "Sur chaque PR (aucun déploiement)", "#b7950b")
    pr = [("1 · Qualité", ["cfn-lint · yamllint · actionlint", "shellcheck · pytest", "chevauchement des plages"]),
          ("2 · Sécurité statique", ["Checkov · cfn-guard", "droits IAM (registre CFN", "et appels des tests) · Gitleaks"]),
          ("2b · SonarQube", ["gate sur tout le code", "vulnérabilités triées", "(bloquant en PR)"]),
          ("3 · SBOM et SCA", ["Syft (SPDX)", "Grype : échec dès", "une vulnérabilité haute"])]
    for i, (t, l) in enumerate(pr):
        s.box(40 + i * 285, 75, 260, 100, "ci", [t] + l)
    s.zone(20, 215, 1160, 160, "Après fusion dans main (file aws-TM : un seul workflow écrit dans AWS à la fois)", "#2e86c1")
    m = [("4 · dev", ["change sets", "rôle d'exécution"]), ("5 · tests dev", ["configuration", "et mesures"]),
         ("Validation", ["manuelle", "(environnement prod)"]), ("6 · prod", ["change sets + tests,", "puis stacks communes"]),
         ("7 · contrôles", ["dérive des stacks", "DORA, journal"])]
    for i, (t, l) in enumerate(m):
        x = 40 + i * 228
        s.box(x, 255, 200, 90, "edge" if t == "Validation" else "calc", [t] + l)
        if i < len(m) - 1:
            s.fleche([(x + 200, 300), (x + 228, 300)])
    s.fleche([(600, 175), (600, 215)], "fusion", 618, 200, anchor="start")
    s.zone(20, 395, 560, 110, "Workflows manuels (même file aws-TM, validation prod)", "#8e44ad")
    s.box(40, 425, 250, 65, "obs", ["preuves", "charge · DAST · pannes · VPN", "conformité · disponibilité · RTO"])
    s.box(310, 425, 250, 65, "obs", ["detruire", "dev · prod · communes · tout", "(fin de séance)"])
    s.zone(600, 395, 580, 110, "Identité : OIDC, aucune clé stockée", "#c0392b")
    s.box(620, 425, 260, 65, "edge", ["Rôle de déploiement", "lecture, change sets, tests"])
    s.box(900, 425, 260, 65, "edge", ["Rôle d'exécution (CloudFormation)", "refus explicite sur les rôles", "de la pipeline"])
    s.fleche([(880, 457), (900, 457)])
    s.ecrire("pipeline.svg")


# ---------------------------------------------------------------- 5. graphique : DORA par sprint
DORA = [("Socle et pipeline", 3, 0), ("01 VPC", 1, 0), ("02 Routage", 2, 1), ("03 Sécurité", 2, 1), ("04 Pare-feu et calcul", 3, 2),
        ("05 Peering", 2, 1), ("06 Transit Gateway", 3, 2), ("07 VPN", 4, 4), ("08 Direct Connect", 1, 0), ("09 et 11 Portail", 1, 0),
        ("10 DNS", 1, 0), ("12 Supervision", 1, 0), ("13 Reprise et preuves", 13, 2)]


def graphe_dora():
    s = Svg(900, 545, "Exécutions sur main par sprint : réussies et en échec")
    X0, X1, Y0, H = 190, 860, 70, 30
    x = lambda v: X0 + (X1 - X0) * v / 14
    legende(s, X0, 52, [(S1, "réussies"), (S2, "en échec")])
    for v in range(0, 15, 2):
        s.ligne(x(v), Y0 - 6, x(v), Y0 + len(DORA) * H, GRILLE)
        s.texte(x(v), Y0 + len(DORA) * H + 16, str(v), 11, color=TXT2)
    s.texte((X0 + X1) / 2, Y0 + len(DORA) * H + 34, "nombre d'exécutions (au 27.11)", 11, color=TXT2)
    for i, (nom, tot, ech) in enumerate(DORA):
        y = Y0 + i * H + 6
        s.texte(X0 - 10, y + 13, nom, 12, "end")
        ok = tot - ech
        if ech:
            s.rect(x(0), y, x(ok) - x(0) - 2, 18, S1)          # 2 px d'écart entre segments
        else:
            barre_arrondie(s, x(0), y, x(ok) - x(0), 18, S1)
        if ech:
            barre_arrondie(s, x(ok), y, x(tot) - x(ok), 18, S2)
        s.texte(x(tot) + 6, y + 13, f"{ech} sur {tot}" if ech else f"{tot}", 11, "start", "bold" if ech else "normal")
    s.texte(450, 530, "Taux d'échec : 47 % le 23.11, 23 % le 25.11 · 35,1 % au total (13 sur 37) · source : scripts/dora.py", 11, color=TXT2)
    s.ecrire("dora-par-sprint.svg")


# ---------------------------------------------------------------- 6. graphiques : latences
def graphe_latences():
    s = Svg(900, 305, "Latence du portail sous charge (k6, 2 min, 3 utilisateurs, preuves #5)")
    X0, X1, Y0 = 170, 860, 60
    x = lambda v: X0 + (X1 - X0) * v / 1000
    vals = [("médiane", 175), ("p95", 348), ("p99", 353), ("max", 362)]
    for v in range(0, 1001, 100):
        s.ligne(x(v), Y0, x(v), Y0 + 4 * 42, GRILLE)
        s.texte(x(v), Y0 + 4 * 42 + 16, f"{v}", 11, color=TXT2)
    s.texte((X0 + X1) / 2, Y0 + 4 * 42 + 34, "millisecondes", 11, color=TXT2)
    for i, (nom, v) in enumerate(vals):
        y = Y0 + i * 42 + 8
        s.texte(X0 - 10, y + 17, nom, 12, "end")
        barre_arrondie(s, x(0), y, x(v) - x(0), 24, S1)
        s.texte(x(v) + 6, y + 17, f"{v} ms", 12, "start", "bold")
    for v, lab in [(500, "SLO p95 < 500 ms"), (1000, "SLO p99 < 1 s")]:
        s.ligne(x(v), Y0 - 8, x(v), Y0 + 4 * 42, "#c0392b", 1.5, "5 4")
        s.texte(x(v) - 4, Y0 - 12, lab, 11, "end", color="#c0392b")
    s.texte(450, 292, "0 % d'erreur (objectif < 0,5 %) · côté ALB, p95 de 2 ms : la latence vient surtout du trajet jusqu'à CloudFront", 11, color=TXT2)
    s.ecrire("latences-portail.svg")

    s = Svg(900, 250, "Chemin dev-01 → app-01 : peering ou Transit Gateway (k6, 30 s, 5 utilisateurs)")
    X0, X1, Y0 = 170, 860, 70
    x = lambda v: X0 + (X1 - X0) * v / 4
    legende(s, X0, 52, [(S1, "peering"), (S3, "Transit Gateway")])
    for v in range(0, 5):
        s.ligne(x(v), Y0, x(v), Y0 + 2 * 60, GRILLE)
        s.texte(x(v), Y0 + 2 * 60 + 16, f"{v} ms", 11, color=TXT2)
    for i, (nom, a, b) in enumerate([("médiane", 1.56, 2.18), ("p95", 2.66, 3.41)]):
        y = Y0 + i * 60 + 6
        s.texte(X0 - 10, y + 25, nom, 12, "end")
        barre_arrondie(s, x(0), y, x(a) - x(0), 20, S1); s.texte(x(a) + 6, y + 15, f"{a:.2f} ms".replace(".", ","), 11, "start", "bold")
        barre_arrondie(s, x(0), y + 24, x(b) - x(0), 20, S3); s.texte(x(b) + 6, y + 39, f"{b:.2f} ms".replace(".", ","), 11, "start", "bold")
    s.texte(450, 235, "Le TGW ajoute environ 0,6 ms en médiane ; il centralise en échange le routage des sites et des environnements.", 11, color=TXT2)
    s.ecrire("latences-reseau.svg")


# ---------------------------------------------------------------- 7. graphique : RTO
def graphe_rto():
    s = Svg(1000, 300, "Reprise de dev depuis le dépôt (rto-dev, preuves #12) : durée de chaque phase")
    phases = [("Destruction", 1852, S2), ("Reconstruction de dev", 1434, S1), ("Tests dev", 325, S3), ("Stacks communes", 1392, S4), ("Tests communs", 188, S3)]
    X0, X1, Y = 40, 960, 120
    tot = sum(p[1] for p in phases)
    fin = 1852 + 3600 + 120
    x = lambda t: X0 + (X1 - X0) * t / fin
    legende(s, X0, 60, [(S2, "destruction"), (S1, "reconstruction de dev"), (S3, "tests"), (S4, "stacks communes")])
    t = 0
    for nom, d, c in phases:
        s.rect(x(t), Y, x(t + d) - x(t) - 2, 40, c, 0)
        mm, ss = divmod(d, 60)
        if x(t + d) - x(t) > 70:
            s.texte((x(t) + x(t + d)) / 2, Y + 25, f"{mm} min {ss:02d} s", 12, color="white", weight="bold")
        t += d
    # repères
    t1 = 1852
    s.ligne(x(t1), Y - 20, x(t1), Y + 70, TXT, 1.5)
    s.texte(x(t1) + 4, Y - 24, "début de la reprise", 11, "start")
    s.ligne(x(t1 + 3600), Y - 20, x(t1 + 3600), Y + 70, "#c0392b", 1.5, "5 4")
    s.texte(x(t1 + 3600) - 4, Y - 24, "objectif RTO : 60 min", 11, "end", color="#c0392b")
    # accolade du RTO
    s.ligne(x(t1), Y + 58, x(t1 + 1434), Y + 58, TXT, 2)
    s.texte((x(t1) + x(t1 + 1434)) / 2, Y + 78, "RTO : 23 min 54 s", 13, weight="bold")
    s.ligne(x(t1), Y + 92, x(t1 + 1434 + 325), Y + 92, TXT2, 1.5)
    s.texte((x(t1) + x(t1 + 1759)) / 2, Y + 110, "avec les tests : 29 min 19 s", 11, color=TXT2)
    s.texte(500, 285, "RPO de la configuration : 0 (tout est dans Git) · total, destruction comprise : 1 h 26 min", 11, color=TXT2)
    s.ecrire("rto-dev.svg")


for f in (chronologie, vpn, tgw, pipeline, graphe_dora, graphe_latences, graphe_rto):
    f()
print("ok", sorted(os.listdir(OUT)))
