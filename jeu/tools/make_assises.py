#!/usr/bin/env python3
"""Assise des parois : make_assises.py data   -> core_low_*.f32 (et la hauteur des étoiles de monde.json). Relançable, à refaire dès que cliffs.bin ou le relief change.
Les parois sont de grands triangles posés 40 cm, parfois 4 m, au-dessus de la neige : le relief à mailles de 2 m coupe les arêtes de la triangulation. Le skieur tenait sur un triangle
qu'on ne voit pas de dos, au-dessus d'un creux ; et la neige formait des lames d'un point de large. Ici, la neige monte jusque sous la roche (JEU), s'en éloigne en pente douce, et les lames de neige sont rabotées ; la roche ne bouge pas.
Rien ne change sur les pistes, dans le snowpark, ni autour des bâtiments."""
import sys, os, json, struct, numpy as np
from PIL import Image
from scipy.ndimage import maximum_filter
Image.MAX_IMAGE_PIXELS = None
D = sys.argv[1]; P = lambda f: os.path.join(D, f); N, LO = 4096, -2048.0
JEU = 0.12          # la roche dépasse la neige de tant (m)
TOLERE = 0.25       # entre deux points du relief, sur une arête, elle peut dépasser de tant : au-delà, on remonte la neige
LAME = 1.3          # écart le plus grand entre un point et le milieu de deux voisins opposés, à 2 m (m)
COULE = 0.22        # au pied d'une paroi, la neige ajoutée descend de tant par maille
H = np.zeros((N, N))
for k in range(4): j, i = (k // 2) * 2048, (k % 2) * 2048; H[j:j + 2048, i:i + 2048] = np.fromfile(P("core_low_%d.f32" % k), "<f4").reshape(2048, 2048)
H0 = H.copy(); M = np.asarray(Image.open(P("core_mask_low.png")).convert("RGBA")); fixe = maximum_filter((M[..., 0] > 5) | (M[..., 3] > 40), 3)
b = open(P("cliffs.bin"), "rb").read(); nb, = struct.unpack_from("<I", b, 0); o = 4; blocs = []
for _ in range(nb):
    n, = struct.unpack_from("<I", b, o); c = np.frombuffer(b, "<f4", 3, o + 4).astype(float); blocs.append((c, np.frombuffer(b, "<f4", n * 3, o + 16).reshape(-1, 3) + c)); o += 16 + n * 24
V = np.concatenate([v for _, v in blocs]); parc = json.load(open(P("parc.json")))["axe"]; q = np.array(parc)
i0, j0 = ((q.min(0) - 70 - LO) / 2).astype(int); i1, j1 = ((q.max(0) + 70 - LO) / 2).astype(int); fixe[j0:j1, i0:i1] = True
def coins(x, z):
    fx, fz = (x - LO) / 2 - .5, (z - LO) / 2 - .5; i, j = np.floor(fx).astype(int).clip(0, N - 2), np.floor(fz).astype(int).clip(0, N - 2); u, v = fx - i, fz - j
    return np.stack([j * N + i, j * N + i + 1, (j + 1) * N + i, (j + 1) * N + i + 1]), np.stack([(1 - u) * (1 - v), u * (1 - v), (1 - u) * v, u * v])
def lire(A, x, z): k, w = coins(x, z); return (A.ravel()[k] * w).sum(0)
ORI = np.array([2048., 2000., 2048.])
def points(V):      # assez de points sur chaque face pour qu'aucune maille n'échappe
    T = V.reshape(-1, 3, 3); c = np.linalg.norm(T - np.roll(T, 1, 1), axis=2).max(1); out = []
    for m, a, e in ((3, 0, 4), (6, 4, 9), (8, 9, 14), (12, 14, 20), (20, 20, 34), (36, 34, 1e9)):
        t = T[(c >= a) & (c < e)]; u, v = np.meshgrid((np.arange(m) + .5) / m, (np.arange(m) + .5) / m); k = u + v < 1; g = np.concatenate([np.stack([1 - u[k] - v[k], u[k], v[k]], 1), [[.98, .01, .01], [.01, .98, .01], [.01, .01, .98], [.49, .49, .02], [.49, .02, .49], [.02, .49, .49]]])
        out.append(np.einsum("sk,fkd->fsd", g.astype("f4"), (t - ORI).astype("f4")).reshape(-1, 3))
    return np.concatenate(out)
def bilan(H, V, quoi):
    p = points(V); x, z = p[:, 0] + 2048., p[:, 2] + 2048.; g = np.concatenate([p[a:a + 2000000, 1] + 2000. - lire(H, x[a:a + 2000000], z[a:a + 2000000]) for a in range(0, len(p), 2000000)]); a = lambda s: len(np.unique(coins(x[g > s], z[g > s])[0][0])); w = coins(x[g > .5], z[g > .5])[0]; w = fixe.ravel()[w].any(0) if w.size else np.zeros(1); print("%s : roche au-dessus de la neige, cachée dessous %.1f %%, médiane %.2f m, 99 %% %.2f, pire %.2f ; mailles à plus de 25 cm : %d, 50 cm : %d, 1 m : %d ; part des plus de 50 cm au bord d'une piste ou d'un bâtiment : %.2f" % (quoi, 100 * (g < -.02).mean(), np.median(g), np.percentile(g, 99), g.max(), a(.25), a(.5), a(1), w.mean()))
def lames(H): return np.stack([H - (np.roll(H, (dj, di), (0, 1)) + np.roll(H, (-dj, -di), (0, 1))) / 2 for dj, di in ((0, 1), (1, 0), (1, 1), (1, -1))]) / np.array([1, 1, 1.41, 1.41])[:, None, None]
def compte(H, quoi): l = np.abs(lames(H)).max(0); l[~libre | couvert] = 0; l[:3] = l[-3:] = 0; l[:, :3] = l[:, -3:] = 0; print("%s : lames et trous de neige d'un point, plus de 1,5 m : %d, 2,5 m : %d" % (quoi, (l > 1.5).sum(), (l > 2.5).sum()))
bilan(H, V, "avant")
libre = ~fixe; libre[:4] = libre[-4:] = False; libre[:, :4] = libre[:, -4:] = False
# aux points du relief que la roche couvre : sa hauteur exacte, moins JEU ; puis, pour les bords de faces entre deux points, on remonte les coins de la maille
f = H.ravel().copy(); li = libre.ravel(); roc = np.full(N * N, -np.inf); G = V.reshape(-1, 3, 3); X = (G[..., 0] - LO) / 2 - .5; Z = (G[..., 2] - LO) / 2 - .5; x0, z0 = np.ceil(X.min(1)), np.ceil(Z.min(1)); la, lb = np.floor(X.max(1)) - x0, np.floor(Z.max(1)) - z0
det = (Z[:, 1] - Z[:, 2]) * (X[:, 0] - X[:, 2]) + (X[:, 2] - X[:, 1]) * (Z[:, 0] - Z[:, 2]); det = np.where(np.abs(det) < 1e-9, 1e-9, det)
for di in range(int(la.max()) + 1):
    for dj in range(int(lb.max()) + 1):
        t = np.flatnonzero((la >= di) & (lb >= dj))
        if not len(t): continue
        x, z = x0[t] + di, z0[t] + dj; u = ((Z[t, 1] - Z[t, 2]) * (x - X[t, 2]) + (X[t, 2] - X[t, 1]) * (z - Z[t, 2])) / det[t]; v = ((Z[t, 2] - Z[t, 0]) * (x - X[t, 2]) + (X[t, 0] - X[t, 2]) * (z - Z[t, 2])) / det[t]
        m = (u > -1e-3) & (v > -1e-3) & (u + v < 1.001) & (x >= 0) & (z >= 0) & (x < N) & (z < N); t = t[m]; np.maximum.at(roc, (z[m] * N + x[m]).astype(int), u[m] * G[t, 0, 1] + v[m] * G[t, 1, 1] + (1 - u[m] - v[m]) * G[t, 2, 1])
couvert = np.isfinite(roc).reshape(N, N); compte(H, "avant"); couvert = couvert.ravel(); r = np.where(couvert, roc, np.nan).reshape(N, N); e = np.full((N, N), -1e4)
for dj, di in ((0, 1), (1, 0), (0, -1), (-1, 0), (1, 1), (1, -1), (-1, 1), (-1, -1)): a = np.roll(r, (dj, di), (0, 1)); c = np.roll(r, (2 * dj, 2 * di), (0, 1)); a = np.where(np.isnan(c), a, a + np.clip(a - c, -9, 2.5)); e = np.fmax(e, a)      # juste hors de la roche : jamais plus haut que la face prolongée
haut = np.where(couvert, roc, e.ravel()) - .03; del r, e; f = np.where(li & couvert, roc - JEU, f); p = points(V); K, W, B = [], [], []
for a in range(0, len(p), 1000000):
    q = p[a:a + 1000000].astype(float) + ORI; k, w = coins(q[:, 0], q[:, 2]); m = q[:, 1] - TOLERE - (f[k] * w).sum(0) > .01; K.append(k[:, m]); W.append(w[:, m]); B.append(q[m, 1] - TOLERE)
k = np.concatenate(K, 1); w = np.concatenate(W, 1); y = np.concatenate(B); s = (w * w).sum(0); del p, K, W, B
for _ in range(60):
    g = y - (f[k] * w).sum(0); m = g > .01
    if not m.any(): break
    d = np.zeros(N * N)
    for c in range(4): np.maximum.at(d, k[c][m], w[c][m] * g[m] / s[m])
    d[~li] = 0; f = np.maximum(f, np.minimum(f + d, haut))
H = f.reshape(N, N); couvert = couvert.reshape(N, N); bilan(H, V, "assis"); d = H - H0
for _ in range(24):          # congère : hors de la roche, la neige ajoutée s'amincit peu à peu
    v = np.maximum.reduce([np.roll(d, 1, 0), np.roll(d, -1, 0), np.roll(d, 1, 1), np.roll(d, -1, 1)]) - COULE; e = np.where(libre & ~couvert, np.maximum(d, np.minimum(v, 5)), d)
    if np.abs(e - d).max() < 1e-3: break
    d = e
H = H0 + d; compte(H, "assis"); tenu = maximum_filter(couvert, 3)      # points qui portent une face
bosse = np.where(tenu, 1.45, LAME)
for _ in range(60):          # raboter les crêtes de neige d'un point de large, combler les fentes
    l = lames(H); d = np.where(l.max(0) > bosse, bosse - l.max(0), 0) + np.where(l.min(0) < -LAME, -(l.min(0) + LAME), 0); d[~libre | couvert] = 0
    if np.abs(d).max() < .02: break
    H += d * .45
H = np.where(np.abs(H - H0) > .004, np.round(H * 1024) / 1024, H0); bilan(H, V, "après"); compte(H, "après")
x = H - H0; print("neige changée : %.1f ha, de %.2f à %.2f m ; sur les pistes : %.3f" % ((np.abs(x) > .02).sum() * 4e-4, x.min(), x.max(), np.abs(x[M[..., 0] > 5]).max()))
if len(sys.argv) > 2: H.astype("<f4").tofile(sys.argv[2]); sys.exit()      # essai : rien d'autre n'est écrit
for k in range(4): j, i = (k // 2) * 2048, (k % 2) * 2048; H[j:j + 2048, i:i + 2048].astype("<f4").tofile(P("core_low_%d.f32" % k))
mo = json.load(open(P("monde.json"))); n = 0
for e in mo["etoiles"]:
    d = float(lire(H - H0, np.array([e[0]]), np.array([e[2]]))[0])
    if abs(d) > .005: e[1] = round(e[1] + d, 2); n += 1
if n: json.dump(mo, open(P("monde.json"), "w"), ensure_ascii=False, separators=(",", ":"))
print("étoiles remontées :", n)
