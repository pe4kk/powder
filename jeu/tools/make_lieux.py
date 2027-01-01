#!/usr/bin/env python3
"""Lieux refaits d'après le vrai terrain (IGN LiDAR HD, 1 m) : make_lowpoly_terrain.py avait creusé sous chaque piste un ruban plat de même largeur partout, et l'on ne reconnaissait plus l'endroit.
  Tuffes : piste non damée, ses vraies buttes et ses vrais creux ; Clair Blanc : entrée étroite depuis la bleue ; mini tunnel de Combettes vers Cachette (data/tunnel.json, scripts/tunnel.gd).
Usage : make_lieux.py data [dossier du LiDAR]      Relançable : repart du relief d'avant, gardé dans tools/lieux_base.npz. À lancer après stitch.py, make_itineraires.py et make_parc.py, puis make_asperites.py --seule=…, bake_sun.py, make_map.py, médailles de ces pistes."""
import json, math, os, struct, subprocess, sys, numpy as np
from PIL import Image, ImageDraw
from scipy.ndimage import gaussian_filter as gf, map_coordinates, distance_transform_edt as edt, zoom
from scipy.spatial import cKDTree
D = sys.argv[1]; LID = sys.argv[2] if len(sys.argv) > 2 else "/tmp/lidar"; BASE = os.path.join(os.path.dirname(os.path.abspath(__file__)), "lieux_base.npz"); P = lambda f: os.path.join(D, f); os.makedirs(LID, exist_ok=True)
LO = -2048; J = lambda f: json.load(open(P(f))); ss = lambda a, b, x: (lambda t: t * t * (3 - 2 * t))(np.clip((x - a) / (b - a), 0, 1))
Q = [np.fromfile(P("core_low_%d.f32" % k), "<f4").reshape(-1) for k in range(4)]; n4 = int(len(Q[0]) ** .5); H = np.block([[Q[0].reshape(n4, n4), Q[1].reshape(n4, n4)], [Q[2].reshape(n4, n4), Q[3].reshape(n4, n4)]]).astype("f8")
MI = Image.open(P("core_mask_low.png")).convert("RGBA"); M = np.asarray(MI).copy(); g = np.fromfile(P("groom.f16"), "<f2"); gn = int((len(g) / 2) ** .5); g = g.reshape(gn, gn, 2).copy()
def lidar(x0, z0, w, h):
    f = "%s/%d_%d_%d_%d.bil" % (LID, x0, z0, w, h)
    if not os.path.exists(f): subprocess.run(["curl", "-sf", "-m", "150", "https://data.geopf.fr/wms-r?SERVICE=WMS&VERSION=1.3.0&REQUEST=GetMap&STYLES=&CRS=EPSG:2154&LAYERS=IGNF_LIDAR-HD_MNT_ELEVATION.ELEVATIONGRIDCOVERAGE.LAMB93&BBOX=%d,%d,%d,%d&WIDTH=%d&HEIGHT=%d&FORMAT=image/x-bil;bits=32" % (996300 + x0, 6506100 - z0 - h, 996300 + x0 + w, 6506100 - z0, w, h), "-o", f], check=True)
    return np.fromfile(f, "<f4").reshape(h, w).astype("f8")
F = J("features.json"); pis = {p["id"]: np.array(p["pts"], float) for p in F["pistes"]}
TUN = dict(a=[-332.2, -250.5], b=[-317.0, -281.5], ya=1747.5, yb=1744.2, l=3.0, h=4.0)      # axe du tunnel, portail haut puis bas ; hauteurs recalées plus bas
# nom : rectangle (x, z, côtés), axes, rayon entier, rayon nul, lissage de la neige (m)
CB = [[885, 1991], [868, 1996], [851, 2001], [812, 2004], [786, 2000], [766, 1989], [732, 1973], [702, 1961], [679, 1945], [648, 1926], [626, 1914], [605, 1867], [603, 1850], [594, 1788], [570, 1706], [548, 1671]]
BL = [[862, 1962], [883, 1992], [855, 2026], [827, 2056], [788, 2082], [725, 2119], [694, 2150]]
ZONES = {"Tuffes": ([760, 3420, 940, 1060], [pis["226708644"][1:]] + [np.array(p["pts"], float) for p in F["pistes"] if p["name"] == "Plagnettes" and not p["area"]], 62, 104, 1.5), "Clair Blanc": ([420, 1540, 620, 720], [np.array(CB), np.array(BL)], 28, 46, 1.8),
         "tunnel": ([-460, -420, 280, 340], [np.array([[-346, -196], [-342, -216], [-336, -240], [-324, -266], [-314, -288], [-306, -303], [-296, -312]])], 15, 27, .7)}
def fil(q, pas=2.0): return np.concatenate([np.linspace(a, b, max(2, int(math.dist(a, b) / pas) + 1)) for a, b in zip(q, q[1:])])
base = dict(np.load(BASE)) if os.path.exists(BASE) else {}; neuf = {}; DH = np.zeros_like(H); WT = np.zeros_like(H)
for nom, (r, axes, r0, r1, lis) in ZONES.items():
    i0, j0, w, h = (r[0] - LO) // 2, (r[1] - LO) // 2, r[2] // 2, r[3] // 2; s = (slice(j0, j0 + h), slice(i0, i0 + w)); zz, xx = np.mgrid[0:h, 0:w]; X, Z = r[0] + xx * 2 + 1.0, r[1] + zz * 2 + 1.0
    if nom + "_h" in base: H[s] = base[nom + "_h"]; M[s] = base[nom + "_m"]; g[j0 // 2:(j0 + h) // 2, i0 // 2:(i0 + w) // 2] = base[nom + "_g"]
    neuf[nom + "_h"] = H[s].astype("f4"); neuf[nom + "_m"] = M[s].copy(); neuf[nom + "_g"] = g[j0 // 2:(j0 + h) // 2, i0 // 2:(i0 + w) // 2].copy()
    L = lidar(*r); n = gf(L, lis); creux = np.maximum(n, gf(L, lis * 4) - .35) if nom != "tunnel" else n; n = gf(creux, .8)      # la neige comble les petites ravines
    n = n.reshape(h, 2, w, 2).mean((1, 3)); pts = np.concatenate([fil(a) for a in axes]); d = cKDTree(pts).query(np.stack([X, Z], -1))[0]; W = 1 - ss(r0, r1, d)
    ec = H[s] - n; big = gf(ec, 24); rel = n + (big if nom != "tunnel" else 0); H0 = H[s].copy(); H[s] = H0 * (1 - W) + rel * W; DH[s] += H[s] - H0; WT[s] = np.maximum(WT[s], W)
    print("%-12s changé de %.2f m en moyenne, au plus %.1f m" % (nom, np.abs(H[s] - H0)[W > .5].mean(), np.abs(H[s] - H0).max()))
    R = M[s][..., 0].astype(float); dl = lambda q: cKDTree(fil(np.array(q, float))).query(np.stack([X, Z], -1)); wob = gf(np.random.default_rng(3).standard_normal((h, w)), 6); wob = wob / wob.std() * 1.2
    if nom == "Clair Blanc":      # entrée de 11 m, qui s'ouvre en descendant ; la bleue garde la largeur de son chemin
        q = fil(np.array(CB, float)); dd, k = cKDTree(q).query(np.stack([X, Z], -1)); lg = 5.5 + 8 * ss(20, 120, k * 2.0) + 9 * ss(200, 260, k * 2.0); a = ss(-2, 2, lg + wob - dd); db, kb = dl(BL); b = ss(-2, 2, 8.5 + 9 * ss(34, 14, kb * 2.0) * (X > 868) + 11 * ss(150, 190, kb * 2.0) + .5 * wob - db)
        ici = 1 - ss(30, 40, np.minimum(dd, dl(BL)[0])); ici *= np.where((Z < 1975) & (X > 840), 0, 1); loin = 1 - ss(0, 30, np.hypot(X - 548, Z - 1671) - 18); ici *= 1 - loin; M[s][..., 0] = (R * (1 - ici) + 255 * np.maximum(a, b) * ici).astype("u1")
    if nom == "Tuffes": gg = g[j0 // 2:(j0 + h) // 2, i0 // 2:(i0 + w) // 2]; k = cKDTree(fil(axes[0])).query(np.stack([X, Z], -1))[0][::2, ::2] < 34; gg[..., 1][k] = np.minimum(gg[..., 1][k], .5)      # jamais damée : pas de marques de dameuse
    if nom == "tunnel":
        a, b = np.array(TUN["a"]), np.array(TUN["b"]); t = (b - a) / math.dist(a, b); nn = np.array([-t[1], t[0]]); u = (X - a[0]) * t[0] + (Z - a[1]) * t[1]; v = (X - a[0]) * nn[0] + (Z - a[1]) * nn[1]; long = math.dist(a, b)
        sur = lambda p: float(map_coordinates(L, [[p[1] - r[1] - .5], [p[0] - r[0] - .5]], order=1)[0]); ya, yb = 1747.49, 1744.31      # dans la pente du vrai passage, relevée au LiDAR devant les deux portails
        # tranchées devant les deux portails : fond plat, droit jusqu'au mur ; au-dessus du tunnel, la neige de la piste Cachette
        for sens, o, y in ((-1, a, ya), (1, b, yb)):
            uu = (u if sens < 0 else long - u) ; q = (uu < 2.6) & (uu > -26) ; fond = 1 - ss(4.3, 6.8, np.abs(v)); k = fond * q * (1 - ss(-12, -26, uu)); pied = np.minimum(y, H[s] * 0 + y); H[s] = H[s] * (1 - k) + pied * k
        toit = ya + (yb - ya) * np.clip(u / long, 0, 1) + TUN["h"] + 1.0; dos = ss(2.6, 3.4, u) * ss(2.6, 3.4, long - u) * (1 - ss(6.5, 13, np.abs(v))); pres = (1 - ss(7, 16, np.minimum(u, long - u))); H[s] = np.where(dos > 0, H[s] * (1 - dos) + dos * np.where(H[s] > toit, H[s] * (1 - pres) + toit * pres, toit), H[s])
        c = ss(-2, 2, 4.2 - dl([[-351, -166], [-343, -179], [-341, -200], [-340, -225], a, b, [-308, -301], [-299, -310]])[0]); M[s][..., 0] = np.maximum(R * (1 - ss(-1, 1, 24 - dl([a, b])[0])), 255 * c).astype("u1")
        TUN.update(ya=round(ya, 2), yb=round(yb, 2)); DH[s] = H[s] - H0
        o = np.round(neuf[nom + "_h"].min(), 1); print("   tunnel : %.0f m, portails à %.1f et %.1f" % (long, ya, yb))
np.savez_compressed(BASE, **{**{k: v for k, v in base.items() if k.startswith(("kick", "saut", "cl"))}, **neuf}); json.dump(TUN, open(P("tunnel.json"), "w"))
for k in range(4): j, i = (k // 2) * n4, (k % 2) * n4; H[j:j + n4, i:i + n4].astype("<f4").tofile(P("core_low_%d.f32" % k))
Image.fromarray(M).save(P("core_mask_low.png")); g.astype("<f2").tofile(P("groom.f16"))
at = lambda A, x, z: map_coordinates(A, [(np.atleast_1d(z) - LO) / 2 - .5, (np.atleast_1d(x) - LO) / 2 - .5], order=1)
for f in ("kickers.json", "sauts.json"):      # tremplins et sauts taillés dans l'ancien ruban : ils n'y sont plus
    l = J(f); r = [k for k in l if at(WT, k["x"], k["z"])[0] < .25]; json.dump(r, open(P(f), "w"), separators=(",", ":"), ensure_ascii=False); print(f, len(l) - len(r), "retirés")
# parois voisines : elles suivent le sol (une seule fois : le fichier se souvient)
raw = open(P("cliffs.bin"), "rb").read(); o = 4; out = [raw[:4]]; marque = base.get("cl_dh"); vieux = np.zeros_like(H)
if marque is not None: k = base["cl_ij"]; vieux[k[0], k[1]] = marque
dd = DH - vieux
for _ in range(struct.unpack("<I", raw[:4])[0]):
    n = struct.unpack("<I", raw[o:o + 4])[0]; c = np.frombuffer(raw[o + 4:o + 16], "<f4"); v = np.frombuffer(raw[o + 16:o + 16 + n * 12], "<f4").reshape(-1, 3).copy(); v[:, 1] += at(dd, v[:, 0] + c[0], v[:, 2] + c[2]); out += [raw[o:o + 16], v.astype("<f4").tobytes(), raw[o + 16 + n * 12:o + 16 + n * 24]]; o += 16 + n * 24
open(P("cliffs.bin"), "wb").write(b"".join(out)); k = np.nonzero(np.abs(DH) > .01); b = dict(np.load(BASE)); b["cl_dh"] = DH[k].astype("f4"); b["cl_ij"] = np.array(k, "i2"); np.savez_compressed(BASE, **b)
