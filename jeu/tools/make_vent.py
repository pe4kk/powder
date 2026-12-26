#!/usr/bin/env python3
"""make_vent.py data : crêtes où le vent arrache la neige -> data/vent.bin (float32 : x, y, z, force, longueur). Relançable ; à refaire si le relief change.
Une crête : le terrain retombe nettement des deux côtés dans le sens du vent (celui des rides de la neige et des rochers), en altitude, et rien de plus haut juste au vent."""
import sys, numpy as np
from scipy import ndimage as nd
D = sys.argv[1]; V = np.array([0.86, 0.50]) / np.hypot(0.86, 0.50)      # sens où il souffle (x, z), comme VENT dans rocks.gd
q = [np.fromfile(f'{D}/core_low_{i}.f32', '<f4').reshape(2048, 2048) for i in range(4)]; h = np.block([[q[0], q[1]], [q[2], q[3]]])[::2, ::2]; PX = 4.0
def a(m): return nd.shift(h, (-V[1] * m / PX, -V[0] * m / PX), order=1, mode='nearest')      # hauteur m mètres plus loin sous le vent
pres = np.minimum(h - a(-20), h - a(20)); large = np.minimum(h - a(-70), h - a(70)); vent = np.max([a(-m) for m in (120, 200, 300)], axis=0) - h
f = np.clip((pres - 1.2) / 5, 0, 1) * np.clip((large - 8) / 26, 0, 1) * np.clip((h - 2150) / 350, 0, 1) * np.clip((60 - vent) / 60, 0, 1)
s = np.minimum.reduce([h - a(4), h - a(-4)]) > -0.02      # le fil même
f = np.where(s, f, 0); n = len(h); r = np.random.default_rng(7); o = []; pris = np.zeros_like(f, bool)
for k in np.argsort(-(f * r.uniform(0.75, 1, f.shape)).ravel())[:60000]:
    j, i = divmod(int(k), n)
    if f[j, i] < 0.12: continue
    if pris[max(0, j - 3):j + 4, max(0, i - 3):i + 4].any() or min(i, j, n - 1 - i, n - 1 - j) < 25: continue
    pris[j, i] = True; o.append((-2048 + i * PX, h[j, i], -2048 + j * PX, f[j, i], (22 + 55 * f[j, i] ** 1.3) * r.uniform(0.7, 1.3)))
o = np.array(o, '<f4'); o.tofile(f'{D}/vent.bin'); print(len(o), 'panaches, force moyenne %.2f' % o[:, 3].mean(), 'altitude', o[:, 1].min().round(), o[:, 1].max().round())
if len(sys.argv) > 2:
    from PIL import Image
    g = np.gradient(h, PX); lum = np.clip(150 + 90 * (g[1] * 0.7 + g[0] * 0.7), 0, 255).astype('u1'); im = np.dstack([lum] * 3)
    for x, y, z, w, l in o: j, i = int((z + 2048) / PX), int((x + 2048) / PX); im[j - 2:j + 3, i - 2:i + 3] = (255, int(200 * (1 - w)), 0)
    Image.fromarray(im).resize((1100, 1100)).save(sys.argv[2])
