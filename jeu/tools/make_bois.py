"""Forêt aussi serrée qu'aux Arcs : ajoute aux sapins de forest.f32 ceux que le relevé laser de l'IGN montre et qui manquent (LiDAR HD, hauteur des arbres au mètre, licence ouverte).
Usage : python make_bois.py data/ CACHE  -> data/bois.f32 (x, z, hauteur) ; forest.f32 n'est jamais modifié, l'outil est donc relançable (après make_glades, make_itineraires, place_rocks, ou si pistes et remontées changent)
Rien sur une piste ni à son bord, dans un couloir, un itinéraire, sous une remontée, dans un saut, contre un bâtiment ou un rocher : ce qu'on skiait ouvert le reste."""
import numpy as np, json, os, re, sys, subprocess
from PIL import Image
from scipy.ndimage import median_filter, gaussian_filter, maximum_filter, distance_transform_edt
from scipy.spatial import cKDTree
d, cache = sys.argv[1], sys.argv[2]; P = lambda n: os.path.join(d, n); os.makedirs(cache, exist_ok=True); rng = np.random.default_rng(31)
X0, Z0, N = -4096, -2048, 10240      # annexe (Peisey) comprise
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__))); import annexe
CIMES, PLEIN = [float(v) for v in (sys.argv[3] if len(sys.argv) > 3 else "5.2,6.0").split(",")]; SORTIE = sys.argv[4] if len(sys.argv) > 4 else P("bois.f32"); PAS = 4.6; URL = "https://data.geopf.fr/wms-r/wms?SERVICE=WMS&VERSION=1.3.0&REQUEST=GetMap&LAYERS=IGNF_LIDAR-HD_MNH_ELEVATION.ELEVATIONGRIDCOVERAGE.LAMB93&STYLES=&CRS=EPSG:2154&BBOX=%d,%d,%d,%d&WIDTH=2048&HEIGHT=2048&FORMAT=image/geotiff"
H = np.zeros((N, N), "f4")
for i in range(5):
    for j in range(5):
        x, z = X0 + i * 2048, Z0 + j * 2048; f = os.path.join(cache, "m_%d_%d.tif" % (x, z)); e, n = 996300 + x, 6506100 - z
        if not os.path.exists(f): subprocess.run(["curl", "-sSf", "-m", "180", "-o", f, URL % (e, n - 2048, e + 2048, n)], check=True)
        H[j * 2048:j * 2048 + 2048, i * 2048:i * 2048 + 2048] = np.array(Image.open(f))
H[(H < 0) | (H > 48)] = 0; H = median_filter(H, 3)
m = annexe.image(d, "core_mask_low"); k = N // m.shape[0]; loin = lambda c, s: np.kron(distance_transform_edt(c < s) * k, np.ones((k, k), "f4"))
libre = (loin(m[..., 0], 24) > 5.5) & (loin(m[..., 3], 20) > 12)
A = json.load(open(P("annexe/objets.json"))); F = json.load(open(P("features.json"))); L = []
def lit(n):
    """liste du jeu et ce que l'annexe y ajoute (Annexe.json)"""
    return json.load(open(P(n + ".json"))) + A.get(n, [])
def flot(n, k):
    """Annexe.floats"""
    a = np.fromfile(P(n), "<f4").reshape(-1, k); return np.concatenate([a[(a[:, 0] >= -1820) & (a[:, 1] < 5720)], np.fromfile(P("annexe/" + n), "<f4").reshape(-1, k)])
def ligne(pts, w):
    for a, b in zip(pts, pts[1:]):
        a, b = np.array(a[:2], float), np.array(b[:2], float); n = max(2, int(np.hypot(*(b - a)) / 2)); q = np.linspace(a, b, n); L.append(np.column_stack([q, np.full(n, w)]))
for n in ("couloirs", "itineraires"):
    for q in lit(n): ligne(q["pts"], 7.5)
for q in F["lifts"] + F["funiculars"] + A["features"]["lifts"] + A["features"]["funiculars"]: ligne(q["pts"], 9.)
for n in ("sauts", "kickers"):
    for q in lit(n): ligne([[q["x"] - np.sin(q["yaw"]) * 25, q["z"] - np.cos(q["yaw"]) * 25], [q["x"] + np.sin(q["yaw"]) * 45, q["z"] + np.cos(q["yaw"]) * 45]], 11.)
for l in open(P("../scripts/map_view.gd")):      # les grands sauts montrés sur le plan (GRANDS) : élan, vol et réception
    if l.startswith('\t{"n": '):
        v = lambda t: [[float(a), float(b)] for a, b in re.findall(r"Vector2\((-?[\d.]+), (-?[\d.]+)\)", t)]; at, vol = v(l.split('"flow"')[0]); u = np.subtract(vol, at) / np.hypot(*np.subtract(vol, at)); ligne(v(l.split('"de"')[1]) + [at, vol, list(np.array(vol) + u * 90)], 14.)
ligne([[154, -1345], [128, -1376], [121, -1404], [112, -1440]], 5.5)      # « Forêt dense » du test de fluidité (Bench.PLACES) : son skieur doit y passer à tous les coups, sinon la mesure est fausse
L = np.concatenate(L); voies = [(cKDTree(L[L[:, 2] == w, :2]), w) for w in np.unique(L[:, 2])]
T = np.concatenate([flot("forest.f32", 3), flot("groves.f32", 3)]); R = flot("rocks.f32", 6); R = R[R[:, 2] > .5]; kr = cKDTree(R[:, :2])
S = gaussian_filter(H, .8); j, i = np.nonzero((S == maximum_filter(S, 5)) & (H > 4.5)); pk = np.column_stack([i + .5 + X0, j + .5 + Z0, H[j, i]])      # les vraies cimes
g = np.mgrid[0:int(N / PAS), 0:int(N / PAS)].reshape(2, -1).T[:, ::-1] * PAS + rng.uniform(0, PAS, (int(N / PAS) ** 2, 2)); gi = np.minimum(g.astype(int), N - 1); hh = H[gi[:, 1], gi[:, 0]]; c = hh > 7; u = rng.random(c.sum())
plein = np.column_stack([g[c] + [X0, Z0], hh[c] * np.where(u > .22, rng.uniform(.78, 1.0, c.sum()), rng.uniform(.22, .55, c.sum()))])      # sous une même couronne, le laser confond plusieurs troncs : on complète, avec quelques jeunes
ok = lambda q: libre[np.clip((q[:, 1] - Z0).astype(int), 0, N - 1), np.clip((q[:, 0] - X0).astype(int), 0, N - 1)] & np.all([kd.query(q[:, :2])[0] > w for kd, w in voies], 0) & (kr.query(q[:, :2])[0] > R[kr.query(q[:, :2])[1], 2] + 1.2)
def passages(ecart, tours=3):
    """lignes ouvertes dans les bois serrés, comme celles que les skieurs y trouvent : elles suivent la pente en serpentant, contournent les arbres de forest.f32 (qui restent tous), et continuent jusqu'à la sortie du bois"""
    Y = gaussian_filter(annexe.relief(d), 5); gz, gx = np.gradient(Y, 2.); c8 = (H > 7).reshape(N // 32, 32, N // 32, 32).mean((1, 3)); kt = cKDTree(T[:, :2]); r = np.random.default_rng(8); V = []; case = {}
    at = lambda M, x, z, k: M[min(max(int((z - Z0) / k), 0), M.shape[0] - 1), min(max(int((x - X0) / k), 0), M.shape[1] - 1)]
    pres = lambda x, z, e: any((x - a) ** 2 + (z - b) ** 2 < e * e for i in (-1, 0, 1) for j in (-1, 0, 1) for a, b in case.get((int(x // ecart) + i, int(z // ecart) + j), ()))
    G = np.argwhere(c8 > .5); G = np.concatenate([G + r.random((len(G), 2)) for _ in range(tours)]) * 32; G = G[:, ::-1] + [X0, Z0]; G = G[np.argsort(-np.array([at(Y, *q, 2) for q in G]))]      # du haut vers le bas
    for x, z in G:
        if pres(x, z, ecart): continue
        L, phi, cap, dehors = [(x, z)], r.uniform(0, 6.28), None, 0
        for s in range(400):
            a, b = -at(gx, x, z, 2), -at(gz, x, z, 2)
            if np.hypot(a, b) < .1: break
            veut = np.arctan2(b, a) + .42 * np.sin(s * 4 / 9. + phi); o = np.arange(-5, 6) * .16; c = veut + o; g = np.stack([x + np.outer((4, 8, 12), np.cos(c)), z + np.outer((4, 8, 12), np.sin(c))], -1)
            note = np.abs(o) * .8 + (np.clip(3.6 - kt.query(g)[0], 0, None) * np.array([1.6, 1.1, .6])[:, None]).sum(0) + (0 if cap is None else np.abs(np.angle(np.exp(1j * (c - cap)))) * .9); cap = c[np.argmin(note)]; x += 4 * np.cos(cap); z += 4 * np.sin(cap); L.append((x, z))
            dehors = dehors + 1 if at(c8, x, z, 32) < .3 else 0
            if dehors > 8 or pres(x, z, 9) or not (X0 + 20 < x < X0 + N - 20 and Z0 + 20 < z < Z0 + N - 20): break
        if len(L) < 15: continue
        for q in L: case.setdefault((int(q[0] // ecart), int(q[1] // ecart)), []).append(q)
        V.append(np.array(L))
    return V
def garde(q, pris, e):
    """retire ce qui est à moins de e mètres d'un arbre déjà là, puis entre eux, les plus hauts d'abord"""
    q = q[ok(q)]; q = q[cKDTree(pris[:, :2]).query(q[:, :2])[0] > e]; q = q[np.argsort(-q[:, 2])]; v = cKDTree(q[:, :2]).query_pairs(e, output_type="ndarray"); sup = np.zeros(len(q), bool); vois = {}
    for a, b in v: vois.setdefault(a, []).append(b)
    for a in range(len(q)):
        if not sup[a]: sup[vois.get(a, [])] = True
    return q[~sup]
OUVRE = [float(v) for v in (sys.argv[5] if len(sys.argv) > 5 else "22,3.3").split(",")]; V = passages(OUVRE[0]); print(len(V), "passages,", int(sum(len(v) for v in V) * 4 / 1000), "km"); v = np.concatenate([q for v in V for q in (v, (v[1:] + v[:-1]) / 2)]); voies.append((cKDTree(v), OUVRE[1]))
if len(sys.argv) > 6: json.dump([v.round(1).tolist() for v in V], open(sys.argv[6], "w"))
a = garde(pk, T, CIMES); b = garde(plein, np.concatenate([T, a]), PLEIN); B = np.concatenate([a, b]); B[:, 2] *= .87      # même échelle que forest.f32, dont les cimes sont rabotées (grandit() dans forest.gd)
np.concatenate([[[len(a), 0, 0]], B]).astype("<f4").tofile(SORTIE);      # première ligne : nombre de cimes relevées, qui viennent avant les arbres de complément
tout = np.concatenate([T, B]); dense = maximum_filter(H, 1) > 7; print(len(T), "déjà là +", len(a), "cimes +", len(b), "complément =", len(tout))
q = tout[:, :2] - [X0, Z0]; n = 64; c = np.histogram2d(q[:, 1], q[:, 0], bins=N // n, range=[[0, N], [0, N]])[0] / n / n * 1e4; cov = (H > 7).reshape(N // n, n, N // n, n).mean((1, 3)); print("pleine forêt : %.0f arbres/ha (médiane %.0f)" % (c[cov > .7].mean(), np.median(c[cov > .7])))
