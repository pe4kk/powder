#!/usr/bin/env python3
"""Prépare une version du jeu pour Powder.exe, et la range dans le dossier qui sera mis en ligne.
publier.py PCK DOSSIER VERSION [--lanceur Powder.exe]
DOSSIER contient la version précédente (version.json, paquets/) ou rien. Seuls les morceaux jamais publiés sont écrits, dans de nouveaux paquets : ne jamais effacer un ancien paquet encore cité par version.json."""
import hashlib, json, os, struct, sys, time, zlib
MORCEAU, PAQUET = 1 << 20, 45_000_000      # GitHub refuse les fichiers de plus de 100 Mo et prévient dès 50

def pieces(p):
    """Le .pck découpé aux frontières de ses fichiers : un fichier inchangé donne les mêmes morceaux, même s'il a changé de place."""
    f = open(p, "rb"); t = os.path.getsize(p); assert f.read(4) == b"GDPC"; v, = struct.unpack("<I", f.read(4)); assert v == 3, "format de .pck inconnu : %d" % v
    f.read(12); drap, = struct.unpack("<I", f.read(4)); base, rep = struct.unpack("<2Q", f.read(16)); f.seek(rep); n, = struct.unpack("<I", f.read(4)); bornes = {0, rep, t}
    for _ in range(n):
        l, = struct.unpack("<I", f.read(4)); f.read(l); o, s = struct.unpack("<2Q", f.read(16)); f.read(20); o += base if drap & 2 else 0; bornes |= {o, o + s}
    b = sorted(bornes); assert b[-1] == t
    for a, z in zip(b, b[1:]):
        for o in range(a, z, MORCEAU): f.seek(o); yield f.read(min(MORCEAU, z - o))

def main():
    a = sys.argv[1:]; exe = a.pop(a.index("--lanceur") + 1) if "--lanceur" in a else None; a = [x for x in a if x != "--lanceur"]; pck, ou, version = a
    os.makedirs(ou + "/paquets", exist_ok=True); av = json.load(open(ou + "/version.json")) if os.path.exists(ou + "/version.json") else {"paquets": [], "morceaux": []}
    connus = {m[1]: m[2:] for m in av["morceaux"]}; paquets = list(av["paquets"]); liste = []; tout = hashlib.sha256(); neufs = 0; k = [None, 0, 0]; marque = time.strftime("%Y%m%d-%H%M%S")      # nom des paquets : ni espace ni accent, il sert d'adresse
    for b in pieces(pck):
        tout.update(b); h = hashlib.sha256(b).hexdigest()[:32]
        if not any(b): liste.append([len(b), "0", 0, 0, 0]); continue
        if h not in connus:
            c = zlib.compress(b, 9); c = c if len(c) < len(b) else b
            if k[0] is None or k[1] + len(c) > PAQUET:
                k = [open("%s/paquets/%s-%d.bin" % (ou, marque, k[2]), "wb"), 0, k[2] + 1]; paquets.append("paquets/" + os.path.basename(k[0].name))
            k[0].write(c); connus[h] = [len(paquets) - 1, k[1], len(c)]; k[1] += len(c); neufs += len(c)
        liste.append([len(b), h] + connus[h])
    # les paquets que plus rien ne cite sortent de la liste (et du dossier)
    cites = sorted({m[2] for m in liste if m[1] != "0"}); rang = {p: i for i, p in enumerate(cites)}
    for m in liste: m[2] = rang.get(m[2], 0)
    for i, p in enumerate(paquets):
        if i not in rang and os.path.exists(ou + "/" + p): os.remove(ou + "/" + p)
    if k[0]: k[0].close()
    v = {"forme": 1, "version": version, "date": time.strftime("%Y-%m-%d"), "taille": os.path.getsize(pck), "sha": tout.hexdigest(), "paquets": [paquets[i] for i in cites], "morceaux": liste, "lanceur": av.get("lanceur", {}), "lanceur_pck": av.get("lanceur_pck", {})}
    if exe:
        d = open(exe, "rb").read(); open(ou + "/Powder.exe", "wb").write(d); v["lanceur"] = {"fichier": "Powder.exe", "sha": hashlib.sha256(d).hexdigest(), "taille": len(d)}
    petit = exe and os.path.join(os.path.dirname(exe), "Powder.pck")
    if petit and os.path.exists(petit):      # la forme en deux fichiers
        d = open(petit, "rb").read(); open(ou + "/Powder.pck", "wb").write(d); v["lanceur_pck"] = {"fichier": "Powder.pck", "sha": hashlib.sha256(d).hexdigest(), "taille": len(d)}
    json.dump(v, open(ou + "/version.json", "w"), separators=(",", ":"))
    print("%s : %d morceaux, %.2f Mo à mettre en ligne, %.1f Mo en tout, %d paquets, liste %d ko" % (version, len(liste), neufs / 1e6, sum(m[4] for m in {m[1]: m for m in liste}.values()) / 1e6, len(cites), os.path.getsize(ou + "/version.json") // 1000))
main()
