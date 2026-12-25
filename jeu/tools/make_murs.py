#!/usr/bin/env python3
"""Matières des murs (bardage, planches, pierre, crépi) : data/mur_*.webp, à partir de textures Poly Haven (CC0).
   python3 -I tools/make_murs.py DOSSIER data      # DOSSIER : <nom>.jpg, <nom>_disp.jpg, <nom>_ao.jpg en 1k (dl.polyhaven.org)
   Rouge et vert : la pente (comme data/roche_*.webp) ; bleu : la clarté, 0,5 = moyenne du mur ; la couleur vient du bâtiment."""
import sys
import numpy as np
from PIL import Image
from scipy.ndimage import gaussian_filter
L = {"bardage": ("weathered_plank_siding", 1024, 1.6, 1.25), "planches": ("old_planks_02", 1024, 1.2, 1.3), "pierre": ("old_stone_wall", 1024, 2.2, 1.15), "crepi": ("yellow_plaster", 512, 0.8, 0.9)}
src, out = sys.argv[1:3]
for n, (t, res, relief, contraste) in L.items():
    lit = lambda s, m: np.asarray(Image.open(f"{src}/{t}{s}.jpg").convert(m).resize((res, res), Image.LANCZOS), float) / 255.0
    rgb, h, ao = lit("", "RGB"), lit("_disp", "L"), lit("_ao", "L")
    l = (rgb ** 2.2 @ [0.2126, 0.7152, 0.0722]) ** (1 / 2.2)
    l = l / np.maximum(gaussian_filter(l, res / 5, mode="wrap"), 0.05)      # ni grande tache claire ni sombre : la répétition ne se voit pas
    b = np.clip(0.5 * (1 + (l * (0.45 + 0.55 * ao / ao.mean()) - 1) * contraste), 0, 1); b *= 0.5 / b.mean()
    h = gaussian_filter((h - h.min()) / (np.ptp(h) + 1e-6), 0.7, mode="wrap"); k = relief * res / 1024 * 14
    dx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) * k; dy = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) * k
    im = np.stack([0.5 + 0.5 * np.clip(dx, -1, 1), 0.5 + 0.5 * np.clip(dy, -1, 1), np.clip(b, 0, 1)], 2)
    Image.fromarray((im * 255 + 0.5).astype("uint8")).save(f"{out}/mur_{n}.webp", quality=86, method=6)
    print(n, "pente", np.abs(dx).mean().round(3), np.abs(dy).mean().round(3), "clarté", b.std().round(3))
