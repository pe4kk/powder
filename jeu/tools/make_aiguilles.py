#!/usr/bin/env python3
"""Aiguilles d'épicéa vues de tout près (Ultra) : python3 tools/make_aiguilles.py data [aperçu.png]   (environ 20 s), puis import.
Les images des branches ont un point tous les 3 ou 4 mm : de près, les aiguilles y font une bouillie. Cette tuile de 0,5 m (un point pour 0,5 mm) les redonne une par une dans arbre.gdshader.
data/aiguilles.png, 1024 x 1024, sans raccord visible : R clarté (0,5 en moyenne), G relief (0 creux, 1 dessus), B et A pente de chaque aiguille. U va vers le bout de la branche. Rien n'est téléchargé, tirage fixe."""
import sys, math, random, numpy as np
from PIL import Image, ImageDraw
from scipy.ndimage import gaussian_filter as gf
N, K = 1024, 2; M = N * K; mm = M / 500.0; r = random.Random(5)
lum, haut, px, py = [Image.new("F", (M, M), v) for v in (0.10, 0.0, 0.0, 0.0)]; D = [ImageDraw.Draw(i) for i in (lum, haut, px, py)]
def trait(x0, y0, x1, y1, w, vals):
    for ox in (-M, 0, M):
        for oy in (-M, 0, M):
            b = (min(x0, x1) + ox, max(x0, x1) + ox, min(y0, y1) + oy, max(y0, y1) + oy)
            if b[1] < -9 or b[0] > M + 9 or b[3] < -9 or b[2] > M + 9: continue
            for d, v in zip(D, vals): d.line((x0 + ox, y0 + oy, x1 + ox, y1 + oy), fill=v, width=w)
NB = 330
for i in range(NB):      # du fond vers le dessus
    z = i / NB; x, y = r.uniform(0, M), r.uniform(0, M); a = r.choice((-1, 1)) * r.gauss(0.55, 0.32); L = r.uniform(70, 150) * mm; courbe = r.gauss(0, 0.5) / L; ton = r.uniform(0.75, 1.25); s = 0.0; k = 0
    while s < L:
        t = s / L; a += courbe * 1.1 * mm; x += math.cos(a) * 1.1 * mm; y += math.sin(a) * 1.1 * mm; s += 1.1 * mm
        if k % 3 == 0: trait(x, y, x + math.cos(a) * 4 * mm, y + math.sin(a) * 4 * mm, int(1.6 * mm), (0.30 * ton * (0.4 + 0.6 * z), z * 0.8, 0.0, 0.0))
        for c in (-1, 1, r.choice((-0.35, 0.35))):
            b = a + c * r.uniform(0.62, 1.05) * (1 - 0.45 * t ** 3); l = r.uniform(11, 17) * mm * (1 - 0.35 * t ** 4); h = z * 0.8 + 0.2 * r.random()
            v = (0.22 + 0.78 * z ** 1.3) * ton * r.uniform(0.62, 1.30); x1, y1 = x + math.cos(b) * l, y + math.sin(b) * l; nx, ny = -math.sin(b), math.cos(b); q = 0.35 * mm
            trait(x + nx * q, y + ny * q, x1 + nx * q, y1 + ny * q, int(0.75 * mm), (v * 0.62, h, nx * 0.8, ny * 0.8)); trait(x - nx * q * .5, y - ny * q * .5, x1, y1, int(0.75 * mm), (v, h, -nx * 0.6, -ny * 0.6))
        k += 1
A = [np.asarray(i).reshape(N, K, N, K).mean((1, 3)) for i in (lum, haut, px, py)]; l, h, nx, ny = A
l = np.clip(l / l.mean() * 0.5, 0, 1); h = np.clip((h - np.percentile(h, 1)) / (np.percentile(h, 99) - np.percentile(h, 1)), 0, 1)
o = np.dstack([l, h, nx * 0.5 + 0.5, ny * 0.5 + 0.5]); Image.fromarray((o * 255 + 0.5).clip(1, 255).astype(np.uint8), "RGBA").save(sys.argv[1] + "/aiguilles.png")
if len(sys.argv) > 2: Image.fromarray((np.dstack([l, h, nx * 0.5 + 0.5]) * 255).astype(np.uint8)).save(sys.argv[2]); print("clarté", l.mean(), l.std(), "relief", h.mean())
