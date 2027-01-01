"""Sapins à facettes : marque (alpha de la couleur à 0) les facettes du tronc et du bourrelet de neige au pied. Dans les bois serrés, elles restent en place quand le feuillage monte (shaders/bois.gdshaderinc) ;
sans cette marque, une facette moitié tronc moitié branche s'étirait du sol à la couronne. Usage : marque_troncs.py models/sapins.glb      (après make_sapins.py, relançable ; puis import)"""
import json, struct, sys, numpy as np
p = sys.argv[1]; b = bytearray(open(p, "rb").read()); n = struct.unpack_from("<I", b, 12)[0]; J = json.loads(b[20:20 + n]); o = 28 + n
def lis(i):
    a = J["accessors"][i]; v = J["bufferViews"][a["bufferView"]]; return np.frombuffer(b, {5126: "<f4", 5123: "<u2", 5121: "u1", 5125: "<u4"}[a["componentType"]], a["count"] * {"SCALAR": 1, "VEC3": 3, "VEC4": 4}[a["type"]], o + v.get("byteOffset", 0) + a.get("byteOffset", 0))
for m in J["meshes"]:
    for q in m["primitives"]:
        A = q["attributes"]; P = lis(A["POSITION"]).reshape(-1, 3); C = lis(A["COLOR_0"]).reshape(-1, 4); T = lis(q["indices"]).reshape(-1, 3); assert len(P) == T.size      # une couleur par facette : aucun sommet partagé
        V = P[T]; r = np.hypot(V[..., 0], V[..., 2]).max(1); h = V[..., 1].max(1); c = C[T[:, 0], :3].astype(int); brun = c[:, 0] > c[:, 1] * 1.1; blanc = c.min(1) > 32767
        fixe = brun & (r < .055) | blanc & (h < .08) & (r < .16); f = np.zeros(len(P), bool); f[T[fixe].ravel()] = True; C[:, 3] = np.where(f, 0, 65535)
        print("%-12s %5d facettes, %4d tronc, %3d pied" % (m["name"], len(T), (brun & fixe).sum(), (blanc & fixe).sum()))
open(p, "wb").write(b)
