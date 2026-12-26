#!/usr/bin/env python3
"""make_piste.py data [images|etat] : la neige des pistes vue de près (terrain.gdshader). Tirage fixe, relançable ; « etat » à refaire après un changement de relief, de pistes, de remontées ou de groom.f16.
piste_amas.png    26 m, se répète : neige brassée, petits tas mous posés sur un fond dur. RG : pente, B : épaisseur de neige ramenée.
piste_etat.png    tout le domaine, 8 m par point. RG : sens de la descente, B : fréquentation, A : piétiné (remontées, jonctions). Hors des pistes : aucun sens, 0, 0."""
import sys, json, numpy as np
from PIL import Image
from scipy.ndimage import gaussian_filter, distance_transform_edt
D = next(a for a in sys.argv[1:] if a not in ("images", "etat")); QUOI = [a for a in sys.argv[1:] if a in ("images", "etat")] or ["images", "etat"]; PENTE = 0.6; TAU = 2 * np.pi
ss = lambda a, b, x: (lambda t: t * t * (3 - 2 * t))(np.clip((x - a) / (b - a), 0, 1)); RNG = np.random.default_rng(26)
def bruit(n, T, l0, l1, e=0.0, etire=1.0):      # bruit qui se répète, longueurs d'onde de l0 à l1 (m), écart type 1 ; etire > 1 : allongé en travers
    f = np.fft.fftfreq(n, T / n); fx, fy = np.meshgrid(f * etire, f); r = np.hypot(fx, fy); w = np.where(r > 0, np.exp(-(np.log(np.maximum(r, 1e-9) * np.sqrt(l0 * l1)) / (np.log(l1 / l0) / 2 + .2)) ** 2) * np.maximum(r, 1e-9) ** (-e - 1), 0)
    a = np.fft.ifft2(np.fft.fft2(RNG.standard_normal((n, n))) * w).real; return (a / a.std()).astype("f4")
def pentes(h, T): p = T / len(h); return (np.roll(h, -1, 1) - np.roll(h, 1, 1)) / (2 * p), (np.roll(h, -1, 0) - np.roll(h, 1, 0)) / (2 * p)
oct_ = lambda a: np.clip(np.round(a * 255), 0, 255).astype("u1")

def amas(n=512, T=26.0):
    g = bruit(n, T, 1.6, 6.0, .6, 1.25) + .16 * bruit(n, T, .6, 1.4); g = gaussian_filter(g, .10 * n / T, mode='wrap'); ep = np.clip(g + .10, 0, None); ep = ep / (1 + .45 * ep); bord = ss(0, .6, ep)      # tas à bord net posés sur un fond plat, dos arrondi
    mottes = np.maximum(bruit(n, T, .22, .5) - .35, 0) * bord; fond = .0022 * bruit(n, T, .3, .9, 0, 2.6) + .010 * bruit(n, T, 2.5, 7.0)
    h = .085 * ep * ss(0, .5, ep) + .006 * mottes * (.4 + .6 * ss(.1, .8, ep)) + fond; sx, sy = pentes(h, T); im = np.stack([oct_(.5 + .5 * sx / PENTE), oct_(.5 + .5 * sy / PENTE), oct_(np.clip(ep / 1.6, 0, 1) ** .7)], -1)
    Image.fromarray(im).save(D + "/piste_amas.png", optimize=True); print("amas : pentes, écart type %.3f, extrême %.2f, tas %.0f %%, hauteur %.0f cm" % (sx.std(), np.abs(sx).max(), 100 * (ep > 0).mean(), 100 * np.percentile(h, 99)))

def etat():
    M = 1024; R = np.asarray(Image.open(D + "/core_mask_low.png").convert("RGBA"))[..., 0].astype("f4") / 255; H = np.empty((4096, 4096), "f4")
    for k in range(4): j, i = (k // 2) * 2048, (k % 2) * 2048; H[j:j + 2048, i:i + 2048] = np.fromfile(D + "/core_low_%d.f32" % k, "<f4").reshape(2048, 2048)
    g = np.fromfile(D + "/groom.f16", "<f2").reshape(2048, 2048, 2).astype("f4"); d2 = lambda a: a.reshape(2048, 2, 2048, 2).mean((1, 3)); p = ss(.3, .7, d2(R)); h = d2(H)
    gz, gx = np.gradient(gaussian_filter(h, 2.5), 4.0); fx, fz = -gx, -gz; r = np.hypot(fx, fz); fx, fz = fx / (r + 1e-6), fz / (r + 1e-6)      # sens de la pente
    az, ax = np.gradient(g[..., 0], 4.0); na = np.hypot(ax, az); ok = (na > .5) * (na < 1.5) * p * ss(.5, 1, g[..., 1]); tx, tz = -az / (na + 1e-6), ax / (na + 1e-6); s = np.sign(gaussian_filter(p * (tx * fx + tz * fz), 6)); s[s == 0] = 1      # sens de la piste, vers le bas
    w = 1.6 * ok; vx, vz = fx * np.clip(r * 3, .15, 1) + tx * s * w, fz * np.clip(r * 3, .15, 1) + tz * s * w; f = lambda a: gaussian_filter(a * (p + 1e-4), 3) / (gaussian_filter(p, 3) + 1e-4); vx, vz = f(vx), f(vz); n = np.hypot(vx, vz) + 1e-6; vx, vz = vx / n, vz / n
    # fréquentation : rien au bord, là où la dameuse a laissé son velours ; au milieu, plus sur les pistes étroites et raides, moins sur les larges boulevards
    e = distance_transform_edt(d2(R) > .5) * 4.0; larg = gaussian_filter(np.where(p > .5, e, 0), 5) / (gaussian_filter((p > .5) * 1., 5) + 1e-4); us = ss(2, 11, e) * (.55 + .45 * ss(.12, .40, r)) * (1 - .35 * ss(9, 20, larg))
    F = json.load(open(D + "/features.json")); J, I = np.mgrid[:2048, :2048]; pi = np.zeros((2048, 2048), "f4")
    for l in F["lifts"]:
        if len(l["pts"]) < 2: continue
        for (x, z, *_), ra in ((l["pts"][0], 30.), (l["pts"][-1], 24.)):
            i, j = (x + 2048) / 4, (z + 2048) / 4; k = 14; a, b_ = max(0, int(j) - k), max(0, int(i) - k); sl = (slice(a, a + 2 * k), slice(b_, b_ + 2 * k)); pi[sl] = np.maximum(pi[sl], 1 - ss(ra * .45, ra, np.hypot(I[sl] - i, J[sl] - j) * 4))
    pi = np.maximum(pi, .6 * (1 - ss(.5, .95, gaussian_filter(np.where(g[..., 1] > .25, g[..., 1], 1), 1.5)))) * p; q = lambda a: a.reshape(M, 2, M, 2).mean((1, 3)); pl = q(p) > .003; im = np.stack([oct_(np.where(pl, .5 + .5 * q(vx), .5)), oct_(np.where(pl, .5 + .5 * q(vz), .5)), oct_(q(us * p)), oct_(q(pi))], -1)
    Image.fromarray(im, "RGBA").save(D + "/piste_etat.png", optimize=True); print("état : fréquentation moyenne %.2f, piétiné %.1f %% des pistes ; signe des axes concordant avec la descente : %.0f %%" % (us[p > .5].mean(), 100 * (pi[p > .5] > .3).mean(), 100 * (s[ok > .5] > 0).mean()))
if "images" in QUOI: amas()
if "etat" in QUOI: etat()
