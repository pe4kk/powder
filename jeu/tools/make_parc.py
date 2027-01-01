#!/usr/bin/env python3
"""Snowpark des Arcs (Apocalypse Park, téléski Snow Park) : pente d'élan, tables, modules, rails et box.
Usage : make_parc.py data [--plan]      relançable sans empiler ; --plan : calcule et affiche les vols sans rien écrire
- le terrain d'avant le parc est gardé dans tools/parc_base.npz (la zone du parc seulement : relief, damage, sapins, rochers, sauts naturels retirés). L'outil repart
  toujours de là. Si data/ sort de stitch.py (pas encore de parc dans features.json), il devient la nouvelle base ;
- axe et place tirés du vrai snowpark (OpenStreetMap 367871544) ; s = distance le long de l'axe, v = écart à gauche(-) / droite(+) en descendant ;
- le terrain (maille de 2 m) reçoit seulement la pente de fond PROFIL ; chaque module est une forme exacte, écrite dans data/parc.json et lue par scripts/parc.gd
  pour l'image ET pour la physique : profil en long (u, y) depuis la lèvre, demi-largeurs, pente et arrondi des flancs ;
- « skier » rejoue la glisse et le vol de scripts/skier.gd (mêmes formules) : si on change l'une, changer l'autre. Contrôles : tests/banc.sh parc et parc_vols."""
import json, math, os, struct, sys, numpy as np
from scipy.ndimage import map_coordinates
from scipy.interpolate import PchipInterpolator, LinearNDInterpolator
from scipy.spatial import cKDTree
from PIL import Image
D = sys.argv[1]; PLAN = "--plan" in sys.argv; LO = -2048; HALF, EDGE = 41.0, 17.0; BASE = os.path.join(os.path.dirname(os.path.abspath(__file__)), "parc_base.npz")
AXE = [(466, 1648), (412, 1530), (300, 1385), (-40, 1335), (-112, 1346)]
# départ inchangé jusqu'à 70 m et sortie inchangée après 690 m (raccords avec les pistes voisines) ; deux plongeons d'élan, vers 95 m et 465 m
PROFIL = [(0, 2207.2), (45, 2202.6), (70, 2201.0), (90, 2199.9), (99, 2198.3), (135, 2181.4), (144, 2179.6), (170, 2177.0), (185, 2175.2), (195, 2173.0), (210, 2168.8), (224, 2163.3), (239, 2156.5), (246, 2154.9), (255, 2153.9), (288, 2150.8), (328, 2147.4), (369, 2144.4), (409, 2141.7), (444, 2139.5), (458, 2138.6), (465, 2136.8), (489, 2124.8), (497, 2123.0), (521, 2120.9), (531, 2119.0), (547, 2114.4), (563, 2108.0), (577, 2102.1), (584, 2100.6), (611, 2098.9), (622, 2097.8), (631, 2096.7), (648, 2093.9), (663, 2090.6), (675, 2086.9), (680, 2085.8), (690, 2085.2), (706, 2084.4), (726, 2083.6)]
def rounded(P, R):
    P = np.array(P, float); out = [P[0]]
    for a, b, c in zip(P, P[1:], P[2:]):
        u, w = (a - b) / np.hypot(*(a - b)), (c - b) / np.hypot(*(c - b)); t = min(R / math.tan(math.acos(np.clip(u @ w, -1, 1)) / 2), .48 * np.hypot(*(a - b)), .48 * np.hypot(*(c - b)))
        out += [(1 - k) ** 2 * (b + u * t) + 2 * k * (1 - k) * b + k * k * (b + w * t) for k in np.linspace(0, 1, 24)]
    o = np.array(out + [P[-1]]); L = np.r_[0, np.cumsum(np.hypot(*np.diff(o, axis=0).T))]; s = np.arange(0, L[-1], .5); return np.c_[np.interp(s, L, o[:, 0]), np.interp(s, L, o[:, 1])]
C = rounded(AXE, 90); n = len(C); F_ = np.gradient(C, axis=0); F_ /= np.hypot(*F_.T)[:, None]; W_ = np.c_[-F_[:, 1], F_[:, 0]]
_b = PchipInterpolator(*zip(*PROFIL)); _x = np.arange(-20, 760, .5); _y = _b(np.clip(_x, 0, 726)); _k = np.exp(-.5 * (np.arange(-16, 17) * .5 / 2.5) ** 2); _z = np.convolve(np.pad(_y, 16, "edge"), _k / _k.sum(), "valid")      # ruptures arrondies
_m = np.clip((_x - 70) / 20, 0, 1) * np.clip((700 - _x) / 20, 0, 1); _y = _y * (1 - _m) + _z * _m; B = lambda s: np.interp(s, _x, _y); slope = lambda s: float(-(B(s + .5) - B(s - .5)))
at = lambda s, v: (np.array([np.interp(s * 2, np.arange(n), C[:, k]) + v * np.interp(s * 2, np.arange(n), W_[:, k]) for k in (0, 1)]))
yaw = lambda s: math.atan2(np.interp(s * 2, np.arange(n), F_[:, 0]), np.interp(s * 2, np.arange(n), F_[:, 1]))
rad = math.radians; TABLEAU = {}
def elan(s, th, R):
    """élan en arc de cercle, de la pente à l'angle th, puis lèvre nette en u = 0"""
    th = rad(th); be = math.atan(slope(s - 7)); La = R * (math.sin(be) + math.sin(th)) + .9 * math.cos(th); y = float(B(s - La)); a = -be; x = -La; st = .3; P = []
    while x < -.9 * math.cos(th) - 1e-6 and a < th: P.append((x, y)); x += st * math.cos(a + st / R / 2); y += st * math.sin(a + st / R / 2); a += st / R
    lip = y - x * math.tan(th); return [(-La - 3, float(B(s - La - 3)) - .12)] + P + [(0., lip)], lip
def pose(s, P, gam, r=5.0, dl=None):
    """fin d'un module : rupture arrondie, réception à gam degrés, raccord doux avec la pente ; P s'arrête au bout du plat"""
    gam = rad(gam); dl = math.atan2(P[-2][1] - P[-1][1], P[-1][0] - P[-2][0]) if dl is None else rad(dl); x0, y0 = P[-1]; P = P[:-1] if len(P) > 1 else P
    for a in np.linspace(dl, gam, 7): P.append((x0 + r * (math.sin(a) - math.sin(dl)), y0 - r * (math.cos(dl) - math.cos(a))))
    x, y = P[-1]; x0 = x
    while x < x0 + 60:
        x += .5; y -= .5 * math.tan(gam); b = float(B(s + x)); e = 1.6; dd = y - b; m = max(y, b) + (max(e - abs(dd), 0) ** 2) / (4 * e)
        if dd < -e: return P + [(x, b - .02), (x + 2.5, float(B(s + x + 2.5)) - .15)]
        P.append((x, m))
    return P
def table(s, D_, th, R, dk, dl, gam, wk, wl, **k):
    """élan, lèvre nette, plat, rupture arrondie, réception raide raccordée à la pente"""
    P, lip = elan(s, th, R); r = 5.0; t = r * math.tan((rad(gam) - rad(dl)) / 2); a = .12 + dk * .45; P += [(.12, lip - .10), (a, lip - dk)]
    P += [(q, lip - dk - (q - a) * math.tan(rad(dl))) for q in np.r_[np.arange(a + 1, D_ - t, 1.0), D_ - t]]; P = pose(s, P, gam, r, dl)
    return dict(kind="table", s=s, P=P, lip=lip, gap=D_, th=rad(th), len=P[-2][0], wk=wk, wl=wl, La=-P[1][0], haut=lip - dk - (D_ - a) * math.tan(rad(dl)) - float(B(s + D_)), **k)
def arrete(s, th, R, L, dk, dl, gam, **k):
    """hip et spine : un élan, puis une arête ; on se pose dessus, ou sur le côté"""
    m = table(s, L, th, R, dk, dl, gam, **k); m["kind"] = "forme"; return m
def montee(s, th, R, trou, D_, up, plat, gam, **k):
    """step-up : on saute vers un plateau plus haut que la lèvre ; court, on se pose dans la montée"""
    P, lip = elan(s, th, R); a = trou * 1.1; P += [(.12, lip - .10), (a, lip - trou)]; q = np.linspace(0, 1, 13)[1:]; P += [(a + (D_ - a) * t, lip - trou + (up + trou) * t * t * (3 - 2 * t)) for t in q]; P += [(D_ + plat * t, lip + up - .06 * plat * t) for t in (.5, 1)]
    P = pose(s, P, gam, 7.0); return dict(kind="forme", s=s, P=P, lip=lip, gap=D_, th=rad(th), len=P[-2][0], La=-P[1][0], **k)
def rouleaux(s, nb, pas, h, **k):
    u = np.arange(0, nb * pas + .01, .5); y = B(s + u) + h * (1 - np.cos(u / pas * math.tau)) / 2; return dict(kind="doux", s=s, P=[(-1.5, float(B(s - 1.5)) - .12)] + [(float(a), float(b)) for a, b in zip(u, y)] + [(float(u[-1]) + 1.5, float(B(s + u[-1] + 1.5)) - .12)], gap=nb * pas, len=nb * pas, lip=float(B(s)) + h, **k)
def baleine(s, h, a, b, c, **k):
    """gros dos rond : montée douce (a m), dos (b m), descente (c m)"""
    u = np.arange(0, a + b + c + .01, .5); f = lambda t: (lambda t: t * t * (3 - 2 * t))(np.clip(t, 0, 1)); y = B(s + u) + h * f(u / a) * f((a + b + c - u) / c) + .35 * np.sin(np.clip((u - a * .6) / (b + a * .4 + c * .4), 0, 1) * math.pi)
    return dict(kind="doux", s=s, P=[(-1.5, float(B(s - 1.5)) - .12)] + [(float(p), float(q)) for p, q in zip(u, y)] + [(float(u[-1]) + 1.5, float(B(s + u[-1] + 1.5)) - .12)], gap=a + b, len=a + b + c, lip=float(B(s + a)) + h, **k)
# ---------------------------------------------------------------- les trois lignes : bleue à droite, rouge au milieu, noire à gauche ; v = écart, tuck = schuss du skieur visé
LINES = {"bleue": dict(v=25., tuck=0.), "rouge": dict(v=1., tuck=.35), "noire": dict(v=-24., tuck=.9)}
# Règle (2027-01-01, « les bosses s'empilent ») : six arrêts par ligne, pas un de plus, et la même rangée pour les trois lignes ; de la neige plate entre la fin d'un module et l'élan
# du suivant, même après un saut trop long : ESPACE mètres au moins (contrôlé plus bas). Pour ajouter un module, en mettre un à côté d'un autre, jamais à la suite.
ESPACE = 30.
T1, M1, M2, R1, T2, T3 = 172, 274, 358, 458, 512, 614      # R1 : bout des rails, juste au bord du plongeon, pour avoir le temps d'un salto en sortant
MODS = [
    table(T1 - 2, 11., 16, 37, .5, 3, 29, 3.2, 5.8, ligne="bleue"), table(T1, 15., 17.5, 43, .7, 3, 33, 3.4, 7.0, ligne="rouge"), table(T1 + 2, 19., 17.5, 47, .9, 3, 35, 3.6, 8.0, ligne="noire"),
    table(T2, 12., 15.5, 38, .5, 3, 31, 3.2, 5.8, ligne="bleue"), table(T2, 15., 17, 43, .7, 3, 34, 3.4, 7.0, ligne="rouge"), table(T2, 19., 17, 47, .9, 3, 36, 3.6, 8.2, ligne="noire"),
    table(T3, 13., 19.5, 36, .8, 4, 34, 3.2, 6.0, ligne="bleue"), table(T3, 17., 20.5, 40, 1.0, 4, 37, 3.4, 7.2, ligne="rouge"), table(T3, 21., 20.5, 44, 1.2, 4, 39, 3.6, 8.4, ligne="noire")]
# entre les premières tables et les rails : deux rangées de modules
MODS += [
    rouleaux(M1 - 12, 3, 11.0, .95, wk=4.2, wl=4.2, fl=[.7, .7], bord=.9, ligne="bleue", nom="Rouleaux"), arrete(M1, 14, 36, 14., .45, 7, 24, wk=3.4, wl=.8, fl=[1.0, .42], bord=.8, ligne="rouge", nom="Hip"), montee(M1, 16, 36, .7, 10.0, .8, 5.0, 25, wk=3.6, wl=5.5, ligne="noire", nom="Step-up"),
    baleine(M2 - 14, 2.0, 9., 9., 13., wk=1.6, wl=1.6, fl=[.75, .75], bord=2.6, ligne="bleue", nom="Baleine"), arrete(M2, 14.5, 28, 15., .4, 7, 22, wk=2.6, wl=.15, fl=[.78, .78], bord=.7, ligne="noire", nom="Spine")]
def ramp(s, h, l=3.6):      # petit élan de neige devant un rail
    P = [(-l - 1.5, float(B(s - l - 1.5)) - .1)]
    for u in np.linspace(-l, 0, 13): P.append((u, float(B(s + u)) + h * ((u + l) / l) ** 1.7))
    return P + [(.08, P[-1][1] - .12), (.3, float(B(s + .3)) - .1)]
def rail(s, L, h, kind, ligne, form="droit", w=.09, **k):
    """dessus du rail (u depuis le bout de l'élan) : 0,5 m de vide, puis L mètres"""
    u = np.linspace(0, 1, 33); base = np.array([float(B(s + .5 + L * q)) for q in u]); y = base[0] + h + (base[-1] - base[0]) * u
    if form in ("arc", "dome"): y = y + {"arc": .75, "dome": 1.5}[form] * np.sin(u * math.pi)
    if form == "casse": y = np.interp(u, [0, .3, .7, 1], [base[0] + h + .15, base[0] + h - L * .3 * slope(s) * 2.0, base[0] + h - L * .3 * slope(s) * 2.0 - .10, base[-1] + h * .75])
    return dict(kind=kind, s=s, P=ramp(s, h * .92), rail=[[round(.5 + L * q, 3), round(float(z), 3)] for q, z in zip(u, y)] if form != "droit" else [[.5, round(float(y[0]), 3)], [.5 + L, round(float(y[-1]), 3)]], wk=1.3 if kind == "box" else 1.0, wl=1.3 if kind == "box" else 1.0, w=w, ligne=ligne, len=L, h=h, form=form, **k)
# une seule rangée de rails : deux par ligne, côte à côte (dv = écart avec le milieu de la ligne), le plus simple dans l'axe
MODS += [rail(M2, 13, .45, "box", "rouge", "dome", w=.85, nom="Dôme"),
    rail(R1 - 14, 14, .42, "box", "bleue", w=.42), rail(R1 - 12, 12, .42, "box", "bleue", "arc", w=.38, dv=8.),
    rail(R1 - 15, 15, .50, "box", "rouge", "arc", w=.27), rail(R1 - 16, 16, .55, "rail", "rouge", w=.05, dv=8.),
    rail(R1 - 21, 21, .70, "rail", "noire", w=.05), rail(R1 - 20, 20, .85, "rail", "noire", "casse", w=.05, dv=8.)]
def vides():
    """neige libre entre deux modules qui se suivent sur une ligne : [(ligne, fin du premier, début du suivant, mètres)]"""
    o = []
    for l in LINES:
        r = sorted((m["s"] + m["P"][0][0], m["s"] + (m["len"] + .5 if "rail" in m else m["P"][-1][0])) for m in MODS if m["ligne"] == l and not m.get("dv")); o += [(l, a[1], b[0], b[0] - a[1]) for a, b in zip(r, r[1:])]
    return o
# ---------------------------------------------------------------- glisse et vol, comme scripts/skier.gd, le long d'une ligne
G, BOOST = 9.81, 1.45
class Ligne:
    def __init__(self, mods):
        x = np.arange(-10, 760, .05); y = B(x)
        for m in mods: P = np.array(m["P"]); i = (x >= m["s"] + P[0, 0]) & (x < m["s"] + P[-1, 0]); y[i] = np.maximum(y[i], np.interp(x[i] - m["s"], P[:, 0], P[:, 1]))
        self.y = y.tolist(); self.lips = [m["s"] for m in mods if m["kind"] in ("table", "forme")]
    def h(self, x): f = (x + 10) * 20; i = int(f); f -= i; return self.y[i] * (1 - f) + self.y[i + 1] * f
    def pente(self, x):
        a, b = x - .45, x + .45
        for l in self.lips:
            if l - 1 < x < l + 1.4:
                if x < l + .02 and b > l - .05: b = l - .05; a = min(x, b) - .6
                elif x >= l + .02 and a < l + .75: a = l + .75; b = max(a, x) + .6
        return (self.h(b) - self.h(a)) / (b - a)
    def descend(self, x, v, tuck=0., jusque=None, saut=(), pop=1.0, cda_air=None):
        """de x à jusque ; saut : lèvres où l'on relâche Espace. Rend la liste des vols et la vitesse finale"""
        dt = 1 / 120; y = self.h(x); p = self.pente(x); c = 1 / math.hypot(1, p); vx, vy = v * c, v * c * p; sol = True; vols = []; t = 0
        while x < (jusque or 700) and t < 60:
            t += dt
            if sol:
                p = self.pente(x); c = 1 / math.hypot(1, p); nx, ny = -p * c, c; sp = math.hypot(vx, vy); flat = 1 - (lambda q: q * q * (3 - 2 * q))(min(1, max(0, (1 - ny - .004) / .008))); mu = .022 * (1 - .68 * flat)
                dr = mu * G * ny + .6 * (.55 - .3 * tuck) / 42 * sp * sp + .012 * max(0, sp - 28) ** 2; ax, ay = nx * G * ny * BOOST, (ny * G * ny - G) * BOOST; k = dr / max(sp, .01)
                if tuck > 0 and sp < 13: ax += c * 4.4 * (1 - sp / 13); ay += c * p * 4.4 * (1 - sp / 13)
                vx += (ax - vx * k) * dt; vy += (ay - vy * k) * dt; q = vx * nx + vy * ny; vx -= q * nx; vy -= q * ny; x += vx * dt; y += vy * dt; h0 = self.h(x); b = 1.2 / sp; w = max(vy, (h0 - self.h(x - vx * b)) / b)
                if sp > 8 and all(h0 + w * u - .5 * G * u * u >= self.h(x + vx * u) + .8 * u for u in (.05, .11, .2)):
                    vy = w; sol = False; x0 = x; t0 = t; y0 = y; v0 = math.hypot(vx, vy); top = 0; po = any(abs(x - l) < 2.5 for l in saut)
                    if po: vx += nx * (3 + 3.4 * pop); vy += ny * (3 + 3.4 * pop)
                else: y = h0
            else:
                vy -= G * dt; k = 1 - .6 * (.5 - .25 * tuck if cda_air is None else cda_air) / 80 * math.hypot(vx, vy) * dt; vx *= k; vy *= k; x += vx * dt; y += vy * dt; h0 = self.h(x); top = max(top, y - h0)
                if y <= h0:
                    y = h0; p = self.pente(x); c = 1 / math.hypot(1, p); nx, ny = -p * c, c; q = vx * nx + vy * ny; hs = abs(vx); vx -= q * nx; vy -= q * ny; sp = math.hypot(vx, vy); k = max(sp * (1 - min(.25, -q * .015) * .3), hs * .985) / sp * (1.03 if t - t0 > .7 else 1); vx *= k; vy *= k; sol = True
                    if t - t0 > .25: vols.append(dict(s=x0, v=v0 * 3.6, d=x - x0, t=t - t0, choc=-q, haut=top))
        return vols, math.hypot(vx, vy) * 3.6
if __name__ == "__main__":
    for l, a, b, d in vides(): print("%-6s libre de %.0f à %.0f : %.0f m%s" % (l, a, b, d, "" if d >= ESPACE else "   TROP SERRÉ"))
    if min(q[3] for q in vides()) < ESPACE: sys.exit("modules trop serrés")
    SOL = {l: Ligne([m for m in MODS if m["ligne"] == l and "rail" not in m]) for l in LINES}; f = lambda q: "%2.0f m %.1f s choc %2.0f" % (q["d"], q["t"], q["choc"])
    for l, o in LINES.items():
        for tuck in (0., o["tuck"], 1.) if 0 < o["tuck"] < 1 else (0., 1.):
            vols, fin = SOL[l].descend(20, 5, tuck); print("%-6s schuss %.0f %% : %s" % (l, tuck * 100, " | ".join("s=%.0f à %.0f km/h %s" % (q["s"], q["v"], f(q)) for q in vols)))
    for m in MODS:
        if m["kind"] != "table": continue
        S_ = SOL[m["ligne"]]; tu = LINES[m["ligne"]]["tuck"]; x0 = m["s"] - m["La"] - 4; vise = next(q["v"] for q in S_.descend(20, 5, tu)[0] if abs(q["s"] - m["s"]) < 2); out = []; v = 40 / 3.6; ref = None
        essai = lambda w, saut=(): next((q for q in S_.descend(x0, w, tu, m["s"] + 80, saut)[0] if abs(q["s"] - m["s"]) < 2), None)
        vk = next((w for w in np.arange(30, 100, 1.) if (lambda q: q and q["d"] > m["gap"] + .5)(essai(w / 3.6))), 0); w0 = next(w for w in np.arange(30, 130, .5) if (lambda q: q and q["v"] >= vise)(essai(w / 3.6)))
        print("%-6s s=%d plat %4.1f m, lèvre +%.1f, rupture +%.1f, fin à %.0f m | visé %.0f km/h à la lèvre, élan %.0f, passe le plat dès %.0f | -20 %% : %s | visé : %s | +20 %% : %s | sauté : %s" % (m["ligne"], m["s"], m["gap"], m["lip"] - B(m["s"]), m["haut"], m["len"], vise, w0, vk, *[f(e) if e else "pas de saut" for e in (essai(w0 / 3.6 * .8), essai(w0 / 3.6), essai(w0 / 3.6 * 1.2), essai(w0 / 3.6, (m["s"],)))]))
    if PLAN: sys.exit()
    # ------------------------------------------------------------ terrain : on repart toujours de la zone d'avant le parc
    PI = lambda f: os.path.join(D, f); J = lambda f: json.load(open(PI(f))); dump = lambda x, f: json.dump(x, open(PI(f), "w"), separators=(",", ":"), ensure_ascii=False)
    def ecrit(f, b):      # n'écrit que ce qui change
        if open(PI(f), "rb").read() != b: open(PI(f), "wb").write(b); print("écrit", f)
    H = np.zeros((4096, 4096))
    for k in range(4): j, i = (k // 2) * 2048, (k % 2) * 2048; H[j:j + 2048, i:i + 2048] = np.fromfile(PI("core_low_%d.f32" % k), "<f4").reshape(2048, 2048)
    F = J("features.json"); HC = H.copy(); tree = cKDTree(C); ss = lambda a, b, x: (lambda t: t * t * (3 - 2 * t))(np.clip((x - a) / (b - a), 0, 1)); END = (n - 1) / 2
    def place(q):
        """(s, v) d'un point, et de combien il dépasse des deux bouts"""
        q = np.asarray(q, float); _, i = tree.query(q); o = q - C[i]; al = (o * F_[i]).sum(-1); return i / 2., (o * W_[i]).sum(-1), np.where(i == 0, np.maximum(-al, 0), np.where(i == n - 1, np.maximum(al, 0), 0))
    i0, i1 = int((C[:, 0].min() - 70 - LO) / 2), int((C[:, 0].max() + 70 - LO) / 2); j0, j1 = int((C[:, 1].min() - 70 - LO) / 2), int((C[:, 1].max() + 70 - LO) / 2); JJ, II = np.mgrid[j0:j1, i0:i1]; Q = np.stack([LO + 2 * II + 1, LO + 2 * JJ + 1], -1).astype(float); sl = (slice(j0, j1), slice(i0, i1)); a4 = (slice(j0 // 2, j1 // 2), slice(i0 // 2, i1 // 2))
    larg = lambda s: np.interp(s, [0, 70, 135, 655, 690, 740], [11, 11, HALF, HALF, 24, 17])      # étroit au départ (l'accès), large dans le parc, resserré à la sortie
    def inside(q, r): s_, v_, o_ = place(q); return (np.abs(v_) < larg(s_) + r) & (o_ < .5)      # r : marge au-delà du bord
    M = np.asarray(Image.open(PI("core_mask_low.png")).convert("RGBA")).copy(); M0 = M.copy(); g = np.fromfile(PI("groom.f16"), "<f2").reshape(2048, 2048, 2).copy(); COLS = {"forest": 3, "groves": 3, "rocks": 6}; SAUTS = ("sauts", "kickers")
    objets = {f: np.fromfile(PI(f + ".f32"), "<f4").reshape(-1, c) for f, c in COLS.items()}; sauts = {f: J(f + ".json") for f in SAUTS}
    dehors = {f: inside(a[:, :2], 4 + (a[:, 2] if COLS[f] == 6 else 0)) for f, a in objets.items()}; sbad = {f: inside([[k["x"], k["z"]] for k in K], 12) for f, K in sauts.items()}
    neuf = not any(p["id"] == "367871544" for p in F["pistes"])
    if neuf:      # terrain neuf, sans parc : il devient la base
        np.savez_compressed(BASE, cadre=[j0, j1, i0, i1], H=H[sl].astype("<f4"), M=M[sl][..., :2], g=g[a4], sauts=json.dumps({f: [k for k, b in zip(sauts[f], sbad[f]) if b] for f in SAUTS}), **{f: a[dehors[f]] for f, a in objets.items()}); print("nouvelle base", BASE)
        dump(F | {"pistes": F["pistes"] + [{"id": "367871544", "name": "Snowpark", "diff": "park", "area": False, "pts": np.round(C[::12], 1).tolist() + [np.round(C[-1], 1).tolist()]}]}, "features.json")
    z = np.load(BASE)
    if z["cadre"].tolist() != [j0, j1, i0, i1]: sys.exit("l'axe a changé : refaire la base depuis un terrain sans parc")
    H[sl] = z["H"]; M[sl][..., :2] = z["M"]; g[a4] = z["g"]; H0 = H.copy()
    s, v, out = place(Q); w = (1 - ss(larg(s), larg(s) + EDGE, np.abs(v))) * (out < .5) * ss(0, 24, s) * ss(0, 20, END - s)
    H[sl] = H[sl] * (1 - w) + B(np.clip(s, 0, END)) * w
    # talus des deux bords : grandes facettes nettes, comme le reste du relief (une courbe lisse posée sur la maille de 2 m ferait des dents de scie)
    lire = lambda q: map_coordinates(H, [(q[:, 1] - LO) / 2 - .5, (q[:, 0] - LO) / 2 - .5], order=1); R_ = np.random.default_rng(7); pts = []
    for sd in (-1, 1):
        for d, pas, jeu in ((-1., 7., 0.), (6., 9., 2.2), (11.5, 9., 2.2), (EDGE + 1, 7., 0.)):
            for a in np.arange(60, END - 24, pas): a_ = a + R_.uniform(-jeu, jeu); pts.append(at(a_, sd * (larg(a_) + d + R_.uniform(-jeu, jeu) * .6)))
    pts = np.array(pts); f_ = LinearNDInterpolator(pts, lire(pts))(Q); d = np.abs(v) - larg(s); k = ss(-1, 0, d) * (1 - ss(EDGE - 5, EDGE, d)) * ss(66, 80, s) * (1 - ss(END - 46, END - 32, s)) * (out < .5)
    H[sl] = np.where((k > 0) & np.isfinite(f_), H[sl] * (1 - k) + np.nan_to_num(f_) * k, H[sl]); H = np.where(np.abs(H - H0) > .002, np.round(H * 1024) / 1024, H0); print("terrain : déblai max %.1f m, remblai max %.1f m ; écart avec le relief précédent %.1f à %.1f m" % ((H - H0).min(), (H - H0).max(), (H - HC).min(), (H - HC).max()))
    dH = lambda q: map_coordinates(H - HC, [(np.asarray(q)[:, 1] - LO) / 2 - .5, (np.asarray(q)[:, 0] - LO) / 2 - .5], order=1)
    for k in range(4): j, i = (k // 2) * 2048, (k % 2) * 2048; ecrit("core_low_%d.f32" % k, H[j:j + 2048, i:i + 2048].astype("<f4").tobytes())
    # damage : même codage que les pistes (rouge = piste, distance signée à l'axe)
    on = (1 - ss(larg(s) - 3, larg(s) + 1, np.abs(v))) * (out < .5); M[sl][..., 0] = np.maximum(M[sl][..., 0], np.round(255 * on)); M[sl][..., 1] = np.round(M[sl][..., 1] * (1 - on))
    if (M != M0).any(): Image.fromarray(M).save(PI("core_mask_low.png")); print("écrit core_mask_low.png")
    J2, I2 = np.mgrid[a4]; s2, v2, o2 = place(np.stack([LO + 4 * I2 + 2, LO + 4 * J2 + 2], -1)); k = (np.abs(v2) < larg(s2) + 6) & (o2 < .5) & (s2 > 14) & (s2 < END - 14); g[a4][k] = np.stack([v2[k], np.ones(k.sum())], -1); ecrit("groom.f16", g.astype("<f2").tobytes())
    # place nette : sapins, rochers, sauts posés là avant (rendus d'abord, au cas où la largeur a changé)
    def drop(a, bad):
        m = len(a) - int(bad.sum()); hole = np.flatnonzero(bad[:m]); a = a.copy(); a[hole] = a[m:][~bad[m:]]; return a[:m]
    for f, a in objets.items():
        a = a if neuf else np.concatenate([a, z[f]]).astype("<f4"); bad = inside(a[:, :2], 4 + (a[:, 2] if COLS[f] == 6 else 0)); print(f, "retirés", bad.sum()); ecrit(f + ".f32", drop(a, bad).astype("<f4").tobytes())
    old = json.loads(str(z["sauts"]))
    for f, K in sauts.items(): K = K if neuf else K + old[f]; bad = inside([[k["x"], k["z"]] for k in K], 12); print(f, "retirés", bad.sum()); K = [k for k, b in zip(K, bad) if not b]; K == sauts[f] or dump(K, f + ".json")
    raw = open(PI("cliffs.bin"), "rb"); blocks = []; gone = 0
    for _ in range(struct.unpack("<I", raw.read(4))[0]):
        m = struct.unpack("<I", raw.read(4))[0]; o = np.array(struct.unpack("<3f", raw.read(12))); V0 = raw.read(m * 12); N0 = raw.read(m * 12); V = np.frombuffer(V0, "<f4").reshape(-1, 3).astype(float) + o; N_ = np.frombuffer(N0, "<f4").reshape(-1, 3); bad = np.zeros(m, bool); up = np.zeros(m)
        if (np.abs(V[:, 0] - 190).min() < 420 and np.abs(V[:, 2] - 1470).min() < 260): bad = np.repeat(inside(V[:, [0, 2]], EDGE).reshape(-1, 3).any(1), 3); up = dH(V[:, [0, 2]])
        if not bad.any() and not up.any(): blocks.append(struct.pack("<I3f", m, *o) + V0 + N0); continue
        gone += bad.sum() // 3; V[:, 1] += up; V, N_ = V[~bad], N_[~bad]
        if len(V): blocks.append(struct.pack("<I3f", len(V), *o) + (V - o).astype("<f4").tobytes() + N_.astype("<f4").tobytes())
    ecrit("cliffs.bin", struct.pack("<I", len(blocks)) + b"".join(blocks)); print("faces de paroi retirées", gone)
    MO = J("monde.json"); q = np.array([[e[0], e[2]] for e in MO["etoiles"]]); up = dH(q); print("étoiles dans le parc", inside(q, 0).sum(), ", déplacées en hauteur", (np.abs(up) > .005).sum(), "; lieux", [(l["n"], l["k"]) for l in MO["lieux"] if inside([[l["x"], l["z"]]], 5)[0]])
    if (np.abs(up) > .005).any():
        for e, d in zip(MO["etoiles"], up): e[1] = round(e[1] + float(d), 2)
        dump(MO, "monde.json")
    for m in MODS:
        m["v"] = LINES[m["ligne"]]["v"] + m.pop("dv", 0.); p_ = at(m["s"], m["v"]); m["x"], m["z"] = round(float(p_[0]), 3), round(float(p_[1]), 3); m["yaw"] = round(yaw(m["s"]), 5); m["P"] = [[round(float(a), 3), round(float(b), 3)] for a, b in m["P"]]
        for k in ("lip", "th", "La", "haut", "len", "gap"):
            if k in m: m[k] = round(float(m[k]), 3)
    dump({"axe": [[round(float(a), 2), round(float(b), 2)] for a, b in C[::8]], "demi": [round(float(larg(q)), 1) for q in np.arange(0, n / 2, 4)], "lignes": {k: l["v"] for k, l in LINES.items()}, "modules": MODS}, "parc.json"); print("data/parc.json :", len(MODS), "modules")
