#!/usr/bin/env python3
"""Des couloirs où l'on peut descendre à travers les barres rocheuses : make_couloirs.py data HAUT.f32   -> change des rochers de data/rocks.f32 et data/annexe/rocks.f32
(demandé le 2027-01-01 : « qu'on puisse quand même skier un peu entre, et descendre de la pointe, même si c'est très dur »)

Là où les rochers sont serrés, on cherche tous les 35 m environ la ligne de descente qui en gêne le moins, et l'on rapetisse, ou l'on retire, seulement ceux qui la bouchent : il reste LIBRE mètres de neige. HAUT.f32 : tools/haut.gd. Compte les deux sortes de rochers, ceux de tout le monde et ceux d'Ultra (make_scans.py).
Relançable : une ligne déjà ouverte est reprise telle quelle. À lancer après place_rocks.py et degage_pistes.py, puis make_ombrage.py."""
import sys, os, heapq, json
import numpy as np
from scipy.ndimage import map_coordinates, distance_transform_edt, uniform_filter
from multiprocessing import Pool
D, HAUT = sys.argv[1:3]; P = lambda f: os.path.join(D, f); N, PAS, X0, Z0 = 5120, 2.0, -4096.0, -2048.0
LIBRE, ECART, TUILE, BORD = 4.4, 42.0, 512, 120       # largeur de neige, distance entre deux couloirs, tuile et marge en cases
H = np.fromfile(HAUT, "<f4").reshape(N, N); LO = np.array([-1.76, -1.04, -1.76])
def haut(x, z): return map_coordinates(H, [(np.atleast_1d(z) - Z0) / PAS - .5, (np.atleast_1d(x) - X0) / PAS - .5], order=1, mode="nearest")
SOMMETS = [(l["x"], l["z"]) for l in json.load(open(P("monde.json")))["lieux"] if l["k"] == "sommet"]
V = [[(np.fromfile(P(f), "<f2").reshape(4, a, b, a).astype("f4"), p) for f, a, b, p in ((u, 56, 47, .064), (g, 81, 67, .044))] for u, g in (("roches_sdf.f16", "roches_grands.f16"), ("scans_sdf.f16", "scans_grands.f16"))]
def emprise(r, pas=1.0):
    """cases d'un mètre que ce rocher occupe à hauteur de skieur (même pose que rocks.gd)"""
    x, z, ra, cap, bas, k = map(float, r); e = 4.0; n = np.array([haut(x - e, z)[0] - haut(x + e, z)[0], 2 * e, haut(x, z - e)[0] - haut(x, z + e)[0]]); n /= np.linalg.norm(n)
    up = n * .45 + np.array([0, .55, 0]); up /= np.linalg.norm(up); ax = np.cross(up, [np.sin(cap), 0, np.cos(cap)]); ax /= np.linalg.norm(ax); c, s = np.cos(bas), np.sin(bas); B = np.stack([ax, up, np.cross(ax, up)], 1) @ np.array([[1, 0, 0], [0, c, -s], [0, s, c]])
    t = np.clip((n[1] - .62) / .28, 0, 1); y = haut(x, z)[0] - ra * (.12 + .42 * (1 - t * t * (3 - 2 * t))); g = np.arange(-np.ceil(ra * 1.5), np.ceil(ra * 1.5) + 1) * pas; X, Z = np.meshgrid(np.floor(x) + g + .5, np.floor(z) + g + .5); Y = haut(X.ravel(), Z.ravel()).reshape(X.shape); o = np.zeros(X.shape, bool)
    for v in V:
        v, p = v[1 if ra > 3.2 else 0]
        for h in (.4, 1.1): q = np.stack([X - x, Y + h - y, Z - z], -1) @ B / ra; o |= map_coordinates(v[int(k)], [(q[..., i] - LO[i]) / p for i in range(3)], order=1, mode="constant", cval=1) < 0
    return X[o], Z[o]
def tuile(a):
    i0, j0, R, num = a; n = TUILE + 2 * BORD; x0, z0 = X0 + (j0 - BORD) * PAS, Z0 + (i0 - BORD) * PAS; occ = np.zeros((n, n), np.int16); qui = []; petit = {}
    def cases(r): x, z = emprise(r); c = np.unique(np.stack([(z - z0) // PAS, (x - x0) // PAS], 1).astype(int), axis=0); return c[(c >= 0).all(1) & (c < n).all(1)]
    for r in R:
        c = cases(r); qui.append(c); occ[c[:, 0], c[:, 1]] += 1
    ii, jj = np.meshgrid(np.arange(n), np.arange(n), indexing="ij"); Y = haut(x0 + (jj.ravel() + .5) * PAS, z0 + (ii.ravel() + .5) * PAS).reshape(n, n); dense = uniform_filter((occ > 0).astype("f4"), 21) > .10; rng = np.random.default_rng(i0 * 7919 + j0); vire = set(); m = int(ECART / PAS); lignes = []
    G = [(i + rng.integers(m), j + rng.integers(m)) for i in range(BORD, BORD + TUILE, m) for j in range(BORD, BORD + TUILE, m)]; vu = np.zeros((n, n), bool); r2 = LIBRE / 2
    G = [(min(i, n - 2), min(j, n - 2)) for i, j in G]
    def boite(p, m=200): return max(0, p[0] - m), min(n, p[0] + m), max(0, p[1] - m), min(n, p[1] + m)
    def voie(dep, sens, but=0):
        """ligne la moins bouchée, toujours vers le bas (ou le haut), jusqu'à sortir de la barre ; but : depuis un sommet, jusqu'à tant de mètres plus bas"""
        a0, a1, b0, b1 = boite(dep); d = np.full((n, n), 9.0, "f4"); d[a0:a1, b0:b1] = distance_transform_edt(occ[a0:a1, b0:b1] == 0) * PAS - 1.0; prix = 1 + 25 * (d < .1) + 5 * (d < r2); dist = {dep: 0.0}; pr = {}; t = [(0.0, dep)]
        while t:
            c, (i, j) = heapq.heappop(t)
            if c > dist[i, j]: continue
            if (Y[dep] - Y[i, j] > but if but else not dense[i, j]) or not (a0 + 2 < i < a1 - 3 and b0 + 2 < j < b1 - 3) or len(dist) > 25000:
                ch = [(i, j)]
                while ch[-1] in pr: ch.append(pr[ch[-1]])
                return ch
            for di in (-1, 0, 1):
                for dj in (-1, 0, 1):
                    q = (i + di, j + dj)
                    if (di or dj) and (Y[q] - Y[i, j]) * sens > (-.25 if but else -.05):
                        e = c + np.hypot(di, dj) * prix[q]
                        if e < dist.get(q, 1e9): dist[q] = e; pr[q] = (i, j); heapq.heappush(t, (e, q))
        return []
    S = [(int((z - z0) // PAS), int((x - x0) // PAS)) for x, z in SOMMETS]; S = [s for s in S if BORD <= s[0] < BORD + TUILE and BORD <= s[1] < BORD + TUILE]      # d'abord une descente depuis chaque sommet
    for s in S + G:
        if s in S: b, h = voie(s, -1, 150), [s]
        elif not dense[s] or vu[max(0, s[0] - m // 2):s[0] + m // 2 + 1, max(0, s[1] - m // 2):s[1] + m // 2 + 1].any(): continue
        else: b, h = voie(s, -1), voie(s, 1)
        ch = np.array(b + h)
        if not len(b) or not len(h): continue
        vu[ch[:, 0], ch[:, 1]] = True; lignes.append(len(ch)); a0, a1, b0, b1 = boite(s); pres = np.zeros((n, n), bool); pres[a0:a1, b0:b1] = distance_transform_edt(~vu[a0:a1, b0:b1]) * PAS < r2 + .5
        for k, c in enumerate(qui):
            if k not in vire and len(c) and pres[c[:, 0], c[:, 1]].any():
                occ[c[:, 0], c[:, 1]] -= 1
                for f in (.72, .5, .34, 0):      # un plus petit, s'il laisse le passage
                    r = R[k].copy(); r[2] *= f
                    if r[2] < .8: vire.add(k); break
                    c = cases(r)
                    if not len(c) or not pres[c[:, 0], c[:, 1]].any(): R[k] = r; qui[k] = c; petit[k] = r[2]; occ[c[:, 0], c[:, 1]] += 1; break
    return [num[k] for k in vire], {num[k]: v for k, v in petit.items() if k not in vire}, len(lignes)
if __name__ == "__main__":
    F = [P("rocks.f32"), P("annexe/rocks.f32")]; L = [np.fromfile(f, "<f4").reshape(-1, 6) for f in F]; R = np.concatenate(L); print(len(R), "rochers"); gros = np.flatnonzero(R[:, 2] > .5); T = []
    zone = [float(v) for v in sys.argv[3].split(",")] if len(sys.argv) > 3 else None      # x,z : une seule tuile, pour essayer
    for i in range(0, N, TUILE):
        for j in range(0, N, TUILE):
            x0, z0 = X0 + j * PAS, Z0 + i * PAS; b = (BORD - 5) * PAS
            if zone and not (x0 <= zone[0] < x0 + TUILE * PAS and z0 <= zone[1] < z0 + TUILE * PAS): continue
            k = gros[(R[gros, 0] > x0 - b) & (R[gros, 0] < x0 + TUILE * PAS + b) & (R[gros, 1] > z0 - b) & (R[gros, 1] < z0 + TUILE * PAS + b)]
            if len(k): T.append((i, j, R[k], k))
    T.sort(key=lambda t: -len(t[3])); ote = np.zeros(len(R), bool); nl = np_ = 0
    with Pool(4) as p:
        for v, q, l in p.imap_unordered(tuile, T):
            ote[v] = True; nl += l; np_ += len(q)
            for k, r in q.items(): R[k, 2] = min(R[k, 2], r)
    print(nl, "couloirs ;", np_, "rochers rapetissés,", ote.sum(), "rochers retirés, dont", (ote & (R[:, 2] > 3.2)).sum(), "gros sur", (R[:, 2] > 3.2).sum()); a = len(L[0]); R[:a][~ote[:a]].astype("<f4").tofile(F[0]); R[a:][~ote[a:]].astype("<f4").tofile(F[1])
