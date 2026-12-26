#!/usr/bin/env python3
"""make_groom.py data : où les marques de la dameuse sont-elles crédibles ? Relançable ; à passer après stitch.py et make_parc.py.
groom.f16 donne la distance à l'axe de la piste (R). Là où plusieurs pistes se rejoignent, ses lignes se replient en losanges et en méandres qu'aucune machine ne ferait :
G passe alors de 1 (lignes régulières) à 0,5 (sens confus), et terrain.gdshader y met une neige tassée et piétinée. 0 : pas d'axe connu, comme avant."""
import sys, numpy as np
from PIL import Image
from scipy.ndimage import gaussian_filter
D = sys.argv[-1]; g = np.fromfile(D + "/groom.f16", "<f2").reshape(2048, 2048, 2).astype("f4"); ok = g[..., 1] > .25
p = np.asarray(Image.open(D + "/core_mask_low.png").convert("RGBA"))[..., 0].reshape(2048, 2, 2048, 2).mean((1, 3)) / 255.0 * ok
gz, gx = np.gradient(g[..., 0], 4.0); n = np.hypot(gx, gz); w = p * (n > .5) * (n < 1.5) + 1e-6; a2 = 2 * np.arctan2(gz, gx); f = lambda a: gaussian_filter(a, 3.0)      # sens des lignes à 180° près, moyenné sur une douzaine de mètres
R = np.hypot(f(w * np.cos(a2)), f(w * np.sin(a2))) / f(p + 1e-6); reg = np.clip((R - .78) / .14, 0, 1); reg = gaussian_filter(reg * reg * (3 - 2 * reg), 1.0)
g[..., 1] = np.where(ok, .5 + .5 * reg, 0); g.astype("<f2").tofile(D + "/groom.f16")
print("pistes : %.1f %% aux marques effacées, %.1f %% adoucies" % (100 * (reg < .1)[p > .6].mean(), 100 * ((reg >= .1) & (reg < .9))[p > .6].mean()))
