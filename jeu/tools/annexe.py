#!/usr/bin/env python3
"""L'annexe : tout ce qui entoure le premier domaine (Peisey-Vallandry à l'ouest, le haut du Ponturin au sud), rangé à part dans data/annexe/ et recollé au chargement (scripts/annexe.gd).
Le premier domaine (data/, x et z de -2048 à 6144) ne change pas : ses outils marchent comme avant. L'ensemble : x de -4096 à 6144, z de -2048 à 8192.
annexe.py colle ZONES data TMP          assemble les zones (build_zone.py … make_village.py) et l'ancien domaine ; écrit TMP/u.npz, TMP/objets.json et trois « fenêtres » TMP/wo, TMP/so, TMP/se :
                                        des dossiers data/ complets, décalés, sur lesquels les outils ordinaires tournent sans rien savoir (make_asperites, make_groom, make_piste etat, bake_glow, make_brasse, make_ombrage…)
annexe.py fenetres TMP                  lance ces outils
annexe.py soleil TMP data               ombres des montagnes (trois jeux d'heures)
annexe.py range TMP data                écrit data/annexe/"""
import sys, os, json, struct, zlib, io, math, subprocess, shutil, numpy as np
from PIL import Image
from scipy.ndimage import gaussian_filter
Image.MAX_IMAGE_PIXELS = None
Q = sys.argv[1] if __name__ == "__main__" else ""; ICI = os.path.dirname(os.path.abspath(__file__))
UX, UZ, NU = -4096, -2048, 5120      # coin et taille (mailles de 2 m) de l'ensemble
ZONES = {"O1": (-2048, 0), "O2": (-2048, 3584), "O3": (-2048, 6144), "S1": (1948, 6144), "S2": (4096, 6144)}
FEN = {"wo": (-4096, -2048), "so": (-4096, 0), "se": (-2048, 0)}      # coin de chaque fenêtre de 8192 m
XV, ZV = -1820, 5720      # en deçà, l'ancien relief ; au-delà, le nouveau (fondu de 160 m : l'ancien bord avait été adouci)
ss = lambda a, b, x: (lambda t: t * t * (3 - 2 * t))(np.clip((x - a) / (b - a), 0, 1))
def vieux(x, z): return (x >= XV) & (z < ZV)                  # relief, arbres, rochers, parois de l'ancien domaine
def dedans(x, z): return (x >= -2048) & (z < 6144)            # pistes, bosses, images
def zone(x, z): return np.where(x < -50, np.where(z < 1600, 0, np.where(z < 5520, 1, 2)), np.where(x < 3900, 3, 4))
J = lambda p: json.load(open(p))
def ecris(p, o): json.dump(o, open(p, "w"), separators=(",", ":"), ensure_ascii=False)
def quatre(D): q = [np.fromfile(f"{D}/core_low_{k}.f32", "<f4").reshape(2048, 2048) for k in range(4)]; return np.block([q[:2], q[2:]])
def parois(p):
    b = open(p, "rb").read(); k, = struct.unpack_from("<I", b, 0); o = 4; V, N = [], []
    for _ in range(k): n, = struct.unpack_from("<I", b, o); c = np.frombuffer(b, "<f4", 3, o + 4); V.append(np.frombuffer(b, "<f4", n * 3, o + 16).reshape(-1, 3) + c); N.append(np.frombuffer(b, "<f4", n * 3, o + 16 + n * 12).reshape(-1, 3)); o += 16 + n * 24
    return (np.concatenate(V).reshape(-1, 3, 3), np.concatenate(N).reshape(-1, 3, 3)) if V else (np.zeros((0, 3, 3), "f4"),) * 2
def ecris_parois(p, V, N):      # par blocs de 256 m, comme make_lowpoly_terrain.py
    m = V.mean(1); q = np.floor(m[:, [0, 2]] / 256).astype(int); u, inv = np.unique(q, axis=0, return_inverse=True); inv = inv.ravel(); o = [struct.pack("<I", len(u))]
    for k in range(len(u)): v, n = V[inv == k].reshape(-1, 3), N[inv == k].reshape(-1, 3); c = np.round(v.mean(0)).astype("f4"); o += [struct.pack("<I", len(v)), c.tobytes(), (v - c).astype("<f4").tobytes(), n.astype("<f4").tobytes()]
    open(p, "wb").write(b"".join(o))

def colle(Z, D, T):
    c = UX + (np.arange(NU) + .5) * 2; r = UZ + (np.arange(NU) + .5) * 2; X, Y = np.meshgrid(c.astype("f4"), r.astype("f4"))
    H = np.zeros((NU, NU), "f4"); W = np.full((NU, NU), 1e-6, "f4"); M = np.zeros((NU, NU, 4), "u1"); TE = np.zeros((NU, NU), "u1"); g = np.zeros((NU // 2, NU // 2, 2), "f4"); qui = zone(X, Y)
    for k, (z, (ox, oz)) in enumerate(ZONES.items()):
        h = np.fromfile(f"{Z}/{z}/core_low.f32", "<f4").reshape(2048, 2048); i0, j0 = (ox - 2048 - UX) // 2, (oz - 2048 - UZ) // 2; a = (slice(max(j0, 0), min(j0 + 2048, NU)), slice(max(i0, 0), min(i0 + 2048, NU))); b = (slice(a[0].start - j0, a[0].stop - j0), slice(a[1].start - i0, a[1].stop - i0))
        # poids : plein dans sa part, puis fondu sur une centaine de mètres là où une autre zone existe aussi
        w = gaussian_filter((qui[a] == k).astype("f4"), 14); e = np.minimum.outer(np.minimum(np.arange(2048), 2047 - np.arange(2048)), np.minimum(np.arange(2048), 2047 - np.arange(2048)))[b]; w *= np.clip(e / 10, 0, 1) + 1e-4; H[a] += h[b] * w; W[a] += w; m = qui[a] == k
        M[a][m] = np.asarray(Image.open(f"{Z}/{z}/core_mask_low.png").convert("RGBA"))[b][m]; t = np.asarray(Image.open(f"{Z}/{z}/core_tint.png").convert("L")); t = t if t.shape[0] == 2048 else np.asarray(Image.fromarray(t).resize((2048, 2048))); TE[a][m] = t[b][m]
        gg = np.fromfile(f"{Z}/{z}/groom.f32", "<f4").reshape(1024, 1024, 2); a2 = tuple(slice(s.start // 2, s.stop // 2) for s in a); b2 = tuple(slice(s.start // 2, s.start // 2 + (s2.stop - s2.start)) for s, s2 in zip(b, a2)); m2 = qui[::2, ::2][a2] == k; g[a2][m2] = gg[b2][m2]
    H /= W; A = quatre(D); d = (slice(0, 4096), slice(1024, 5120)); w = ss(XV - 80, XV + 80, X[d]) * (1 - ss(ZV - 80, ZV + 80, Y[d])); H[d] = H[d] * (1 - w) + A * w
    M[d] = np.asarray(Image.open(D + "/core_mask_low.png").convert("RGBA")); TE[d] = np.asarray(Image.open(D + "/core_tint.png").convert("L")); g[:2048, 512:] = np.fromfile(D + "/groom.f16", "<f2").reshape(2048, 2048, 2)
    lis = lambda f, n: [(k, np.fromfile(f"{Z}/{z}/{f}", "<f4").reshape(-1, n) + np.array([ox, oz] + [0] * (n - 2), "f4")) for k, (z, (ox, oz)) in enumerate(ZONES.items())]
    bord = lambda x, z: (x > UX + 3) & (z < UZ + 2 * NU - 3)
    P = {}
    for f, n in (("forest.f32", 3), ("groves.f32", 3), ("rocks.f32", 6)):
        N = np.concatenate([a[(zone(a[:, 0], a[:, 1]) == k) & ~vieux(a[:, 0], a[:, 1]) & bord(a[:, 0], a[:, 1])] for k, a in lis(f, n)]); P[f] = N; print(f, len(N), "nouveaux")
    V, N = [], []
    for k, (z, (ox, oz)) in enumerate(ZONES.items()): v, n = parois(f"{Z}/{z}/cliffs.bin"); v = v + np.array([ox, 0, oz], "f4"); m = v.mean(1); e = (zone(m[:, 0], m[:, 2]) == k) & ~vieux(m[:, 0], m[:, 2]) & bord(m[:, 0] - 20, m[:, 2] + 20); V.append(v[e]); N.append(n[e])
    V, N = np.concatenate(V), np.concatenate(N)
    # dans les fondus, la roche suit le relief recollé : une face qui s'en écarte de plus de 70 cm est retirée (la pente reste, en neige)
    from scipy.ndimage import map_coordinates
    y = map_coordinates(H, [(V[..., 2].ravel() - UZ) / 2 - .5, (V[..., 0].ravel() - UX) / 2 - .5], order=1, mode="nearest").reshape(-1, 3); e = V[..., 1] - y; m = V.mean(1)
    couture = np.minimum.reduce([abs(m[:, 0] - XV) + 1e4 * (m[:, 2] > ZV + 90), abs(m[:, 2] - ZV) + 1e4 * (m[:, 0] < XV - 90), np.where(m[:, 0] < -50, np.minimum(abs(m[:, 2] - 1600), abs(m[:, 2] - 5520)), 1e4), abs(m[:, 0] + 50), abs(m[:, 0] - 3900)]) < 110
    ok = ~(couture & (np.abs(e).max(1) > .9)); print("parois :", len(V), "faces, retirées aux coutures :", (~ok).sum()); ecris_parois(T + "/cliffs.bin", V[ok], N[ok])
    F0 = J(D + "/features.json"); F = {k: [] for k in ("pistes", "lifts", "buildings", "funiculars", "places", "pois", "roads")}; vus = set(); cle = lambda p: tuple(round(v / 3) for q in (p[0], p[-1]) for v in q)
    deja = {k: [np.array([q["pts"][0], q["pts"][-1]]) for q in F0[k]] for k in ("pistes", "lifts", "roads")}
    for k, (z, (ox, oz)) in enumerate(ZONES.items()):
        G = J(f"{Z}/{z}/features.json"); dep = lambda p: [round(p[0] + ox, 2), round(p[1] + oz, 2)]
        for s in ("pistes", "lifts", "roads"):
            for q in G[s]:
                p = [dep(a) for a in q["pts"]]; n = np.array(p); u = (n[:, 0] > UX) & (n[:, 1] < UZ + 2 * NU); i = q.get("id") or cle(p)
                if i in vus or (s, cle(p)) in vus or dedans(n[:, 0], n[:, 1]).all() and s != "roads" or any(np.abs(d - n[[0, -1]]).max() < 4 for d in deja[s]): continue
                if s == "pistes" and not u.all() or u.mean() < .4 or q.get("name", "").startswith(("Route des Bauches", "Esselet")): continue
                if s == "roads" and dedans(n[:, 0], n[:, 1]).mean() > .5: continue
                vus.add(i); vus.add((s, cle(p))); F[s].append({**{a: b for a, b in q.items() if a != "bosses"}, "pts": p})
        for b in G["buildings"]:
            p = [dep(a) for a in b["pts"]]; n = np.array(p).mean(0)
            if zone(*n) == k and not dedans(*n) and bord(*n): F["buildings"].append({"pts": p, "h": b["h"], "base": b["base"]})
        for s in ("places", "pois"):
            for q in G[s]:
                p = dep(q["p"])
                if zone(*p) == k and not dedans(*p) and not any(a["name"] == q["name"] for a in F0[s] + F[s]): F[s].append({**q, "p": p})
    O = {"features": F}; from scipy.spatial import cKDTree
    for f in ("couloirs", "kickers", "sauts"):
        O[f] = []
        for k, (z, (ox, oz)) in enumerate(ZONES.items()):
            for q in J(f"{Z}/{z}/{f}.json"):
                if f == "couloirs": p = [[round(a + ox, 1), round(b + oz, 1)] for a, b in q["pts"]]; n = np.array(p); m = n.mean(0); ok = not dedans(n[:, 0] - 12, n[:, 1] + 12).any() and bord(n[:, 0] - 40, n[:, 1] + 40).all(); q = {**q, "pts": p}
                else: q = {**q, "x": round(q["x"] + ox, 2), "z": round(q["z"] + oz, 2)}; m = [q["x"], q["z"]]; ok = not dedans(m[0] - 20, m[1] + 20) and bord(m[0] - 60, m[1] + 60)
                if ok and zone(*m) == k: O[f].append(q)
    if O["couloirs"]:
        C = cKDTree(np.concatenate([np.array(c["pts"]) for c in O["couloirs"]])); O["sauts"] = [s for s in O["sauts"] if s["lieu"] not in ("foret", "couloir") or C.query([s["x"], s["z"]])[0] < 14]
    O["village"] = {}
    for k, (z, (ox, oz)) in enumerate(ZONES.items()):
        for s, l in J(f"{Z}/{z}/village.json").items(): O["village"].setdefault(s, []).extend([round(q[0] + ox, 2), round(q[1] + oz, 2), *q[2:]] for q in l if zone(q[0] + ox, q[1] + oz) == k and not dedans(q[0] + ox, q[1] + oz) and bord(q[0] + ox, q[1] + oz))
    print({k: len(v) for k, v in F.items()}, {k: len(v) for k, v in O.items()}, {k: len(v) for k, v in O["village"].items()}); ecris(T + "/objets.json", retouches(O))
    for f in P: P[f].astype("<f4").tofile(f"{T}/{f}")
    np.savez(T + "/u.npz", H=H, M=M, T=TE, g=g.astype("f2")); fenetres(T, D, H, M, g, O, P)

def fenetres(T, D, H, M, g, O, P):
    F0 = J(D + "/features.json")
    for w, (cx, cz) in FEN.items():
        W = f"{T}/{w}"; os.makedirs(W, exist_ok=True); i, j = (cx - UX) // 2, (cz - UZ) // 2; dx, dz = -2048 - cx, -2048 - cz; h = H[j:j + 4096, i:i + 4096]
        for k in range(4): a, b = (k // 2) * 2048, (k % 2) * 2048; h[a:a + 2048, b:b + 2048].tofile(f"{W}/core_low_{k}.f32")
        Image.fromarray(M[j:j + 4096, i:i + 4096]).save(W + "/core_mask_low.png"); g[j // 2:j // 2 + 2048, i // 2:i // 2 + 2048].astype("<f2").tofile(W + "/groom.f16")
        def dep(o):
            if isinstance(o, dict):
                if "x" in o and "z" in o: o = {**o, "x": o["x"] + dx, "z": o["z"] + dz}
                return {k: ([[a[0] + dx, a[1] + dz] for a in v] if k in ("pts", "axe") else [v[0] + dx, v[1] + dz] if k == "p" else [dep(a) for a in v] if isinstance(v, list) and v and isinstance(v[0], dict) else v) for k, v in o.items()}
            return [dep(a) for a in o]
        ecris(W + "/features.json", dep({k: F0[k] + O["features"].get(k, []) for k in F0 if isinstance(F0[k], list) and k != "farBuildings"}))
        for f in ("couloirs", "kickers", "sauts"): ecris(f"{W}/{f}.json", dep(J(f"{D}/{f}.json") + O[f]))
        for f in ("itineraires", "rampes", "parc"): ecris(f"{W}/{f}.json", dep(J(f"{D}/{f}.json")))
        c = J(D + "/chronos.json"); ecris(W + "/chronos.json", {k: {"ghost": [[a[0] + dx, a[1], a[2] + dz, *a[3:]] for a in v["ghost"]]} for k, v in c.items()})
        v = J(D + "/village.json"); ecris(W + "/village.json", {k: [[a[0] + dx, a[1] + dz, *a[2:]] for a in v[k] + O["village"].get(k, []) if -2040 < a[0] + dx < 6136 and -2040 < a[1] + dz < 6136] for k in v}); ecris(W + "/monde.json", {"etoiles": [], "lieux": [{"x": l["x"] + dx, "z": l["z"] + dz} for l in J(D + "/monde.json")["lieux"] if "x" in l]})
        for f, n in (("forest.f32", 3), ("groves.f32", 3), ("rocks.f32", 6)):
            a = np.fromfile(f"{D}/{f}", "<f4").reshape(-1, n); a = np.concatenate([a[vieux(a[:, 0], a[:, 1])], P[f]]); a[:, 0] += dx; a[:, 1] += dz; a.astype("<f4").tofile(f"{W}/{f}")
        v0, n0 = parois(D + "/cliffs.bin"); m = v0.mean(1); k = vieux(m[:, 0], m[:, 2]); v1, n1 = parois(T + "/cliffs.bin"); v = np.concatenate([v0[k], v1]) + np.array([dx, 0, dz], "f4"); ecris_parois(W + "/cliffs.bin", v, np.concatenate([n0[k], n1]))
        print("fenêtre", w, flush=True)
LIEUX = [("village", "Vallandry", -2848, 3925), ("village", "Plan-Peisey", -2775, 4560), ("village", "Peisey", -3384, 5004), ("village", "Nancroix", -2052, 6361), ("village", "Rosuel", 64, 7851), ("sommet", "Mont Pourri", 4886, 6666), ("col", "Brèche Puiseux", 5136, 7337),
         ("restaurant", "La Bergerie de Raphaël", -2806, 3791), ("restaurant", "Le 3227", -2762, 3967), ("restaurant", "La Table d'Emma", -2807, 4387), ("restaurant", "Refuge de Rosuel", 632, 7976)]
def retouches(O):      # ce que la carte ne dit pas comme il faut
    O["monde"] = {"lieux": [{"k": k, "m": [], "n": n, "s": "Vallandry – Peisey" if x < 0 or k in ("village", "restaurant") else "Aiguille Rouge", "x": x, "z": z} for k, n, x, z in LIEUX]}
    L = [l for l in O["features"]["lifts"] if l["name"] != "Vanoise Express 2"]; O["features"]["lifts"] = L      # les deux câbles du Vanoise Express : chez nous, une seule ligne à deux cabines
    for l in L:
        if l["name"] == "Vanoise Express 1": l["name"] = "Vanoise Express"
    return O
if Q == "colle": os.makedirs(sys.argv[4], exist_ok=True); colle(*sys.argv[2:5])

OUTILS = ["make_assises", "make_asperites", "make_groom", "make_piste etat", "bake_glow", "make_brasse", "make_ombrage", "make_bords_parois", "make_parois"]
def outils(T, seuls):
    o = T + "/outils"; os.makedirs(o, exist_ok=True); qui = os.environ.get("FENETRE", "wo so se").split()
    for f in OUTILS: shutil.copy(f"{ICI}/{f.split()[0]}.py", o)
    b = io.BytesIO(); Image.fromarray(np.zeros((130, 130, 2), "u1"), "LA").save(b, "PNG"); vide = struct.pack("<I", 0) + b.getvalue()
    def un(w):
        os.makedirs(f"{o}/{w}", exist_ok=True)
        for f in OUTILS: shutil.copy(f"{o}/{f.split()[0]}.py", f"{o}/{w}")
        open(f"{o}/{w}/bosses_base.bin", "wb").write(vide)      # aucun champ de bosses d'origine par ici
        if not os.path.exists(f"{T}/{w}/moguls.bin") or seuls == OUTILS: open(f"{T}/{w}/moguls.bin", "wb").write(b"BOS2")
        with open(f"{T}/{w}.log", "a") as l:
            for f in seuls:
                n, *a = f.split(); print("==", f, file=l, flush=True)
                if subprocess.run([sys.executable, f"{o}/{w}/{n}.py", f"{T}/{w}", *a], stdout=l, stderr=l, env={**os.environ, "OMP_NUM_THREADS": "1"}).returncode: print(w, f, "ÉCHEC", flush=True); return
        print(w, "fini", flush=True)
    from concurrent.futures import ThreadPoolExecutor
    with ThreadPoolExecutor(3) as ex: list(ex.map(un, qui))
if Q == "fenetres": outils(sys.argv[2], [f for f in OUTILS if len(sys.argv) < 4 or f.split()[0] in sys.argv[3:]])

# ---- lecture de ce que le jeu a (pour les autres outils : make_loin.py, place_gens…)
def relief(D):
    b = open(D + "/annexe/relief.bin", "rb").read(); a = np.frombuffer(zlib.decompress(b[4:]), "<f4"); H = np.empty((NU, NU), "f4"); H[3840:] = a[3840 * 1184:].reshape(1280, NU); H[:3840, :1184] = a[:3840 * 1184].reshape(3840, 1184); H[:3840, 1184:] = quatre(D)[:3840, 160:]; return H

def images(D):
    b = open(D + "/annexe/images.bin", "rb").read(); o = 4; r = {}
    for _ in range(struct.unpack_from("<I", b)[0]): n, = struct.unpack_from("<I", b, o); k = b[o + 4:o + 4 + n].decode(); o += 4 + n; n, = struct.unpack_from("<I", b, o); r[k] = (o + 4, n); o += 4 + n
    return lambda k: np.asarray(Image.open(io.BytesIO(b[r[k][0]:r[k][0] + r[k][1]])))
def image(D, nom):
    """une carte du domaine (core_mask_low, sun_core…), annexe comprise"""
    a = Image.open(f"{D}/{nom}.png"); a = np.asarray(a.convert("RGBA") if nom in ("core_mask_low", "piste_etat") else a); I = images(D); n = len(a); q = n // 4; o = np.zeros((n + q, n + q) + a.shape[2:], a.dtype); o[:n, q:] = a
    for c, s in (("_o", (slice(0, n), slice(0, q))), ("_s", (slice(n, n + q), slice(0, n + q)))): b = I(nom + c); o[s] = b if b.shape[2:] == a.shape[2:] else np.dstack([b, np.full(b.shape[:2], 255, "u1")])
    return o

def soleil(T, D):
    """les mêmes formules que bake_sun.py et bake_heures.py, sur l'ensemble ; les deux bandes de l'annexe seulement"""
    from concurrent.futures import ThreadPoolExecutor
    argv = sys.argv; sys.argv = ["x", D]; g = {"__name__": "soleil"}; s = open(ICI + "/bake_sun.py", encoding="utf8").read().split("pick()\nif len")[0]; exec(s, g); sys.argv = argv
    g["OFF"] = (3198.353226594705, 5580.434620263853); H = relief(D); samp = g["samp"]
    def haut(x, z):
        m = np.maximum(abs(x), abs(z)); out = samp(2, x, z); k = m < 8100; out[k] = samp(1, x[k], z[k]); k = np.maximum(abs(x - 1024), abs(z - 3072)) < 5110
        i = (x[k] - UX) / 2 - .5; j = (z[k] - UZ) / 2 - .5; i0 = np.clip(i.astype("i4"), 0, NU - 2); j0 = np.clip(j.astype("i4"), 0, NU - 2); u = (i - i0).astype("f4"); v = (j - j0).astype("f4"); out[k] = (H[j0, i0] * (1 - u) + H[j0, i0 + 1] * u) * (1 - v) + (H[j0 + 1, i0] * (1 - u) + H[j0 + 1, i0 + 1] * u) * v; return out
    g["height"] = haut; g["reach"] = lambda x, z: np.maximum(abs(x - 1024), abs(z - 3072)) - 1024      # les petits nuages jusqu'au nouveau bord
    o = {}; SUNS = {"": [(230, 28), (250, 18), (262, 8)], "matin": [(125, 25), (166, 40)]}
    for nom, (x0, x1, z0, z1) in (("o", (UX, -2048, -2048, 6144)), ("s", (UX, 6144, 6144, 8192))):
        x, z = [a.ravel() for a in np.meshgrid(np.arange(x0 + 2, x1, 4.), np.arange(z0 + 2, z1, 4.))]; sh = ((z1 - z0) // 4, (x1 - x0) // 4); base = haut(x, z) + .72; L = np.array_split(np.arange(x.size), 16)
        def un(q): return lambda i: g["light"](x[i], z[i], g["relief"](x[i], z[i], base[i], q, 6., 14000., .03))
        with ThreadPoolExecutor(4) as ex: c = [(np.concatenate(list(ex.map(un(q), L))).reshape(sh) * 255).astype("u1") for q in SUNS[""] + SUNS["matin"]]
        nul = np.zeros_like(c[0]); o["sun_core_" + nom] = np.dstack(c[:3]); o["sun_core_matin_" + nom] = np.dstack([c[3], c[4], nul]); o["sun_core_jour_" + nom] = np.dstack([c[0], c[4], nul]); print("soleil", nom, [round(a.mean() / 255, 2) for a in c], flush=True)
    np.savez(T + "/soleil.npz", **o)

def lit_bosses(p):
    b = open(p, "rb").read(); n, co = struct.unpack("<II", b[4:12]); o = 12 + 4 * n; l, = struct.unpack_from("<I", b, o); A = np.asarray(Image.open(io.BytesIO(b[o + 4:o + 4 + l]))); return {struct.unpack_from("<HH", b, 12 + 4 * k): A[k // co * 68:k // co * 68 + 68, k % co * 68:k % co * 68 + 68] for k in range(n)}
def range_(T, D):
    A = D + "/annexe"; os.makedirs(A, exist_ok=True); u = np.load(T + "/u.npz"); H = u["H"].copy(); o = {}
    place = {w: ((cx - UX) // 2, (cz - UZ) // 2) for w, (cx, cz) in FEN.items()}
    def recolle(f, n, canaux=()):      # n : points par fenêtre ; rend l'ensemble (seules les deux bandes comptent)
        m = n * 5 // 4; r = None
        for w in ("se", "so", "wo"):
            a = f(f"{T}/{w}"); r = np.zeros((m, m) + a.shape[2:], a.dtype) if r is None else r; i, j = (v * n // 4096 for v in place[w])
            # « wo » fait foi jusqu'à z = 5632, puis « so » à l'ouest de 1024, « se » à l'est
            h = n * 3840 // 4096; k = n * 2560 // 4096
            if w == "wo": r[:h, :n] = a[:h]
            elif w == "so": r[h:, :k] = a[h - j:, :k]
            else: r[h:, k:] = a[h - j:, k - i:]
        return r
    H[:] = recolle(quatre, 4096)
    mid = np.fromfile(D + "/mid_low.f32", "<f4").reshape(1024, 1024); g = (UX + (np.arange(NU) + .5) * 2 + 8192) / 16 - .5, (UZ + (np.arange(NU) + .5) * 2 + 8192) / 16 - .5
    if os.path.exists(T + "/bord_pret"):      # une fois make_loin.py passé : au bord, le relief rejoint le fond
        from scipy.ndimage import map_coordinates
        X, Y = np.meshgrid(np.arange(NU), np.arange(NU)); d = np.minimum.reduce([X, Y, NU - 1 - X, NU - 1 - Y]) * 2.; k = d < 260; w = ss(20, 240, d[k]); H[k] = H[k] * w + map_coordinates(mid, [g[1][Y[k]], g[0][X[k]]], order=1, mode="nearest") * (1 - w)
    b = np.concatenate([H[:3840, :1184].ravel(), H[3840:].ravel()]); b = (np.round(b * 64) / 64).astype("<f4").tobytes(); open(A + "/relief.bin", "wb").write(struct.pack("<I", len(b)) + zlib.compress(b, 9))
    g = recolle(lambda w: np.fromfile(w + "/groom.f16", "<f2").reshape(2048, 2048, 2), 2048); b = np.concatenate([g[:2048, :512].ravel(), g[2048:].ravel()]).astype("<f2").tobytes(); open(A + "/groom.bin", "wb").write(struct.pack("<I", len(b)) + zlib.compress(b, 9))
    def bandes(nom, a): n = a.shape[0] * 4 // 5; q = n // 4; o[nom + "_o"] = a[:n, :q]; o[nom + "_s"] = a[n:]
    bandes("core_mask_low", u["M"]); bandes("core_tint", u["T"]); im = lambda f: lambda w: np.asarray(Image.open(f"{w}/{f}.png"))
    for f, n in (("glow", 2048), ("brasse", 2048), ("piste_etat", 1024), ("paroi_bord", 4096), ("ombrage", 4096)): bandes(f, recolle(im(f), n))
    if os.path.exists(T + "/soleil.npz"): o.update(np.load(T + "/soleil.npz"))
    L = [struct.pack("<I", len(o))]
    def webp(a): b = io.BytesIO(); Image.fromarray(a).save(b, "WEBP", lossless=True, exact=True, method=4); return b.getvalue()
    from concurrent.futures import ThreadPoolExecutor
    with ThreadPoolExecutor(4) as ex: R = list(ex.map(webp, o.values()))
    for k, b in zip(o, R): k = k.encode(); L += [struct.pack("<I", len(k)), k, struct.pack("<I", len(b)), b]; print("%-22s %6d ko" % (k.decode(), len(b) // 1024))
    open(A + "/images.bin", "wb").write(b"".join(L))
    # bosses et bords de piste : les pages hors du premier domaine ; au raccord, sur 24 m, la hauteur rejoint celle de la page voisine
    P = {}; vieilles = {(x + 32, z): a for (x, z), a in lit_bosses(D + "/moguls.bin").items()}
    for w in ("se", "so", "wo"):
        dx, dz = (v // 32 for v in place[w])
        for (x, z), a in lit_bosses(f"{T}/{w}/moguls.bin").items():
            x += dx; z += dz
            if x >= 32 and z < 128: continue
            if w == "wo" and z >= 120 or w != "wo" and z < 120 or w == "so" and x >= 80 or w == "se" and x < 80: continue
            P[x, z] = a
    for z in range(128):      # bord ouest : x = -2048 est le 65e mètre de la page 31
        v = vieilles.get((32, z)); a = P.get((31, z))
        if v is None and a is None: continue
        a = np.zeros((68, 68, 2), "u1") if a is None else a; c = np.zeros((68, 1, 2)) if v is None else v[:, 2:3].astype(float); w = np.clip((np.arange(68) - 42) / 24, 0, 1)[None, :, None]; P[31, z] = (a * (1 - w) + c * w + .5).astype("u1")
    for x in range(32, 160):
        v = vieilles.get((x, 127)); a = P.get((x, 128))
        if v is None and a is None: continue
        a = np.zeros((68, 68, 2), "u1") if a is None else a; c = np.zeros((1, 68, 2)) if v is None else v[66:67].astype(float); w = np.clip((26 - np.arange(68)) / 24, 0, 1)[:, None, None]; P[x, 128] = (a * (1 - w) + c * w + .5).astype("u1")
    l = sorted((k for k in P if P[k].any()), key=lambda k: (k[1], k[0])); S = np.zeros((-(-len(l) // 60) * 68, 60 * 68, 2), "u1"); pr = np.zeros((1280, 1280), "u1")
    for k, (x, z) in enumerate(l): a = P[x, z]; S[k // 60 * 68:k // 60 * 68 + 68, k % 60 * 68:k % 60 * 68 + 68] = a; pr[z * 8:z * 8 + 8, x * 8:x * 8 + 8] = a[2:66, 2:66].max(-1).reshape(8, 8, 8, 8).max((1, 3)) > 1
    from scipy.ndimage import maximum_filter
    def png(a, m): b = io.BytesIO(); Image.fromarray(a, m).save(b, "PNG", optimize=True); return struct.pack("<I", len(b.getvalue())) + b.getvalue()
    open(A + "/moguls.bin", "wb").write(b"BOS2" + struct.pack("<II", len(l), 60) + b"".join(struct.pack("<HH", *k) for k in l) + png(S, "LA") + png(maximum_filter(pr, 3) * 255, "L")); print("bosses :", len(l), "pages")
    for f in ("forest.f32", "groves.f32", "rocks.f32", "cliffs.bin", "objets.json"): shutil.copy(f"{T}/{f}", A)
    subprocess.run([sys.executable, ICI + "/make_bords_parois.py", A], check=True); carte(D, H, u); print({f: os.path.getsize(f"{A}/{f}") // 1024 for f in sorted(os.listdir(A))})

def carte(D, H, u):
    """fond du plan, comme make_map.py"""
    A = D + "/annexe"; s = open(ICI + "/make_map.py", encoding="utf8").read(); a = s.index("dx = np.zeros_like(H)"); b = s.index("# pistes, remontées et noms ne sont"); O = J(A + "/objets.json")["features"]; F = J(D + "/features.json")
    t = np.fromfile(A + "/forest.f32", "<f4").reshape(-1, 3); v = np.fromfile(D + "/forest.f32", "<f4").reshape(-1, 3); v = v[vieux(v[:, 0], v[:, 1])]; t = np.concatenate([t, v])
    s = s[a:b].replace("tr = np.fromfile(os.path.join(D, 'forest.f32'), np.float32).reshape(-1, 3)", "tr = T_").replace("(x + half) / 2", "(x + 4096) / 2").replace("(z + half) / 2", "(z + 2048) / 2").replace("(p[0] + half) / 2", "(p[0] + 4096) / 2").replace("(p[1] + half) / 2", "(p[1] + 2048) / 2")
    g = {"np": np, "os": os, "D": D, "H": gaussian_filter(H, 1.6), "S": NU, "half": 2048., "T_": t, "f": {"buildings": O["buildings"] + F["buildings"]}, "Image": Image, "ImageDraw": __import__("PIL.ImageDraw", fromlist=["x"]), "gaussian_filter": gaussian_filter}; exec(s, g)
    g["im"].crop((1024, 0, 5120, 4096)).save(D + "/map.jpg", quality=90, subsampling=0)      # le premier domaine aussi : sinon une couture, et pas un arbre sur ses 200 derniers mètres
    g["im"].crop((0, 0, 1024, 4096)).save(A + "/carte_o.jpg", quality=88, subsampling=0); g["im"].crop((0, 4096, 5120, 5120)).save(A + "/carte_s.jpg", quality=88, subsampling=0)
if Q == "soleil": soleil(*sys.argv[2:4])
if Q == "carte": carte(sys.argv[3], relief(sys.argv[3]), None)
if Q == "range": range_(*sys.argv[2:4])
