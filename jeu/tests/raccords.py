#!/usr/bin/env python3
"""raccords.py : les bruits posés sur le monde peuvent-ils se couper en traits droits ? Depuis jeu/ : python3 tests/raccords.py
Un tirage écrit h(i + vec2(1, 0)) laisse la carte graphique calculer i * k + k au lieu de (i + 1) * k : l'arrondi change, et le coin commun à deux cases n'a plus la même valeur des deux côtés.
1. cherche cette écriture dans les shaders ; 2. mesure l'écart qu'elle donne loin de l'origine, et celui de floor(i + 1.5)."""
import re, glob, sys, numpy as np
LOCAUX = {"buee", "casque", "ski_wear", "givre"}      # petites coordonnées, sur le corps ou le casque : écart nul
mal = [f"{f}:{n}" for f in sorted(glob.glob("shaders/*.gdshader*")) if not f.endswith(".uid") and f.split("/")[1].split(".")[0] not in LOCAUX
       for n, l in enumerate(open(f), 1) if re.search(r"\b\w*h\w*\(i \+ vec2\((1|0)", l) and "ro_h(" not in l]
F = np.float32; K = F(0.1031); fr = lambda x: F(x - np.floor(x))
def h(a, b):      # hash12, une fois les deux produits faits
    x, y, z = fr(a), fr(b), fr(a); k = F(33.33); d = F(F(x * F(y + k)) + F(y * F(z + k))) + F(z * F(x + k)); return fr(F(F(F(x + d) + F(y + d)) * F(z + d)))
r = np.random.default_rng(1)
for loin in (100, 1000, 5000, 20000):
    i = np.floor(loin * (1 + r.random(20000))).astype(F); b = F(np.floor(r.random(20000) * loin).astype(F) * K); vrai = h(F((i + F(1)) * K), b)
    e = [np.minimum(abs(v - vrai), 1 - abs(v - vrai)) for v in (h(F(F(i * K) + K), b), h(F(np.floor(i + F(1.5)) * K), b))]
    print(f"case {loin:>6} : regroupé, écart moyen {e[0].mean():.3f} ; avec floor(i + 1.5), {e[1].max():.3f}")
print("RACCORDS défauts", len(mal), *mal); sys.exit(bool(mal))
