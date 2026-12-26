#!/usr/bin/env python3
"""Relief et bords des parois : make_parois.py data   -> data/roche_relief.png et data/paroi_bord.png (paroi_bord à refaire dès que cliffs.bin change)
roche_relief : un carré de 32 m qui se répète, la roche en éclats de trois tailles, coupée de quelques bancs et fractures. Rouge : de combien elle avance (0 à 1) ; vert : un bruit doux ; bleu : creux et fissures, pour l'ombre.
paroi_bord : tout le domaine, une mesure tous les 2 m : distance au bord libre le plus proche de la paroi, en mètres, (valeur * 10 - 2) ; négative dehors.
Lus par la carte graphique (paroi.gdshaderinc) et par la physique (parois.gd) : ce qu'on voit est ce sur quoi on skie."""
import sys, math, struct, numpy as np
from PIL import Image
from scipy.ndimage import distance_transform_edt, gaussian_filter
from scipy.interpolate import LinearNDInterpolator
D = sys.argv[1]; N, C = 512, 32.0; rng = np.random.default_rng(11)
def bruit(s, graine): a = gaussian_filter(np.random.default_rng(graine).standard_normal((N, N)), s, mode="wrap"); return a / a.std()
u, v = np.meshgrid((np.arange(N) + .5) / N * C, (np.arange(N) + .5) / N * C)
u = u + bruit(30, 1) * .25 + bruit(5, 2) * .05; v = v + bruit(40, 3) * .30 + bruit(5, 4) * .04
def cailloux(nu, nv, biais, graine, p=3.0):
    """éclats : le carré partagé en morceaux anguleux ; chacun est une petite face plane, avancée et inclinée à sa façon. Rend le numéro du morceau et la place dedans"""
    g = np.random.default_rng(graine); U, V = u / C * nu, v / C * nv; i, j = np.floor(U).astype(int), np.floor(V).astype(int); a, b = g.uniform(.08, .92, (nv, nu)), g.uniform(.08, .92, (nv, nu)); m = np.full(U.shape, 1e9); k = np.zeros(U.shape, int); x, y = np.zeros(U.shape), np.zeros(U.shape)
    for dj in (-2, -1, 0, 1, 2):
        for di in (-2, -1, 0, 1, 2):
            c, l = (i + di) % nu, (j + dj) % nv; du, dv = U - (i + di + a[l, c]), V - (j + dj + b[l, c]); d = np.abs(du + biais * dv) ** p + np.abs(dv - .25 * du) ** p; t = d < m; m[t] = d[t]; k[t] = (l * nu + c)[t]; x[t] = du[t]; y[t] = dv[t]
    return k, x, y
def eclats(nu, nv, biais, graine, saut, pente):
    k, x, y = cailloux(nu, nv, biais, graine); g = np.random.default_rng(graine + 1); n = nu * nv; return (g.uniform(-1, 1, n) * saut)[k] + (g.uniform(-1, 1, n) * pente)[k] * x + (g.uniform(-1.3, .5, n) * pente)[k] * y
def facettes(nu, nv, biais, graine):
    """roche taillée : des points avancés au hasard, reliés par des faces planes ; de vraies arêtes, sans joints"""
    g = np.random.default_rng(graine); x, y = np.meshgrid((np.arange(nu) + .5) / nu, (np.arange(nv) + .5) / nv); x = (x + g.uniform(-.42, .42, x.shape) / nu).ravel(); y = (y + g.uniform(-.42, .42, y.shape) / nv).ravel(); h = g.uniform(-1, 1, nu * nv)
    P = np.concatenate([np.stack([x + a, y + b], 1) for a in (-1, 0, 1) for b in (-1, 0, 1)]); m = (np.abs(P - .5) < 1.0).all(1); e = np.array([1.0 * nu, 1.0 * nv]); q = (P[m] * e); q[:, 0] += biais * q[:, 1]
    U, V = (u / C) % 1 * nu, (v / C) % 1 * nv; return LinearNDInterpolator(q, np.tile(h, 9)[m])(U + biais * V, V)
# grands bancs, peu nombreux et inégaux : chacun avance vers le haut puis casse net ; v va vers le bas
v0 = v + bruit(40, 21) * .40; haut = np.array([2.1, 6.4, 1.3, 4.7, 7.6, 2.6, 5.2, 2.1]); lim = np.concatenate([[0], np.cumsum(haut)]) * C / haut.sum(); kb = (np.searchsorted(lim, v0 % C, "right") - 1).clip(0, 7); f = (v0 % C - lim[kb]) / np.diff(lim)[kb]
force = np.clip(.55 + bruit(22, 22) * .45, 0, 1)      # un banc s'efface par endroits
r = np.array([.30, -.10, .36, .02, -.22, .28, -.04, .20])[kb] * force + (.5 - f) * .34 * force
r += facettes(6, 9, .3, 31) * .40 + facettes(15, 24, -.4, 41) * .21 + facettes(44, 70, .3, 51) * .06
r += eclats(5, 7, .4, 61, .15, .10)      # quelques morceaux partis d'un bloc
r = gaussian_filter(r, 1.1, mode="wrap"); fente = np.zeros((N, N))      # (une marche d'un seul point ferait des pointillés) quelques longues fractures, presque droites, interrompues
for a, b, ph, l in ((1, 2, 3., .035), (-1, 3, 11., .03), (3, -1, 7., .03)):
    w = ((a * u + b * v + bruit(30, 60 + a + 5 * b) * .35 + ph) % C) / math.hypot(a, b); d = np.minimum(w, C / math.hypot(a, b) - w); fente = np.maximum(fente, np.clip(1 - d / (l * 2.2), 0, 1) * np.clip(bruit(34, 70 + a + 5 * b) * 1.2, 0, 1))
r -= fente * .16; r += bruit(10, 5) * .035 + bruit(3, 6) * .012; lo, hi = np.percentile(r, [.05, 99.95]); r = np.clip((r - lo) / (hi - lo), 0, 1); r = .5 + (r - r.mean())
r = r.clip(0, 1); creux = np.clip(.52 + (r - gaussian_filter(r, 14, mode="wrap")) * .9 + (r - gaussian_filter(r, 4, mode="wrap")) * .9 - fente * .3, 0, 1); doux = np.clip(.5 + bruit(18, 7) * .16 + bruit(48, 8) * .14 + bruit(6, 9) * .05, 0, 1)
Image.fromarray((np.stack([r, doux, creux], 2) * 255 + .5).astype(np.uint8)).save(D + "/roche_relief.png")
# les pentes de ce relief, calculées d'avance : une seule lecture par point de l'écran. Rouge et vert : pente en travers et vers le bas ; bleu : creux ; transparence : haut des grands bancs, où la neige tient
pente = lambda a: np.clip((np.roll(r, -1, a) - np.roll(r, 1, a)) * N / C / 2 * 2.2, -1.5, 1.5) / 3 + .5
q = gaussian_filter(r, 4, mode="wrap"); replat = np.clip((np.roll(q, -7, 0) - np.roll(q, 2, 0)) * 4, 0, 1); Image.fromarray((np.stack([pente(1), pente(0), creux, replat], 2) * 255 + .5).astype(np.uint8), "RGBA").save(D + "/roche_pente.png", optimize=True); print("relief : moyenne %.2f, écart type %.2f" % (r.mean(), r.std()))
if "--relief" in sys.argv: sys.exit()
b = open(D + "/cliffs.bin", "rb").read(); k, = struct.unpack_from("<I", b, 0); o = 4; P = []
for i in range(k): n, = struct.unpack_from("<I", b, o); c = np.frombuffer(b, "<f4", 3, o + 4); P.append(np.frombuffer(b, "<f4", n * 3, o + 16).reshape(-1, 3) + c); o += 16 + n * 24
T = np.concatenate(P).astype(float).reshape(-1, 3, 3); M = 8192; roc = np.zeros(M * M, bool); X, Z = T[..., 0] + 2048 - .5, T[..., 2] + 2048 - .5      # cases d'un mètre
x0, z0 = np.ceil(X.min(1)), np.ceil(Z.min(1)); la, lb = np.floor(X.max(1)) - x0, np.floor(Z.max(1)) - z0; det = (Z[:, 1] - Z[:, 2]) * (X[:, 0] - X[:, 2]) + (X[:, 2] - X[:, 1]) * (Z[:, 0] - Z[:, 2]); det = np.where(np.abs(det) < 1e-9, 1e-9, det)
for di in range(int(la.max()) + 1):
    for dj in range(int(lb.max()) + 1):
        t = np.flatnonzero((la >= di) & (lb >= dj))
        if not len(t): continue
        x, z = x0[t] + di, z0[t] + dj; p = ((Z[t, 1] - Z[t, 2]) * (x - X[t, 2]) + (X[t, 2] - X[t, 1]) * (z - Z[t, 2])) / det[t]; q = ((Z[t, 2] - Z[t, 0]) * (x - X[t, 2]) + (X[t, 0] - X[t, 2]) * (z - Z[t, 2])) / det[t]
        m = (p > -1e-3) & (q > -1e-3) & (p + q < 1.001) & (x >= 0) & (z >= 0) & (x < M) & (z < M); roc[(z[m] * M + x[m]).astype(int)] = True
roc = roc.reshape(M, M); out = np.zeros((M // 2, M // 2)); B = 1024
for j in range(0, M, B):
    a, c = max(0, j - 16), min(M, j + B + 16); s = roc[a:c]; d = np.where(s, np.minimum(distance_transform_edt(s), 9) - .5, .5 - np.minimum(distance_transform_edt(~s), 9))[j - a:j - a + B]; out[j // 2:(j + B) // 2] = d.reshape(B // 2, 2, M // 2, 2).mean((1, 3))
out = np.where(out < -2, -2, out); Image.fromarray((np.clip((out + 2) / 10, 0, 1) * 255 + .5).astype(np.uint8)).save(D + "/paroi_bord.png", optimize=True)
import os; print("bords : %.0f ha de paroi, %d ko" % (roc.mean() * M * M / 1e4, os.path.getsize(D + "/paroi_bord.png") // 1024))
