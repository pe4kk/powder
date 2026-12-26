#!/usr/bin/env python3
"""bake_heures.py data [core] [mid] [far] [loin] : ombres des montagnes pour les autres heures (matin, midi ; la lune prend la place du soleil de grand bleu). À relancer après bake_sun.py
ou make_loin.py, puis : godot --headless --path . -s tools/pack_heures.gd
Le jeu ne garde en mémoire qu'un jeu d'ombres à la fois et change son contenu en route (Mood.ombres) : le matin (R matin, G midi), l'après-midi (R grand bleu, G midi), le soir (images d'origine).
Deux jeux voisins ont une heure en commun, à la même place : on passe de l'un à l'autre à cette heure-là sans que rien ne bouge. Sortie provisoire : /tmp/heures/NOM_{matin,jour}.png"""
import sys, os, time, numpy as np
from PIL import Image
from concurrent.futures import ThreadPoolExecutor
D = sys.argv[1]; QUOI = sys.argv[2:] or ["core", "mid", "far", "loin"]; T = "/tmp/heures"; os.makedirs(T, exist_ok=True)
exec(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "bake_sun.py"), encoding="utf8").read().split("pick()\nif len")[0])      # mêmes formules, même terrain
OFF = (3198.353226594705, 5580.434620263853)      # nuages : résultat de pick(), à reprendre de bake_sun.py s'il change
HEURES = [(125, 25), (166, 40)]      # matin, midi : les mêmes que dans scripts/mood.gd
def par(f, x, z, n=16):      # par tranches, sur quatre cœurs
    with ThreadPoolExecutor(4) as ex: return np.concatenate(list(ex.map(lambda i: f(x[i], z[i]), np.array_split(np.arange(x.size), n))))
def pose(nom, bleu, matin, midi):
    for q, r in (("matin", matin), ("jour", bleu)): Image.fromarray(np.dstack([r, midi, np.zeros_like(midi)])).save(f"{T}/{nom}_{q}.png")
    print(nom, "moyennes : matin %.2f midi %.2f grand bleu %.2f, %d s" % (matin.mean() / 255, midi.mean() / 255, bleu.mean() / 255, time.time() - t0), flush=True)
t0 = time.time()
for lv, n, half, first, reach_, soft in (("core", 2048, 4096., 6., 14000., .03), ("mid", 1024, 8192., 20., 20000., .03), ("far", 1024, 40960., 90., 40000., .03)):
    if lv not in QUOI: continue
    c = (np.arange(n) + .5) / n * 2 * half - half + (AT if lv == "core" else 0); x, z = [a.ravel() for a in np.meshgrid(c, c)]; o = []
    for sn in HEURES:
        def f(x, z): v = relief(x, z, height(x, z) + first * .12, sn, first, reach_, soft); return v if lv == "far" else light(x, z, v)
        o.append((par(f, x, z).reshape(n, n) * 255).astype("u1"))
    pose("sun_" + lv, np.asarray(Image.open(f"{D}/sun_{lv}.png"))[..., 0], *o)
if "loin" in QUOI:      # comme dans make_loin.py, sur le relief livré avec le jeu (mid et far) : ses données de départ, 800 Mo, ne sont pas gardées
    from scipy import ndimage as nd
    DEMI, NT, G0, GK = 4096., 4096, 6., .00192; n = 2048
    def vers_m(u): a = abs(u) * NT / 2; n0 = DEMI / G0; return np.sign(u) * np.where(a < n0, a * G0, DEMI + (np.exp(np.minimum((a - n0) * GK, 9)) - 1) * G0 / GK) + AT
    um = vers_m((np.arange(n) + .5) / n * 2 - 1); X, Z = np.meshgrid(um, um); k = (reach(X, Z) > DEMI - 60) & (np.maximum(abs(X), abs(Z)) < 40500); x, z = X[k], Z[k]; d = reach(X, Z) - DEMI; w = np.clip(d / 650, 0, 1); w = 1 - w * w * (3 - 2 * w)
    j = [np.clip((np.clip(c, -2044, 6140) + 2048) / 4, 0, 2047).astype("i4") for c in (X, Z)]; v3 = nd.gaussian_filter(k.astype("f4"), 2); o = []; hs = np.zeros(1)
    for q, sn in enumerate(HEURES):
        dx, dz, tn = np.sin(np.radians(sn[0])), -np.cos(np.radians(sn[0])), np.tan(np.radians(sn[1]))
        def f(x, z):
            b = height(np.clip(x, -40900, 40900), np.clip(z, -40900, 40900)) + 3; p = np.maximum(12, reach(x, z) * .0035).astype("f4"); v = np.ones(x.size, "f4"); t = p.copy(); viv = np.arange(x.size)
            while len(viv):
                tt = t[viv]; h = height(np.clip(x[viv] + dx * tt, -40900, 40900), np.clip(z[viv] + dz * tt, -40900, 40900)); v[viv] = np.minimum(v[viv], np.clip(.5 + (b[viv] + tn * tt - h) / (tt * .016 + p[viv] * .5), 0, 1))
                t[viv] = tt + np.maximum(p[viv], tt * .05); viv = viv[(v[viv] > 0) & (t[viv] < 30000) & (b[viv] + tn * t[viv] < 4850)]
            return v
        a = np.ones((n, n), "f4") * .8; a[k] = par(f, x, z); co = np.asarray(Image.open(f"{T}/sun_core_matin.png"))[..., q].astype("f4") / 255; a = a * (1 - w) + co[j[1], j[0]] * w; a = a * v3 + nd.gaussian_filter(a, 8) * (1 - v3); o.append((a * 255).astype("u1"))
    pose("loin_soleil", np.asarray(Image.open(f"{D}/loin_soleil.jpg"))[..., 0], *o)
