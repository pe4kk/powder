#!/usr/bin/env python3
"""make_passages.py data lignes.json [image.png] : quelques traces de skis sur chaque piste, qui vont quelque part. Tirage fixe, relançable ; à refaire si les pistes changent
(lignes.json : tools/passages_lignes.gd). Chaque passage est une descente entière, du haut en bas, avec le style d'un skieur (grands virages, moyens ou petits) ; là où une piste
naît d'une autre ou s'y jette, il sort d'un passage de l'autre ou le rejoint : rien ne commence ni ne finit au milieu de la neige, sauf au pied et en haut des remontées.
Sortie : data/passages.bin (premier domaine) et data/annexe/passages.bin (le reste : 40 secteurs de large à partir de x = -4096, z = -2048), 1024 ou 1600 secteurs de 256 m (place, taille, taille dépliée, en u32), puis les passages de chacun, format de memoire_neige.gd, pliés (zlib)."""
import sys, json, zlib, struct, numpy as np
from PIL import Image
from scipy.ndimage import gaussian_filter1d, map_coordinates
from scipy.spatial import cKDTree
D = sys.argv[1]; L = json.load(open(sys.argv[2])); PAS = 1.0; R = np.random.default_rng(12); TAU = 2 * np.pi
sys.path.insert(0, __file__.rsplit("/", 1)[0] if "/" in __file__ else "."); import annexe
M = annexe.image(D, "core_mask_low")[..., 0].astype("f4") / 255; NM = len(M); COTE, OX, OZ, MARGE, NB, VB = 256.0, -4096.0, -2048.0, 32.0, 40, 32
piste = lambda p: map_coordinates(M, [(p[:, 1] - OZ) / 2 - .5, (p[:, 0] - OX) / 2 - .5], order=1, mode="nearest")
ss = lambda a, b, x: (lambda t: t * t * (3 - 2 * t))(np.clip((x - a) / (b - a), 0, 1))
def pas(p, d=PAS): s = np.r_[0, np.cumsum(np.hypot(*np.diff(p, axis=0).T))]; t = np.arange(0, s[-1], d); return np.stack([np.interp(t, s, p[:, k]) for k in (0, 1)], 1)
def cote(p): t = np.gradient(p, axis=0); t /= np.maximum(np.hypot(*t.T), 1e-6)[:, None]; return np.stack([-t[:, 1], t[:, 0]], 1), t

class Piste: pass
P = []
for l in L:
    c = pas(np.array(l["p"], float))
    if len(c) < 90: continue
    q = Piste(); q.n = l["n"]; q.c = pas(np.stack([gaussian_filter1d(c[:, k], 9, mode="nearest") for k in (0, 1)], 1)); w, _ = cote(q.c); n = len(q.c); lar = np.zeros((2, n))
    for j, sg in enumerate((-1, 1)):      # largeur libre de chaque côté
        ok = np.ones(n, bool)
        for d in np.arange(1.5, 26, 1.5): ok &= piste(q.c + w * sg * d) > .55; lar[j] += ok * 1.5
    q.g, q.d = (gaussian_filter1d(np.array([a[max(0, i - 12):i + 13].min() for i in range(n)]), 12, mode="nearest") for a in lar); q.w = w; q.s = np.arange(n) * PAS; P.append(q)
ARB = [cKDTree(q.c) for q in P]
def voisine(i, p, fin):      # piste où l'on arrive (ou d'où l'on vient) : la plus proche qui continue assez loin
    best = (32.0, None, 0)
    for j, q in enumerate(P):
        if j == i: continue
        d, k = ARB[j].query(p)
        if d < best[0] and (len(q.c) - k > 130 if fin else k > 130): best = (d, j, k)
    return best[1:]
vus = np.zeros((1280, 1280), "u1"); case = lambda p: (np.clip(((p[:, 1] - OZ) / 8).astype(int), 0, 1279), np.clip(((p[:, 0] - OX) / 8).astype(int), 0, 1279))
for i in np.argsort([-len(q.c) for q in P]):
    q = P[i]; n = len(q.c); s = q.s; a = case(q.c); deja = (vus[a] > 0).mean(); q.pas = []
    for y in (-1, 0, 1):
        for x in (-1, 0, 1): vus[np.clip(a[0] + y, 0, 1279), np.clip(a[1] + x, 0, 1279)] = 1
    large = np.median(q.g + q.d); nb = 1 if deja > .5 else 4 if large > 30 else 3 if large > 14 else 2; q.h = voisine(i, q.c[0], False); q.b = voisine(i, q.c[-1], True)
    for k in range(nb):
        f = (k + .5) / nb * 2 - 1 + R.uniform(-.2, .2); genre = R.choice(3, p=[.42, .36, .22]); lo, am = [(R.uniform(46, 66), R.uniform(3.4, 5.4)), (R.uniform(27, 36), R.uniform(1.5, 2.4)), (R.uniform(14, 18), R.uniform(.55, .95))][genre]
        lent = lambda e: gaussian_filter1d(R.standard_normal(n + 400), e)[200:n + 200] * np.sqrt(2 * e * np.sqrt(np.pi))      # variations lentes d'un vrai skieur
        ph = np.cumsum(TAU / (lo * np.clip(1 + .20 * lent(35), .65, 1.5))) * PAS + R.uniform(0, TAU); a = am * np.clip(1 + .30 * lent(40), .35, 1.5)
        bout = ss(0, 45, s) * ss(0, 45, s[-1] - s); g, d = np.maximum(q.g - 2.2, .3), np.maximum(q.d - 2.2, .3); mil = (d - g) / 2; demi = (g + d) / 2; a = np.minimum(a, demi * .8)
        u = mil + np.clip(f * .85 + .22 * lent(70), -1, 1) * (demi - a) * (.12 + .88 * bout) + a * np.sin(ph) * bout; u = gaussian_filter1d(u, 1.5); q.pas.append(q.c + q.w * u[:, None])
def lien(a, b):      # de la fin de a au début de b, sans angle
    ta, tb = a[-1] - a[-4], b[3] - b[0]; e = np.hypot(*(b[0] - a[-1])); ta, tb = ta / np.hypot(*ta) * e, tb / np.hypot(*tb) * e; t = np.linspace(0, 1, max(4, int(e)))[1:-1, None]
    return (2 * t ** 3 - 3 * t ** 2 + 1) * a[-1] + (t ** 3 - 2 * t ** 2 + t) * ta + (3 * t ** 2 - 2 * t ** 3) * b[0] + (t ** 3 - t ** 2) * tb
def bon(p): return len(p) and piste(p).min() > .45
def tourne(a, b): x, y = a[-1] - a[-4], b[-1] - b[0]; return np.dot(x, y) / (np.hypot(*x) * np.hypot(*y) + 1e-6)
T = []; lies = [0, 0, 0, 0]
for i, q in enumerate(P):
    for k, p in enumerate(q.pas):
        for sens, (j, c) in ((0, q.h), (1, q.b)):
            if j is None: continue
            lies[sens * 2] += 1; best = None
            for v in P[j].pas:
                for av in (35, 50, 70, 95):
                    for co in (12, 30):
                        if sens: a, b = p[:-co], v[c + av:c + av + 12]
                        else: a, b = v[max(0, c - av - 12):max(1, c - av)], p[co:]
                        if len(a) < 30 - 20 * (1 - sens) or len(b) < 10: continue
                        m = lien(a, b[:12]); 
                        if not bon(m): continue
                        z = np.vstack([a[-8:], m, b[:8]]); t = np.diff(z, axis=0); an = np.arctan2(t[:, 1], t[:, 0]); cour = np.abs((np.diff(an) + np.pi) % TAU - np.pi) / np.maximum(np.hypot(*t.T)[1:], .2); note = cour.max() + len(m) * .001
                        if best is None or note < best[0]: best = (note, m, co)
            if best and best[0] < .30: lies[sens * 2 + 1] += 1; p = np.vstack([p[:-best[2]], best[1]]) if sens else np.vstack([best[1], p[best[2]:]])
        p = pas(p, .5)      # épingles : un écart plus grand que le rayon du virage repliait la trace sur elle-même
        for _ in range(3): d1 = np.gradient(p, axis=0); d2 = np.gradient(d1, axis=0); r = np.abs(d1[:, 0] * d2[:, 1] - d1[:, 1] * d2[:, 0]) / np.maximum(np.hypot(*d1.T), .05) ** 3; f = np.clip(gaussian_filter1d((r > .24).astype(float), 8) * 3, 0, 1)[:, None]; p = pas(p * (1 - f) + f * np.stack([gaussian_filter1d(p[:, k], 9, mode="nearest") for k in (0, 1)], 1), .5)
        T.append(p)
print("%d pistes, %d passages, %d km ; naissances reliées %d sur %d, arrivées %d sur %d" % (len(P), len(T), sum(len(t) for t in T) * .5 / 1000, lies[1], lies[0], lies[3], lies[2]))
SECT = [bytearray() for _ in range(NB * NB)]; ech = 65535 / (COTE + 2 * MARGE); num = 1
for t in T:
    w, ta = cote(np.stack([gaussian_filter1d(t[:, k], 2, mode="nearest") for k in (0, 1)], 1)); an = np.unwrap(np.arctan2(ta[:, 1], ta[:, 0])); cour = gaussian_filter1d(np.gradient(an) / .5, 2); ser = np.clip(np.abs(cour) / .14, 0, 1); hors = piste(t) < .5
    ix = [0]      # peu de points en ligne droite, plus dans les virages
    while ix[-1] < len(t) - 1: r = np.abs(cour[ix[-1]:ix[-1] + 5]).max(); ix.append(min(len(t) - 1, ix[-1] + max(1, int(min(2.6, np.sqrt(8 * .012 / max(r, 1e-4))) / .5))))
    ix = np.array(ix); sec = np.floor((t[ix] - [OX, OZ]) / COTE).astype(int); i0 = 0
    for e in range(1, len(ix) + 1):
        if e < len(ix) and (sec[e] == sec[i0]).all() and e - i0 < 590 and hors[ix[e]] == hors[ix[i0]]: continue
        v = ix[i0:min(e + 1, len(ix))]; sx, sy = sec[i0]; i1 = i0; i0 = e
        if len(v) < 2 or hors[ix[i1]] or not (0 <= sx < NB and 0 <= sy < NB): continue
        o = np.array([OX + sx * COTE - MARGE, OZ + sy * COTE - MARGE]); b = bytearray(struct.pack("<IIHH", num, 0, len(v), 0)); num += 1
        for z in v:
            xy = np.clip(np.round((t[z] - o) * ech), 0, 65535).astype(int); x = -w[z]; g = int((np.arctan2(x[0], x[1]) % TAU) / TAU * 65535); ec = .12 + .05 * ser[z]; la = .038 + .030 * ser[z]
            b += struct.pack("<HHHbbBBBBBB", xy[0], xy[1], g, -round(ec / .012), round(ec / .012), round(la * 250), 0, 0, 0, 0, 0)
        SECT[sy * NB + sx] += b
def ecrit(f, S):
    corps = bytearray(); tete = bytearray()
    for b in S: z = zlib.compress(bytes(b), 9) if b else b""; tete += struct.pack("<III", 12 * len(S) + len(corps), len(z), len(b)); corps += z
    open(f, "wb").write(tete + corps); print("%s : %.2f Mo, %d points, secteur le plus plein %d ko" % (f, (len(tete) + len(corps)) / 1e6, sum(map(len, S)) // 14, max(map(len, S)) // 1024))
ecrit(D + "/passages.bin", [SECT[y * NB + x + 8] for y in range(VB) for x in range(VB)]); ecrit(D + "/annexe/passages.bin", [b"" if x >= 8 and y < VB else SECT[y * NB + x] for y in range(NB) for x in range(NB)])
if len(sys.argv) > 3:
    from PIL import ImageDraw
    x0, z0, c = 380, 100, 700; e = 1400 / c; im = Image.fromarray((M[int((z0 - OZ) / 2):int((z0 + c - OZ) / 2), int((x0 - OX) / 2):int((x0 + c - OX) / 2)] * 90).astype("u1")).resize((1400, 1400)).convert("RGB"); dr = ImageDraw.Draw(im)
    for i, t in enumerate(T): dr.line([((x - x0) * e, (z - z0) * e) for x, z in t], fill=[(255, 200, 90), (120, 220, 255), (190, 255, 150), (255, 140, 200)][i % 4], width=2)
    im.save(sys.argv[3])
