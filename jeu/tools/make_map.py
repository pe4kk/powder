#!/usr/bin/env python3
"""Fond du plan (4096², 2 m/px) : relief ombré, courbes de niveau, forêt (arbres réels), bâtiments. Pistes, remontées et noms : scripts/plan.gd."""
import json, numpy as np, os
from scipy.ndimage import gaussian_filter
from PIL import Image, ImageDraw
D = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), 'data')
f = json.load(open(os.path.join(D, 'features.json')))
Q = [np.fromfile(os.path.join(D, 'core_low_%d.f32' % k), np.float32).reshape(2048, 2048) for k in range(4)]; H = gaussian_filter(np.block([Q[:2], Q[2:]]), 1.6)
S, half = 4096, 2048.0      # le carré va de -2048 à 6144 m
dx = np.zeros_like(H); dz = np.zeros_like(H)
dx[:, 1:-1] = (H[:, :-2] - H[:, 2:]) / 4; dz[1:-1, :] = (H[:-2, :] - H[2:, :]) / 4
l = np.sqrt(dx * dx + 1 + dz * dz)
sh = np.clip(0.35 + ((dx * -0.6 + 0.75 + dz * -0.55) / l) * 0.75, 0, 1)
img = np.stack([160 + 95 * sh, 175 + 80 * sh, 200 + 55 * sh], -1)
# forêt : densité des arbres réels
tr = np.fromfile(os.path.join(D, 'forest.f32'), np.float32).reshape(-1, 3)
dens = np.zeros((S, S))
for x, z, h in tr:
    px, pz = (x + half) / 2, (z + half) / 2; rad = max(1.2, (1.2 + h * 0.22) / 2)
    i0, i1 = int(px - rad), int(px + rad) + 1; j0, j1 = int(pz - rad), int(pz + rad) + 1
    if i0 < 0 or j0 < 0 or i1 >= S or j1 >= S: continue
    yy, xx = np.mgrid[j0:j1, i0:i1]
    q = ((xx + .5 - px) ** 2 + (yy + .5 - pz) ** 2) / rad ** 2
    dens[j0:j1, i0:i1] += np.clip(1 - q, 0, 1) * 0.9
t = np.clip(dens * 1.6, 0, 1)[..., None]
img = img * (1 - t) + np.stack([30 + 40 * sh, 62 + 50 * sh, 45 + 35 * sh], -1) * t
# courbes de niveau tous les 50 m
c = np.floor(H / 50)
edge = (c != np.roll(c, 1, 0)) | (c != np.roll(c, 1, 1))
major = (np.floor(H / 200) != np.roll(np.floor(H / 200), 1, 0)) | (np.floor(H / 200) != np.roll(np.floor(H / 200), 1, 1))
img[edge] *= 0.86; img[major] *= 0.84
im = Image.fromarray(np.clip(img, 0, 255).astype(np.uint8))
d = ImageDraw.Draw(im)
P = lambda p: ((p[0] + half) / 2, (p[1] + half) / 2)
for b in f['buildings']:
    if len(b['pts']) >= 3: d.polygon([P(p) for p in b['pts']], fill=(150, 110, 90))
# pistes, remontées et noms ne sont plus peints ici : le jeu les trace lui-même, nets à tous les zooms (scripts/plan.gd)
im.save(os.path.join(D, 'map.jpg'), quality=90, subsampling=0)
print('ok')
