#!/usr/bin/env python3
"""Grain de la neige vu de tout près (Ultra) : python3 tools/make_grain.py data [aperçu.png]   (environ 15 s), puis import.
data/grain.png, 1024 x 1024, tuile de 0,8 m sans raccord : R, G pente x, z ; B hauteur (0,5 en moyenne) ; A éclat (rares facettes). Des grains et de petits agrégats posés les uns sur les autres, sur une surface à peine bosselée. Tirage fixe."""
import sys, numpy as np
from PIL import Image
from scipy.ndimage import gaussian_filter as gf
N = 1024; r = np.random.default_rng(3); b = lambda s: (lambda x: x / x.std())(gf(r.standard_normal((N, N)), s, mode="wrap"))
fond = b(34) * 0.5 + b(13) * 0.8 + b(5) * 0.7; dens = b(48); h = fond.copy()      # hauteur en points (0,8 mm)
Y, X = np.mgrid[-14:15, -14:15]
for rmin, rmax, nb in ((3.2, 6.0, 2600), (2.0, 4.0, 16000), (1.3, 2.6, 60000)):      # petits agrégats, grains nombreux
    for x, y, s, a, q in zip(r.integers(0, N, nb), r.integers(0, N, nb), rmin + (rmax - rmin) * r.random(nb) ** 2.2, r.random(nb) * np.pi, r.uniform(0.6, 1.0, nb)):
        if rmin > 2 and dens[y, x] < 0.25 * r.standard_normal(): continue
        k = int(s) + 1; X1, Y1 = X[14 - k:15 + k, 14 - k:15 + k], Y[14 - k:15 + k, 14 - k:15 + k]; u, v = X1 * np.cos(a) + Y1 * np.sin(a), (Y1 * np.cos(a) - X1 * np.sin(a)) / q
        d = s * s - (np.abs(u) ** 2.0 + v * v) * (1 + 0.45 * np.sin(np.arctan2(v, u) * 3 + a * 5)); ys, xs = (y + np.arange(-k, k + 1)) % N, (x + np.arange(-k, k + 1)) % N; I = np.ix_(ys, xs); h[I] = np.where(d > 0, np.maximum(h[I], fond[y, x] + 0.62 * np.sqrt(np.maximum(d, 0)) - 0.1 * s), h[I])
h = gf(h, 0.6, mode="wrap"); gx, gy = [(np.roll(h, -1, a) - np.roll(h, 1, a)) / 2 for a in (1, 0)]; l = h - gf(h, 26, mode="wrap"); l = np.clip(0.5 + l / (6 * l.std()), 0, 1)
e = np.clip((b(0.7) - 2.6) / 0.9, 0, 1); o = np.dstack([np.clip(gx / 2.4 * .5 + .5, 0, 1), np.clip(gy / 2.4 * .5 + .5, 0, 1), l, e])
Image.fromarray((o * 255 + .5).astype(np.uint8), "RGBA").save(sys.argv[1] + "/grain.png")
if len(sys.argv) > 2: Image.fromarray((np.clip(.62 - gx * .22 - gy * .12, 0, 1) * 255).astype(np.uint8)).save(sys.argv[2])
