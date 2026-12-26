#!/usr/bin/env python3
"""Nuages du ciel, calculés une fois pour toutes : python3 tools/make_ciel.py data   (environ 4 min, numpy scipy pillow), puis import.
ciel_cumulus.png : petits cumulus en vrai volume, vus de la station sur 360°. R : lumière du soleil de grand bleu, G : du crépuscule (les autres heures sont entre
les deux), B : lumière du ciel et de la neige, A : opacité ; R, G, B déjà multipliés par A (R et G divisés par 2, les liserés dépassent 1).
ciel_voile.png : gris = fibres de cirrus, A = petits moutons d'altitude.
ciel_rang.png : rang de chaque amas (le shader ne montre que ceux sous nues.x) ; petite.
Colonne = atan(x, z), ligne = d.y de 0 (bas) à HAUT (la moitié pour les cumulus et les rangs). Images sans compression : le rendu sans carte graphique lit les autres cinq fois plus lentement. Rien n'est téléchargé : tout vient de ce tirage au sort."""
import sys, numpy as np
from multiprocessing import Pool
from PIL import Image
from scipy import ndimage as nd
L, H, HAUT = 4096, 1024, 0.80      # aucun cumulus dans la moitié du haut : elle n'est pas enregistrée
BASE = 1150.0      # dessous des nuages, au-dessus du regard
def sun(az, el): a, e = np.radians([az, el]); return np.array([np.sin(a) * np.cos(e), np.sin(e), -np.cos(a) * np.cos(e)])
SOLEILS = [sun(230, 28), sun(262, 9)]      # Mood.M : grand bleu, crépuscule (un degré plus haut, les bases restent lisibles)
def lisse(a, b, x): t = np.clip((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)
def tuile(n, s, dim, graine):
    t = nd.gaussian_filter(np.random.default_rng(graine).standard_normal((n,) * dim), s, mode="wrap"); return (t / t.std()).astype(np.float32)
B3 = tuile(96, 2.4, 3, 1)
def b3(p, pas, dec): return nd.map_coordinates(B3, [c * (6.0 / pas) + dec * k for c, k in zip(p, (1.0, 1.7, 2.3))], order=1, mode="grid-wrap")

def nuage(a):
    """a : graine, cap (rad), distance, largeur, hauteur -> fenêtre (x0, y0, image RGBA prémultipliée)"""
    g, cap, D, W, Ht = a; r = np.random.default_rng(g); v = max(D * 2 * np.pi / L * 1.05, W / 290)
    P = W * r.uniform(0.6, 0.9); nx, ny, nz = int(W * 1.45 / v), int(Ht * 1.35 / v) + 6, int(P * 1.45 / v)
    X, Y, Z = np.meshgrid((np.arange(nx) - nx / 2) * v, (np.arange(ny) - 3) * v, (np.arange(nz) - nz / 2) * v, indexing="ij"); X, Y, Z = [q.astype(np.float32) for q in (X, Y, Z)]
    # bulles d'air chaud : des boules tassées sous un profil bombé, plus petites vers les bords, un peu penchées par le vent
    F = np.full(X.shape, -1e9, np.float32); pen = r.uniform(-0.3, 0.3); bosses = r.uniform(-0.28, 0.28, (int(r.integers(2, 4)), 2)); fort = r.uniform(0.6, 1.0, len(bosses)); fort[0] = 1.0
    for i in range(34):
        q = r.uniform(0, 1) ** 0.6 * 0.40; an = r.uniform(0, 2 * np.pi); cx, cz = q * np.cos(an), q * np.sin(an)
        pr = max(f * np.exp(-((cx - b[0]) ** 2 + (cz - b[1]) ** 2) / 0.028) for f, b in zip(fort, bosses)); top = Ht * (0.20 + 0.80 * pr) * r.uniform(0.75, 1.0)
        R = min(W * r.uniform(0.06, 0.13) * (0.6 + 0.7 * pr), 0.55 * top + 0.03 * W); y = max(top - R, 0.0) * r.uniform(0.3, 1.0)
        pied = y * (0.15 if i % 3 else 0.9); f = R - np.sqrt((X - cx * W - pen * Y) ** 2 + (Y - np.clip(Y, pied, y)) ** 2 + (Z - cz * P) ** 2); k = np.clip(0.5 + 0.5 * (F - f) / (0.45 * R), 0, 1); F = f + (F - f) * k + 0.45 * R * k * (1 - k)
    f = (1 - np.sqrt((X / (0.40 * W)) ** 2 + (Z / (0.40 * P)) ** 2 + (Y / (0.30 * Ht)) ** 2)) * 0.24 * Ht; k = np.clip(0.5 + 0.5 * (F - f) / (0.10 * Ht), 0, 1); F = f + (F - f) * k + 0.10 * Ht * k * (1 - k)      # le socle commun, qui donne le dessous plat
    d = r.uniform(0, 60); p = (X, Y, Z); haut = lisse(0.0, 0.5 * Ht, Y); S = 0.16 * W
    # bourgeons : |bruit| fait des bosses rondes séparées par des plis, comme un chou-fleur ; le bas reste effiloché
    for k in range(7):
        t = S * 0.55 ** k
        if t < 2.0 * v: break
        n = np.clip(b3(p, t, d + 11 * k), -1.7, 1.7); F += t * (0.30 * (np.abs(n) - 0.8) * (0.35 + 0.65 * haut) + 0.20 * n * (1 - 0.45 * haut))
    sol = 0.05 * Ht * (1 + 0.8 * b3(p, W * 0.12, d + 5)); F -= 0.10 * W * (1 - lisse(-0.6, 1.0, Y / np.maximum(sol, v)))      # dessous plat, à peine gondolé
    # bord vaporeux : la densité monte peu à peu, mangée par un bruit fin
    fr = np.maximum(0.035 * W, 2.5 * v); rho = lisse(0.0, 1.0, F / fr - 0.30 * b3(p, 5.0 * v, d + 71) * lisse(1.6, 0.2, F / fr)) * lisse(0.0, 2.5 * fr, F + 0.6 * fr) * lisse(-0.5, 1.2, Y / np.maximum(sol, v))
    for ax, q, n_ in ((0, X, nx), (2, Z, nz)): rho *= lisse(0.5 * n_ * v, 0.40 * n_ * v, np.abs(q))
    sig = 26.0 / W     # opacité par mètre
    # soleil : épaisseur traversée, sur une grille deux fois moins fine
    q = rho[::2, ::2, ::2]; c, s = np.cos(cap), np.sin(cap); lum = []
    for S_ in SOLEILS:
        l = np.array([S_[0] * c - S_[2] * s, S_[1], S_[0] * s + S_[2] * c]); tau = np.zeros_like(q); t = 0.0; pas = 1.0      # repère du nuage : droite, haut, au loin
        for k in range(22):
            t += pas; tau += nd.shift(q, -l * t, order=1, mode="constant") * pas; pas *= 1.13
            if t > max(q.shape): break
        lum.append((tau * sig * 2 * v, l))
    dessus = np.cumsum(rho[:, ::-1], axis=1)[:, ::-1] * sig * v; dessous = np.cumsum(rho, axis=1) * sig * v
    amb = 0.60 * np.exp(-0.30 * dessus) + 0.20 * np.exp(-0.5 * dessous) + 0.18 * lisse(0, Ht, Y)
    # regard : un rayon par point de l'image
    demi = np.arctan(W * 0.78 / D); e0, e1 = (BASE - 4 * v) / np.hypot(D + P * .7, BASE), (BASE + Ht * 1.35) / np.hypot(max(D - P * .7, 500), BASE + Ht * 1.35)
    x0, x1 = int(np.floor((cap - demi) / (2 * np.pi) * L)), int(np.ceil((cap + demi) / (2 * np.pi) * L)); y0, y1 = max(0, int(e0 / HAUT * H) - 2), min(H, int(e1 / HAUT * H) + 3)
    U, V = np.meshgrid((np.arange(x0, x1) + 0.5) / L * 2 * np.pi - cap, (np.arange(y0, y1) + 0.5) / H * HAUT); co = np.sqrt(1 - V * V); dx, dy, dz = np.sin(U) * co, V, np.cos(U) * co
    n = int(nz * 1.05); T = np.ones_like(U); C = np.zeros(U.shape + (3,))
    ph = []
    for _, l in lum:
        m = np.clip(dx * l[0] + dy * l[1] + dz * l[2], -1, 1); ph.append(m)
    hg = lambda m, g_: (1 - g_ * g_) / (1 + g_ * g_ - 2 * g_ * m) ** 1.5
    for k in range(n):
        z = (k + 0.5) / n * nz * v - nz * v / 2; t = (D + z) / dz; co_ = [(dx * t) / v + nx / 2, (dy * t - BASE) / v + 3, np.full_like(U, z / v + nz / 2)]
        w = nd.map_coordinates(rho, co_, order=1); al = 1 - np.exp(-w * sig * nz * v / n / dz)
        if al.max() < 1e-4: continue
        for i in range(2):
            ta = nd.map_coordinates(lum[i][0], [c_ / 2 for c_ in co_], order=1, mode="nearest"); m = ph[i]
            # la lumière rebondit dans le nuage : trois passages, de plus en plus diffus ; vers le soleil, le bord fin s'allume
            e = 0.42 * np.exp(-ta) * (0.55 + 0.45 * np.minimum(hg(m, 0.72), 7.0)) + 0.40 * np.exp(-0.36 * ta) * (0.75 + 0.25 * hg(m, 0.4)) + 0.20 * np.exp(-0.08 * ta)
            C[..., i] += T * al * e
        C[..., 2] += T * al * nd.map_coordinates(amb, co_, order=1, mode="nearest"); T *= 1 - al
    return x0, y0, np.dstack([C, 1 - T]).astype(np.float32), D

def cumulus(pool):
    r = np.random.default_rng(12); liste = []
    def groupe(cap, D, n, W0, W1, et):
        for i in range(n):
            dd = D * r.uniform(0.82, 1.25); W = r.uniform(W0, W1) * (0.7 if i else 1.1); liste.append((len(liste) + 50, cap + r.normal(0, et), dd, W, W * r.uniform(0.20, 0.36)))
    # au loin, des rangées serrées sur l'horizon ; plus près, quelques-uns, jamais au-dessus de la tête
    for i in range(11): groupe(i / 11 * 2 * np.pi + r.uniform(-0.2, 0.2), r.uniform(20e3, 30e3), int(r.integers(2, 5)), 2600, 6000, 0.10)
    for i in range(12): groupe(i / 12 * 2 * np.pi + r.uniform(-0.2, 0.2), r.uniform(9e3, 14e3), int(r.integers(1, 3)), 2000, 4200, 0.11)
    for i in range(9): groupe(i / 9 * 2 * np.pi + r.uniform(-0.25, 0.25), r.uniform(4.6e3, 6.6e3), int(r.integers(1, 3)), 1300, 2900, 0.13)
    im = np.zeros((H, L, 4), np.float32)
    for x0, y0, c, D in sorted(pool.imap_unordered(nuage, liste), key=lambda t: -t[3]):
        ix = np.arange(x0, x0 + c.shape[1]) % L; bl = im[y0:y0 + c.shape[0]]; bl[:, ix] = c + bl[:, ix] * (1 - c[..., 3:])
    # rang : un seul par amas d'un tenant, les petits d'abord
    m = nd.binary_dilation(np.hstack([im[..., 3], im[..., 3]]) > 0.03, iterations=1); lab, n = nd.label(m); g = lab[:, L // 2:L // 2 + L]; g = np.roll(g, L // 2, 1)      # découpe à cheval sur la couture
    # les deux bords de cette découpe peuvent couper un amas : on réunit ses deux moitiés
    for y in range(H):
        a, b = g[y, L // 2 - 1], g[y, L // 2]
        if a and b and a != b: g[g == b] = a
    n = np.bincount(g.ravel()); fin = np.bincount(g.ravel(), im[..., 3].ravel()) / np.maximum(n, 1); miette = ((n < 1500) | (fin < 0.55))[g] & (g > 0); im[miette] = 0; g[miette] = 0; im[nd.distance_transform_edt(g == 0) > 6] = 0      # miettes et lambeaux transparents, qui feraient des taches isolées
    ids = [i for i in np.unique(g) if i]; ta = {i: (g == i).sum() for i in ids}; o = sorted(ids, key=lambda i: 0.60 * np.log(ta[i]) + r.normal(0, 0.8)); rang = np.zeros(g.max() + 1); 
    for k, i in enumerate(o): rang[i] = (k + 0.5) / len(o)
    ii = nd.distance_transform_edt(g == 0, return_distances=False, return_indices=True); print("%d nuages, ciel couvert à %.1f %% ; %d amas : nues.x (Mood.M) doit être un multiple de 1/%d, sinon un amas reste à moitié dissous" % (len(liste), 100 * im[..., 3].mean(), len(ids), len(ids)))
    return im, rang[g][ii[0], ii[1]]

def voile():
    B2 = tuile(1024, 2.4, 2, 5); r = np.random.default_rng(3)
    b = lambda p, f, d=0.0: nd.map_coordinates(B2, [p[0] * f * 6 + d * 31.7, p[1] * f * 6 + d * 17.3], order=1, mode="grid-wrap")
    U, V = np.meshgrid((np.arange(L) + 0.5) / L * 2 * np.pi - np.pi, (np.arange(H) + 0.5) / H * HAUT); co = np.sqrt(1 - V * V); t = 1.0 / (V + 0.30); p = [np.sin(U) * co * t, np.cos(U) * co * t]      # 0,30 : plafond adouci, sinon les fibres fuient toutes vers un même point de l'horizon, en éventail
    # cirrus : des grains étirés le long d'un vent qui tourne d'un endroit à l'autre (jamais tous vers un même point)
    ang = lambda q: 0.9 + 0.75 * b(q, 0.25, 1) + 0.45 * b(q, 0.8, 2)
    def fibres(f, n, pas, d):
        s = np.zeros_like(U); po = 0.0
        for sg in (-1, 1):
            q = [p[0].copy(), p[1].copy()]
            for k in range(n):
                w = 1 - k / n if sg > 0 else (1 - k / n) ** 3; a = ang(q); s += w * b(q, f, d); po += w * w; q[0] += sg * np.cos(a) * pas; q[1] += sg * np.sin(a) * pas      # tête nette d'un côté, longue traîne de l'autre
        return s / np.sqrt(po)
    f1, f2, f3 = fibres(9.0, 16, 0.016, 3), fibres(22.0, 24, 0.011, 4), fibres(50.0, 28, 0.007, 6)
    f = lambda x: x / x.std()
    fil = 0.35 * f(f1) + 0.55 * f(f2) + 0.60 * f(f3); lieu = 0.6 * b(p, 0.35, 7) + 0.75 * b(p, 0.9, 8) + 0.55 * b(p, 2.4, 9)
    ci = lisse(0.9, 3.1, lieu + 0.2 * fil) * lisse(-2.2, 2.4, fil + 0.5 * lieu)
    # moutons : petites balles serrées, rangées en vagues
    q = [p[0] + 0.05 * b(p, 2.0, 11), p[1] + 0.05 * b(p, 2.0, 12)]; o = np.sin((q[0] * 0.8 + q[1] * 0.6) * 52 + 2.2 * b(q, 0.8, 13)); n = 0.75 * np.abs(b(q, 17.0, 14)) + 0.45 * np.abs(b(q, 36.0, 15)) + 0.25 * b(q, 70.0, 18) + 0.28 * o
    li = 0.9 * b(p, 0.28, 16) + 0.5 * b(p, 0.9, 17) + 0.3 * b(p, 3.0, 19); mo = lisse(0.1, 2.3, n + 0.5 * (li - 0.9)) * lisse(0.6, 2.2, li)
    b_ = lisse(0.015, 0.10, V) * (1 - lisse(0.55, 0.79, V)); return ci * b_, mo * b_

if __name__ == "__main__":
    o = sys.argv[1]; quoi = sys.argv[2] if len(sys.argv) > 2 else ""      # « cumulus » ou « voile » : refaire l'une des deux seulement
    e = lambda a: (np.clip(a, 0, 1)[::-1] * 255 + 0.5).astype(np.uint8)      # ligne 0 = le haut
    with Pool(4) as pool:
        vo = pool.apply_async(voile) if quoi != "cumulus" else None
        if quoi != "voile":
            im, rang = cumulus(pool); Image.fromarray(e(rang)[H // 2 + 2::4, 2::4], "L").save(o + "/ciel_rang.png", optimize=True)
            Image.fromarray(np.dstack([e(im[..., 0] / 2), e(im[..., 1] / 2), e(im[..., 2]), e(im[..., 3])])[H // 2:], "RGBA").save(o + "/ciel_cumulus.png", optimize=True)
        if vo: ci, mo = vo.get(); Image.fromarray(np.dstack([e(ci), e(mo)]), "LA").save(o + "/ciel_voile.png", optimize=True)
