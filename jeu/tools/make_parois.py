#!/usr/bin/env python3
"""Relief et bords des parois : make_parois.py data   -> data/roche_relief.png et data/paroi_bord.png (paroi_bord à refaire dès que cliffs.bin change)
roche_relief : un carré de 32 m qui se répète, la roche en bancs, cassée en blocs. Rouge : de combien elle avance (0 à 1) ; vert : un bruit doux ; bleu : creux et fissures, pour l'ombre.
paroi_bord : tout le domaine, une mesure tous les 2 m : distance au bord libre le plus proche de la paroi, en mètres, (valeur * 10 - 2) ; négative dehors.
Lus par la carte graphique (paroi.gdshaderinc) et par la physique (parois.gd) : ce qu'on voit est ce sur quoi on skie."""
import sys, struct, numpy as np
from PIL import Image
from scipy.ndimage import distance_transform_edt, gaussian_filter, map_coordinates
D = sys.argv[1]; N, C = 256, 32.0; rng = np.random.default_rng(11)
def bruit(s, graine): a = gaussian_filter(np.random.default_rng(graine).standard_normal((N, N)), s, mode="wrap"); return a / a.std()
u, v = np.meshgrid((np.arange(N) + .5) / N * C, (np.arange(N) + .5) / N * C)
u = u + bruit(12, 1) * .30 + bruit(3, 2) * .05; v = v + bruit(20, 3) * .32 + bruit(3, 4) * .05
def coupes(a, b):      # épaisseurs au hasard, qui font le tour du carré
    l = []
    while sum(l) < C: l.append(rng.uniform(a, b) * (0.55 if rng.random() < .3 else 1.0))
    l = np.array(l) * C / sum(l); return np.concatenate([[0], np.cumsum(l)])
r = np.zeros((N, N)); fente = np.zeros((N, N)); bancs = coupes(1.0, 3.6); kv = np.searchsorted(bancs, v % C, "right") - 1; kv = kv.clip(0, len(bancs) - 2); haut = np.diff(bancs); saut = rng.uniform(0, 1, len(haut)); saut = np.where(np.arange(len(haut)) % 2 == 0, .55 + .45 * saut, .5 * saut)
for k in range(len(haut)):
    m = kv == k; j = coupes(1.6, 6.5) if haut[k] > 1.2 else coupes(1.0, 3.5); ph = rng.uniform(0, C); w = (u + ph + (v - bancs[k]) * rng.uniform(-.35, .35)) % C; q = (np.searchsorted(j, w, "right") - 1).clip(0, len(j) - 2); nb = len(j) - 1
    a, b = w - j[q], j[q + 1] - w; f = (v % C - bancs[k]) / haut[k]; large = j[q + 1] - j[q]
    dec, pu, pv, casse = rng.uniform(-.30, .30, nb), rng.uniform(-.22, .22, nb), rng.uniform(-.30, .12, nb), rng.random(nb)
    h = saut[k] + dec[q] + pu[q] * ((a - b) / large) + pv[q] * (f - .5)
    coin = np.minimum(np.where(casse[q] < .5, a, b) / large, np.where(casse[q] % .5 < .25, f, 1 - f)); h -= np.clip(.22 - coin, 0, 1) * 1.6 * (casse[q] > .2)      # un angle parti
    d = np.minimum(np.minimum(a, b), np.minimum(f, 1 - f) * haut[k] * 1.6); h -= .16 * np.clip(1 - d / .22, 0, 1); fente = np.where(m, np.clip(1 - d / .30, 0, 1), fente); r = np.where(m, h, r)
r += bruit(5, 5) * .045 + bruit(1.5, 6) * .018; lo, hi = np.percentile(r, [.5, 99.5]); r = np.clip((r - lo) / (hi - lo), 0, 1)
creux = np.clip(.5 + (r - gaussian_filter(r, 7, mode="wrap")) * 1.1 - fente * .35, 0, 1); doux = np.clip(.5 + bruit(9, 7) * .16 + bruit(24, 8) * .14 + bruit(3, 9) * .05, 0, 1)
Image.fromarray((np.stack([r, doux, creux], 2) * 255 + .5).astype(np.uint8)).save(D + "/roche_relief.png"); print("relief : moyenne %.2f, écart type %.2f" % (r.mean(), r.std()))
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
