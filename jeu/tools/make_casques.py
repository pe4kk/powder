"""Casques au choix (Réglages → Casque), modélisés pour ce jeu dans Blender, autour de la même tête que tools/make_outfit.py.
Usage : python3 (pip install bpy) make_casques.py models/casques.glb ; make_casques.py --origine models/casque_origine.glb pour le seul casque noir de départ (même silhouette que celui de human.glb, en détail)
Repère Blender du corps : Z haut, le skieur regarde vers -Y, +X = sa gauche. Le jeu accroche chaque objet à l'os de la tête (skier_body.gd, casque()).
Chaque sommet porte : COLOR.r = matière (0 coque, 1 pièce rapportée, 2 plastique, 3 mousse, 4 sangle, 5 maille ; sur 5), COLOR.g = ombre des creux ;
UV = tour de tête (0,5 = devant) et hauteur ; UV2 = travers et avant-arrière, en décimètres : les motifs se dessinent dessus (casque.gdshader)."""
import bpy, bmesh, sys, math, numpy as np
from mathutils import Vector, noise
from mathutils.bvhtree import BVHTree
OUT = sys.argv[-1]; SEUL = '--origine' in sys.argv; pi = math.pi
bpy.ops.wm.read_factory_settings(use_empty=True)
def smooth(a, b, x): t = min(1.0, max(0.0, (x - a) / (b - a))); return t * t * (3 - 2 * t)
MATS = {}
def mat(k):
    if k not in MATS: MATS[k] = bpy.data.materials.new(k)
    return MATS[k]
ZONES = {"coque": 0, "piece": 1, "plastique": 2, "mousse": 3, "sangle": 4, "maille": 5}

def finish(o, deg):
    bm = bmesh.new(); bm.from_mesh(o.data); bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=2e-6); bmesh.ops.recalc_face_normals(bm, faces=bm.faces); bm.to_mesh(o.data); bm.free()
    bpy.ops.object.select_all(action='DESELECT'); o.select_set(True); bpy.context.view_layer.objects.active = o
    bpy.ops.object.shade_smooth() if deg >= 180 else bpy.ops.object.shade_smooth_by_angle(angle=math.radians(deg)); return o
def make(name, V, F, zones, midx=None):
    me = bpy.data.meshes.new(name); me.from_pydata([tuple(map(float, v)) for v in V], [], F); me.update(); o = bpy.data.objects.new(name, me); bpy.context.collection.objects.link(o)
    for z in zones if isinstance(zones, tuple) else (zones,): me.materials.append(mat(z))
    if midx: me.polygons.foreach_set("material_index", midx)
    return o
def grid(name, f, nu, nv, zones, closed=False, deg=180, midx=None):
    V = []; F = []; M = []; cols = nu if closed else nu + 1
    for j in range(nv + 1):
        for i in range(cols): V.append(f(i / nu, j / nv))
    for j in range(nv):
        for i in range(nu): a = j * cols + i; b = j * cols + (i + 1) % cols; F.append((a, b, b + cols, a + cols)); M.append(midx((i + .5) / nu, (j + .5) / nv) if midx else 0)
    return finish(make(name, V, F, zones, M), deg)
def mod(o, kind, **kw):
    m = o.modifiers.new("m", kind)
    for k, v in kw.items(): setattr(m, k, v)
    bpy.ops.object.select_all(action='DESELECT'); o.select_set(True); bpy.context.view_layer.objects.active = o; bpy.ops.object.modifier_apply(modifier=m.name); return o
def join(name, obs):
    bpy.ops.object.select_all(action='DESELECT'); [o.select_set(True) for o in obs]; bpy.context.view_layer.objects.active = obs[0]
    if len(obs) > 1: bpy.ops.object.join()
    obs[0].name = name; obs[0].data.name = name; return obs[0]
def tube(name, path, r, zone, n=8, closed=True, caps=True):
    P = np.array(path); m = len(P); T = np.roll(P, -1, 0) - np.roll(P, 1, 0) if closed else np.gradient(P, axis=0); T /= np.linalg.norm(T, axis=1)[:, None]
    A = np.cross(T, [0, 0, 1.0]); bad = np.linalg.norm(A, axis=1) < 1e-3; A[bad] = [1, 0, 0]; A /= np.linalg.norm(A, axis=1)[:, None]; B = np.cross(T, A)
    rr = [r(i / (m - 1)) if callable(r) else r for i in range(m)]
    V = [P[i] + A[i] * rr[i][0] * math.cos(2 * pi * k / n) + B[i] * rr[i][1] * math.sin(2 * pi * k / n) for i in range(m) for k in range(n)]
    F = [(i * n + k, i * n + (k + 1) % n, ((i + 1) % m) * n + (k + 1) % n, ((i + 1) % m) * n + k) for i in range(m if closed else m - 1) for k in range(n)]
    if not closed and caps: F += [tuple(range(n)), tuple((m - 1) * n + k for k in range(n))[::-1]]
    return finish(make(name, V, F, zone), 60)
az = lambda a: abs((a + pi) % (2 * pi) - pi)      # écart à l'avant, 0 à pi

class Forme:
    """coque : ellipsoïde carré de demi-axes R autour de C ; rim(d) : hauteur du bord selon l'azimut ; bosse(a, z) : relief ajouté"""
    def __init__(s, R, rim, C=(0, -.058, 1.768), n=2.25, kh=2.15, kb=3.4, bosse=None): s.R, s.rim, s.C, s.n, s.kh, s.kb, s.bosse = R, rim, C, n, kh, kb, bosse
    def pt(s, a, z, e=0.0):
        h = (z - s.C[2]) / s.R[2]; k = max(0.0, 1 - min(1, abs(h)) ** (s.kh if h > 0 else s.kb)) ** (1 / 2.15); c, q = math.cos(a), math.sin(a)
        r = (abs(q / s.R[0]) ** s.n + abs(c / s.R[1]) ** s.n) ** (-1 / s.n) * k + e; return np.array([r * q, s.C[1] - r * c, z])
    def dome(s, u, w, e=0.0):
        a = 2 * pi * u; zt = s.C[2] + s.R[2]; z = min(zt - (zt - s.rim(az(a))) * (1 - math.cos(w * pi / 2)), zt - 1e-5); q = s.pt(a, z, e); q[2] += e * math.cos(w * pi / 2)
        if w == 0: q = np.array([0, s.C[1], zt + e])
        if s.bosse:
            n = np.array([q[0] / s.R[0] ** 2, (q[1] - s.C[1]) / s.R[1] ** 2, (q[2] - s.C[2]) / s.R[2] ** 2]); q = q + n / np.linalg.norm(n) * s.bosse(q)
        return q
    def coque(s, nu=84, nv=24, ep=.012, trous=(), vif=30, biseau=.0011):
        h = grid("Coque", s.dome, nu, nv, ("coque", "mousse"), True)
        mod(h, 'SOLIDIFY', thickness=ep, offset=-1, material_offset_rim=0, material_offset=1, use_even_offset=False)
        if trous: 
            c = join("trous", list(trous)); c.data.materials.clear(); c.data.materials.append(mat("mousse")); mod(h, 'BOOLEAN', object=c, operation='DIFFERENCE', solver='EXACT', material_mode='TRANSFER'); bpy.data.objects.remove(c)
        if biseau: mod(h, 'BEVEL', width=biseau, segments=2, limit_method='ANGLE', angle_limit=math.radians(42), use_clamp_overlap=True)
        return finish(h, vif)
    def doublure(s, e=-.019): return grid("Calotte", lambda u, w: s.dome(u, w, e), 40, 10, "mousse", True)
    def bord(s, e=-.006, r=(.0075, .005), zone="plastique", n=96): return tube("Bord", [s.dome(i / n, 1.0, e) for i in range(n)], r, zone)

def fente(x, y, L, l, tilt=0.0, z=1.9, rx=0.0):
    """fente à bouts ronds, enfoncée de haut en bas"""
    V = []; N = 9
    for h in (-.055, .055):
        for sg in (1, -1):
            for i in range(N): t = -pi / 2 + pi * i / (N - 1); V.append((l / 2 * math.cos(t + (0 if sg > 0 else pi)) , sg * 0 + l / 2 * math.sin(t + (0 if sg > 0 else pi)), h))
    V = []
    for h in (-.055, .055):
        for i in range(2 * N):
            t = pi * i / (N - 1) if i < N else pi + pi * (i - N) / (N - 1); V.append((l / 2 * math.cos(t), (L / 2 - l / 2) * (1 if i < N else -1) + l / 2 * math.sin(t), h))
    m = 2 * N; F = [tuple(range(m))[::-1], tuple(range(m, 2 * m))] + [(i, (i + 1) % m, m + (i + 1) % m, m + i) for i in range(m)]
    from mathutils import Matrix
    M = Matrix.Translation((x, y, z)) @ Matrix.Rotation(rx, 4, 'X') @ Matrix.Rotation(tilt, 4, 'Z'); return finish(make("f", [M @ Vector(v) for v in V], F, "mousse"), 30)

# ------------------------------------------------------------------ masque de ski, sangle ajustée à chaque coque
GZ, GH, GA = 1.759, .0415, 1.02
def gsurf(a, z, e=0.0): r = 1 / math.sqrt((math.sin(a) / .108) ** 2 + (math.cos(a) / .140) ** 2) + e; return np.array([r * math.sin(a), -.055 - r * math.cos(a), z])
def outline(t, k=1.0):
    c, s = math.cos(t), math.sin(t); a = GA * k * math.copysign(abs(c) ** (2 / 3), c); z = GH * k * math.copysign(abs(s) ** (2 / 3), s)
    if s < 0: z += .020 * k * math.exp(-(a / .17) ** 2) * abs(s) ** (2 / 3)
    return a, GZ + z * (1 - .12 * abs(a) / GA)
def masque(f, monte=.012, haut=.036):
    fr = grid("Cadre", lambda u, w: gsurf(*outline(2 * pi * u, .975 - .075 * math.cos(2 * pi * w)), .004 + .008 * math.sin(2 * pi * w)), 64, 8, "plastique", True)
    mo = grid("Mousse", lambda u, w: gsurf(*outline(2 * pi * u, 1.0 - .03 * w), .002 - .034 * w), 56, 2, "mousse", True)
    def verre(u, w): k = max(w * .95, 1e-4); return gsurf(*outline(2 * pi * u, k), .006 + .007 * (1 - k ** 2.4))
    ve = grid("Verre", verre, 56, 8, "ecran", True)
    def sg(u, w):
        a = .93 + u * (2 * pi - 1.86); d = min(a, 2 * pi - a); k = smooth(.98, 1.32, d); z = GZ + monte * smooth(1.05, 2.4, d) + (w - .5) * haut
        q = f.pt(a, z, .0035)
        if f.bosse: q = q + (q - np.array(f.C)) / np.linalg.norm(q - np.array(f.C)) * max(0, f.bosse(q))
        return gsurf(a, z, .002) * (1 - k) + q * k
    sa = grid("Sangle", sg, 72, 2, "sangle"); mod(sa, 'SOLIDIFY', thickness=.0025, offset=1); finish(sa, 40)
    q = [sg(.5 + dx, w) for dx, w in ((-.012, -.12), (.012, -.12), (.012, 1.12), (-.012, 1.12))]      # attache, derrière
    cl = make("Attache", [v + np.array([0, e, 0]) for e in (.001, .0065) for v in q], [(0, 1, 2, 3), (7, 6, 5, 4), (0, 4, 5, 1), (1, 5, 6, 2), (2, 6, 7, 3), (3, 7, 4, 0)], "plastique"); mod(cl, 'BEVEL', width=.0022, segments=2); finish(cl, 40)
    return [fr, mo, ve, sa, cl]

out = {}
nu = lambda: Forme((.1000, .1070, .125), lambda d: 1.768 - .080 * smooth(.95, 1.45, d), C=(0, -.055, 1.766), n=2.1).doublure(0)      # la cagoule du corps s'arrête sous le casque d'origine : celle-ci la continue, sinon on verrait à travers
# ------------------------------------------------------------------ 1. visière intégrée : coque relevée devant, grand écran galbé jusqu'aux tempes
f = Forme((.121, .143, .131), lambda d: 1.838 - .140 * smooth(1.02, 1.46, d) - .006 * smooth(1.9, 3.1, d))
t = [fente(sx * x, y, L, .0105, sx * a) for sx in (-1, 1) for x, y, L, a in ((.030, -.045, .058, .05), (.062, -.020, .062, .12), (.032, .035, .050, -.06))]
VZ, VH, VA = 1.779, .063, 1.17
def vsurf(a, z, e=0.0):
    r = 1 / math.sqrt((math.sin(a) / .1255) ** 2 + (math.cos(a) / .155) ** 2) + e - .010 * smooth(1.79, 1.85, z) - .006 * smooth(1.755, 1.715, z); return np.array([r * math.sin(a), -.056 - r * math.cos(a), z])
def vout(t, k=1.0):
    c, s = math.cos(t), math.sin(t); a = VA * k * math.copysign(abs(c) ** .5, c); z = VH * k * math.copysign(abs(s) ** .62, s)
    if s < 0: z += .017 * k * math.exp(-(a / .20) ** 2) * abs(s) ** .6
    return a, VZ + z * (1 - .30 * (abs(a) / VA) ** 2)
ve = grid("Visiere", lambda u, w: vsurf(*vout(2 * pi * u, max(w, 1e-4))), 84, 14, "ecran", True)
cadre = tube("Filet", [vsurf(*vout(2 * pi * i / 96), .0005) for i in range(96)], (.0032, .0040), "plastique")
dess = grid("Dessous", lambda u, w: vsurf(*vout(2 * pi * u, 1.0 - .02 * w), -.002 - .040 * w), 72, 2, "mousse", True)
piv = []
for sx in (-1, 1):
    o = vsurf(sx * 1.13, 1.786, .001); n = np.array([math.sin(sx * 1.13) / .1255, -math.cos(sx * 1.13) / .155, 0]); n /= np.linalg.norm(n); tg = np.cross([0, 0, 1], n)
    def disque(u, w, o=o, n=n, tg=tg): r = [.0135, .0135, .0120, .0050, .0045, 0][int(round(w * 5))]; h = [-.006, .0025, .0042, .0042, .0030, .0030][int(round(w * 5))]; return o + n * h + (tg * math.cos(2 * pi * u) + np.array([0, 0, 1]) * math.sin(2 * pi * u)) * r
    piv.append(grid("Pivot", disque, 28, 5, "piece", True, 30))
out["Visiere"] = join("Visiere", [f.coque(trous=t), f.doublure(), f.bord(), cadre, dess, ve] + piv)

# ------------------------------------------------------------------ 2. freestyle : boule haute, bord droit, trous ronds, oreillettes de tissu
f = Forme((.1245, .1465, .133), lambda d: 1.806 - .046 * smooth(.85, 1.30, d) - .014 * smooth(1.8, 2.9, d), n=2.05, kh=2.05)
t = [fente(sx * x, y, L, .015, 0) for sx in (-1, 1) for x, y, L in ((.026, -.098, .024), (.026, -.058, .024), (.026, -.018, .024), (.026, .022, .024), (.066, -.078, .020), (.066, -.030, .020))]
def oreille(sx):
    def g(u, w):
        a = sx * (1.02 + .98 * u); lo = 1.692 + .020 * smooth(.55, 1, u) + .030 * smooth(.30, 0, u); z = 1.792 - (1.792 - lo) * w; b = math.sin(pi * min(1, max(0, u))) ** .4 * (1 - w ** 6) ** .5
        r = .104 + .0125 * b + .012 * smooth(1.5, 1.95, abs(a)); return np.array([r * math.sin(a), -.056 - r * math.cos(a) * 1.02, z])
    o = grid("Oreille", g, 22, 16, "sangle"); mod(o, 'SOLIDIFY', thickness=.012, offset=-1); mod(o, 'BEVEL', width=.003, segments=2, limit_method='ANGLE', angle_limit=.9); return finish(o, 60)
out["Rond"] = join("Rond", [f.coque(trous=t, ep=.014, biseau=.0016), nu(), f.bord(-.0065, (.0080, .0045)), oreille(-1), oreille(1)] + masque(f, .034))

# ------------------------------------------------------------------ 3. course : lisse, oreilles dures, queue tirée, barre de menton
def pont(q): return .0045 * math.exp(-(q[0] / .020) ** 2) * smooth(1.80, 1.86, q[2]) + .010 * smooth(.03, .085, q[1]) * math.exp(-((q[2] - 1.80) / .035) ** 2) * math.exp(-(q[0] / .07) ** 2)
f = Forme((.1205, .147, .130), lambda d: 1.804 - .128 * smooth(1.00, 1.34, d) + .020 * smooth(1.9, 2.7, d), kb=4.2, bosse=pont)
t = [fente(sx * .034, -.150, .020, .008, sx * .5, 1.85, .9) for sx in (-1, 1)] + [fente(sx * .030, .068, .026, .008, sx * -.5, 1.84, -.9) for sx in (-1, 1)]
trou = []
for sx in (-1, 1):      # ouïes devant l'oreille
    for i in range(3): trou.append(finish(make("o", *(lambda c: ([(c[0] + sx * dx, c[1] + dy, c[2] + dz) for dx in (-.03, .03) for dy, dz in ((-.003, -.011), (.003, -.011), (.003, .011), (-.003, .011))], [(0, 1, 2, 3), (7, 6, 5, 4), (0, 4, 5, 1), (1, 5, 6, 2), (2, 6, 7, 3), (3, 7, 4, 0)]))((sx * .118, -.052 + i * .013, 1.722)), "mousse"), 30))
def barre(u): a = (u - .5) * 2; s = math.sin(a * 1.42); return np.array([.121 * math.copysign(abs(s) ** .8, a), -.062 - .172 * max(0, math.cos(a * 1.42)) ** .62, 1.690 - .016 * (1 - a * a)])
b = tube("Barre", [barre(i / 40) for i in range(41)], (.0050, .0062), "piece", 10, False)
att = [tube("Fixe", [barre(u) + np.array([0, 0, 0]) for u in ((0, .012, .03, .045) if u0 == 0 else (1, .988, .97, .955))], (.0078, .0098), "plastique", 10, False) for u0 in (0, 1)]
out["Course"] = join("Course", [f.coque(trous=t + trou, vif=34), nu(), f.doublure(), f.bord(-.006, (.0072, .0045)), b] + att + masque(f, .016))

# ------------------------------------------------------------------ 4. arête : panneau central relevé, longues fentes, petite casquette
def arete(q): return .0062 * (1 - smooth(.030, .043, abs(q[0]) - .010 * smooth(-.05, .06, q[1]))) * smooth(1.800, 1.832, q[2])
f = Forme((.1205, .1445, .129), lambda d: 1.808 - .110 * smooth(.98, 1.40, d) - .004 * smooth(1.9, 3.1, d), bosse=arete)
t = [fente(sx * x, y, L, l, sx * a) for sx in (-1, 1) for x, y, L, l, a in ((.0165, -.075, .060, .0095, 0), (.0165, .010, .060, .0095, 0), (.062, -.078, .052, .012, .20), (.070, -.010, .062, .012, .03), (.058, .048, .036, .011, -.30))]
def visor(u, w):
    a = (u - .5) * 1.75; e = math.cos(a / .875 * pi / 2) ** .55; p = f.dome(((a) % (2 * pi)) / (2 * pi), 1.0, -.004); q = p + np.array([math.sin(a) * .10, -math.cos(a) * 1.0, 0]) * .036 * e * w; q[2] += .010 - .010 * w * e + .0035 * e * math.sin(pi * w); return q
c = grid("Casquette", visor, 40, 6, "piece"); mod(c, 'SOLIDIFY', thickness=.0045, offset=-1); mod(c, 'BEVEL', width=.0014, segments=2, limit_method='ANGLE', angle_limit=.8); finish(c, 40)
h = f.coque(nu=128, nv=30, trous=t)
out["Arete"] = join("Arete", [h, nu(), f.doublure(), f.bord(), c] + masque(f))

# ------------------------------------------------------------------ 5. bonnet de laine à revers, porté sous la sangle du masque
def plis(q): return (.0075 * noise.noise(Vector((q[0] * 15, q[1] * 15, q[2] * 34))) + .0035 * noise.noise(Vector((q[0] * 9, q[1] * 9, q[2] * 70 + 4)))) * smooth(1.795, 1.835, q[2])
f0 = Forme((.1085, .1275, .146), lambda d: 1.803 - .098 * smooth(.72, 1.62, d) - .006 * smooth(1.9, 3.1, d), C=(0, -.055, 1.766), n=2.1, kh=1.95, kb=3.2, bosse=plis)
bo = grid("Laine", lambda u, w: f0.dome(u, min(1, w * .97)), 120, 30, "maille", True)
def revers(u, w):
    a = 2 * pi * u; z0 = f0.rim(az(a)); hh = .074 - .036 * smooth(1.75, .35, az(a)); x = w * 2 * pi; ep = .0055
    z = z0 + hh * (.5 - .5 * math.cos(x)) + .002 * math.sin(a * 3 + 1); q = f0.pt(a, z, .0035 + ep * math.sin(x) + .0012 * noise.noise(Vector((math.sin(a) * 2, math.cos(a) * 2, 5)))); return q
re = grid("Revers", revers, 120, 18, "maille", True)
fm = Forme((.1085 + .0095, .1275 + .0095, .146), f0.rim, C=f0.C, n=2.1, kh=1.9, kb=3.2)
bonnet = [bo, re, nu()] + masque(fm, .022)
out["Bonnet"] = join("Bonnet", bonnet)
rng = np.random.default_rng(4); V = []; F = []; c0 = np.array([0, -.040, 1.927])      # pompon : brins de laine en boule
for i in range(1100):
    d = rng.normal(size=3); d /= np.linalg.norm(d); L = .026 * (.82 + .30 * rng.random()); s = np.cross(d, rng.normal(size=3)); s /= np.linalg.norm(s); b_ = d + rng.normal(size=3) * .16; k = len(V)
    V += [c0 + d * .008 - s * .0011, c0 + d * .008 + s * .0011, c0 + b_ * L * .8 + s * .0016, c0 + b_ * L * .8 - s * .0016, c0 + b_ * L]; F += [(k, k + 1, k + 2, k + 3), (k + 3, k + 2, k + 4)]
po = make("Pompon", V, F, "maille"); N = [Vector(np.array(v) - c0).normalized() for v in V]; [setattr(p, "use_smooth", True) for p in po.data.polygons]; po.data.normals_split_custom_set_from_vertices(N); out["Pompon"] = po

# ------------------------------------------------------------------ 6. casque noir de départ : coque haute posée sur une coque basse, vraies aérations grillagées, molette de réglage à la nuque, boucle qui tient la sangle, rivets
if SEUL:
    marche = lambda a: 1.822 + .010 * smooth(.6, 1.6, az(a)) - .020 * smooth(1.9, 3.0, az(a))
    def saillie(q): a = math.atan2(q[0], -(q[1] + .058)); d = q[2] - marche(a); return .0024 * smooth(-.0012, .0016, d) - .0010 * math.exp(-(d / .0016) ** 2) + .0016 * math.exp(-((abs(q[0]) - .043 - .014 * smooth(.05, -.12, q[1])) / .0045) ** 2) * smooth(1.86, 1.885, q[2])
    f = Forme((.1185, .1405, .1295), lambda d: 1.803 - .108 * smooth(.98, 1.42, d) - .004 * smooth(1.9, 3.1, d), bosse=saillie)
    TR = [(.021, -.112, .044, .0105, .03), (.021, -.040, .052, .0105, 0), (.021, .032, .044, .0100, -.02), (.064, -.082, .046, .0115, .26), (.070, -.018, .054, .0115, .05), (.062, .048, .040, .0105, -.24)]
    h = f.coque(nu=116, nv=34, trous=[fente(sx * x, y, L, l, sx * a) for sx in (-1, 1) for x, y, L, l, a in TR])
    def grille(sx, x, y, L, l, a):      # nid d'abeille simplifié : barrettes en travers, au fond de la fente
        out = []
        for k in range(4):
            t = (k + .5) / 4 - .5; cx, cy = sx * x - math.sin(sx * a) * L * t, y + math.cos(a) * L * t; zz = 1.768 + .1295 * max(0, 1 - (abs(cx / .1185) ** 2.25 + abs((cy + .058) / .1405) ** 2.25) ** (2.15 / 2.25)) ** (1 / 2.15) - .0068 / math.sqrt(max(.12, 1 - (cx / .1185) ** 2 - ((cy + .058) / .1405) ** 2))
            out.append(tube("g", [(cx - l * .62, cy, zz - .001), (cx, cy, zz), (cx + l * .62, cy, zz - .001)], (.0011, .0014), "plastique", 6, False))
        return out
    gr = [o for sx in (-1, 1) for q in TR for o in grille(sx, *q)]
    zc = 1.7185; y0 = f.pt(pi, zc)[1]; MO = []      # molette : bouton cranté dans son berceau
    MO.append(grid("Berceau", lambda u, w: np.array([(.030 - .004 * w) * math.copysign(abs(math.sin(2 * pi * u)) ** .7, math.sin(2 * pi * u)), y0 - .006 + .0095 * smooth(0, .7, w), zc + (.0135 - .003 * w) * math.copysign(abs(math.cos(2 * pi * u)) ** .8, math.cos(2 * pi * u))]) if w < 1 else np.array([0, y0 + .0035, zc]), 40, 6, "plastique", True, 40))
    MO.append(grid("Bouton", lambda u, w: np.array([math.sin(2 * pi * u) * (r := (.0118 + .0007 * math.cos(2 * pi * u * 12)) * (1 if w < .75 else (1 - w) * 4 * .86)), y0 + .0030 + .0075 * min(1, w / .72), zc + math.cos(2 * pi * u) * r]), 72, 6, "piece", True, 34))
    ri = [grid("Rivet", lambda u, w, sx=sx, a0=a0, z0=z0: f.pt(sx * a0 + math.sin(2 * pi * u) * .030 * (1 - w), z0 + math.cos(2 * pi * u) * .0040 * (1 - w), .0002 + .0020 * smooth(0, .5, w)), 16, 4, "piece", True) for sx in (-1, 1) for a0, z0 in ((1.42, 1.800), (2.52, 1.742))]
    M = masque(f, .012); att = M.pop(); bpy.data.objects.remove(att)
    def bande(a, z, e): q = f.pt(a, z, .0035 + e); return q + (q - np.array(f.C)) / np.linalg.norm(q - np.array(f.C)) * f.bosse(q)
    zb = GZ + .012      # boucle de retenue au dos du casque : la sangle passe dessous, un bouton-pression la ferme
    cl = grid("Attache", lambda u, w: bande(pi + (w - .5) * .19 * (1 - .25 * abs(2 * u - 1) ** 3), zb + (u - .5) * .058, .0030 + .0014 * math.sin(pi * u)), 16, 6, "piece"); mod(cl, 'SOLIDIFY', thickness=.0024, offset=1); mod(cl, 'BEVEL', width=.0010, segments=2, limit_method='ANGLE', angle_limit=.8); finish(cl, 40)
    bp = grid("Pression", lambda u, w: bande(pi + math.sin(2 * pi * u) * .048 * (1 - w), zb - .021 + math.cos(2 * pi * u) * .0056 * (1 - w), .0060 + .0016 * smooth(0, .45, w) - .0008 * smooth(.6, .8, w)), 20, 6, "plastique", True)
    reg = []      # réglage de la sangle : une boucle à deux passants de chaque côté
    for sx in (-1, 1):
        a0 = sx * 2.18; zr = GZ + .012 * smooth(1.05, 2.4, abs(a0)); c2 = [(-.052, -.021), (.052, -.021), (.052, .021), (-.052, .021)]
        reg.append(tube("Reglage", [bande(a0 + a + da, zr + z + dz, .0030) for (a, z), (b, y) in zip(c2, c2[1:] + c2[:1]) for t in (0, .33, .66) for da, dz in [((b - a) * t, (y - z) * t)]], (.0021, .0016), "plastique", 6)); reg.append(tube("Barrette", [bande(a0, zr + z, .0030) for z in (-.021, -.007, .007, .021)], (.0020, .0014), "plastique", 6, False))
    out = {"Origine": join("Origine", [h, nu(), f.doublure(), f.bord()] + gr + MO + ri + M + [cl, bp] + reg)}
    for o in list(bpy.data.objects):
        if o.name != "Origine": bpy.data.objects.remove(o)

# ------------------------------------------------------------------ couleurs, coordonnées des motifs, ombre des creux, export
D = rng.normal(size=(48, 3)); D /= np.linalg.norm(D, axis=1)[:, None]
for nm, o in out.items():
    me = o.data; names = [m.name for m in me.materials]; bv = BVHTree.FromPolygons([v.co for v in me.vertices], [p.vertices for p in me.polygons])
    P = np.array([v.co for v in me.vertices]); NV = np.array([v.normal for v in me.vertices]); ao = np.ones(len(P))
    if nm != "Pompon":
        for i in range(len(P)):
            d = D * np.where(D @ NV[i] < 0, -1, 1)[:, None]; w = d @ NV[i]; q = Vector(P[i] + NV[i] * .0012); ao[i] = sum(w[k] for k in range(48) if bv.ray_cast(q, Vector(d[k]), .05)[0] is None) / w.sum()
    else: ao = np.clip(np.linalg.norm(P - c0, axis=1) / .028, .25, 1)
    ca = me.color_attributes.new("Col", 'FLOAT_COLOR', 'CORNER'); u1 = me.uv_layers.new(name="UVMap"); u2 = me.uv_layers.new(name="UV2"); pan = 1 if nm == "Arete" else 0      # l'arête : le panneau central se peint au pixel près
    for p in me.polygons:
        z = ZONES.get(names[p.material_index], 0) / 5; A = [math.atan2(P[me.loops[l].vertex_index][0], -(P[me.loops[l].vertex_index][1] + .057)) for l in p.loop_indices]; m = max(A, key=abs)
        for l, a in zip(p.loop_indices, A):
            q = P[me.loops[l].vertex_index]
            if abs(a - m) > pi: a += math.copysign(2 * pi, m)
            ca.data[l].color = (z, ao[me.loops[l].vertex_index], pan, 1); u1.data[l].uv = (a / (2 * pi) + .5, 1 - (q[2] - 1.66) / .25)
            th = math.atan2(q[1] + .057, max(q[2] - 1.74, .001)); u2.data[l].uv = (q[0] * 10, 1 - th * 1.35)
    ec = names.index("ecran") if "ecran" in names else -1; idx = [1 if p.material_index == ec else 0 for p in me.polygons]; me.materials.clear(); me.materials.append(mat("casque"))
    if ec >= 0: me.materials.append(mat("ecran"))
    me.polygons.foreach_set("material_index", idx); me.color_attributes.active_color = ca; me.update(); tri = sum(len(p.vertices) - 2 for p in me.polygons); print("CASQUE", nm, len(P), "sommets", tri, "triangles", P.min(0).round(3), P.max(0).round(3))
bpy.ops.object.select_all(action='SELECT')
bpy.ops.export_scene.gltf(filepath=OUT, export_format='GLB', use_selection=True, export_apply=True, export_normals=True, export_yup=True, export_animations=False, export_morph=False, export_skins=False, export_vertex_color='ACTIVE')
