#!/usr/bin/env python3
"""Les gens de la station : quels os suit chaque sommet de data/foule.bin, et tous les mouvements de tools/bake_passants.gd dans une image.
Usage : 1) tests/banc.sh tools/bake_passants.gd DOSSIER   2) python3 tools/make_passants.py DOSSIER data/foule.bin data/passants.bin
À relancer après make_foule.py. passants.bin : nombre de maillages, puis pour chacun n, 4 os (u1) et 4 poids (u1) par sommet ; largeur, hauteur, image RGBA (f2, trois points par os :
les lignes de sa matrice par rapport à la pose de foule.bin ; une ligne par instant) ; longueur, puis texte JSON {clips: nom, ligne, images, durée}, cou}."""
import sys, glob, os, json, numpy as np
from scipy.spatial import cKDTree
from scipy.sparse import coo_matrix
from scipy.sparse.csgraph import connected_components
D, FOULE, OUT = sys.argv[1:4]; NB = 26
P, W, part, noms = [], [], [], []
for f in sorted(glob.glob(D + "/*_*.bin")):
    b = open(f, "rb").read(); n = np.frombuffer(b, "<u4", 1)[0]; P.append(np.frombuffer(b, "<f4", n * 3, 4).reshape(-1, 3)); W.append(np.frombuffer(b, "<f4", n * NB, 4 + n * 12).reshape(-1, NB)); part += [len(noms)] * n; noms.append(os.path.basename(f)[:-4])
P, W, part = np.concatenate(P), np.concatenate(W), np.array(part); arbre = [cKDTree(P[part == i]) for i in range(len(noms))]
fam = np.array([n.split("_")[0] for n in noms]); LIB = {1: ["Veste"], 3: ["Pantalon"], 7: ["Sac"], 9: ["Capuche"], 10: ["Capuchesac"], 12: ["Col"]}      # cases de teinte de make_foule.py -> pièces ; les autres : gants, casque, skis…
b = open(FOULE, "rb").read(); q = np.frombuffer(b, "<u4", 1)[0]; o = 4; out = [np.uint32(q).tobytes()]
for lv in range(q):
    n, m = np.frombuffer(b, "<u4", 2, o); o += 8; V = np.frombuffer(b, "<f4", n * 3, o).reshape(-1, 3); o += n * (12 + 12 + 24 + 8); teinte = np.frombuffer(b, "u1", n * 4, o).reshape(-1, 4)[:, 3]; o += n * 4; I = np.frombuffer(b, "<i4", m, o).reshape(-1, 3); o += m * 4
    _, u = np.unique(np.concatenate([np.round(V, 4), teinte[:, None] * 0], 1), axis=0, return_inverse=True); u = u.ravel(); e = np.concatenate([I[:, :2], I[:, 1:]]); k, comp = connected_components(coo_matrix((np.ones(len(e)), (u[e[:, 0]], u[e[:, 1]])), shape=(u.max() + 1,) * 2), directed=False); comp = comp[u]
    os4 = np.zeros((n, 4), "u1"); po4 = np.zeros((n, 4)); pire = 0
    for c in range(k):
        s = np.where(comp == c)[0]; t = np.bincount(teinte[s]).argmax(); pos = [i for i in range(len(noms)) if fam[i] in LIB[t]] if t in LIB else [i for i in range(len(noms)) if not any(fam[i] in v for v in LIB.values())]
        if t == 8: w = np.zeros((len(s), NB)); w[:, 5] = 1      # natte : suit la tête
        else:
            d = [arbre[i].query(V[s], k=min(3, arbre[i].n)) for i in pos]; best = int(np.argmin([np.percentile(x[0][:, 0], 90) for x in d])); dd, ii = d[best]; g = 1 / (dd + 1e-4); g /= g.sum(1, keepdims=True); w = (W[part == pos[best]][ii] * g[..., None]).sum(1); pire = max(pire, np.percentile(dd[:, 0], 90))
            if len(s) > 60 and lv == 0: print("   ", len(s), "sommets, case", t, "->", noms[pos[best]], "écart 90 %% %.1f mm" % (np.percentile(dd[:, 0], 90) * 1000))
        r = np.argsort(-w, 1)[:, :4]; g = np.take_along_axis(w, r, 1); g /= g.sum(1, keepdims=True); os4[s] = r; po4[s] = g
    w8 = np.round(po4 * 255).astype(int); w8[:, 0] += 255 - w8.sum(1); out += [np.uint32(n).tobytes(), os4.tobytes(), w8.astype("u1").tobytes()]; print("maillage", lv, n, "sommets,", k, "morceaux, pire écart %.1f mm" % (pire * 1000))
b = open(D + "/mouvements.bin", "rb").read(); nc, nb = np.frombuffer(b, "<u4", 2); o = 8; info = json.load(open(D + "/clips.json")); R = []; y = 0; assert nb == NB
for c in range(nc):
    n = int(np.frombuffer(b, "<u4", 1, o)[0]); o += 4; R.append(np.frombuffer(b, "<f4", n * nb * 12, o).reshape(n, nb * 3, 4)); o += n * nb * 48; info["clips"][c]["ligne"] = y; y += n
R = np.concatenate(R); assert np.isfinite(R).all(); out += [np.array([R.shape[1], R.shape[0]], "<u4").tobytes(), R.astype("<f2").tobytes()]; j = json.dumps(info, ensure_ascii=False).encode(); out += [np.uint32(len(j)).tobytes(), j]
open(OUT, "wb").write(b"".join(out)); print("mouvements", R.shape, "max", np.abs(R).max(), "fichier", os.path.getsize(OUT) // 1024, "Ko")
