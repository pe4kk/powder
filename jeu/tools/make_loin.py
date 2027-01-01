"""Paysage lointain : tout ce qu'on voit au-delà de la zone skiable, tiré du vrai relief et des vraies forêts.
Usage : tools/fetch_loin.sh DOSSIER (environ 800 Mo, une fois), puis python3 tools/make_loin.py DOSSIER data [relief|vue|maille|arbres|images|soleil]…
Écrit data/loin.bin (maille : beaucoup de points sur les crêtes qu'on voit se découper, presque rien derrière), data/loin_arbres.bin (arbres juste au-delà du bord), data/loin_pente.jpg (pentes), data/loin_sol.jpg (R roche, G forêt, B ciel visible),
data/loin_soleil.jpg (ombres des montagnes, une ambiance par couleur) et refait data/mid_low.f32 d'après la maille : maisons et vallées posées sur ce qui est dessiné.
Au bord de la zone skiable, l'altitude reste celle d'avant : core_low, lui, ne change pas. Environ 15 minutes, 5 Go de mémoire."""
import numpy as np, sys, os, zlib
from PIL import Image
from scipy import ndimage as nd, sparse
from scipy.spatial import Delaunay
S, D = sys.argv[1], sys.argv[2]; QUOI = sys.argv[3:] or ["relief", "vue", "maille", "arbres", "images"]
AT, DEMI = 2048., 4096.                      # milieu et demi-côté des images : le premier domaine, sans l'annexe (elles décrivent aussi ce qu'il y a sous elle, cela ne gêne pas)
BX, BZ, BD = 1024., 3072., 5120.             # zone skiable d'aujourd'hui, annexe comprise (tools/annexe.py) : la maille et les arbres commencent à ce bord-là
def bordure(x, z): return np.maximum(abs(x - BX), abs(z - BZ)) - BD
P = lambda n: os.path.join(S, n)
def pas(a, b, x): t = np.clip((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)
def bloc(nom, n): return np.block([[np.fromfile(P(f"{nom}_{j}{i}.bil"), "<f4").reshape(2048, 2048) for i in range(n)] for j in range(n)])
def lit(a, x, z, m, x0): return nd.map_coordinates(a, [(z - x0) / m - .5, (x - x0) / m - .5], order=1, mode="nearest", output="f4")      # a : grille de maille m dont le coin est en (x0, x0)
def reach(x, z): return np.maximum(abs(x - AT), abs(z - AT))
def ensemble():
    """relief de toute la zone skiable, 5120², 2 m"""
    sys.path.insert(0, os.path.dirname(os.path.abspath(__file__))); import annexe; return annexe.relief(D)
def bruit(n, L, graine, octaves=5):
    """bruit de relief n × n, de grain L (points) à L / 2^octaves"""
    r = np.random.default_rng(graine); o = np.zeros((n, n), "f4"); a = 1.
    for k in range(octaves):
        c = int(n / L) + 4; g = r.standard_normal((c, c)).astype("f4"); o += a * nd.zoom(g, (int(np.ceil(n / (c - 3))),) * 2, order=1 if L < 6 else 3)[:n, :n] if L >= 1.5 else 0; a *= .5; L /= 2
    return o
NP, MP, XP = 4096, 5., -8192.                # grille « pres » : 20,48 km autour de la zone skiable, 5 m
NL, ML, XL = 8192, 10., -40960.              # grille « loin » : 81,92 km, 10 m

if "relief" in QUOI:
    # loin : IGN, et Copernicus (data/far_h.f32, 40 m) au-delà de la frontière ; ce relief-là, tout lisse, reçoit des arêtes et des couloirs
    a = bloc("loin_mnt", 4); trou = (a < 5) | (a > 4900); h = nd.zoom(np.fromfile(os.path.join(D, "far_h.f32"), "<f4").reshape(2048, 2048), 4, order=1, grid_mode=True, mode="nearest"); h = nd.gaussian_filter(h, 2.)
    gz, gx = np.gradient(h, ML); raide = pas(.25, .9, np.hypot(gx, gz)); b = 1 - 2 * abs(bruit(NL, 48, 5, 5)); h += (b * 13 * raide).astype("f4"); del gx, gz, raide, b
    w = np.clip(nd.distance_transform_edt(nd.binary_erosion(~trou[::4, ::4], iterations=2)) / 14, 0, 1); w = nd.zoom(w.astype("f4"), 4, order=1); w[trou] = 0; a = np.where(trou, h, a) * w + h * (1 - w); np.save(P("loin.npy"), a.astype("f4")); np.save(P("loin_vrai.npy"), w > .5); del h, w, trou
    p = bloc("pres_mnt", 2); mauvais = p < 5; c = XP + (np.arange(NP) + .5) * MP; x, z = np.meshgrid(c, c); p = np.where(mauvais, lit(a, x, z, ML, XL), p)
    # au bord de la zone skiable : l'altitude d'avant, puis le vrai relief en 420 m
    mid = np.fromfile(P("mid_avant.f32") if os.path.exists(P("mid_avant.f32")) else os.path.join(D, "mid_low.f32"), "<f4").reshape(1024, 1024); mid.tofile(P("mid_avant.f32")); m = lit(mid, x, z, 16., -8192.); r = reach(x, z); k = 1 - pas(DEMI + 10, DEMI + 420, r); p = p + (m - p) * k
    np.save(P("pres.npy"), p.astype("f4")); print("relief", a.min(), a.max(), p.min(), p.max(), flush=True); del a, p, m, r, k, x, z

LO = np.load(P("loin.npy"), mmap_mode="r"); PR = np.load(P("pres.npy"), mmap_mode="r")
def haut(x, z):
    """altitude dessinée au-delà de la zone skiable"""
    o = np.zeros(x.shape, "f4"); m = np.maximum(abs(x - AT), abs(z - AT)); k = pas(9200, 10100, m)
    q = m < 10150; o[q] = lit(PR, x[q], z[q], MP, XP); l = m > 9150; f = lit(LO, x[l], z[l], ML, XL); o[l] = np.where(m[l] < 10150, o[l] * (1 - k[l]) + f * k[l], f)
    return o - 400 * pas(34960, 40960, np.maximum(abs(x), abs(z)))      # bord du monde

if "vue" in QUOI:
    # ce qu'on voit depuis la zone skiable (carré de 512 m par carré de 512 m, et les sommets), et les crêtes qui s'y découpent sur un plan plus lointain ou sur le ciel
    n = 2048; m = 40.; core = ensemble()
    c = XL + (np.arange(n) + .5) * m; x, z = np.meshgrid(c, c); H = haut(x.ravel(), z.ravel()).reshape(n, n); q = bordure(x, z) < 0; H[q] = nd.map_coordinates(core, [(z[q] - BZ + BD) / 2 - .5, (x[q] - BX + BD) / 2 - .5], order=1, mode="nearest")
    x0, z0 = BX - BD, BZ - BD; yeux = [(x0 + 512 * (i + .5), z0 + 512 * (j + .5)) for i in range(20) for j in range(20)]; t = core.reshape(20, 256, 20, 256).transpose(0, 2, 1, 3).reshape(400, -1).argmax(1); yeux += [(x0 + 512 * (k % 20) + 2 * (v % 256), z0 + 512 * (k // 20) + 2 * (v // 256)) for k, v in enumerate(t)]
    r = [60.]
    while r[-1] < 58000: r.append(r[-1] + max(40., r[-1] * .009))
    r = np.array(r, "f4"); az = np.arange(4096) / 4096 * 2 * np.pi; dx, dz = np.sin(az), np.cos(az); vu = np.zeros(n * n, bool); cr = np.zeros(n * n, "f4")
    for ex, ez in yeux:
        px = ex + dx[:, None] * r; pz = ez + dz[:, None] * r; dans = (abs(px) < 40900) & (abs(pz) < 40900); i = np.clip((px - XL) / m, 0, n - 1).astype("i4") + np.clip((pz - XL) / m, 0, n - 1).astype("i4") * n
        eye = float(core[min(5119, int((ez - z0) / 2)), min(5119, int((ex - x0) / 2))]) + 25; an = np.where(dans, (H.ravel()[i] - eye) / r, -9.); hz = np.maximum.accumulate(an, 1); vis = dans.copy(); vis[:, 1:] &= an[:, 1:] > hz[:, :-1] - 15 / r[1:]; vu[i[vis]] = True
        mx = an >= hz; mx[:, :5] = False      # sommet de l'horizon à cet instant ; suivi d'un trou assez long, c'est une crête qui se découpe
        nxt = np.full(an.shape, 1e9, "f4"); last = np.full(4096, 1e9, "f4")
        for k in range(len(r) - 1, -1, -1): nxt[:, k] = last; last = np.where(mx[:, k], r[k], last)
        co = mx & dans & (nxt > r * 1.12 + 250); cr[i[co]] = np.maximum(cr[i[co]], 1)
    vu = nd.binary_dilation(vu.reshape(n, n), iterations=2); cr = nd.maximum_filter(cr.reshape(n, n), 3); np.save(P("vu.npy"), vu); np.save(P("crete.npy"), cr > 0); print("vue : visible %.2f, crêtes %.3f" % (vu.mean(), (cr > 0).mean()), flush=True)

if "maille" in QUOI:
    vu = np.load(P("vu.npy")); cr = np.load(P("crete.npy")); FIN, LEGER = 1., 3.5
    def cand(a, b, m):      # points de relief possibles entre deux distances au bord
        c = np.arange(-40960 + m / 2, 40960, m) if m > 10 else np.arange(XP + 2.5, XP + NP * MP, m); x, z = np.meshgrid(c[abs(c - BX) < BD + b], c[abs(c - BZ) < BD + b]); r = bordure(x, z); k = (r >= a) & (r < b); return np.stack([x[k], z[k]], 1).astype("f8")
    def carte(a, p): i = np.clip((p - XL) / 40, 0, 2047).astype("i4"); return a[i[:, 1], i[:, 0]]
    C = np.concatenate([cand(8, 700, 5.), cand(700, 6000, 10.), cand(6000, 45000, 40.)]); e = cand(6000, 45000, 20.); C = np.concatenate([C, e[carte(cr, e)]]); C = C[np.maximum(abs(C[:, 0]), abs(C[:, 1])) < 40940]
    h = haut(C[:, 0], C[:, 1]).astype("f8"); d = bordure(C[:, 0], C[:, 1]); tol = .0013 * (d + 2200) * np.where(carte(cr, C), 1., np.where(carte(vu, C), 4.5, 25.)); print("points possibles", len(C), flush=True)
    # bord de la zone skiable : le vrai relief tous les 16 m (annexe.py y ramène celui de la zone) ; bord du monde : tous les 5 km
    x0, x1, z0, z1 = BX - BD, BX + BD, BZ - BD, BZ + BD; tx = np.r_[x0, np.arange(x0 + 8, x1, 16.), x1]; tz = np.r_[z0, np.arange(z0 + 8, z1, 16.), z1][1:-1]; B = np.concatenate([np.stack([np.full_like(tz, x0), tz], 1), np.stack([np.full_like(tz, x1), tz], 1), np.stack([tx, np.full_like(tx, z0)], 1), np.stack([tx, np.full_like(tx, z1)], 1)])
    u = np.linspace(-40960, 40960, 17); E = np.array([(a, b) for a in u for b in u if max(abs(a), abs(b)) > 40950]); V = np.concatenate([B, E]); mid = np.fromfile(P("mid_avant.f32"), "<f4").reshape(1024, 1024)
    m = lit(mid, B[:, 0], B[:, 1], 16., -8192.); hB = np.where(reach(B[:, 0], B[:, 1]) < DEMI + 1, m, haut(B[:, 0], B[:, 1])); hV = np.r_[hB, haut(E[:, 0], E[:, 1])].astype("f8"); rg = np.random.default_rng(1); pris = np.zeros(len(C), bool); lots = {}
    def tour(V, hV, tl, part):
        k = np.flatnonzero(~pris) if part >= 1 else rg.choice(len(C), int(len(C) * part), replace=False); T = Delaunay(V); s = np.concatenate([T.find_simplex(C[q]) for q in np.array_split(k, max(1, len(k) // 400000))]); k = k[s >= 0]; s = s[s >= 0]
        X = T.transform[s]; b = np.einsum("ijk,ik->ij", X[:, :2], C[k] - X[:, 2]); I = T.simplices[s]; f = hV[I[:, 0]] * b[:, 0] + hV[I[:, 1]] * b[:, 1] + hV[I[:, 2]] * (1 - b.sum(1)); e = abs(h[k] - f) / (tol[k] * tl)
        o = np.lexsort((-e, s)); s2 = s[o]; pre = np.r_[True, s2[1:] != s2[:-1]]; g = o[pre]; g = g[e[g] > 1]; return k[g], e
    for nom, tl in (("leger", LEGER), ("fin", FIN)):
        for n in range(40):
            part = min(1., .04 * 1.6 ** n) if nom == "leger" else 1.; g, e = tour(V, hV, tl, part); g = g[~pris[g]]
            if len(g) < 150 and part >= 1: break
            # deux points voisins dans deux triangles voisins : le second attendra
            pris[g] = True; V = np.concatenate([V, C[g]]); hV = np.r_[hV, h[g]]
            print(nom, n, "points", len(V), "+%d" % len(g), "au-dessus : %.4f" % (e > 1).mean(), flush=True)
        lots[nom] = len(V)
    np.savez(P("maille.npz"), V=V, h=hV, leger=lots["leger"], fin=lots["fin"], nB=len(B))

def range_tri(I):
    """sommets renumérotés dans l'ordre de première utilisation"""
    I = I.reshape(-1, 3); u, inv = np.unique(I, return_index=True)[0], None; ordre = np.full(I.max() + 1, -1); ordre_l = I.ravel(); _, p = np.unique(ordre_l, return_index=True); p = ordre_l[np.sort(p)]; ordre[p] = np.arange(len(p)); return p, ordre[I]
if "maille" in QUOI or "fichier" in QUOI:
    Z = np.load(P("maille.npz")); V, hV, nB = Z["V"], Z["h"], int(Z["nB"]); O = []; tete = []; SECT = 12
    for nom in ("fin", "leger"):
        n = int(Z[nom]); T = Delaunay(V[:n]); I = T.simplices; a, b, c = (V[I[:, k]] for k in range(3)); s = (b - a)[:, 0] * (c - a)[:, 1] - (b - a)[:, 1] * (c - a)[:, 0]; I = np.where(s[:, None] > 0, I[:, [0, 1, 2]], I[:, [0, 2, 1]])      # face vers le ciel
        g = V[I].mean(1); I = I[bordure(g[:, 0], g[:, 1]) > 0]; g = V[I].mean(1); an = np.arctan2(g[:, 0] - BX, g[:, 1] - BZ); r = bordure(g[:, 0], g[:, 1]); sec = ((an / (2 * np.pi) + .5) * SECT).astype(int) % SECT + SECT * (r > 5000)
        # jupe : le bord descend de 40 m, pour qu'aucune fente ne s'ouvre contre la maille mobile de la zone skiable
        bo = {}; A = np.sort(np.stack([I[:, [0, 1]], I[:, [1, 2]], I[:, [2, 0]]], 1).reshape(-1, 2), 1); A = A[(A < nB).all(1)]; A, k = np.unique(A, axis=0, return_counts=True); A = A[(k == 1)]
        for q in range(2 * SECT):
            J = I[sec == q]; m = V[J].mean(1); o = np.lexsort((np.arctan2(m[:, 0] - BX, m[:, 1] - BZ), (bordure(m[:, 0], m[:, 1]) + BD) // (250 if q < SECT else 600)));      # du plus proche au plus lointain : hors du rendu complet, rien ne trie, et une montagne cachée serait peinte pour rien
            p, J = range_tri(J[o]); v = np.stack([V[p][:, 0], hV[p], V[p][:, 1]], 1).astype("<f4"); v[:, 1] = np.round(v[:, 1] * 10) / 10
            if q < SECT:
                rg_ = np.full(len(V), -1); rg_[p] = np.arange(len(p)); e = A[(rg_[A] >= 0).all(1)]; e = rg_[e]; w = np.unique(e); bas = np.full(len(p), -1); bas[w] = np.arange(len(w)) + len(v); f = v[w].copy(); f[:, 1] -= 40; v = np.concatenate([v, f]); x, y = e[:, 0], e[:, 1]; X, Y = bas[x], bas[y]
                J = np.concatenate([J] + [np.stack(k, 1) for k in ((x, y, X), (y, Y, X), (x, X, y), (y, X, Y))])
            O += [v.tobytes(), J.astype("<i4").tobytes()]; tete += [len(v), len(J)]
        print(nom, "sommets", n, "triangles", len(I), flush=True)
    brut = np.array([2, 2 * SECT] + tete, "<i4").tobytes() + b"".join(O); z = zlib.compress(brut, 9); open(os.path.join(D, "loin.bin"), "wb").write(np.array([len(brut)], "<i4").tobytes() + z); print("loin.bin %.2f Mo" % (len(z) / 1e6))
    # mid_low : la maille fine, relevée tous les 16 m ; le premier rang dans la zone skiable est tel que le bord tombe juste
    from scipy.interpolate import LinearNDInterpolator
    old = np.fromfile(P("mid_avant.f32"), "<f4").reshape(1024, 1024); c = -8192 + (np.arange(1024) + .5) * 16; x, z = np.meshgrid(c, c); k = bordure(x, z) > 0; new = old.copy(); proche = np.maximum(abs(V[:, 0]), abs(V[:, 1])) < 15000
    f = LinearNDInterpolator(V[proche], hV[proche]); new[k] = f(x[k], z[k]); i0, i1, j0 = (int((v + 8192) / 16) for v in (BX - BD, BX + BD, BZ - BD)); e = nd.distance_transform_edt(~k) * 16      # dans la zone : la maille prolongée, puis ce qu'il y avait ; première case (i0…i1-1, j0…)
    b = f(np.full(1024, BX - BD + .01), c); new[j0:, i0] = (2 * b - new[:, i0 - 1])[j0:]; b = f(np.full(1024, BX + BD - .01), c); new[j0:, i1 - 1] = (2 * b - new[:, i1])[j0:]; b = f(c, np.full(1024, BZ - BD + .01)); new[j0, i0:i1] = (2 * b - new[j0 - 1])[i0:i1]; b = f(c, np.full(1024, BZ + BD - .01)); new[-1, i0:i1] = b[i0:i1]      # au sud, la grille finit avec la zone
    assert np.isfinite(new).all(); new.astype("<f4").tofile(os.path.join(D, "mid_low.f32")); print("mid_low : écart moyen avec l'ancien %.1f m, le plus grand %.1f m" % (abs(new - old)[k].mean(), abs(new - old)[k].max()))

def bois_lidar():
    """hauteur des arbres autour de la zone skiable, 5 m : lidar, ou surface moins relief là où il manque ; le lidar prend les toits pour des arbres, on les retire"""
    from PIL import ImageDraw; import json; p = np.load(P("pres.npy")); a = bloc("pres_mnh", 2); b = bloc("pres_mns", 2) - bloc("pres_mnt", 2); a = np.where(a < -1, b, a); a = np.where((a < 1.2) | (a > 55) | (p > 2450), 0, a); a = nd.median_filter(a, 2)
    im = Image.new("L", (NP, NP)); dr = ImageDraw.Draw(im); F = json.load(open(os.path.join(D, "features.json")))
    A = json.load(open(os.path.join(D, "annexe/objets.json")))["features"]
    for q in F["buildings"] + A["buildings"] + F["farBuildings"]: dr.polygon([((x - XP) / MP, (z - XP) / MP) for x, z in q["pts"]], fill=255)
    a[nd.binary_dilation(np.array(im) > 0, iterations=2)] = 0; return a
if "arbres" in QUOI or "images" in QUOI:
    # vrais arbres au-delà du bord, à leur place relevée au lidar : jusqu'à 1 400 m, là où une forêt peinte se verrait ; un par carré de 7 m au plus
    from scipy.interpolate import LinearNDInterpolator
    a = bois_lidar(); a[a > 45] = 0; f = nd.maximum_filter(a, 3); j, i = np.nonzero((a == f) & (a > 5)); x = XP + (i + .5) * MP; z = XP + (j + .5) * MP; r = bordure(x, z); k = (r > 1) & (r < 1400); x, z, a = x[k], z[k], a[j, i][k]; r = np.random.default_rng(4)
    o = np.argsort(-a - r.uniform(0, 6, len(a))); x, z, a = x[o], z[o], a[o]; _, u = np.unique((x // 7).astype("i8") * 100000 + (z // 7).astype("i8"), return_index=True); x, z, a = x[u], z[u], a[u]; x += r.uniform(-2, 2, len(x)); z += r.uniform(-2, 2, len(x))
    Q = np.load(P("maille.npz")); V, hV = Q["V"], Q["h"]; q = bordure(V[:, 0], V[:, 1]) < 2500; y = LinearNDInterpolator(V[q], hV[q])(x, z); c = np.floor(x / 512).astype(int) * 1000 + np.floor(z / 512).astype(int); o = np.argsort(c, kind="stable")
    q = lambda v, u: np.round(v * u) / u; h = q(a, 8); T = np.zeros((len(x), 12), "<f4"); T[:, 0] = T[:, 5] = T[:, 10] = h; T[:, 3] = q(x, 4); T[:, 7] = q(y - .4, 8); T[:, 11] = q(z, 4); T = T[o]; _, n = np.unique(c[o], return_counts=True)      # une matrice 3 × 4 par arbre, telle que la carte graphique la lit
    brut = np.r_[len(n), n].astype("<i4").tobytes() + T.tobytes(); w = zlib.compress(brut, 9); open(os.path.join(D, "loin_arbres.bin"), "wb").write(np.array([len(brut)], "<i4").tobytes() + w); print("arbres", len(T), "%.2f Mo" % (len(w) / 1e6), "hauteur moyenne %.1f" % a.mean(), flush=True)

# --- images : 4096 points de côté, 6 m par point sur la zone skiable et à son bord, puis de plus en plus larges avec la distance (la même formule est dans shaders/loin.gdshaderinc)
G0, GK, NT = 6., .00192, 4096
def vers_m(u): a = abs(u) * NT / 2; n0 = DEMI / G0; return np.sign(u) * np.where(a < n0, a * G0, DEMI + (np.exp(np.minimum((a - n0) * GK, 9)) - 1) * G0 / GK) + AT
def tasse(n, src, m, x0):
    """matrice qui fait la moyenne des points src (maille m, coin x0) sous chacun des n points de l'image"""
    b = (vers_m(np.linspace(-1, 1, n + 1)) - x0) / m; b = np.clip(b, 0, src); L, C, W = [], [], []
    for i in range(n):
        a, c = b[i], b[i + 1]
        if c - a < 1e-6: continue
        if c - a < 1: j0 = min(max((a + c) / 2 - .5, 0), src - 1.001); k = np.array([int(j0), int(j0) + 1]); w = np.array([1 - j0 % 1, j0 % 1])
        else: k = np.arange(int(a), min(int(np.ceil(c)), src)); w = np.minimum(k + 1, c) - np.maximum(k, a); w = w / w.sum()
        L += [i] * len(k); C += k.tolist(); W += w.tolist()
    return sparse.csr_matrix((np.array(W, "f4"), (L, C)), (n, src))
if "images" in QUOI:
    um = vers_m((np.arange(NT) + .5) / NT * 2 - 1); X, Z = np.meshgrid(um, um); KP = 1 - pas(9000, 10000, np.maximum(abs(X - AT), abs(Z - AT)).astype("f4")); TP = tasse(NT, NP, MP, XP); TL = tasse(NT, NL, ML, XL)
    def pose(p, l): return (TP @ (TP @ np.asarray(p, "f4")).T).T * KP + (TL @ (TL @ np.asarray(l, "f4")).T).T * (1 - KP)      # moyenne en hauteur puis en largeur
    def ciel(h, m):
        """part de ciel visible, versants d'en face compris : 1 sur une crête, moins au fond des vallées et des couloirs"""
        o = np.zeros_like(h); n = 10
        for a in range(n):
            t = np.zeros_like(h); s = 1.5
            while s * m < 6000: q = nd.shift(h, (np.cos(a / n * 2 * np.pi) * s, np.sin(a / n * 2 * np.pi) * s), order=0 if s > 8 else 1, mode="nearest"); t = np.maximum(t, (q - h) / (s * m)); s *= 1.75
            o += 1 / (1 + t * t)
        return o / n
    clc = np.array(Image.open(P("LANDCOVER.CLC18.png")).convert("RGB")).astype("i4"); est = lambda *c: abs(clc - np.array(c)).sum(2) < 14      # occupation du sol, 40 m
    france = nd.binary_opening(~est(255, 255, 255), iterations=3); glace = est(166, 230, 204); zoom = lambda a, k: nd.zoom(nd.gaussian_filter(a.astype("f4"), 1.2), k, order=1, grid_mode=True, mode="nearest")
    def sol(h, m, arbres, g, gl, graine, lisse=0):
        """roche (0 à 1) et pentes, d'après la pente, la forme et l'exposition ; arbres : hauteur de la forêt"""
        gz, gx = np.gradient(h, m); pente = np.degrees(np.arctan(np.hypot(gx, gz))); s = 60 / m; creux = nd.gaussian_filter(h, s) - h; creux = np.clip(creux / 14, -1, 1); sud = gz / np.maximum(np.hypot(gx, gz), .05) * -1      # sud : +1 face au sud (z vers le sud)
        n = bruit(len(h), 260 / m, graine, 4); lim = (45. if m < 8 else 41.) + 7 * creux - 3.5 * sud + 2.2 * n + 16 * gl - 2.5 * pas(2300, 3000, h) - 6 * lisse; r = pas(-4, 6, pente - lim)
        ga = np.gradient(np.minimum(nd.gaussian_filter(arbres, .6), 24) * .55, m); return r * (1 - np.clip(g, 0, 1) * .85), gx + np.clip(ga[1], -1.1, 1.1), gz + np.clip(ga[0], -1.1, 1.1)
    # près : hauteur des arbres au lidar (5 m)
    p = np.load(P("pres.npy")); a = bois_lidar(); bois = pas(1.5, 5, a)
    c = np.clip(((XP + (np.arange(NP) + .5) * MP) - XL) / 40, 0, 2047).astype("i4"); gl = nd.gaussian_filter(glace.astype("f4"), 1.5)[np.ix_(c, c)]; r1, gx1, gz1 = sol(p, MP, a, bois, gl, 3); f1 = bois; s1 = zoom(ciel(nd.zoom(p, .5, order=1), 10.), 2); print("près", r1.mean(), f1.mean(), flush=True)
    # loin : surface moins relief (10 m) en France ; ailleurs, la forêt suit l'altitude, la pente et l'exposition
    l = np.load(P("loin.npy")); a = bloc("loin_mns", 4) - bloc("loin_mnt", 4); fr = zoom(france, 4) > .55; gl = zoom(glace, 4); lisse = nd.uniform_filter(abs(np.gradient(a, axis=0)), 7) < .12; a = np.where((a < 2) | (a > 50) | (l > 2400) | (gl > .1) | lisse | ~fr, 0, a); f2 = pas(1.8, 6, a)
    gz, gx = np.gradient(nd.gaussian_filter(l, 6), ML); q = np.hypot(gx, gz); n = bruit(NL, 90, 11, 6); lis = 2020 - 110 * gz / np.maximum(q, .1) * -1 + 130 * n; hors = pas(-90, 90, lis - l) * pas(.22, .42, q + .10 * n) * (1 - pas(1.0, 1.4, q)) * pas(-.9, -.2, n + .8 * pas(1000, 1500, l)); f2 = np.where(fr, f2, hors); a = np.where(fr, a, hors * 14); del gz, gx, q, lis, hors, lisse
    r2, gx2, gz2 = sol(l, ML, a, f2, gl, 5, ~np.load(P("loin_vrai.npy"))); s2 = zoom(ciel(nd.zoom(l, .25, order=1), 40.), 4); print("loin", r2.mean(), f2.mean(), flush=True)
    vu = nd.binary_dilation(np.load(P("vu.npy")), iterations=5); i = np.clip((um - XL) / 40, 0, 2047).astype("i4"); vv = nd.gaussian_filter(vu[np.ix_(i, i)].astype("f4"), 4); vv = np.maximum(vv, 1 - pas(DEMI + 200, DEMI + 500, reach(X, Z)))
    def flou(a): return a * vv + nd.gaussian_filter(a, 14) * (1 - vv)      # ce qu'on ne voit jamais ne pèse rien dans le fichier
    def ecrit(nom, ch, q):
        im = Image.fromarray(np.dstack([np.clip(c * 255 + .5, 0, 255).astype("u1") for c in ch])); t = [int(v) for v in np.clip(np.array(Image.new("L", (8, 8)) and [16, 11, 10, 16, 24, 40, 51, 61, 12, 12, 14, 19, 26, 58, 60, 55, 14, 13, 16, 24, 40, 57, 69, 56, 14, 17, 22, 29, 51, 87, 80, 62, 18, 22, 37, 56, 68, 109, 103, 77, 24, 35, 55, 64, 81, 104, 113, 92, 49, 64, 78, 87, 103, 121, 120, 101, 72, 92, 95, 98, 112, 100, 103, 99]) * q, 1, 255)]
        im.save(os.path.join(D, nom), qtables=[t, t], subsampling=0, optimize=True, progressive=False); print(nom, "%.2f Mo" % (os.path.getsize(os.path.join(D, nom)) / 1e6), flush=True)
    gx = flou(pose(gx1, gx2)); gz = flou(pose(gz1, gz2)); n = np.sqrt(1 + gx * gx + gz * gz); ecrit("loin_pente.jpg", [.5 - gx / n * .5, .5 - gz / n * .5, 0 * n + .5], .5); del gx1, gz1, gx2, gz2, gx, gz, n
    roche = flou(pose(r1, r2)); bois = flou(pose(f1, f2)); clair = flou(pose(s1, s2)); np.save(P("sol_ctl.npy"), np.dstack([roche, bois, clair])[::4, ::4]); ecrit("loin_sol.jpg", [roche, bois, clair], .78); del r1, r2, f1, f2, s1, s2, roche, bois, clair

if "images" in QUOI or "soleil" in QUOI:
    # soleil par-dessus les montagnes ; près du bord, on prolonge l'ombre de la zone skiable (nuages compris), puis elle s'efface
    n = 2048; um = vers_m((np.arange(n) + .5) / n * 2 - 1); X, Z = np.meshgrid(um, um); vu = nd.binary_dilation(np.load(P("vu.npy")), iterations=4); i = np.clip((um - XL) / 40, 0, 2047).astype("i4"); k = vu[np.ix_(i, i)] & (reach(X, Z) > DEMI - 60); x, z = X[k], Z[k]
    core = np.block([[np.fromfile(os.path.join(D, "core_low_%d.f32" % (b * 2 + a)), "<f4").reshape(2048, 2048)[::4, ::4] for a in range(2)] for b in range(2)]); lom = np.asarray(LO)[::3, ::3]
    def alt(x, z): o = haut(np.clip(x, -40900, 40900), np.clip(z, -40900, 40900)); q = reach(x, z) < DEMI - 20; o[q] = lit(core, x[q], z[q], 8., -2048. - 3); return o
    base = alt(x, z) + 3; co = np.array(Image.open(os.path.join(D, "sun_core.png"))).astype("f4") / 255; ch = []; from concurrent.futures import ThreadPoolExecutor
    pas_ = np.maximum(12, reach(x, z) * .0035).astype("f4")
    def un(q):
        az, el = np.radians([(230, 28), (250, 18), (262, 8)][q]); dx, dz, tn = np.sin(az), -np.cos(az), np.tan(el); v = np.ones(x.size, "f4"); t = pas_.copy(); viv = np.arange(x.size)      # mêmes soleils que scripts/mood.gd
        while len(viv):
            tt = t[viv]; h = alt(x[viv] + dx * tt, z[viv] + dz * tt); v[viv] = np.minimum(v[viv], np.clip(.5 + (base[viv] + tn * tt - h) / (tt * .016 + pas_[viv] * .5), 0, 1)); t[viv] = tt + np.maximum(pas_[viv], tt * .05); viv = viv[(v[viv] > 0) & (t[viv] < 30000) & (base[viv] + tn * t[viv] < 4850)]
        o = np.ones((n, n), "f4") * .8; o[k] = v; d = reach(X, Z) - DEMI; j = [np.clip((np.clip(c, -2044, 6140) + 2048) / 4, 0, 2047).astype("i4") for c in (X, Z)]; w = 1 - pas(0, 650, d); return o * (1 - w) + co[j[1], j[0], q] * w
    with ThreadPoolExecutor(3) as ex: ch = list(ex.map(un, range(3)))
    v3 = nd.gaussian_filter(k.astype("f4"), 2); ch = [c * v3 + nd.gaussian_filter(c, 8) * (1 - v3) for c in ch]; Image.fromarray(np.dstack([(c * 255).astype("u1") for c in ch])).save(os.path.join(D, "loin_soleil.jpg"), quality=86, subsampling=0, optimize=True); print("soleil", [round(float(c[k].mean()), 2) for c in ch], os.path.getsize(os.path.join(D, "loin_soleil.jpg")) / 1e6)
