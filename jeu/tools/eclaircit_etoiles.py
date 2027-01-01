#!/usr/bin/env python3
"""Garde peu d'étoiles dans data/monde.json (demandé le 2027-01-01) : 20 par secteur, seulement au-dessus d'un saut naturel ou dans un couloir, le plus loin possible les unes des autres.
À lancer après tools/place_monde.gd, qui les repose toutes : python3 tools/eclaircit_etoiles.py [data]. Relançable : ne change plus rien la deuxième fois. Les étoiles gardées ne bougent pas, celles déjà prises le restent."""
import json, math, sys
from pathlib import Path
D = Path(sys.argv[1] if len(sys.argv) > 1 else "data"); PAR = 20
m = json.loads((D / "monde.json").read_text()); sauts = [(k["x"], k["z"]) for k in json.loads((D / "sauts.json").read_text())]
couloirs = [g["pts"][int(u * (len(g["pts"]) - 1))] for g in json.loads((D / "couloirs.json").read_text()) for u in (0.35, 0.72)]
loin = lambda s, l: min(math.hypot(s[0] - q[0], s[2] - q[1]) for q in l)
bonnes = [s for s in m["etoiles"] if loin(s, sauts) < 7.5 or loin(s, couloirs) < 1.0]
garde = []
for sec in dict.fromkeys(s[3] for s in m["etoiles"]):
    l = [s for s in bonnes if s[3] == sec]; cx = sum(s[0] for s in l) / len(l); cz = sum(s[2] for s in l) / len(l)
    pris = [min(l, key=lambda s: (s[0] - cx) ** 2 + (s[2] - cz) ** 2)]
    while len(pris) < min(PAR, len(l)):
        pris.append(max((s for s in l if s not in pris), key=lambda s: loin(s, [(q[0], q[2]) for q in pris])))
    garde += pris; print("%s : %d gardées sur %d" % (sec, len(pris), sum(s[3] == sec for s in m["etoiles"])))
if len(m["etoiles"]) > len(garde):
    m["etoiles"] = [s for s in m["etoiles"] if s in garde]; (D / "monde.json").write_text(json.dumps(m, ensure_ascii=False, separators=(",", ":")))
print("ETOILES %d" % len(m["etoiles"]))
