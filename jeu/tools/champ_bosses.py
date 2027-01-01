"""Un champ de bosses, fait comme en vrai : des bosses de départ en désordre, puis des centaines de skieurs qui passent, creusent leurs virages et déposent la neige vers le dehors et l'aval.
Appelé par make_asperites.py (demande numba : pip install numba). Calcul à 25 cm, rendu à 1 m. D'après de vraies photos (piste Edelweiss aux Arcs, piste Bosses à Peisey) :
bosses inégales et de biais, dessus large, flanc raide là où l'on dérape, creux étroits et raclés qui se rejoignent en serpentant ; jamais de rangées."""
import numpy as np, numba as nb
from scipy.ndimage import gaussian_filter, map_coordinates
N = 4; C = 1.0 / N      # quatre points par mètre
LIM = 1.7               # au-delà, une bosse n'a plus d'effet

@nb.njit(cache=True)
def _graines(g, H, W, wx, wz):
    d1 = np.full((H, W), LIM, np.float32); d2 = d1.copy(); ha = np.zeros((H, W), np.float32)
    for e in range(len(g)):
        gx, gz, ht, l1, l2, la, fx, fz, bi = g[e, 0], g[e, 1], g[e, 2], g[e, 3], g[e, 4], g[e, 5], g[e, 6], g[e, 7], g[e, 8]; r = LIM * max(l1, la) + 4; i0 = int(gz * N); j0 = int(gx * N); k = int(r * N)
        for i in range(max(0, i0 - k), min(H, i0 + k)):
            for j in range(max(0, j0 - k), min(W, j0 + k)):
                dx = j * C - gx + wx[i % 2048, j % 2048]; dz = i * C - gz + wz[i % 2048, j % 2048]; u = dx * fx + dz * fz; b = -dx * fz + dz * fx; u = u + bi * b * .5 + .05 * b * b      # de biais, et enroulée vers l'aval
                d = np.sqrt((u / (l1 if u < 0 else l2)) ** 2 + (b / la) ** 2)
                if d < d1[i, j]: d2[i, j] = d1[i, j]; d1[i, j] = d; ha[i, j] = ht
                elif d < d2[i, j]: d2[i, j] = d
    return d1, d2, ha

@nb.njit(cache=True)
def _lis(a, z, x, pas):
    i = z / pas; j = x / pas; H, W = a.shape; i = min(max(i, 0.), H - 1.001); j = min(max(j, 0.), W - 1.001); p = int(i); q = int(j); u = i - p; v = j - q
    return (a[p, q] * (1 - u) + a[p + 1, q] * u) * (1 - v) + (a[p, q + 1] * (1 - u) + a[p + 1, q + 1] * u) * v

@nb.njit(cache=True)
def _tache(h, x, z, tx, tz, lo, la, q):      # la neige prise ou laissée par les skis : q m3, tache allongée dans le sens du passage
    H, W = h.shape; r = int(2.2 * lo * N) + 1; i0 = int(z * N + .5); j0 = int(x * N + .5); k = q / (2 * np.pi * lo * la)
    for i in range(max(0, i0 - r), min(H, i0 + r + 1)):
        for j in range(max(0, j0 - r), min(W, j0 + r + 1)):
            a = j * C - x; b = i * C - z; d = ((a * tx + b * tz) / lo) ** 2 + ((-a * tz + b * tx) / la) ** 2
            if d < 5: h[i, j] += k * np.exp(-d / 2)

@nb.njit(cache=True)
def _skie(h, g, bord, zo, fx, fz, pl, n, graine, er, dep, acc, sui):
    """n skieurs, chacun part d'une bosse au hasard et descend 120 m : il suit les creux, pivote sur les sommets, dérape en fin de virage"""
    np.random.seed(graine); cas = 4.0
    for _ in range(n):
        e = np.random.randint(len(g)); x = g[e, 0] + np.random.normal() * 3; z = g[e, 1] + np.random.normal() * 3; lm = 2 * pl * np.random.uniform(.8, 1.25); ph = np.random.uniform(0, 2 * np.pi); A = np.random.uniform(.55, 1.); th = 0.; kg = sui * np.random.uniform(.6, 1.4); hors = 0
        for pas in range(480):
            dx = _lis(fx, z, x, cas); dz = _lis(fz, z, x, cas); l = max(1e-3, np.hypot(dx, dz)); dx /= l; dz /= l      # sens de la pente
            c = np.cos(th); s = np.sin(th); tx = dx * c - dz * s; tz = dz * c + dx * s; nx = -tz; nz = tx      # sens des skis, et leur gauche
            ax = x + 1.5 * tx; az = z + 1.5 * tz; gp = (_lis(h, az + nz * .7, ax + nx * .7, C) - _lis(h, az - nz * .7, ax - nx * .7, C)) / 1.4
            ha = _lis(h, z, x, C) - .25 * (_lis(h, z + 2, x, C) + _lis(h, z - 2, x, C) + _lis(h, z, x + 2, C) + _lis(h, z, x - 2, C))
            ph += 2 * np.pi / lm * C * (1 + min(1.5, max(-.6, acc * ha * 6))); tc = A * np.cos(ph); b = _lis(bord, z, x, 1.)
            if b < 2.5:      # près du bord, on revient vers la piste
                gb = _lis(bord, z + nz, x + nx, 1.) - _lis(bord, z - nz, x - nx, 1.); tc += .4 * (2.5 - b) * (1 if gb > 0 else -1)
            o = th; th += (tc - th) * .16 - kg * gp * C; th = min(1.25, max(-1.25, th)); cu = (th - o) * N; x += tx * C; z += tz * C
            k = _lis(zo, z, x, 1.); hors = hors + 1 if k < .1 else 0
            if hors > 24 or x < 2 or z < 2 or x > h.shape[1] * C - 2 or z > h.shape[0] * C - 2: break
            q = er * k * (abs(s) * .5 + min(1., abs(cu) * 2.5)) * min(1., pas / 20.); sg = -1. if cu > 0 else 1.; m = dep * np.random.uniform(.6, 1.4)
            _tache(h, x, z, tx, tz, .7, .38, -q); _tache(h, x + nx * sg * m + dx * .5, z + nz * sg * m + dz * .5, tx, tz, .8, .5, q)

@nb.njit(cache=True)
def _tasse(h, pente):      # la neige ne tient pas plus raide
    H, W = h.shape
    for i in range(1, H - 1):
        for j in range(1, W - 1):
            if h[i, j] <= 0: continue
            for a, b in ((1, 0), (0, 1), (-1, 0), (0, -1)):
                d = h[i, j] - h[i + a, j + b] - pente * C
                if d > 0: h[i, j] -= d * .25; h[i + a, j + b] += d * .25

def champ(g, bord, x0, z0, pl, graine, des, er=.014, tours=12, par=2.2, garde=.09, brut=False):
    """g : bosses de départ (make_asperites.py) ; bord : distance au bord de piste à 1 m ; par : skieurs par bosse. Rend la hauteur et la zone, à 1 m"""
    r = np.random.default_rng(graine); g = g.copy(); g[:, 0] -= x0; g[:, 1] -= z0; h1, w1 = bord.shape; H, W = (h1 - 1) * N + 1, (w1 - 1) * N + 1; bord = bord.astype("f4")
    wx, wz = (gaussian_filter(r.normal(size=(2048, 2048)).astype("f4"), 15, mode="wrap") * 53 * (.75 + .9 * des) for _ in range(2))
    d1, d2, ha = _graines(g, H, W, wx, wz); f = np.clip((d2 - d1) / np.maximum(d2 + d1, 1e-3), 0, 1); h0 = ha * (1 - np.exp(-3.2 * f)) * (1 - .22 * np.clip(d1, 0, 1) ** 2); h0 = gaussian_filter(h0, 1.1)
    # force du champ, et sens de la pente tous les 4 m
    fo = np.zeros((h1, w1), "f4"); zz, xx = np.mgrid[0:h1, 0:w1]; zk = np.clip((LIM - d1[::N, ::N]) * 2.2, 0, 1); p = np.round(g[:, :2]).astype(int); num = np.zeros((h1, w1), "f4"); den = num.copy(); np.add.at(num, (p[:, 1], p[:, 0]), g[:, 9]); np.add.at(den, (p[:, 1], p[:, 0]), 1)
    num = gaussian_filter(num, 4); den = gaussian_filter(den, 4); fo = np.where(den > 1e-7, num / np.maximum(den, 1e-7), 0) * zk; ga = lambda q: (lambda a: gaussian_filter(a, 6))((lambda a: (np.add.at(a, (p[:, 1], p[:, 0]), q), a)[1])(np.zeros((h1, w1), "f4")))[::4, ::4]
    fx, fz = ga(g[:, 6]), ga(g[:, 7]); l = np.maximum(np.hypot(fx, fz), 1e-9); fx, fz = fx / l, fz / l; t = np.clip(bord / 1.3, 0, 1); fo = gaussian_filter(fo * t * t * (3 - 2 * t), .7)
    h = h0.copy(); n = max(4, int(len(g) * par / tours))
    for k in range(tours):
        _skie(h, g, bord, fo, fx, fz, pl, n, graine * 100 + k, er, 1.1, 1.5, .9); h = gaussian_filter(h, .4); _tasse(h, .85); h = h * (1 - garde) + h0 * garde
    h = np.where(h > .12, h, .12 * np.exp(np.minimum(0, h - .12) / .12))      # un creux ne descend jamais sous la neige damée
    t = map_coordinates(t, np.mgrid[0:H, 0:W] * C, order=1); h = np.minimum(h, 1.25 + .3 * np.tanh((h - 1.25) / .3)) * t; bas = gaussian_filter(h, 1.5)
    return (bas[::N, ::N], fo) if not brut else (bas[::N, ::N], fo, h)
