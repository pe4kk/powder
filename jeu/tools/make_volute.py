#!/usr/bin/env python3
"""make_volute.py data : image des volutes de la poudreuse en l'air (data/volute.png, 256², se répète). Lue par nuage.gdshader et jet.gdshader à la place de bruits calculés à chaque pixel.
R, G : pente du bouillonné (0,5 = plat) ; B : épaisseur du bouillonné, en chou-fleur ; A : grain fin. Après un changement : import de Godot, avec mipmaps."""
import sys
import numpy as np
from PIL import Image
N = 256; rng = np.random.default_rng(12)

def perlin(f):
    a = rng.uniform(0, 2 * np.pi, (f, f)); g = np.stack([np.cos(a), np.sin(a)], -1); t = np.arange(N) * f / N; i = t.astype(int); x = t - i; u = x * x * x * (x * (x * 6 - 15) + 10)
    X, Y = np.meshgrid(x, x); U, V = np.meshgrid(u, u); I, J = np.meshgrid(i, i)
    d = lambda di, dj: (g[(J + dj) % f, (I + di) % f] * np.stack([X - di, Y - dj], -1)).sum(-1)
    return (d(0, 0) * (1 - U) + d(1, 0) * U) * (1 - V) + (d(0, 1) * (1 - U) + d(1, 1) * U) * V

def norme(a): lo, hi = np.percentile(a, [0.5, 99.5]); return np.clip((a - lo) / (hi - lo), 0, 1)

# bosses rondes séparées par des creux nets, dont la place est tordue par un bruit plus large : ni cases ni nid d'abeille
o = [np.abs(perlin(f)) for f in (5, 11, 23, 47)]; large = perlin(3) * 0.35; h = norme(o[0] + o[1] * 0.55 + o[2] * 0.30 + o[3] * 0.15 + large)
g = norme(o[0] + o[1] * 0.45 + o[2] * 0.14 + o[3] * 0.03 + large)      # la lumière ne suit que les grosses volutes : trop de détail la rendrait râpeuse
gx = (np.roll(g, -1, 1) - np.roll(g, 1, 1)) * N / 2; gy = (np.roll(g, -1, 0) - np.roll(g, 1, 0)) * N / 2
fin = norme(perlin(20) * 0.8 + perlin(41) + perlin(64) * 0.7 + rng.normal(0, 0.08, (N, N)))
c = lambda a: np.clip(a * 255 + 0.5, 0, 255).astype(np.uint8)
Image.fromarray(np.stack([c(0.5 + gx / 20), c(0.5 + gy / 20), c(h), c(fin)], -1), 'RGBA').save(sys.argv[1] + '/volute.png', optimize=True)
