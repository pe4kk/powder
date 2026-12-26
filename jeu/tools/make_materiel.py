"""Matériel de ski du joueur : skis et fixations, chaussures (coque et collier articulé), bâtons -> models/gear.glb.
Usage : python3 (pip install bpy numpy pillow) tools/make_materiel.py models/      puis import, puis tools/bake_mains.gd (la vue subjective recopie les bâtons)
Repère Blender : Z haut, le skieur regarde vers -Y, +X = sa gauche ; origine : sous la chaussure, semelle du ski à 0. Cheville : (0, .045, .173) (SkierBody.ANKLE).
Chaque sommet porte sa couleur, assombrie dans les creux (COLOR.rgb), et sa rugosité (COLOR.a), lues par shaders/materiel.gdshader. Aucun modèle tiers, aucune marque."""
import bpy, bmesh, sys, os, math, numpy as np
from mathutils import Vector
from mathutils.bvhtree import BVHTree
OUT = sys.argv[-1]; pi = math.pi
bpy.ops.wm.read_factory_settings(use_empty=True)
def sm(a, b, x): t = min(1., max(0., (x - a) / (b - a))); return t * t * (3 - 2 * t)
lerp = lambda x, xs, ys: float(np.interp(x, xs, ys))
# matières : couleur (linéaire), rugosité, métal
MAT = {"noir": ((.016, .017, .020), .60, 0), "coque": ((.024, .026, .031), .30, 0), "coque2": ((.040, .043, .050), .42, 0), "gomme": ((.012, .012, .014), .88, 0), "gris": ((.085, .090, .100), .45, 0), "clair": ((.13, .135, .15), .50, 0),
       "mousse": ((.030, .031, .035), .95, 0), "sangle": ((.026, .027, .032), .90, 0), "semelle": ((.02, .02, .024), .40, 0), "tube": ((.030, .031, .036), .28, 0), "chant": ((.028, .029, .033), .55, 0), "metal": ((.40, .41, .43), .36, 1), "acier": ((.38, .39, .41), .40, 1)}
BM = {k: bpy.data.materials.new(k) for k in MAT}; MAT_V = bpy.data.materials.new("mat_v"); METAL_V = bpy.data.materials.new("metal_v"); METAL_V.use_nodes = True; MAT_V.use_nodes = True
_p = METAL_V.node_tree.nodes["Principled BSDF"]; _p.inputs["Metallic"].default_value = .9; _p.inputs["Roughness"].default_value = .32; MAT_V.node_tree.nodes["Principled BSDF"].inputs["Roughness"].default_value = .45

def fini(o, deg):
    bm = bmesh.new(); bm.from_mesh(o.data); bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=2e-6); bmesh.ops.recalc_face_normals(bm, faces=bm.faces); bm.to_mesh(o.data); bm.free(); return lisse(o, deg)
def seul(o): bpy.ops.object.select_all(action='DESELECT'); o.select_set(True); bpy.context.view_layer.objects.active = o
def lisse(o, deg): seul(o); bpy.ops.object.shade_smooth() if deg >= 180 else bpy.ops.object.shade_smooth_by_angle(angle=math.radians(deg)); return o
def make(V, F, m, deg=40, midx=None, uv=None):
    me = bpy.data.meshes.new("m"); me.from_pydata([tuple(map(float, v)) for v in V], [], F); me.update(); o = bpy.data.objects.new("m", me); bpy.context.collection.objects.link(o)
    for k in ([m] if isinstance(m, str) else m): me.materials.append(BM[k])
    if midx: me.polygons.foreach_set("material_index", midx)
    if uv is not None:
        l = me.uv_layers.new(name="UVMap")
        for lp in me.loops: l.data[lp.index].uv = uv[lp.vertex_index]
        return lisse(o, deg)
    return fini(o, deg)
def mod(o, kind, **k):
    m = o.modifiers.new("m", kind); [setattr(m, a, b) for a, b in k.items()]; seul(o); bpy.ops.object.modifier_apply(modifier=m.name); return o
def nappe(f, nu, nv, m, ferme=False, bouche=False, ep=0., deg=40, bis=0.):
    c = nu if ferme else nu + 1; V = [f(i / nu, j / nv) for j in range(nv + 1) for i in range(c)]; F = [(j * c + i, j * c + (i + 1) % c, (j + 1) * c + (i + 1) % c, (j + 1) * c + i) for j in range(nv) for i in range(nu)]
    if bouche: F += [tuple(range(c))[::-1], tuple(nv * c + i for i in range(c))]
    o = make(V, F, m, deg)
    if ep: mod(o, 'SOLIDIFY', thickness=ep, offset=1)
    if bis: mod(o, 'BEVEL', width=bis, segments=1, limit_method='ANGLE', angle_limit=.8)
    return lisse(o, deg)
def bloc(c, s, m, bis=.003, rot=(0, 0, 0), haut=(1, 1), seg=2, cis=0.):
    """pavé aux arêtes adoucies ; haut : rétrécissement du dessus en x et y ; cis : dessus décalé vers l'arrière"""
    V = [(x * s[0] / 2 * (haut[0] if z > 0 else 1), y * s[1] / 2 * (haut[1] if z > 0 else 1) + (cis if z > 0 else 0), z * s[2] / 2) for x in (-1, 1) for y in (-1, 1) for z in (-1, 1)]
    o = make(V, [(0, 1, 3, 2), (4, 6, 7, 5), (0, 4, 5, 1), (2, 3, 7, 6), (0, 2, 6, 4), (1, 5, 7, 3)], m); mod(o, 'BEVEL', width=min(bis, min(s) * .45), segments=seg); o.location = c; o.rotation_euler = rot; seul(o); bpy.ops.object.transform_apply(location=True, rotation=True, scale=True); return lisse(o, 50)
def fil(P, r, m, n=8, ferme=False, plat=1.):
    P = np.array(P, float); k = len(P); T = np.roll(P, -1, 0) - np.roll(P, 1, 0) if ferme else np.gradient(P, axis=0); T /= np.linalg.norm(T, axis=1)[:, None]
    A = np.cross(T, [0, 0, 1.]); b = np.linalg.norm(A, axis=1) < 1e-3; A[b] = [1, 0, 0]; A /= np.linalg.norm(A, axis=1)[:, None]; B = np.cross(T, A); R = [r(i / (k - 1)) if callable(r) else r for i in range(k)]
    V = [P[i] + (A[i] * math.cos(2 * pi * q / n) + B[i] * plat * math.sin(2 * pi * q / n)) * R[i] for i in range(k) for q in range(n)]; F = [(i * n + q, i * n + (q + 1) % n, ((i + 1) % k) * n + (q + 1) % n, ((i + 1) % k) * n + q) for i in range(k if ferme else k - 1) for q in range(n)]
    if not ferme: F += [tuple(range(n)), tuple((k - 1) * n + q for q in range(n))[::-1]]
    return make(V, F, m, 60)
def tour(prof, m, n=16, ax='z', c=(0, 0, 0), plat=1., deg=40):
    """pièce tournée : (hauteur, rayon)… autour de l'axe donné"""
    ix = {'z': (0, 1, 2), 'x': (1, 2, 0), 'y': (2, 0, 1)}[ax]; V = []
    for h, r in prof:
        for i in range(n): a = 2 * pi * i / n; q = [0, 0, 0]; q[ix[0]] = r * math.cos(a) * plat; q[ix[1]] = r * math.sin(a); q[ix[2]] = h; V.append(np.array(q) + c)
    k = len(prof); return make(V, [(j * n + i, j * n + (i + 1) % n, (j + 1) * n + (i + 1) % n, (j + 1) * n + i) for j in range(k - 1) for i in range(n)] + [tuple(range(n))[::-1], tuple((k - 1) * n + i for i in range(n))], m, deg)
def groupe(nom, L):
    bpy.ops.object.select_all(action='DESELECT'); [o.select_set(True) for o in L]; bpy.context.view_layer.objects.active = L[0]; bpy.ops.object.join() if len(L) > 1 else None; L[0].name = nom; L[0].data.name = nom; return L[0]

# ================================================================== dessus du ski : pochoir de shaders/ski_dessus.gdshader (seuils sur la clarté : motif .018 à .10, nom au-dessus de .10)
W, H = 256, 2048; yy, xx = np.mgrid[0:H, 0:W]; u = xx / W; t = yy / H; im = np.zeros((H, W, 3)); im[:] = (.011, .0115, .013)
hh = sum(a * np.sin(u * p + q) * np.sin(t * s + c) for a, p, q, s, c in ((1, 2.1, .3, 9, 0), (.6, 4.2, 1, 21, 2), (.4, 6.5, 4, 37, 1), (1.2, .8, 0, 5, 3))); im[np.abs(np.mod(hh * 5, 1) - .5) < .045] = (.050, .052, .058)
for y0, h in ((.80, .10), (.74, .07), (.30, .05)): im[(t > y0) & (t < y0 + h * (1 - np.abs(u - .5) * 1.7))] = (.028, .029, .033)
im[(u < .045) | (u > .955)] = (.02, .02, .025)
from PIL import Image, ImageDraw, ImageFont
def ecrit(txt, k0, taille, force, x0=.5):
    """texte lu de la spatule vers le talon, commençant à k0"""
    fp = next(p for p in ("/usr/share/fonts/truetype/dejavu/DejaVuSans-BoldOblique.ttf", "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf", "/usr/share/fonts/truetype/liberation/LiberationSans-Bold.ttf") if os.path.exists(p)); f = ImageFont.truetype(fp, taille * 2)
    q = Image.new("L", (int(ImageDraw.Draw(Image.new("L", (1, 1))).textlength(txt, font=f)) + 20, W), 0); ImageDraw.Draw(q).text((8, W * x0), txt, font=f, fill=255, anchor="lm")
    A = np.rot90(np.array(q) / 255., 1)[..., None]; i = int(k0 * H); n = min(len(A), H - i); im[i:i + n] = im[i:i + n] * (1 - A[:n]) + force * A[:n]
ecrit("ARC 1600", .035, 80, .30); ecrit("172  R18", .60, 22, .22, .30); ecrit("FREERIDE 98", .705, 26, .22, .72)
img = bpy.data.images.new("ski_dessus", W, H); img.colorspace_settings.name = 'sRGB'; s = np.where(im < .0031308, im * 12.92, 1.055 * np.power(np.maximum(im, 1e-6), 1 / 2.4) - .055); img.pixels.foreach_set(np.concatenate([s, np.ones((H, W, 1))], 2).astype(np.float32).ravel()); img.pack()
DESSUS = bpy.data.materials.new("ski_dessus"); DESSUS.use_nodes = True; p = DESSUS.node_tree.nodes["Principled BSDF"]; n = DESSUS.node_tree.nodes.new("ShaderNodeTexImage"); n.image = img; DESSUS.node_tree.links.new(n.outputs["Color"], p.inputs["Base Color"]); p.inputs["Roughness"].default_value = .26; p.inputs["Coat Weight"].default_value = .6; p.inputs["Coat Roughness"].default_value = .12
BM["dessus"] = DESSUS; MAT["dessus"] = ((1, 1, 1), .26, 0)

# ================================================================== ski : ligne de cote, spatule et talon relevés et arrondis, chants, carres en acier
L = 1.72; K = np.unique(np.r_[np.linspace(0, .022, 9) ** 1.0, np.linspace(.022, .92, 44), 1 - np.linspace(.08, 0, 22) ** 1.0, 1 - np.linspace(0, .012, 6)]); V, F, M, UV = [], [], [], []
for k in K:
    y = .80 - L * k; q = 2 * k - 1; hw = .0355 + .0215 * q * q + (.004 * q if q > 0 else 0); fin = min(k, 1 - k) * L; rnd = .115 if q > 0 else .034
    if fin < rnd: hw *= max(.05, (1 - ((rnd - fin) / rnd) ** 2.3) ** .5)
    z = .105 * ((k - .86) / .14) ** 2.1 if k > .86 else .014 * ((.05 - k) / .05) ** 2 if k < .05 else 0; th = .005 + .011 * max(0, 1 - abs(q) ** 2.2); th *= .55 + .45 * sm(0, .02, fin); e = .0022
    for x, h in ((-hw, 0), (-hw, e), (-hw * .975, th * .80), (-hw * .925, th), (-hw * .45, th * 1.03), (0, th * 1.05), (hw * .45, th * 1.03), (hw * .925, th), (hw * .975, th * .80), (hw, e), (hw, 0)): V.append((x, y, z + h)); UV.append((x / (2 * max(hw * .95, 1e-4)) + .5, k))
n = 11
for j in range(len(K) - 1):
    for i in range(n): a = j * n + i; b = j * n + (i + 1) % n; F.append((a, a + n, b + n, b)); M.append([1, 2, 0, 0, 0, 0, 0, 0, 2, 1, 3][i])
F += [tuple(range(n)), tuple((len(K) - 1) * n + i for i in range(n))[::-1]]; M += [2, 2]
ski = make(V, F, ("dessus", "acier", "chant", "semelle"), 34, M, UV)
# --- fixation. Dessus du ski à environ .0165 sous le pied ; la chaussure repose de .036 à .046
def aile(sx):      # mâchoire avant et sa molette
    c = np.array([sx * .0, -.196, .058]); return [fil([c + [sx * x, y, 0] for x, y in ((.006, -.010), (.020, -.002), (.030, .014), (.033, .030))], lambda q: .0095 - .002 * q, "gris", 8, False, .9), tour([(-.009, .0065), (-.007, .0078), (.007, .0078), (.009, .0065)], "noir", 12, 'z', c + [sx * .0315, .032, .0])]
fix = [bloc((0, -.205, .0205), (.066, .125, .010), "noir", .004), bloc((0, .165, .0205), (.062, .235, .010), "noir", .004), bloc((0, -.150, .0285), (.058, .040, .008), "clair", .003, (0, 0, 0), (.92, .8)),
       bloc((0, -.222, .041), (.056, .070, .034), "coque", .008, (0, 0, 0), (.80, .74), 3, .008), bloc((0, -.236, .061), (.036, .052, .014), "gris", .005, (.16, 0, 0), (.8, .8)), tour([(-.262, .009), (-.254, .0105), (-.250, .0105)], "acier", 14, 'y', (0, 0, .041)), bloc((0, -.262, .058), (.012, .003, .009), "clair", .001)]
for sx in (-1, 1): fix += aile(sx) + [tour([(0, .0034), (.0022, .0034), (.0030, .0020)], "acier", 8, 'z', (sx * .024, y, .0255)) for y in (-.165, -.255, .235, .262)]
# talonnière : rail, corps bombé, griffe, levier, frein en fil d'acier qui remonte de chaque côté
fix += [bloc((0, .215, .029), (.036, .130, .010), "acier", .002), nappe(lambda a, w: (lambda q: np.array([q[0] * math.copysign(abs(math.cos(2 * pi * a)) ** .55, math.cos(2 * pi * a)), q[1] + q[2] * math.copysign(abs(math.sin(2 * pi * a)) ** .55, math.sin(2 * pi * a)), .030 + .056 * w]))([lerp(w, [0, .3, .75, 1], [.030, .031, .026, .017]), lerp(w, [0, 1], [.214, .206]), lerp(w, [0, .3, .75, 1], [.040, .041, .034, .022])]), 22, 7, "coque", True, True, 0, 35),
        bloc((0, .176, .074), (.052, .026, .016), "gris", .005, (-.25, 0, 0), (.86, .8)), bloc((0, .163, .053), (.040, .018, .010), "acier", .003), nappe(lambda a, w: np.array([(a - .5) * (.036 - .010 * w), .214 + .078 * w, .087 + .016 * math.sin(w * 2.0) - .002 * (2 * a - 1) ** 2]), 4, 8, "gris", False, False, .006, 45, .0015), bloc((0, .288, .101), (.030, .012, .004), "clair", .0015, (-.05, 0, 0)),
        tour([(.250, .010), (.254, .0115), (.258, .0115), (.262, .007)], "acier", 14, 'y', (0, 0, .056)), bloc((0, .186, .0885), (.018, .010, .003), "clair", .001)]
for sx in (-1, 1): fix += [fil([(sx * x, y, z) for x, y, z in ((.020, .118, .031), (.040, .122, .031), (.053, .132, .031), (.0575, .165, .035), (.0600, .205, .043), (.0615, .228, .050))], .0026, "acier", 7), bloc((sx * .0625, .238, .0525), (.011, .040, .014), "noir", .004, (-.28, 0, 0), (.8, .9))]
SKI = groupe("Ski", [ski] + fix)

# ================================================================== chaussure : bas de coque moulé (talon -> pointe), semelle à talons, languette rabattue, boucles ; collier avec arête dorsale, boucles hautes, sangle de serrage, chausson
def se(a, n): c, s = math.cos(a), math.sin(a); return math.copysign(abs(c) ** (2 / n), c), math.copysign(abs(s) ** (2 / n), s)
def bas(a, w, e=0., cote=1):
    k = w; y = .152 - .332 * k; a = 2 * pi * a
    hw = lerp(k, [0, .03, .10, .22, .36, .5, .62, .74, .86, .95, 1], [.012, .027, .0385, .0420, .0415, .0445, .0500, .0530, .0480, .0350, .014]); top = lerp(k, [0, .05, .14, .28, .40, .5, .6, .72, .85, .95, 1], [.130, .182, .206, .213, .203, .183, .160, .138, .121, .104, .082]); bot = lerp(k, [0, .05, .9, 1], [.066, .052, .052, .064])
    c, s = se(a, lerp(k, [0, .3, .7, 1], [2.5, 2.7, 2.9, 2.5])); z = (top + bot) / 2 + (top - bot) / 2 * s; tp = 1 - lerp(k, [0, .3, .6, 1], [.16, .34, .30, .18]) * max(0, s) ** 1.4; ga = .0035 * cote * sm(.5, .8, k)      # pointe un peu tournée vers l'intérieur : pied gauche et droit
    q = np.array([hw * tp * c - ga, y, z]); d = np.array([c, 0, s * .9]); d /= max(np.linalg.norm(d), 1e-6); g = .0022 * math.exp(-((z - .086) / .005) ** 2) - .0014 * math.exp(-((k - .335) / .012) ** 2) * (s > -.3); return q + d * (e + g)
def tige(a, w, e=0.):
    a = 2 * pi * a; s, c = math.sin(a), math.cos(a); dos = max(0., -c); z = -.045 + w * (.215 + .035 * dos)
    rx = lerp(w, [0, .25, .6, 1], [.0495, .0515, .0565, .0625]) + e; ry = lerp(w, [0, .25, .6, 1], [.072, .066, .069, .075]) + e; q = np.array([rx * s, .012 - ry * c, z]); return q + np.array([0, .0045 * math.exp(-(s / .34) ** 2) * dos * sm(.0, .25, w), 0])
def boucle(P, N, T, l, ouvert=.0):
    """boucle : levier cintré en alu, étrier en fil, crémaillère. P : place, N : vers l'extérieur, T : sens du serrage (vers la crémaillère)"""
    P, N, T = [np.array(v, float) for v in (P, N, T)]; N /= np.linalg.norm(N); T -= N * (T @ N); T /= np.linalg.norm(T); S = np.cross(N, T); out = []
    out.append(nappe(lambda a, w: P + S * (a - .5) * l * (1 - .25 * w) + T * (.004 - .040 * w) + N * (.0060 + .0045 * math.sin(pi * w) + (.004 + ouvert) * w * w), 3, 6, "metal", False, False, .0022, 40))
    out.append(bloc(P + T * .002 + N * .0035, (.012, l * .95, .007), "acier", .002)); o = out[-1]
    B = np.stack([T, S, N], 1); c = np.array(P + T * .002 + N * .0035)
    for v in o.data.vertices: v.co = Vector(c + B @ (np.array(v.co) - c))
    for d in (-1, 1): out.append(fil([P + S * d * l * .36 + T * .004 + N * .0060, P + S * d * l * .36 + T * .022 + N * .0072, P + S * d * l * .30 + T * .034 + N * .0062], .0013, "metal", 5))
    out.append(fil([P + S * d * l * .30 + T * .034 + N * .0062 for d in (-1, 1)], .0013, "metal", 5))
    out.append(nappe(lambda a, w: P + S * (a - .5) * l * .62 + T * (.018 + .034 * w) + N * (.0014 + .0030 * (abs((w * 5) % 1 - .5) < .28)), 1, 10, "acier", False, False, .0016, 30)); return out
GEAR = [SKI]
for nm, sg in (("l", 1), ("r", -1)):
    f = lambda a, w, e=0.: bas(a, w, e, sg); ps = [nappe(f, 34, 40, "coque", True, True, 0, 40)]
    ps += [bloc((0, .108, .0455), (.064, .088, .019), "gomme", .004), bloc((-.0025 * sg, -.122, .0455), (.072, .112, .019), "gomme", .005, (0, 0, 0), (.96, .97))] + [bloc((x * .5, y, .0385), (.070, .006, .006), "noir", .001) for y in (.075, .092, .124, .138, -.082, -.098, -.142, -.158) for x in (0,)]
    # languette de recouvrement sur le cou-de-pied, et deux boucles basses (levier vers l'extérieur du pied)
    ps.append(nappe(lambda a, w: f(.09 + .28 * a, .40 + .46 * w, .0028), 12, 12, "coque2", False, False, .0024, 45, .0008))
    for k, l in ((.505, .024), (.715, .024)):
        a0 = .035 if sg > 0 else .465; a1 = .30 if sg > 0 else .20; P = f(a0, k, .001); Q = f(a0 + (a1 - a0) * .25, k - .01, .001); N = P - np.array([0, P[1], (.075 if k > .6 else .11)]); ps += boucle(P, N, Q - P, l)
        ps.append(nappe(lambda a, w: f(a0 + (a1 - a0) * (.30 + .75 * a), k + (w - .5) * .052, .0052), 10, 1, "coque2", False, False, .0022, 45))
    GEAR.append(groupe("Chaussure_" + nm, ps))
    ps = [nappe(tige, 40, 12, "coque", True, False, .0045, 45, .0008)]
    ps.append(nappe(lambda a, w: tige(.43 + .14 * a, .06 + .90 * w, .0050 + .0018 * math.sin(pi * a)), 6, 10, "coque2", False, False, .0030, 45, .001))      # arête dorsale
    b = tige(.5, .60, .0055); ps += [bloc(b, (.016, .008, .052), "noir", .003, (-.06, 0, 0)), bloc(b + [0, .003, .010], (.010, .005, .022), "sangle", .002, (.06, 0, 0))]      # levier marche ou ski
    ps.append(nappe(lambda a, w: tige(a, .84 + .30 * w - .06 * math.cos(2 * pi * a) * w, -.004 - .006 * w), 32, 4, "mousse", True, False, .009, 60))
    ps.append(nappe(lambda a, w: np.array([(a - .5) * (.058 - .012 * w), .012 - .078 - .010 * w + .010 * (2 * a - 1) ** 2, .135 + .095 * w]), 6, 5, "mousse", False, False, .010, 60, .002))      # languette du chausson
    ps.append(fil([tige(.5, 1.0, .004) + np.array([0, y, z]) for y, z in ((-.004, -.012), (.006, .006), (.010, .024), (.004, .036), (-.004, .026), (-.008, .006))], .0085, "sangle", 6, False, .16))      # tirant
    ps.append(nappe(lambda a, w: tige(a, .885 + (w - .5) * .185, .0062), 40, 1, "sangle", True, False, .0030, 45)); ps.append(nappe(lambda a, w: tige(.04 * -sg + .17 * sg * a, .885 + (w - .5) * .150, .0098), 6, 1, "gris", False, False, .0016, 45))
    for w0, m in ((.27, 1.), (.57, 1.)):
        a0 = .165 * sg; P = tige(a0, w0, .0055); Q = tige(a0 - .05 * sg, w0, .0055); ps += boucle(P, P - np.array([0, .012, P[2]]), Q - P, .026); ps.append(nappe(lambda a, w: tige(a0 - .06 * sg - .20 * sg * a, w0 + (w - .5) * .095, .0060), 10, 1, "coque2", False, False, .0024, 45))
    for d in (1, -1): P = tige(.25 * d, .21, .0045); ps.append(tour([(0, .013), (.0020, .013), (.0032, .0105), (.0028, .0045), (.0016, .0040)] if d > 0 else [(0, .013), (-.0020, .013), (-.0032, .0105), (-.0028, .0045), (-.0016, .0040)], "metal", 20, 'x', P))
    o = groupe("Tige_" + nm, ps); bm = bmesh.new(); bm.from_mesh(o.data); bmesh.ops.delete(bm, geom=[f for f in bm.faces if min((o.matrix_world @ v.co).z for v in f.verts) > .112], context='FACES'); bm.to_mesh(o.data); bm.free(); GEAR.append(o)      # le haut est toujours caché par le pantalon : rien ne doit pouvoir percer le tissu

# ================================================================== bâton : origine au creux de la main, pointe vers le bas
prof = [(-.088, .0118), (-.080, .0158), (-.070, .0160), (-.058, .0142), (-.046, .0160), (-.034, .0168), (-.022, .0146), (-.010, .0162), (.002, .0170), (.014, .0148), (.026, .0162), (.038, .0166), (.050, .0160), (.062, .0190), (.072, .0222), (.080, .0218), (.086, .0170), (.0885, .0080)]
ps = [tour([(-.088, .0088), (-.50, .0080), (-.80, .0070), (-1.08, .0056), (-1.17, .0050)], "tube", 12), tour([(-.115, .0093), (-.117, .0096), (-.155, .0094), (-.157, .0090)], "clair", 12), tour([(-.40, .00865), (-.402, .0089), (-.62, .0083), (-.622, .0079)], "coque2", 12), tour([(-.640, .0082), (-.648, .0081)], "clair", 12), tour(prof, "gomme", 18, 'z', (0, 0, 0), .84, 50),
      tour([(.074, .0226), (.0785, .0228), (.0835, .0192)], "gris", 18, 'z', (0, 0, 0), .86, 40), tour([(-1.165, .0052), (-1.186, .0056), (-1.188, .0040), (-1.205, .0014)], "acier", 10), tour([(-1.096, .0070), (-1.100, .0125), (-1.112, .0140), (-1.126, .0130), (-1.132, .0075)], "noir", 14)]
N = 48; ro = lambda a, r: r * (1 + .055 * math.cos(6 * a)); ps.append(fil([(ro(2 * pi * i / N, .043) * math.cos(2 * pi * i / N), ro(2 * pi * i / N, .043) * math.sin(2 * pi * i / N), -1.1185) for i in range(N)], .0046, "noir", 7, True, .62))
ps.append(fil([(ro(2 * pi * i / N, .0275) * math.cos(2 * pi * i / N), ro(2 * pi * i / N, .0275) * math.sin(2 * pi * i / N), -1.1175) for i in range(N)], .0026, "noir", 5, True, .8)); ps += [fil([(.010 * math.cos(q), .010 * math.sin(q), -1.115), (.026 * math.cos(q), .026 * math.sin(q), -1.1165), (.045 * math.cos(q), .045 * math.sin(q), -1.119)], lambda s: .0042 - .001 * s, "noir", 6, False, .6) for q in np.arange(6) * pi / 3]
# dragonne : sangle plate qui sort du pommeau, fait le tour du poignet et revient, avec son coulisseau
g = np.linspace(0, 2 * pi, 44); ps.append(fil([(.005 * math.sin(3 * q) + .010 * math.sin(q), .016 + .046 * (1 - math.cos(q)) * .5, .072 - .078 * math.sin(q * .5) - .020 * math.sin(q)) for q in g], .0088, "sangle", 8, False, .15)); ps += [bloc((.006, .034, .036), (.0215, .0045, .013), "noir", .0015, (.9, 0, .15)), bloc((0, .0195, .075), (.014, .012, .008), "gris", .002)]
GEAR.append(groupe("Baton", ps))

# ================================================================== couleurs, ombre des creux, export
rg = np.random.default_rng(2); D = rg.normal(size=(40, 3)); D /= np.linalg.norm(D, axis=1)[:, None]
for o in GEAR:
    me = o.data; nms = [m.name for m in me.materials]; bv = BVHTree.FromPolygons([v.co for v in me.vertices], [p.vertices for p in me.polygons]); me.calc_loop_triangles(); Nc = np.empty(len(me.loops) * 3); me.corner_normals.foreach_get("vector", Nc); Nc = Nc.reshape(-1, 3); ca = me.color_attributes.new("Col", 'FLOAT_COLOR', 'CORNER'); mem = {}
    new = []; idx = []
    for p in me.polygons:
        k = nms[p.material_index]; c, r, mt = MAT.get(k, MAT["dessus"]); q = k if k == "ski_dessus" else "metal_v" if mt else "mat_v"
        if q not in new: new.append(q)
        idx.append(new.index(q))
        for l in p.loop_indices:
            vi = me.loops[l].vertex_index; key = (vi, tuple(Nc[l].round(1)))
            if key not in mem:
                nn = Nc[l]; d = D * np.where(D @ nn < 0, -1, 1)[:, None]; w = d @ nn; s = me.vertices[vi].co + Vector(nn * .0015); mem[key] = sum(w[i] for i in range(40) if bv.ray_cast(s, Vector(d[i]), .06)[0] is None) / w.sum()
            a = .30 + .70 * mem[key] ** .8; ca.data[l].color = (c[0] * a, c[1] * a, c[2] * a, r)
    me.materials.clear(); [me.materials.append(bpy.data.materials[q]) for q in new]; me.polygons.foreach_set("material_index", idx); me.color_attributes.active_color = ca
    if not me.uv_layers: me.uv_layers.new(name="UVMap")
    print("MATERIEL", o.name, len(me.vertices), "sommets", len(me.loop_triangles), "triangles", new)
bpy.ops.object.select_all(action='DESELECT'); [o.select_set(True) for o in GEAR]
bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, "gear.glb"), export_skins=False, export_format='GLB', use_selection=True, export_apply=True, export_normals=True, export_yup=True, export_animations=False, export_morph=False, export_vertex_color='ACTIVE', export_image_format='JPEG', export_jpeg_quality=88)
