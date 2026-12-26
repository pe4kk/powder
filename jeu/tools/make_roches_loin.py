"""Rochers vus de loin : make_roches_loin.py data   (pip install fast-simplification). Refait dans data/roches.bin la finesse 1 (jusqu'à 200 m) à partir de la finesse 0, celle de près. Relançable ; à passer après make_roches.py.
La simplification de Blender coupait les sommets et tirait des pans en éventail : un piton changeait de forme quand on s'en approchait. Le reste ne change pas, collisions comprises ; essayé aussi pour la finesse 2 : moins bon que Blender, qui part là d'un volume adouci."""
import sys, struct, numpy as np, fast_simplification as fs
from scipy.spatial import cKDTree
F = sys.argv[1] + '/roches.bin'; b = open(F, 'rb').read(); o = 0; M = []; rng = np.random.default_rng(0)
CIBLES = {False: ((170, 48),), True: ((380, 70),)}      # facettes de pierre et de neige, par finesse ; blocs, puis massifs
def lit(t, n, c=1):
    global o; a = np.frombuffer(b, t, n * c, o).reshape(-1, c); o += n * c * 4; return a
for k in range(32): n, ni = lit('<i4', 2)[:, 0]; M.append((lit('<f4', n, 3), lit('<f4', n, 3), lit('<f4', n, 4), lit('<i4', ni // 3, 3)))
def soude(v, ix):
    _, a, i = np.unique(np.round(v * 250).astype(int), axis=0, return_index=True, return_inverse=True); t = i.ravel()[ix]; return v[a], t[(t[:, 0] != t[:, 1]) & (t[:, 1] != t[:, 2]) & (t[:, 2] != t[:, 0])]
def points(v, ix, n=40000):
    t = v[ix]; a = np.linalg.norm(np.cross(t[:, 1] - t[:, 0], t[:, 2] - t[:, 0]), axis=1); i = rng.choice(len(t), n, p=a / a.sum()); u = np.sort(rng.random((n, 2)), 1); return t[i, 0] * u[:, :1] + t[i, 1] * (u[:, 1:] - u[:, :1]) + t[i, 2] * (1 - u[:, 1:])
def ecart(A, B): a, c = points(A[0], A[3]), points(B[0], B[3]); return np.percentile(np.r_[cKDTree(c).query(a)[0], cKDTree(a).query(c)[0]], 95)
for k in range(8):
    v, nn, c, ix = M[k * 4]; nei = c[ix[:, 0], 1] > .5
    for e, cible in enumerate(CIBLES[k > 3], 1):
        V, N, C, I, q = [], [], [], [], 0
        for part, but, proches in ((~nei, cible[0], 14), (nei, cible[1], 5)):
            s = np.unique(ix[part]); P, T = fs.simplify(*soude(v, ix[part]), target_count=but, agg=7); u, T = np.unique(T, return_inverse=True); P = P[u]; T = T.reshape(-1, 3)
            d, i = cKDTree(v[s]).query(P, k=proches); w = 1 / (d + .02); w /= w.sum(1, keepdims=True); i = s[i]; n = (nn[i] * w[..., None]).sum(1); n /= np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-6)      # ombre propre et pente de la neige : celles du modèle de près, juste à côté
            V.append(P); N.append(n); C.append((c[i] * w[..., None]).sum(1)); I.append(T + q); q += len(P)
        neuf = tuple(np.concatenate(x) for x in (V, N, C, I)); print('modèle %d finesse %d : %d facettes au lieu de %d, écart au modèle de près %.3f au lieu de %.3f, hauteur %.2f (de près %.2f)' % (k, e, len(neuf[3]), len(M[k * 4 + e][3]), ecart(M[k * 4], neuf), ecart(M[k * 4], M[k * 4 + e]), neuf[0][:, 1].max(), v[:, 1].max())); M[k * 4 + e] = neuf
with open(F, 'wb') as f:
    for v, n, c, ix in M: f.write(struct.pack('<II', len(v), ix.size)); f.write(v.astype('<f4').tobytes() + n.astype('<f4').tobytes() + c.astype('<f4').tobytes() + ix.astype('<i4').tobytes())
