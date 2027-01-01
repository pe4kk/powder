#!/usr/bin/env python3
"""pose_lance.py dossier [A,B] : range les mesures de tests/lance.gd (dossier/lance_*.json) dans data/chronos.json, clef « lance » = [[km/h sur la ligne, secondes gagnées], ...].
Gain compté à 85 % et jamais plus petit à plus grande vitesse : mieux vaut en laisser un peu au joueur que lui en prendre trop."""
import json, glob, os, sys
F = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), 'data/chronos.json')
G = json.load(open(F)); n = 0
for f in sorted(glob.glob(sys.argv[1] + '/lance_*.json')):
    for nom, t in json.load(open(f)).items():
        if nom not in G or len(t) < 2: continue
        out = [[round(t[0][0] + 3), 0.0]]; haut = 0.0
        for v, s in t[1:]:
            haut = max(haut, round((t[0][1] - s) * 0.85, 1))
            if v > out[-1][0] + 2: out.append([round(v), haut])
        if haut >= 0.3 and len(out) > 1: G[nom]['lance'] = out; n += 1
        else: G[nom].pop('lance', None)
json.dump(G, open(F, 'w'), separators=(',', ':'), ensure_ascii=False); print(n, 'pistes où partir lancé fait gagner du temps')
