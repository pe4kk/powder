#!/usr/bin/env python3
"""Moins de rochers au bord des pistes : degage_pistes.py data   -> data/rocks.f32 (relançable : ne retire rien de plus la deuxième fois ; à lancer après place_rocks.py)

Entre le bord de la piste et la pierre : sous 9 m, un groupe sur douze reste ; de 9 à 30 m, de plus en plus ; au-delà, tout reste. Le tirage se fait par cases de 24 m : une barre part ou reste entière. Rien sur la piste."""
import sys, os
import numpy as np
from PIL import Image
from scipy.ndimage import distance_transform_edt
Image.MAX_IMAGE_PIXELS = None
P = lambda f: os.path.join(sys.argv[1], f); M = np.asarray(Image.open(P("core_mask_low.png")).convert("RGBA"))[..., 0]; px = 8192 / len(M)
d = distance_transform_edt(M < 128) * px; R = np.fromfile(P("rocks.f32"), "<f4").reshape(-1, 6)
c = lambda v: ((v + 2048) / px).astype(int).clip(0, len(M) - 1); D = d[c(R[:, 1]), c(R[:, 0])]; e = D - R[:, 2]
q = np.floor(R[:, :2] / 24.0); h = np.sin(q[:, 0] * 127.1 + q[:, 1] * 311.7) * 43758.5453; h -= np.floor(h)
garde = (h < 0.08 + 0.92 * np.clip((e - 9) / 21, 0, 1) ** 1.3) & (D > 1.0) & (e > 0.5)
for a, b in ((0, 6), (6, 15), (15, 30), (30, 1e9)): k = (D >= a) & (D < b); print("à %2d m et plus : %6d rochers, %6d gardés" % (a, k.sum(), (k & garde).sum()))
R[garde].astype("<f4").tofile(P("rocks.f32"))
