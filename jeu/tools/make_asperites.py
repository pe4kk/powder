#!/usr/bin/env python3
"""Petites formes de neige des pistes, ajoutées à la planche des bosses (data/moguls.bin), à lancer après stitch.py et make_parc.py :
  1. champs de bosses, un type par piste (BOSSES) : hautes, longues, serrées, en marches, sauvages… Les bosses d'origine ne disent plus que OÙ il y en a ; Crêtes, Tuffes, Lanches et Refuge : parties raides seulement ;
  2. aspérités : roulis, ruptures et petits paquets de neige, espacés et irréguliers, un petit envol à partir de 50 km/h environ ;
  3. bords : le long de toutes les pistes, une marche de 27 à 57 cm vers la poudreuse, restée plus haute que la neige damée.
Usage : make_asperites.py data/        Relançable sans empiler : les bosses d'origine sont gardées dans tools/bosses_base.bin
(si data/moguls.bin sort de stitch.py, il devient la nouvelle base). Tirage fixe : mêmes données, même résultat.
--seule=Tuffes (ou --seule=Tuffes,Clair Blanc,@-325:-265 : plusieurs pistes, et des points x:z ; ou --seule=bosses : toutes les pistes à bosses) : ne remplace le relief qu'à moins de 44 m de ces pistes, le reste du fichier en place est gardé tel quel (sinon les aspérités de tout le domaine sont retirées au sort).
Seules les vraies bosses ont une « zone » (canal A) ; le reste n'est que du relief, sans l'effet des bosses sur le skieur.
Fichier écrit : « BOS2 », nombre de pages, pages par rangée, place de chaque page (x, z), puis deux PNG précédés de leur taille :
la planche (pages de 64 m + 2 m de marge de chaque côté ; L = hauteur sur 1,6 m, A = zone) et la présence (1024², carrés de 8 m)."""
import io, json, math, os, struct, sys, numpy as np
from PIL import Image
from scipy.ndimage import gaussian_filter, map_coordinates, distance_transform_edt, maximum_filter
from scipy.spatial import cKDTree
D = [a for a in sys.argv[1:] if a[:2] != "--"][-1]; SEULE = next((a[8:] for a in sys.argv if a.startswith("--seule=")), ""); P = lambda f: os.path.join(D, f); BASE = os.path.join(os.path.dirname(os.path.abspath(__file__)), "bosses_base.bin")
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
for p in LIGNES:
    if p["id"] == "1150161332": p["name"] = "Lanches"      # la carte nomme « Dou de l'Homme » ce second tracé du haut de Lanches : une seule et même piste, un seul champ de bosses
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
# Un vrai champ de bosses n'est pas du plat avec des buttes posées dessus : ce sont les skieurs qui creusent, toujours aux mêmes endroits. Tout est donc bosse ou creux :
# rangées en quinconce, sommets larges et ronds, creux étroits qui serpentent sans s'arrêter de bosse en bosse, montée douce côté amont, dos raide et raclé côté aval.
# [hauteur, écart entre rangs, écart en travers, montée/descente (1 : dos rond ; 2 : longue montée puis marche), désordre] en mètres ; désordre : 0 rangées nettes .. 1 sauvage
TYPES = {"classiques": (1.00, 5.4, 5.0, 1.35, .14), "hautes": (1.32, 6.2, 5.5, 1.45, .12), "géantes": (1.52, 8.0, 7.2, 1.45, .15), "longues": (1.15, 7.8, 5.4, 1.40, .12),
         "serrées": (.92, 4.7, 4.2, 1.30, .10), "petites": (.62, 4.5, 4.2, 1.25, .15), "marches": (1.10, 6.8, 5.6, 2.30, .12), "dos ronds": (.80, 6.8, 6.6, 1.10, .18), "sauvages": (1.12, 5.9, 5.4, 1.40, .50),
         "grosses": (1.28, 7.4, 6.4, 1.45, .15)}
BOSSES = {"Bois de l'Ours": ["classiques"], "Rouelles": ["hautes"], "Comborcière": ["longues"], "Clair Blanc": ["petites"], "Fond Blanc": ["serrées"], "Muguet": ["dos ronds"], "Malgovert": ["sauvages"], "Droset": ["longues", "hautes"], "Dou de l'Homme": ["géantes"],
          "Varet": ["serrées", "classiques"], "Robert Blanc": ["hautes", "marches"], "Bosses": ["petites", "classiques", "longues", "hautes"], "Crêtes": ["marches"], "Tuffes": ["grosses"], "Lanches": ["grosses", "hautes"], "Refuge": ["classiques", "hautes"]}      # plusieurs types : l'un après l'autre en descendant
NEUVES = {"Crêtes": (.27, .36), "Tuffes": (.17, .27), "Lanches": (.22, .32), "Refuge": (.26, .37)}      # champs absents de la base : pente où ils commencent, pente où ils sont entiers
rng = RNG["bosses"]; faits = []; cases = {}; saut = cKDTree(np.array([av(k, d) for k in K + S if k["lieu" if "lieu" in k else "x"] not in ("pente", "foret") for d in (-10, 0, 14)])); ligne = LOIN[0][0]
def pres(a, r):      # une bosse déjà posée à moins de r mètres ?
    i, j = int(a[0] // 8), int(a[1] // 8); return any(math.dist(a, o) < r for x in (-1, 0, 1) for z in (-1, 0, 1) for o in cases.get((i + x, j + z), ()))
LIM = 1.18      # une bosse sans voisine s'arrête là (1 : à mi-chemin de la voisine)
D1 = np.full((M + 1, M + 1), LIM, "f2"); D2 = D1.copy(); HA = np.zeros((M + 1, M + 1), "f2")      # distance à la bosse la plus proche, à la suivante, et hauteur de la plus proche
WX, WZ = (gaussian_filter(rng.normal(size=(512, 512)).astype("f4"), 3.2, mode="wrap") * 5.2 for _ in range(2))      # contours vivants : le dessin des creux est tordu d'environ 50 cm
def poser(a, k, nom, tj):
    ht, pl, pt, r, des = TYPES[nom]; q = rng.uniform(1 - .45 * des, 1 + .40 * des); ha = ht * k * rng.uniform(1 - .7 * des - .06, 1.05)
    faits.append(a); cases.setdefault((int(a[0] // 8), int(a[1] // 8)), []).append(a); e = 8.0; g = np.array([lire(G, a + [e, 0])[0] - lire(G, a - [e, 0])[0], lire(G, a + [0, e])[0] - lire(G, a - [0, e])[0]]); f = -g / max(np.hypot(*g), 1e-6) * .6 + tj * .4; f /= np.linalg.norm(f)
    L1, L2, la = .78 * pl * 2 * r / (1 + r) * q, .78 * pl * 2 / (1 + r) * q, .5 * pt * q; sl, dx, dz = carre(a, int(LIM * L1) + 3); zi, xi = np.mgrid[sl[0].start % 512:sl[0].start % 512 + dx.shape[0], sl[1].start % 512:sl[1].start % 512 + dx.shape[1]] % 512
    dx = dx + WX[zi, xi]; dz = dz + WZ[zi, xi]; u = dx * f[0] + dz * f[1]; b = -dx * f[1] + dz * f[0]; u = u + .035 * b * b      # la crête s'enroule vers l'amont : on descend de part et d'autre, dans les creux
    d = np.minimum(np.sqrt((u / np.where(u < 0, L1, L2)) ** 2 + (b / la) ** 2), LIM); o = D1[sl]; m = d < o; D2[sl] = np.where(m, o, np.minimum(D2[sl], np.maximum(d, o))); HA[sl] = np.where(m, ha, HA[sl]); D1[sl] = np.where(m, d, o)
    zone[sl] = np.maximum(zone[sl], k * smooth(0, 1.0, sd[sl]) * np.clip((LIM - d) * 5, 0, 1))
for i, p in enumerate(LIGNES):
    if p["name"] not in BOSSES or AXES[i] is None: continue
    s, c, t, pente, _ = AXES[i]; neuf = NEUVES.get(p["name"]); w = np.stack([-t[:, 1], t[:, 0]], 1); nb = {}; s0 = 4.0; rang = 0; ailleurs = cKDTree(AX[NOMS[AN] != p["name"]])
    if neuf: raide = gaussian_filter(smooth(*neuf, pente), 8)      # par longs passages : le champ entier apparaît et s'efface en douceur
    while s0 < s[-1] - 4:
        l = BOSSES[p["name"]]; nom = l[min(len(l) - 1, int(s0 / s[-1] * len(l)))]; ht, pl, pt, r, des = TYPES[nom]; rang += 1; j0 = int(s0)
        lg, ld = (next((e for e in np.arange(1, 36, .5) if bord(c[j0] + w[j0] * k * e)[0] < 0), 36.0) for k in (-1, 1)); vs = np.arange(-36, 37, 1.0); q = np.clip(np.round(c[j0] + w[j0] * vs[:, None] - LO).astype(int), 0, M); ici = OU[q[:, 1], q[:, 0]]
        rangee = np.arange(-7, 7.1) * pt + (pt / 2 if rang % 2 else 0); rangee = rangee[np.argsort(np.abs(rangee), kind="stable")]
        for n_, v0 in enumerate(np.r_[rangee, ld - .32 * pt, -lg + .32 * pt, np.arange(-lg + .32 * pt, ld - .3 * pt, pt / 4)]):      # la rangée en quinconce, puis une bosse contre chaque bord de piste, puis ce qui serait resté vide
            net = n_ < len(rangee); j = int(np.clip(s0 + rng.uniform(-1, 1) * (.5 + 2.2 * des), 0, len(c) - 1)); a = c[j] + w[j] * (v0 + rng.uniform(-1, 1) * ((.45 + 1.7 * des) if net else .3))
            if np.abs(a - 2048).max() > 4080 or bord(a)[0] < .9: continue
            if neuf: force = raide[j]
            else:      # le champ d'origine, prolongé vers le dehors : rien si le bord a déjà le sien plus loin (passage lisse voulu au milieu)
                dehors = vs * np.sign(v0) >= abs(v0) - .5; dedans = ~dehors & (vs * np.sign(v0) >= abs(v0) - 18); force = smooth(.12, .62, OU[int(round(a[1] - LO)), int(round(a[0] - LO))])
                if ici[dehors].max(initial=0) < .6 or bord(a)[0] < 4.5: force = max(force, smooth(.12, .62, ici[dedans].max(initial=0)) * smooth(13, 22, ailleurs.query(a)[0]) * smooth(10, 40, s0) * smooth(10, 45, s[-1] - s0) * smooth(18, 32, saut.query(a)[0]) * smooth(22, 40, ligne.query(a)[0]))
            k = force * smooth(5, 10, lire(bat, a)[0])
            if neuf: k *= smooth(13, 22, ailleurs.query(a)[0]) * smooth(10, 45, s0) * smooth(10, 55, s[-1] - s0) * smooth(18, 32, saut.query(a)[0]) * smooth(22, 40, ligne.query(a)[0])
            if k < .15 or pres(a, (.66 if net else .74) * min(pl, pt)): continue
            poser(a, k, nom, t[j]); nb[nom] = nb.get(nom, 0) + 1
        s0 += pl
    if nb: print("%-16s %5d m, %s" % (p["name"], s[-1], nb))
rn = rng.normal(size=(512, 512)).astype("f4"); GRUM = gaussian_filter(rn, .8, mode="wrap") * 2.8; TON = gaussian_filter(rn[::-1], 6, mode="wrap") * 21      # neige brassée par les skis ; et des creux plus ou moins profonds d'un endroit à l'autre
for z0 in range(0, M, 512):
    for x0 in range(0, M, 512):
        za, xa = max(0, z0 - 4), max(0, x0 - 4); sl = (slice(za, z0 + 517), slice(xa, x0 + 517)); d1, d2 = D1[sl].astype("f4"), D2[sl].astype("f4")
        if d1.min() >= LIM: continue
        ix = np.ix_(np.arange(za, za + d1.shape[0]) % 512, np.arange(xa, xa + d1.shape[1]) % 512); f = np.clip((d2 - d1) / np.maximum(d2 + d1, 1e-3), 0, 1)      # 0 au fond du creux, 1 au sommet
        g = gaussian_filter(.5 - .5 * np.cos(np.pi * f ** .70), .5, mode="nearest"); h = np.clip(HA[sl] * g * (1 + .07 * np.clip(TON[ix], -2, 2)) + .035 * GRUM[ix] * smooth(0, .25, f) * np.minimum(1, HA[sl] * 2), 0, TOP) * smooth(0, 1.3, sd[sl])
        n_ = (slice(z0, z0 + 513), slice(x0, x0 + 513)); out[n_] = np.maximum(out[n_], h[z0 - za:, x0 - xa:][:513, :513])      # 4 m de marge pour le lissage : pas de couture entre carreaux
print("bosses : %d, plus haute %.2f m ; champs d'origine laissés sans bosses : %.1f %%" % (len(faits), out.max(), 100 * ((OU > .6) & (zone < .05)).sum() / max(1, (OU > .6).sum())))
faits = np.array(faits); TF = cKDTree(faits)      # largeur vraiment couverte, bord à bord, là où le champ est établi
for nom in BOSSES:
    cou = []
    for i, p in enumerate(LIGNES):
        if p["name"] != nom or AXES[i] is None: continue
        s, c, t, _, _ = AXES[i]; w = np.stack([-t[:, 1], t[:, 0]], 1)
        for j in range(20, len(c) - 20, 5):
            q = c[j] + w[j] * np.arange(-35, 35.1, .5)[:, None]; e = bord(q); m = e > .8; m[np.abs(np.arange(-35, 35.1, .5)) > 1 + next((v for v in np.arange(1, 36, .5) if min(bord(c[j] + w[j] * v)[0], bord(c[j] - w[j] * v)[0]) < 0), 36)] = False
            y = np.round(q - LO).astype(int); zo = zone[y[:, 1].clip(0, M), y[:, 0].clip(0, M)] > .3
            if m.any() and zo[m].mean() > .4: cou.append(zo[m].mean())
    if cou: print("  couverture %-16s %3.0f %% de la largeur (au pire %2.0f %%), sur %d m" % (nom, 100 * np.mean(cou), 100 * np.min(cou), 5 * len(cou)))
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

# ---- 3. bords de piste : la dameuse a tassé la piste, la poudreuse d'à côté est restée plus haute. Une marche de neige tout le long, qui varie, puis la poudreuse
# rejoint doucement son relief ; par longs tronçons, la marche est plus haute : on peut sauter dessus, ou s'en servir de tremplin.
rng = RNG["rebords"]
def bruit(pas):      # bruit doux de tout le domaine : tirages tous les « pas » mètres, entre -1 et 1
    k = M // pas + 3; return rng.uniform(-1, 1, (k, k)).astype("f4")
def lire_bruit(a, pas, z, x): return map_coordinates(a, [z / pas, x / pas], order=1)
from scipy.ndimage import label
il, nb_ = label(R <= SEUIL); t_ = np.bincount(il.ravel()) * 4.0; petit = (t_ < 420.0)[il] & (R <= SEUIL); ILOT = distance_transform_edt(~petit) * 2.0      # petit îlot non damé au milieu d'une piste (autour d'un poteau, d'un arbre) : pas de marche, on y verrait un trou
print("îlots écartés :", int((t_[1:] < 420).sum())); del il, petit
GR, MO, PE = bruit(46), bruit(13), bruit(4)
RI = [(cKDTree(np.array([q for l in lifts for q in (l[0], l[-1])])), 20, 34), (cKDTree(fil(parc["axe"])), large - 6, large + 6), (cKDTree(np.array([av(k, d) for k in SUR + [q for q in S if q["lieu"] != "piste"] for d in (-12, 0, 12, 26)])), 7, 15),
      (cKDTree(np.array([[g[k][0], g[k][2]] for g in (c["ghost"] for c in C.values()) for k in (0, -1)])), 12, 24), (cKDTree(np.concatenate([fil(c["pts"]) for c in J("couloirs.json") + W])), 5, 12)]      # gares, snowpark, sauts, départs et arrivées, itinéraires : pas de marche en travers
RA = np.array([[r["x"], r["z"]] for r in J("rampes.json")]); RI.append((cKDTree(RA), 14, 22)); fait = 0; somme = 0.0
for j in range(0, M, 512):
    for i in range(0, M, 512):
        e_ = sd[j:j + 512, i:i + 512]; zz, xx = np.nonzero((e_ > -11.0) & (e_ < 1.6))
        if not len(zz): continue
        z, x = zz + j, xx + i; P_ = np.stack([x + LO, z + LO], 1).astype("f4"); v = e_[zz, xx] + .34 * lire_bruit(MO, 13, z, x) + .22 * lire_bruit(PE, 4, z, x)      # le trait n'est jamais tiré à la règle
        k = smooth(2.0, 8.0, lire(ILOT, P_)) * smooth(3.0, 9.0, lire(bat, P_)) * smooth(60, 90, 4096 - np.abs(P_ - 2048).max(1)); g = lire(G, P_ + [4, 0]) - lire(G, P_ - [4, 0]), lire(G, P_ + [0, 4]) - lire(G, P_ - [0, 4]); k *= 1 - smooth(.62, .85, np.hypot(*g) / 8)      # ni sous les murs, ni dans les pentes de roche
        for t, a, b in RI: d = t.query(P_, distance_upper_bound=b + 1)[0]; k *= smooth(a, b, np.minimum(d, b))
        haut = .34 + .07 * lire_bruit(MO, 13, z, x) + .16 * smooth(.05, .55, lire_bruit(GR, 46, z, x))      # 27 à 57 cm
        h = haut * k * smooth(-.45, .80, -v) * (1 - smooth(3.0, 10.0, -v)) * (1 + .10 * lire_bruit(PE, 4, z, x))
        h *= 1 - np.clip(zone[z, x] * 1.5, 0, 1); b = out[j:j + 512, i:i + 512]; b[zz, xx] = np.maximum(b[zz, xx], h); fait += len(zz); somme += (h > .2).sum()
print("bords : %.0f ha touchés, marche sur %.0f ha" % (fait / 1e4, somme / 1e4))

# ---- écriture
del sd, H, G, OU, D1, D2, HA; W_ = PAGE + 2 * EDGE; at = []; pages = []; X = np.zeros((M + 2 * EDGE, M + 2 * EDGE, 2), "u1")      # marge de 2 m tout autour
for a in range(0, M, 512): X[a + EDGE:a + EDGE + 512, EDGE:-EDGE, 0] = np.clip(out[a:a + 512, :M] * (255 / TOP) + .5, 0, 255); X[a + EDGE:a + EDGE + 512, EDGE:-EDGE, 1] = np.clip(zone[a:a + 512, :M] * 255.0, 0, 255)
if SEULE:
    raw = open(P("moguls.bin"), "rb").read(); n, co = struct.unpack("<II", raw[4:12]); o = 12 + 4 * n; q = np.asarray(Image.open(io.BytesIO(raw[o + 4:o + 4 + struct.unpack("<I", raw[o:o + 4])[0]]))); V = np.zeros_like(X)
    for k in range(n): tx, tz = struct.unpack("<HH", raw[12 + 4 * k:16 + 4 * k]); V[tz * PAGE:tz * PAGE + W_, tx * PAGE:tx * PAGE + W_] = q[k // co * W_:, k % co * W_:][:W_, :W_]
    c = np.concatenate([AXES[i][1] for i, p in enumerate(LIGNES) if (p["name"] in SEULE.split(",") or SEULE == "bosses" and p["name"] in BOSSES) and AXES[i] is not None] + [np.array([[float(v) for v in q[1:].split(":")]]) for q in SEULE.split(",") if q[:1] == "@"]) - LO + EDGE; T_ = cKDTree(c)
    for z0 in range(0, len(X), 512):
        for x0 in range(0, len(X), 512):
            zz, xx = np.mgrid[z0:min(z0 + 512, len(X)), x0:min(x0 + 512, len(X))]
            if T_.query([x0 + 256, z0 + 256])[0] > 410: continue
            w = (1 - smooth(34, 44, T_.query(np.stack([xx, zz], -1).reshape(-1, 2), distance_upper_bound=50)[0].reshape(zz.shape)))[..., None]; o_ = (slice(z0, z0 + 512), slice(x0, x0 + 512)); V[o_] = V[o_] * (1 - w) + X[o_] * w + .5
    X = V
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
