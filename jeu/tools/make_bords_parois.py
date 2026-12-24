#!/usr/bin/env python3
"""Bords libres des parois : make_bords_parois.py data   -> data/cliffs_bord.bin (à relancer dès que cliffs.bin change ; sans lui, ou s'il ne correspond plus, les parois gardent leurs découpes en triangles)
Les parois sont des triangles du relief choisis un par un selon leur pente : leurs bords sont des lignes droites. Pour chaque sommet, trois distances (en huitièmes de mètre)
aux trois côtés de son triangle, 255 si le côté touche une autre face de paroi : rocher.gdshader y fait mordre la neige d'un bord irrégulier."""
import sys, struct, zlib, numpy as np
D = sys.argv[1]; b = open(D + "/cliffs.bin", "rb").read(); k, = struct.unpack_from("<I", b, 0); o = 4; P = []
for i in range(k):
    n, = struct.unpack_from("<I", b, o); c = np.frombuffer(b, "<f4", 3, o + 4); P.append(np.frombuffer(b, "<f4", n * 3, o + 16).reshape(-1, 3) + c); o += 16 + n * 24
P = np.concatenate(P).astype(float); _, s = np.unique(np.round(P * 2).astype(int), axis=0, return_inverse=True); s = s.reshape(-1, 3); T = P.reshape(-1, 3, 3)
E = np.sort(np.stack([s[:, [1, 2]], s[:, [2, 0]], s[:, [0, 1]]], 1), axis=2); _, inv, nb = np.unique(E.reshape(-1, 2), axis=0, return_inverse=True, return_counts=True); libre = (nb[inv.ravel()] == 1).reshape(-1, 3)
aire2 = np.linalg.norm(np.cross(T[:, 1] - T[:, 0], T[:, 2] - T[:, 0]), axis=1); H = np.stack([aire2 / np.maximum(1e-3, np.linalg.norm(T[:, (j + 2) % 3] - T[:, (j + 1) % 3], axis=1)) for j in range(3)], 1)
out = np.full((len(T), 3, 4), 255, np.uint8)      # triangle, sommet, côté : hauteur au sommet d'en face, 0 aux deux autres
for j in range(3):
    for v in range(3): out[:, v, j] = np.where(libre[:, j], np.clip(H[:, j] * 8, 0, 254) if v == j else 0, 255)
z = zlib.compress(out.tobytes(), 9); open(D + "/cliffs_bord.bin", "wb").write(struct.pack("<I", out.size) + z); print(len(T), "faces,", libre.mean().round(3), "de côtés libres,", len(z) // 1024, "ko")
