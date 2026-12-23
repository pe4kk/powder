#!/usr/bin/env python3
"""Petites formes de neige des pistes, ajoutées à la planche des bosses (data/moguls.bin), à lancer après stitch.py et make_parc.py :
  1. champs de bosses, un type par piste (BOSSES) : hautes, longues, serrées, en marches, sauvages… Les bosses d'origine ne disent plus que OÙ il y en a ; Crêtes et Tuffes : parties raides seulement ;
  2. aspérités : roulis, ruptures et petits paquets de neige, espacés et irréguliers, un petit envol à partir de 50 km/h environ ;
  3. rebords : par longs tronçons, un bourrelet taillé juste à la limite de la piste, en pente douce côté piste et net côté poudreuse.
Usage : make_asperites.py data/        Relançable sans empiler : les bosses d'origine sont gardées dans tools/bosses_base.bin
(si data/moguls.bin sort de stitch.py, il devient la nouvelle base). Tirage fixe : mêmes données, même résultat.
Seules les vraies bosses ont une « zone » (canal A) ; le reste n'est que du relief, sans l'effet des bosses sur le skieur.
Fichier écrit : « BOS2 », nombre de pages, pages par rangée, place de chaque page (x, z), puis deux PNG précédés de leur taille :
la planche (pages de 64 m + 2 m de marge de chaque côté ; L = hauteur sur 1,6 m, A = zone) et la présence (1024², carrés de 8 m)."""
import io, json, math, os, struct, sys, numpy as np
from PIL import Image
from scipy.ndimage import gaussian_filter, map_coordinates, distance_transform_edt, maximum_filter
from scipy.spatial import cKDTree
D = sys.argv[-1]; P = lambda f: os.path.join(D, f); BASE = os.path.join(os.path.dirname(os.path.abspath(__file__)), "bosses_base.bin")
LO, M, TOP, PAGE, EDGE, COLS = -2048, 8192, 1.6, 64, 2, 60      # TOP : hauteur codée par 255 (aussi dans heightfield.gd et terrain.gdshader)
RNG = {k: np.random.default_rng(i) for i, k in enumerate(("bosses", "asperites", "rebords"), 41)}      # un tirage par famille : toucher à l'une ne change pas les autres
J = lambda f: json.load(open(P(f))); smooth = lambda a, b, x: (lambda t: t * t * (3 - 2 * t))(np.clip((x - a) / (b - a), 0, 1))

# ---- base : les bosses d'origine (planche de pages de 128 m)
raw = open(P("moguls.bin"), "rb").read()
if raw[:4] != b"BOS2": open(BASE, "wb").write(raw)
raw = open(BASE, "rb").read(); n = struct.unpack("<I", raw[:4])[0]; A = np.asarray(Image.open(io.BytesIO(raw[4 + 4 * n:])))
out = np.zeros((M + 1, M + 1), "f2"); zone = np.zeros((M + 1, M + 1), "f2")      # valeurs aux mètres entiers
for i in range(n):
    tx, tz = struct.unpack("<HH", raw[4 + 4 * i:8 + 4 * i]); a = A[i // 16 * 130:, i % 16 * 130:][:129, :129] / 255.0; s = (slice(tz * 128, tz * 128 + 129), slice(tx * 128, tx * 128 + 129)); zone[s] = np.maximum(zone[s], a[..., 1])
OU = np.clip(gaussian_filter(maximum_filter(zone.astype('f4'), 5), 1.5), 0, 1); zone[:] = 0      # où : force du champ d'origine (passages lisses, abords des sauts et des croisements compris)

# ---- le terrain
H = np.empty((4096, 4096), "f4")
for k in range(4): j, i = (k // 2) * 2048, (k % 2) * 2048; H[j:j + 2048, i:i + 2048] = np.fromfile(P("core_low_%d.f32" % k), "<f4").reshape(2048, 2048)
G = gaussian_filter(H, 5); mask = np.asarray(Image.open(P("core_mask_low.png")).convert("RGBA")); R = mask[..., 0].astype("f4"); bat = distance_transform_edt(mask[..., 3] < 40) * 2.0
def lire(a, q): q = np.atleast_2d(q); return map_coordinates(a, [(q[:, 1] - LO) / 2 - .5, (q[:, 0] - LO) / 2 - .5], order=1, mode="nearest")
# distance au bord de piste (m, positive sur la piste), aux mètres entiers, par carreaux
SEUIL = 118.0; sd = np.full((M + 1, M + 1), -12.0, "f4")
for j in range(0, M, 1024):
    for i in range(0, M, 1024):
        a, b = np.arange(max(0, j - 24), min(M, j + 1048) + 1), np.arange(max(0, i - 24), min(M, i + 1048) + 1); m = map_coordinates(R, np.meshgrid(a / 2 - .5, b / 2 - .5, indexing="ij"), order=1, mode="nearest") > SEUIL
        if not m.any(): continue
        e = np.where(m, distance_transform_edt(m) - .5, .5 - distance_transform_edt(~m)) if not m.all() else np.full(m.shape, 12.0); e = gaussian_filter(np.clip(e, -12, 12), 1.2)
        sd[a[0]:a[-1] + 1, b[0]:b[-1] + 1][j - a[0]:j - a[0] + 1025, i - b[0]:i - b[0] + 1025] = e[j - a[0]:j - a[0] + 1025, i - b[0]:i - b[0] + 1025]
bord = lambda q: map_coordinates(sd, [np.atleast_2d(q)[:, 1] - LO, np.atleast_2d(q)[:, 0] - LO], order=1, mode="nearest")

# ---- ce dont il faut rester loin : [arbre des points, rayon pour les aspérités, rayon pour les rebords]
F = J("features.json"); LIGNES = [p for p in F["pistes"] if not p["area"] and len(p["pts"]) > 1]
def fil(pts, pas=4.0): return np.concatenate([np.linspace(a, b, max(2, int(math.dist(a, b) / pas) + 1)) for a, b in zip(pts, pts[1:])])
LOIN = []
def loin(pts, ra, rb): LOIN.append((cKDTree(np.array(pts, float).reshape(-1, 2)), ra, rb))
C = J("chronos.json"); loin([[g[k][0], g[k][2]] for g in (c["ghost"] for c in C.values()) for k in (0, -1)], 32, 30)
W = J("itineraires.json"); loin(np.concatenate([fil(c["pts"]) for c in J("couloirs.json") + W]), 12, 16)
K = J("kickers.json"); S = J("sauts.json"); av = lambda k, d: [k["x"] + math.sin(k["yaw"]) * d, k["z"] + math.cos(k["yaw"]) * d]
SUR = K + [k for k in S if k["lieu"] == "piste"]; loin([av(k, d) for k in SUR for d in (-14, -4, 6, 18, 30)], 15, 17)
loin([av(k, d) for k in S if k["lieu"] == "vagues" for d in (-18, 0, 18)], 18, 14); loin([av(k, d) for k in S if k["lieu"] not in ("piste", "vagues") for d in (-10, 0, 12, 24)], 10, 12)
lifts = [l["pts"] for l in F["lifts"] if len(l["pts"]) > 1]; loin(np.concatenate([fil(l) for l in lifts]), 11, 10); loin([q for l in lifts for q in (l[0], l[-1])], 45, 45)
parc = J("parc.json"); large = float(np.max(parc["demi"])) + 25; loin(fil(parc["axe"]), large, large)
V = J("village.json"); loin([q[:2] for l in V.values() for q in l], 12, 14); loin([[l["x"], l["z"]] if "x" in l else l["p"][:2] if "p" in l else [l[1], l[2]] for l in J("monde.json")["lieux"]], 14, 14)
CACH = np.concatenate([fil(p["pts"]) for p in LIGNES if p["name"] == "Cachette"]); loin(CACH, 24, 0)      # le slalom : bosses de neige interdites sur toute la piste
ARB = cKDTree(np.concatenate([np.fromfile(P(f), "<f4").reshape(-1, k)[:, :2] for f, k in (("forest.f32", 3), ("groves.f32", 3), ("rocks.f32", 6))]))
def libre(q, col, marge=0.0):
    q = np.atleast_2d(q); ok = (lire(bat, q) > 12) & (np.abs(q - 2048).max(1) < 4096 - 90)
    for t in LOIN:
        if t[col] > 0: ok &= t[0].query(q)[0] > t[col] + marge
    return ok
# axes de toutes les pistes, avec leur direction : repérer croisements, liaisons, départs et arrivées
AX, AD, AN = [], [], []
for i, p in enumerate(LIGNES):
    q = fil(p["pts"], 3.0); d = np.gradient(q, axis=0); d /= np.maximum(np.linalg.norm(d, axis=1), 1e-6)[:, None]; AX.append(q); AD.append(d); AN.append(np.full(len(q), i))
AX, AD, AN = np.concatenate(AX), np.concatenate(AD), np.concatenate(AN); TA = cKDTree(AX); NOMS = np.array([p["name"] for p in LIGNES])
def seul(i, q, d, r, meme):
    """aucune autre piste à moins de r mètres, sauf la suite du même nom (meme) et de même direction"""
    ok = np.ones(len(q), bool)
    for k, v in enumerate(TA.query_ball_point(q, r)):
        v = np.array(v); v = v[AN[v] != i]
        if len(v): c = np.abs(AD[v] @ d[k]) > .8; ok[k] = (c & (NOMS[AN[v]] == NOMS[i]) & (NOMS[i] != "")).all() if meme else c.all()
    return ok
bouts = np.array([q for p in LIGNES for q in (p["pts"][0], p["pts"][-1])], float); TB = cKDTree(bouts)
def fin(i, k):
    """ce bout de tronçon est-il un vrai départ, une arrivée ou un embranchement ? (sinon : la même piste continue)"""
    q = LIGNES[i]["pts"][k]; v = [e for e in TB.query_ball_point(q, 4.0) if e // 2 != i]; return not (len(v) == 1 and LIGNES[v[0] // 2]["name"] == LIGNES[i]["name"] != "")
def axe(i):
    q = np.array(LIGNES[i]["pts"], float); f = [fin(i, 0), fin(i, -1)]
    if lire(G, q[:1])[0] < lire(G, q[-1:])[0]: q = q[::-1]; f = f[::-1]
    L = np.r_[0, np.cumsum(np.linalg.norm(np.diff(q, axis=0), axis=1))]
    if L[-1] < 30: return None
    s = np.arange(0, L[-1], 1.0); c = np.stack([gaussian_filter(np.interp(s, L, q[:, k]), 7, mode="nearest") for k in (0, 1)], 1); t = np.gradient(c, axis=0); t /= np.maximum(np.linalg.norm(t, axis=1), 1e-6)[:, None]
    h = lire(G, c); return s, c, t, -np.gradient(gaussian_filter(h, 6, mode="nearest")), f
AXES = [axe(i) for i in range(len(LIGNES))]
def carre(a, r):
    x0, z0 = int(round(a[0] - LO)), int(round(a[1] - LO)); zz, xx = np.mgrid[max(0, z0 - r):min(M + 1, z0 + r + 1), max(0, x0 - r):min(M + 1, x0 + r + 1)]; return (slice(zz[0, 0], zz[-1, 0] + 1), slice(xx[0, 0], xx[0, -1] + 1)), xx + LO - a[0], zz + LO - a[1]

# ---- 1. bosses
# [hauteur, écart entre rangs, écart en travers, montée, descente, demi-largeur, désordre] en mètres ; désordre : 0 rangées nettes .. 1 sauvage
TYPES = {"classiques": (.86, 6.0, 4.5, 3.9, 2.9, 2.6, .12), "hautes": (1.22, 7.0, 5.0, 4.4, 3.0, 2.9, .12), "géantes": (1.42, 10.5, 6.6, 6.6, 4.6, 4.0, .15), "longues": (.98, 9.4, 5.6, 6.2, 4.4, 3.3, .12),
         "serrées": (.74, 4.9, 3.8, 3.1, 2.3, 2.15, .10), "petites": (.50, 4.6, 3.6, 3.0, 2.4, 2.1, .15), "marches": (1.02, 7.4, 5.0, 5.4, 1.9, 2.9, .12), "dos ronds": (.66, 8.0, 6.2, 4.8, 4.4, 3.9, .18), "sauvages": (.92, 6.6, 5.0, 4.0, 2.8, 2.7, .60)}
BOSSES = {"Bois de l'Ours": ["classiques"], "Rouelles": ["hautes"], "Comborcière": ["longues"], "Clair Blanc": ["petites"], "Fond Blanc": ["serrées"], "Muguet": ["dos ronds"], "Malgovert": ["sauvages"], "Droset": ["longues", "hautes"], "Dou de l'Homme": ["géantes"],
          "Varet": ["serrées", "classiques"], "Robert Blanc": ["hautes", "marches"], "Bosses": ["petites", "classiques", "longues", "hautes"], "Crêtes": ["marches"], "Tuffes": ["dos ronds"]}      # plusieurs types : l'un après l'autre en descendant
NEUVES = {"Crêtes": (.27, .36), "Tuffes": (.17, .27)}      # champs absents de la base : pente où ils commencent, pente où ils sont entiers
rng = RNG["bosses"]; faits = [np.zeros(2)]; cases = {}; autre = cKDTree(AX[~np.isin(NOMS[AN], list(NEUVES))]); saut = cKDTree(np.array([av(k, d) for k in K + S if k["lieu" if "lieu" in k else "x"] not in ("pente", "foret") for d in (-10, 0, 14)])); ligne = LOIN[0][0]
def pres(a, r):      # une bosse déjà posée à moins de r mètres ?
    i, j = int(a[0] // 8), int(a[1] // 8); return any(math.dist(a, o) < r for x in (-1, 0, 1) for z in (-1, 0, 1) for o in cases.get((i + x, j + z), ()))
for i, p in enumerate(LIGNES):
    if p["name"] not in BOSSES or AXES[i] is None: continue
    s, c, t, pente, _ = AXES[i]; neuf = NEUVES.get(p["name"]); cote = 1.0 if len(faits) % 2 else -1.0; nb = {}; s0 = 4.0; rang = 0; w = np.stack([-t[:, 1], t[:, 0]], 1) * cote
    if neuf: raide = gaussian_filter(smooth(*neuf, pente), 8)      # par longs passages : le champ entier apparaît et s'efface en douceur
    while s0 < s[-1] - 4:
        l = BOSSES[p["name"]]; nom = l[min(len(l) - 1, int(s0 / s[-1] * len(l)))]; ht, pl, pt, L1, L2, la, des = TYPES[nom]; rang += 1
        for v0 in (np.arange(-14.5, 7.0, pt) if neuf else np.arange(-4 * pt, 4.1 * pt, pt)) + (pt / 2 if rang % 2 else 0):
            j = int(np.clip(s0 + rng.uniform(-1, 1) * (.4 + 2.2 * des), 0, len(c) - 1)); a = c[j] + w[j] * (v0 + rng.uniform(-1, 1) * (.25 + 1.6 * des)); alea = rng.uniform(1 - .9 * des - .06, 1.06), rng.uniform(-.25, .25, 7) + rng.uniform(0, 6.28), rng.uniform(.9, 1.1, 7), rng.uniform(1 - .5 * des, 1 + .35 * des)
            z0, x0 = int(round(a[1] - LO)), int(round(a[0] - LO))
            if not (8 < z0 < M - 8 and 8 < x0 < M - 8): continue
            k = raide[j] * smooth(16, 26, autre.query(a)[0]) * smooth(10, 50, s0) * smooth(10, 60, s[-1] - s0) * smooth(18, 32, saut.query(a)[0]) * smooth(22, 40, ligne.query(a)[0]) * smooth(0, 3, bord(a)[0]) if neuf else smooth(.12, .62, OU[z0, x0])
            if k < .12 or pres(a, .62 * min(pl, pt)): continue
            faits.append(a); cases.setdefault((int(a[0] // 8), int(a[1] // 8)), []).append(a); nb[nom] = nb.get(nom, 0) + 1; e = 8.0; g = np.array([lire(G, a + [e, 0])[0] - lire(G, a - [e, 0])[0], lire(G, a + [0, e])[0] - lire(G, a - [0, e])[0]]); f = -g / max(np.hypot(*g), 1e-6) * .6 + t[j] * .4; f /= np.linalg.norm(f)
            q_ = alea[3]; sl, dx, dz = carre(a, int(L1 * q_ * 1.15) + 3); u = dx * f[0] + dz * f[1]; b = -dx * f[1] + dz * f[0]; th = np.arange(7) * 2 * np.pi / 7 + alea[1]
            # bloc taillé : sept pans inclinés et un dessus presque plat, amont doux, aval plus raide
            rr = np.max([(np.cos(q) * u / ((L1 if np.cos(q) < 0 else L2) * q_) + np.sin(q) * b / (la * q_)) * h_ for q, h_ in zip(th, alea[2])], axis=0)
            out[sl] = np.maximum(out[sl], alea[0] * ht * k * np.clip(np.minimum(1.45 * (1 - rr), .90 + .10 * (1 - rr)), 0, 1)); zone[sl] = np.maximum(zone[sl], k * np.clip((L1 * q_ + 2.6 - np.hypot(u, b)) / 3, 0, 1))
        s0 += pl
    if nb: print("%-16s %5d m, %s" % (p["name"], s[-1], nb))
print("bosses : %d, plus haute %.2f m ; champs d'origine laissés sans bosses : %.1f %%" % (len(faits) - 1, out.max(), 100 * ((OU > .6) & (zone < .05)).sum() / max(1, (OU > .6).sum())))
ZB = cKDTree(np.argwhere(zone[::4, ::4] > .02)[:, ::-1] * 4.0 + LO)      # rien d'autre près des bosses

# ---- 2. aspérités
SANS = ("Cachette", "Boardercross", "Kilomètre Lancé", "Ski tranquille", "Premiers Virages", "Snowpark"); CHEMIN = ("Route", "Chemin", "Accès", "Liaison", "Vers", "Traversée", "Retour", "Rue", "Allée", "Impasse")
PAS = {"novice": 150.0, "easy": 46.0, "intermediate": 36.0, "advanced": 34.0, "expert": 34.0, "freeride": 45.0}
debut = [p["pts"] for p in F["pistes"] if p["area"] and p["diff"] == "novice"]; loin(np.concatenate([fil(p) for p in debut]), 40, 40)
rng = RNG["asperites"]; pose = []; genre = {"roulis": 0, "rupture": 0, "paquet": 0}; PAR = {}
def bosse(a, f, L1, L2, l, h, biais, arc, dent):
    """travers de neige : montée douce sur L1, crête, descente sur L2 ; demi-largeur l, de biais et un peu cintré"""
    sl, dx, dz = carre(a, int(max(L1, l) + 5)); u = dx * f[0] + dz * f[1]; v = -dx * f[1] + dz * f[0]; u = u + v * biais + arc * v * v / max(l, 1) + dent * np.sin(v * 1.1 + a[0])
    q = h * np.where(u < 0, np.clip((u + L1) / L1, 0, 1) ** 1.35, np.clip(1 - u / L2, 0, 1)) * smooth(0, 1, np.clip((l - np.abs(v)) / min(2.6, l * .7), 0, 1)) * smooth(.8, 3.2, sd[sl]); out[sl] = np.maximum(out[sl], q)
for i in np.argsort([-len(p["pts"]) for p in LIGNES], kind="stable"):
    p = LIGNES[i]
    if AXES[i] is None or p["diff"] not in PAS or p["name"] in SANS: continue
    s, c, t, pente, f = AXES[i]; pas = PAS[p["diff"]] * (1.0 if p["name"] and not p["name"].startswith(CHEMIN) else 1.9); x = rng.uniform(.4, 1.0) * pas; w = np.stack([-t[:, 1], t[:, 0]], 1); bon = seul(i, c, t, 11, False)
    while x < s[-1] - 14:
        j = int(x); v = rng.uniform(-1, 1); tir = rng.uniform(); alea = rng.uniform(-1, 1, 6); x += 5
        lg, ld = (next((e for e in range(3, 26) if bord(c[j] + w[j] * k * e)[0] < 0), 26) for k in (-1, 1)); larg = lg + ld      # largeur de la piste ici
        l = min(larg * .36, 5.4 + 2.2 * alea[0]); a = c[j] + w[j] * ((ld - lg) / 2 + v * max(0, larg / 2 - l * .8)); autour = [a + t[j] * e for e in (-9, 0, 9, 16)]
        if larg < 9 or not .07 < pente[j] < .62 or not bon[max(0, j - 12):j + 16].all() or (f[0] and j < 32) or (f[1] and s[-1] - j < 32) or not libre(autour, 1).all() or bord(a)[0] < 2.5 or ZB.query(autour)[0].min() < 13: continue
        if pose and min(math.dist(a, o) for o in pose) < 22: continue
        pose.append(a); PAR[p["name"]] = PAR.get(p["name"], 0) + 1; x += pas * rng.uniform(.55, 1.45); doux = .8 if p["diff"] == "novice" else 1.0
        if tir < .56: bosse(a, t[j], 4.2 + .7 * alea[1], 3.2 + .6 * alea[2], l, (.27 + .05 * alea[3]) * doux, .26 * alea[4], .16 * alea[5], .12); genre["roulis"] += 1      # roulis en travers
        elif tir < .80: bosse(a, t[j], 5.4 + .7 * alea[1], 1.9 + .3 * alea[2], l * .9, (.31 + .05 * alea[3]) * doux, .30 * alea[4], .12 * alea[5], .10); genre["rupture"] += 1      # rupture : se casse d'un coup vers l'aval
        else:      # paquets de neige ramenée, plus petits, par grappes : on les sent, on ne s'envole guère
            for q in range(rng.integers(3, 6)): bosse(a + t[j] * rng.uniform(-6, 6) + w[j] * rng.uniform(-1, 1) * min(5.0, larg * .3), t[j], rng.uniform(1.9, 2.8), rng.uniform(1.6, 2.3), rng.uniform(1.6, 2.7), rng.uniform(.11, .18), rng.uniform(-.4, .4), rng.uniform(-.2, .2), .0)
            genre["paquet"] += 1
print("aspérités :", len(pose), genre, {k: v for k, v in PAR.items() if v > 9})

# ---- 3. rebords
rng = RNG["rebords"]; long = 0.0; nt = 0; deja = np.zeros((0, 2))
for i, p in enumerate(LIGNES):
    if AXES[i] is None or p["diff"] not in ("easy", "intermediate", "advanced", "expert") or not p["name"] or p["name"].startswith(CHEMIN) or p["name"] in SANS[1:]: continue
    s, c, t, pente, f = AXES[i]
    if s[-1] < 90: continue
    ok0 = seul(i, c, t, 34, True) & (not f[0] or s > 45) & (not f[1] or s < s[-1] - 45) & (pente > .05)
    pts = {}
    for k in (-1.0, 1.0):
        w = np.stack([-t[:, 1], t[:, 0]], 1) * k; e = np.full(len(s), 99.0); q = np.zeros_like(c)
        for r in np.arange(3.0, 26.0, .5):      # premier passage du bord en partant de l'axe
            m = c + w * r; n_ = (e > 90) & (bord(m) < 0); e[n_] = r; q[n_] = m[n_]
        pts[k] = (e, q, w)
    for k in (-1.0, 1.0):
        e, q, w = pts[k]; ok = ok0 & (e > 5.0) & (e < 25) & (e + pts[-k][0] > 13); ok &= np.abs(np.gradient(gaussian_filter(e, 2))) < .45
        dehors = [bord(q + w * r) for r in (3.0, 6.0, 10.0)]; ok &= (dehors[0] < -1.5) & (dehors[1] < -3) & (dehors[2] < -3)      # vraiment du hors-piste derrière
        h0, h1, h2 = (lire(G, q + w * r) for r in (-3.0, 3.0, 9.0)); ok &= ((h1 - h0) / 6 < .30) & ((h2 - h1) / 6 < .34) & ((h2 - h1) / 6 > -.72)      # ni contre un talus, ni au-dessus d'un vide
        ok &= libre(q, 2) & (ARB.query(q + w * 1.0)[0] > 2.6) & (ZB.query(q)[0] > 9)
        if len(deja): ok &= cKDTree(deja).query(q)[0] > 14
        vrai = np.convolve(ok, np.ones(5), "same") >= 3; x = 0      # un trou d'un ou deux mètres ne coupe pas
        while x < len(s):
            if not vrai[x]: x += 1; continue
            z = x
            while z < len(s) and vrai[z]: z += 1
            y = x + rng.integers(0, 14)
            while z - y > 34:      # tronçons de 45 à 110 m, séparés par des passages libres
                fin_ = min(z, y + int(rng.uniform(45, 110)))
                if z - fin_ < 20: fin_ = z
                u = np.arange(y, fin_); amp = (.52 + .05 * np.sin(u / 11.0 + y)) * smooth(0, 11, u - y) * smooth(0, 11, fin_ - 1 - u); B = q[u]; T = cKDTree(B)
                x0, z0 = np.floor(B.min(0) - LO).astype(int) - 7; x1, z1 = np.ceil(B.max(0) - LO).astype(int) + 8; zz, xx = np.mgrid[z0:z1, x0:x1]; e_ = sd[z0:z1, x0:x1]; pr = np.abs(e_) < 6; dd, ii = T.query(np.stack([xx[pr] + LO, zz[pr] + LO], 1)); v = e_[pr]
                # côté piste : montée de 4 m qui se redresse ; arête à 0,3 m dehors ; côté poudreuse : flanc de 1,7 m
                g = np.where(v > -.3, np.clip(1 - (v + .3) / 4.2, 0, 1) ** 1.25, np.clip(1 + (v + .3) / 1.7, 0, 1)) * amp[ii] * (dd < 6.5)
                b = out[z0:z1, x0:x1]; b[pr] = np.maximum(b[pr], g); long += fin_ - y; nt += 1; pts.setdefault("faits", []).append(B); y = fin_ + int(rng.uniform(26, 44))
            x = z
    if "faits" in pts: deja = np.vstack([deja] + pts["faits"])      # pas deux rebords l'un sur l'autre quand deux tracés se suivent
print("rebords : %d tronçons, %.1f km" % (nt, long / 1000))

# ---- écriture
del sd, H, G, OU; W_ = PAGE + 2 * EDGE; at = []; pages = []; X = np.zeros((M + 2 * EDGE, M + 2 * EDGE, 2), "u1")      # marge de 2 m tout autour
for a in range(0, M, 512): X[a + EDGE:a + EDGE + 512, EDGE:-EDGE, 0] = np.clip(out[a:a + 512, :M] * (255 / TOP) + .5, 0, 255); X[a + EDGE:a + EDGE + 512, EDGE:-EDGE, 1] = np.clip(zone[a:a + 512, :M] * 255.0, 0, 255)
X[..., 0][X[..., 0] < 2] = 0
for tz in range(M // PAGE):
    for tx in range(M // PAGE):
        a = X[tz * PAGE:tz * PAGE + W_, tx * PAGE:tx * PAGE + W_]
        if a[EDGE:-EDGE + 1, EDGE:-EDGE + 1].any(): at.append((tx, tz)); pages.append(a)
rows = -(-len(at) // COLS); A = np.zeros((rows * W_, COLS * W_, 2), "u1"); assert max(A.shape) <= 8192
for k, a in enumerate(pages): A[k // COLS * W_:, k % COLS * W_:][:W_, :W_] = a
V8 = X[EDGE:-EDGE, EDGE:-EDGE].max(-1); pres = (V8.reshape(1024, 8, 1024, 8).max((1, 3)) > 1).astype("u1"); pres = maximum_filter(pres, 3) * 255
def png(a, mode): b = io.BytesIO(); Image.fromarray(a, mode).save(b, "PNG", optimize=True); return struct.pack("<I", len(b.getvalue())) + b.getvalue()
open(P("moguls.bin"), "wb").write(b"BOS2" + struct.pack("<II", len(at), COLS) + b"".join(struct.pack("<HH", *q) for q in at) + png(A, "LA") + png(pres, "L"))
print("%d pages, planche de %d x %d, fichier de %.1f Mo, relief sur %.0f ha" % (len(at), A.shape[1], A.shape[0], os.path.getsize(P("moguls.bin")) / 1e6, (X[..., 0] > 8).sum() / 1e4))
