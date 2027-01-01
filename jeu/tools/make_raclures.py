#!/usr/bin/env python3
"""Neige des champs de bosses vue de près : python3 tools/make_raclures.py data [aperçu.png]   (quelques secondes), puis import.
data/raclures.png, 1024 x 1024, tuile de 6 m sans raccord, les skis vont vers +x : R, G pente x, y ; B hauteur (0,5 en moyenne) ; A mottes. Dérapages larges et leur bourrelet, carres fines par deux, mottes roulées. D'après des photos des Arcs et de Peisey.
Le sol la tourne dans le sens où les skis passent à cet endroit (raclures() dans terrain.gdshader) : on ne voit ni tuile ni rangée. Tirage fixe."""
import sys, numpy as np
from PIL import Image
from scipy.ndimage import gaussian_filter as gf
N = 1024; T = 6.0; P = N / T; r = np.random.default_rng(8); h = np.zeros((N, N)); m = np.zeros((N, N))
b = lambda s: (lambda x: x / x.std())(gf(r.standard_normal((N, N)), s, mode="wrap"))
stries = (lambda x: x / x.std())(gf(r.standard_normal((N, N)), (1.3, 90), mode="wrap")) + .6 * (lambda x: x / x.std())(gf(r.standard_normal((N, N)), (3.5, 60), mode="wrap"))
def trait(x, y, L, a, c, larg, prof, bourre, cote, strie):      # un passage : arc de longueur L, direction a, courbure c ; creux plat de largeur larg, bourrelet du côté « cote »
    n = int(L * P / 3) + 2; t = np.linspace(0, L, n); th = a + c * t; px = x + np.concatenate([[0], np.cumsum(np.cos(th[1:]) * np.diff(t))]); py = y + np.concatenate([[0], np.cumsum(np.sin(th[1:]) * np.diff(t))])
    R = larg * .5 + .16; k = int(R * P) + 2; x0, x1, y0, y1 = int(px.min() * P) - k, int(px.max() * P) + k, int(py.min() * P) - k, int(py.max() * P) + k; X, Y = np.meshgrid(np.arange(x0, x1) / P, np.arange(y0, y1) / P)
    s = ((X - x) * np.cos(a) + (Y - y) * np.sin(a)).clip(0, L); i = (s / L * (n - 1)).astype(int); d = -(X - px[i]) * np.sin(th[i]) + (Y - py[i]) * np.cos(th[i]); bout = np.clip(np.minimum(s, L - s) / (.22 * L), 0, 1); bout = bout * bout * (3 - 2 * bout)
    e = np.clip((larg * .5 - np.abs(d)) / max(.012, larg * .16), 0, 1) * bout; q = np.exp(-((d * cote - larg * .5 - .045) / .05) ** 2) * bout
    I = np.ix_(np.arange(y0, y1) % N, np.arange(x0, x1) % N); o = h[I]; h[I] = o * (1 - .75 * e * strie) - prof * e + bourre * q + e * strie * .0016 * stries[I]; m[I] = np.maximum(m[I] * (1 - e), q * (bourre > .008))
h += .010 * b(40) + .005 * b(14)
for _ in range(70): trait(*r.uniform(0, T, 2), r.uniform(1.2, 3.6), r.normal() * .16, r.normal() * .14, r.uniform(.25, .75), r.uniform(.010, .028), r.uniform(.012, .034), r.choice((-1, 1)), 1.0)
for _ in range(64):
    x, y, L, a, c, p = *r.uniform(0, T, 2), r.uniform(1.0, 4.5), r.normal() * .20, r.normal() * .16, r.uniform(.006, .016); e = r.uniform(.10, .32)
    for k in (0, 1): trait(x + k * r.uniform(-.1, .1), y + k * e, L, a, c, r.uniform(.022, .05), p, p * .5, 1, 0.0)
# mottes : sur les bourrelets surtout
Y, X = np.mgrid[-16:17, -16:17]; dens = gf(m, 7, mode="wrap") * 3.2 + np.clip(b(45) - .6, 0, 1) * .8; mo = np.zeros((N, N))
for x, y, s, a, q, u in zip(*r.integers(0, N, (2, 26000)), .9 + 5.6 * r.random(26000) ** 5, r.random(26000) * np.pi, r.uniform(.6, 1, 26000), r.random(26000)):
    if u > dens[y, x]: continue
    k = int(s) + 1; c = slice(16 - k, 17 + k); u_, v_ = X[c, c] * np.cos(a) + Y[c, c] * np.sin(a), (Y[c, c] * np.cos(a) - X[c, c] * np.sin(a)) / q; d = s * s - u_ ** 2 - v_ ** 2; I = np.ix_((y + np.arange(-k, k + 1)) % N, (x + np.arange(-k, k + 1)) % N); z = np.sqrt(np.maximum(d, 0)) * .75 / P; h[I] += z * .8; mo[I] = np.maximum(mo[I], d > 0)
h += .0006 * b(1.2); h = gf(h, .7, mode="wrap"); gx, gy = [(np.roll(h, -1, a) - np.roll(h, 1, a)) * P / 2 for a in (1, 0)]; l = np.clip(.5 + (h - gf(h, 60, mode="wrap")) / .09, 0, 1)
print("pente typique", gx.std(), gy.std(), "hauteur", h.std()); o = np.dstack([np.clip(gx * .5 + .5, 0, 1), np.clip(gy * .5 + .5, 0, 1), l, np.clip(gf(mo, 1.5, mode="wrap"), 0, 1)])
Image.fromarray((o * 255 + .5).astype(np.uint8), "RGBA").save(sys.argv[1] + "/raclures.png")
if len(sys.argv) > 2: Image.fromarray((np.clip(.62 - gx * .5 - gy * .9, 0, 1) * 255).astype(np.uint8)).save(sys.argv[2])
