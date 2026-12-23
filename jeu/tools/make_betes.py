"""Animaux de la montagne, à facettes, avec des pattes qui marchent. Usage : python (avec bpy) make_betes.py models/betes.glb
Repère de travail = celui de Godot : X côté, Y haut, Z avant, sabots à Y = 0. UV.x dit la partie au shader (shaders/bete.gdshader) :
0 corps, 1 et 2 pattes avant, 3 et 4 pattes arrière (impair : X négatif), 5 cou et tête ; UV.y = avancée dans la partie, 0..1 (pattes : 0,5 = genou ou jarret).
Les hanches, genoux et sabots au repos sont écrits aussi dans scripts/betes.gd : changer les deux ensemble."""
import bpy, sys, math, random
from mathutils import Vector
bpy.ops.wm.read_factory_settings(use_empty=True)
mat = bpy.data.materials.new("bete"); r = random.Random(5)
mix = lambda a, b, t: tuple(x + (y - x) * max(0, min(1, t)) for x, y in zip(a, b))
class Bete:
    def __init__(s): s.p = []
    def tri(s, a, b, c, col, uv): s.p.append((a, b, c, col, uv))
    def loft(s, rings, n, col, part=0, w=(0, 1), cap=(True, True), side=Vector((1, 0, 0)), turn=0.0, jit=.05):
        """membre d'un seul tenant. rings : (centre, demi-largeur, demi-hauteur[, demi-hauteur du dessous]) ; col(i, u, k) : u avancée 0..1, k = 1 dessus, -1 dessous"""
        P = [Vector(q[0]) for q in rings]; R = []; W = []; m = len(rings) - 1; av = None
        for i, q in enumerate(rings):
            t = (P[min(i + 1, m)] - P[max(i - 1, 0)]).normalized(); u = (side - t * side.dot(t)).normalized(); v = t.cross(u); v = -v if (v.dot(av) < 0 if av else (v.y < 0 if abs(v.y) > .2 else v.z < 0)) else v; av = v; lo = q[3] if len(q) > 3 else q[2]
            R.append([P[i] + u * math.cos(turn + k / n * math.tau) * q[1] + v * (lambda e: e * (q[2] if e > 0 else lo))(math.sin(turn + k / n * math.tau)) for k in range(n)]); W.append(q[4] if len(q) > 4 else w[0] + (w[1] - w[0]) * i / m)
        def face(a, b, c, wa, wb, wc, u, k):
            g = 1 + r.uniform(-jit, jit); s.tri(a, b, c, tuple(x * g for x in col(u, k)), ((part, wa), (part, wb), (part, wc)))
        mid_ = lambda i: sum(R[i], Vector()) / n
        for i in range(m):
            for k in range(n):
                l = (k + 1) % n; a, b, c, d = R[i][k], R[i][l], R[i + 1][l], R[i + 1][k]; up = math.sin(turn + (k + .5) / n * math.tau); o = (mid_(i) + mid_(i + 1)) / 2
                fl = (b - a).cross(d - a).dot((a + b + c + d) / 4 - o) < 0
                for q in (((a, b, c), (i, i, i + 1)), ((a, c, d), (i, i + 1, i + 1))):
                    (x, y, z), (e, f, g) = q; (y, z, f, g) = (z, y, g, f) if fl else (y, z, f, g); face(x, y, z, W[e], W[f], W[g], (i + .5) / m, up)
        for i, on in ((0, cap[0]), (m, cap[1])):
            if not on: continue
            o = mid_(i); out = o - mid_(1 if i == 0 else m - 1)
            for k in range(n):
                a, b = R[i][k], R[i][(k + 1) % n]
                if (a - o).cross(b - o).dot(out) < 0: a, b = b, a
                face(o, a, b, W[i], W[i], W[i], 0 if i == 0 else 1, math.sin(turn + (k + .5) / n * math.tau))
    def done(s, name):
        V = []; F = []
        for a, b, c, _, _ in s.p: n = len(V); V += [(q.x, -q.z, q.y) for q in (a, b, c)]; F.append((n, n + 1, n + 2))
        me = bpy.data.meshes.new(name); me.from_pydata(V, [], F); me.materials.append(mat)
        ca = me.color_attributes.new("Col", 'FLOAT_COLOR', 'CORNER'); uv = me.uv_layers.new(name="UV")
        for i, q in enumerate(s.p):
            for j in range(3): ca.data[i * 3 + j].color = (*q[3], 1); uv.data[i * 3 + j].uv = (q[4][j][0], 1 - q[4][j][1])
        me.color_attributes.active_color = ca; o = bpy.data.objects.new(name, me); bpy.context.collection.objects.link(o); print(name, len(F), "triangles")
flat = lambda c: (lambda u, k: c)
V3 = lambda x, y, z: Vector((x, y, z))

def patte(m, k, av, H, K, F, w, col, bas, sabot, haut):
    """patte : cuisse ou épaule large, canon fin, boulet, sabot. w = largeur du canon ; haut = (demi-largeur, demi-profondeur) en haut"""
    H, K, F = (V3(q[0] * k, q[1], q[2]) for q in (H, K, F)); L = lambda t: H.lerp(K, t * 2) if t < .5 else K.lerp(F, t * 2 - 1)
    up = (K - H) * -.22
    rg = [(L(0) + up, haut[0] * .55, haut[1] * .60, haut[1] * .60, 0.0), (L(.0), haut[0], haut[1], haut[1], 0.0), (L(.22), haut[0] * .80, haut[1] * .74, haut[1] * .74, .22), (L(.42), w * 1.35, w * 1.75, w * 1.75, .42), (L(.5), w * 1.25, w * 1.55, w * 1.55, .5), (L(.60), w, w * 1.2, w * 1.2, .60), (L(.85), w * .95, w * 1.1, w * 1.1, .85), (L(.92), w * 1.2, w * 1.45, w * 1.45, .92)]
    m.loft(rg, 8, lambda u, q: mix(col, bas, (u - .30) * 3.2), 1 + (0 if av else 2) + (0 if k < 0 else 1), side=V3(1, 0, 0))
    a = L(.90); m.loft([(a, w * 1.05, w * 1.25, w * 1.25, .92), (F + V3(0, 0, w * .35), w * 1.35, w * 1.9, w * 1.9, 1.0)], 6, flat(sabot), 1 + (0 if av else 2) + (0 if k < 0 else 1))

def oreille(m, b, d, l, w, c, c2, part=5):
    """oreille en cornet aplati : b base, d direction"""
    d = Vector(d).normalized(); s = d.cross(V3(0, 0, 1)).normalized()
    m.loft([(b, w * .55, w * .30), (b + d * l * .45, w, w * .34), (b + d * l * .8, w * .55, w * .22), (b + d * l, w * .08, w * .06)], 5, lambda u, k: c2 if u > .6 else c, part, (1, 1), side=s)

def caprin(name, male, chamois=False):
    m = Bete(); BR = (.088, .050, .029) if not chamois else (.034, .021, .015); DOS = mix(BR, (.05, .03, .02), .55); VT = (.27, .215, .155) if not chamois else (.085, .055, .036); NR = (.020, .014, .011); CL = (.17, .115, .072) if not chamois else (.40, .33, .25)
    if male and not chamois: BR = (.064, .036, .022); DOS = (.034, .020, .014)
    g = 1.0 if male else .90
    def robe(u, k): return DOS if k > .80 else (VT if k < -.72 and .12 < u < .82 else mix(BR, DOS, k * .35))
    m.loft([(V3(0, .755, -.66), .060 * g, .075, .080), (V3(0, .755, -.58), .140 * g, .135, .150), (V3(0, .735, -.42), .192 * g, .172, .205), (V3(0, .715, -.20), .205 * g, .172, .230), (V3(0, .700, .04), .218 * g, .178, .245), (V3(0, .710, .25), .206 * g, .205, .250), (V3(0, .735, .42), .178 * g, .190, .235), (V3(0, .765, .56), .115 * g, .150, .170), (V3(0, .785, .64), .060 * g, .080, .100)], 10, robe, turn=.314)
    m.loft([(V3(0, .86, -.62), .045, .030), (V3(0, .82, -.72), .038, .022), (V3(0, .74, -.76), .012, .010)], 5, flat(NR))                      # queue courte
    e = 1.12 if male and not chamois else (.86 if not chamois else .82)
    cou = lambda u, k: mix(BR, CL if chamois and k < -.3 else BR, .9) if k < .8 else DOS
    m.loft([(V3(0, .765, .36), .135 * e, .130 * e, .190 * e, 0.0), (V3(0, .905, .53), .108 * e, .150 * e, .185 * e, .35), (V3(0, 1.045, .660), .086 * e, .112 * e, .128 * e, .7), (V3(0, 1.14, .735), .066 * e, .080 * e, .085 * e, 1.0)], 9, cou, 5, turn=.35)
    face = CL if chamois else mix(BR, (.15, .095, .060), .45)
    def tete(u, k):
        if chamois: return NR if (-.15 < k < .55 and u < .80) else CL                                 # masque clair, bandeau sombre sur l'œil
        return DOS if k > .75 and u < .5 else (mix(face, NR, .5) if u > .86 else face)
    T = V3(0, 1.155, .70); f = V3(0, -.50, .866); n_ = V3(0, .866, .50); q = .90 if chamois else 1.0
    m.loft([(T + f * -.035 * q, .050 * q, .055 * q), (T + f * .05 * q, .074 * q, .082 * q), (T + f * .13 * q, .066 * q, .074 * q), (T + f * .22 * q, .046 * q, .050 * q, .056 * q), (T + f * .30 * q, .040 * q, .036 * q, .042 * q), (T + f * .345 * q, .026 * q, .020 * q, .026 * q)], 8, tete, 5, (1, 1), turn=.39)
    for k in (-1, 1):
        m.loft([(T + f * .345 * q + V3(k * .008, .004, .002), .012, .012), (T + f * .358 * q + V3(k * .009, .004, 0), .006, .006)], 4, flat(NR), 5, (1, 1))
        o = T + f * .085 * q + n_ * .030 * q + V3(k * .068 * q, 0, 0); m.loft([(o, .017, .014), (o + V3(k * .010, 0, .003), .008, .007)], 5, flat((.012, .009, .008)), 5, (1, 1), side=V3(0, 0, 1))      # œil
        oreille(m, T + n_ * .035 + f * -.01 + V3(k * .052 * q, 0, 0), (k * 1.0, .32, -.25), .135 * q, .034, BR if not chamois else CL, mix(BR, NR, .5) if not chamois else NR)
        b = T + n_ * .060 * q + f * .045 * q + V3(k * .030, 0, 0)
        if chamois:                                                                                    # cornes fines et droites, en crochet
            pts = [b + n_ * h + f * -z + V3(k * x, 0, 0) for h, z, x in ((-.02, 0, 0), (.08, .004, .006), (.16, .012, .014), (.205, .030, .020), (.215, .062, .023), (.185, .085, .024), (.155, .088, .024))]
            m.loft([(p, .0125 - .0014 * i, .0135 - .0015 * i) for i, p in enumerate(pts)], 5, flat(NR), 5, (1, 1))
        elif male:                                                                                     # grandes cornes en cimeterre, bourrelets sur l'avant
            N = 23; R = .39; hn = n_ * .90 + f * -.43; hf = f * .90 + n_ * .43                             # couchées vers le dos dès la base
            for_ = lambda t: b + hn * (R * math.sin(t * 2.05)) + hf * (-R * 1.02 * (1 - math.cos(t * 2.05))) + V3(k * (.02 + .17 * t ** 1.3), 0, 0)
            m.loft([(for_(i / (N - 1)) + n_ * -.02 * (i == 0), .029 * (1 - .78 * (i / (N - 1)) ** 1.3), (.044 if i % 2 else .034) * (1 - .80 * (i / (N - 1)) ** 1.2), .034 * (1 - .80 * (i / (N - 1)) ** 1.2)) for i in range(N)], 6, lambda u, q: mix((.060, .045, .033), (.028, .021, .017), u), 5, (1, 1), jit=.10)
        else:                                                                                          # étagne : cornes courtes
            m.loft([(b + n_ * (.23 * math.sin(t * 1.5)) + f * (-.16 * (1 - math.cos(t * 1.5))) + V3(k * .05 * t, 0, 0), .017 * (1 - .75 * t), .022 * (1 - .75 * t)) for t in (0, .2, .4, .6, .8, 1)], 5, flat((.050, .038, .028)), 5, (1, 1), jit=.10)
        bas = NR if chamois else (.026, .017, .013); w = .024 if male and not chamois else .0205
        patte(m, k, True, (.112 * g, .60, .40), (.108 * g, .315, .415), (.108 * g, 0, .395), w, BR, bas, NR, (.066, .125)); patte(m, k, False, (.112 * g, .63, -.42), (.108 * g, .345, -.555), (.108 * g, 0, -.50), w, BR, bas, NR, (.080, .170))
    if male and not chamois: m.loft([(T + f * .19 + n_ * -.045, .020, .024), (T + f * .17 + n_ * -.115, .013, .015), (T + f * .16 + n_ * -.150, .002, .002)], 5, flat(DOS), 5, (1, 1))      # barbiche
    m.done(name)
caprin("Bouquetin", True); caprin("Etagne", False); caprin("Chamois", True, True)

# --- renard roux, debout ; corps long et bas, queue épaisse à bout blanc
m = Bete(); RX = (.30, .078, .017); RD = (.17, .044, .012); BL = (.60, .54, .46); NR = (.030, .022, .020)
m.loft([(V3(0, .345, -.33), .040, .045), (V3(0, .345, -.27), .075, .080), (V3(0, .335, -.14), .086, .088, .080), (V3(0, .330, .02), .086, .084, .086), (V3(0, .335, .15), .088, .092, .100), (V3(0, .350, .24), .066, .075, .085), (V3(0, .360, .30), .030, .036, .044)], 9, lambda u, k: RD if k > .80 else (BL if k < -.75 and u > .3 else RX), turn=.35)
m.loft([(V3(0, .36, .18), .060, .078, .090, 0.0), (V3(0, .43, .28), .052, .064, .072, .6), (V3(0, .475, .345), .044, .046, .050, 1.0)], 8, lambda u, k: BL if k < -.4 else RX, 5, turn=.39)
T = V3(0, .49, .34); f = V3(0, -.22, .975); n_ = V3(0, .975, .22)
m.loft([(T + f * -.03, .036, .034), (T + f * .025, .060, .046, .042), (T + f * .075, .050, .036, .036), (T + f * .105, .026, .021, .024), (T + f * .165, .017, .014, .015), (T + f * .195, .009, .008)], 8, lambda u, k: BL if k < -.25 else RX, 5, (1, 1), turn=.39)
m.loft([(T + f * .190 + n_ * .004, .010, .009), (T + f * .203 + n_ * .004, .006, .005)], 5, flat(NR), 5, (1, 1))
for k in (-1, 1):
    o = T + f * .072 + n_ * .017 + V3(k * .040, 0, 0); m.loft([(o, .009, .007), (o + V3(k * .006, 0, .004), .004, .004)], 5, flat((.012, .008, .006)), 5, (1, 1), side=V3(0, 0, 1))
    oreille(m, T + n_ * .034 + f * .008 + V3(k * .036, 0, 0), (k * .30, 1.0, -.05), .092, .030, RX, NR)
    patte(m, k, True, (.050, .28, .175), (.048, .150, .180), (.048, 0, .175), .0125, RX, NR, NR, (.034, .058)); patte(m, k, False, (.052, .30, -.205), (.048, .165, -.275), (.048, 0, -.245), .0125, RX, mix(RX, NR, .7), NR, (.038, .078))
m.loft([(V3(0, .36, -.31), .026, .026), (V3(0, .33, -.42), .050, .050), (V3(0, .285, -.55), .064, .062), (V3(0, .250, -.66), .052, .052), (V3(0, .235, -.75), .030, .030), (V3(0, .230, -.79), .006, .006)], 8, lambda u, k: BL if u > .78 else (RD if k > .7 else RX), turn=.39)
m.done("Renard")

# --- lièvre variable en hiver : tout blanc, bout des oreilles noir, grandes pattes arrière
m = Bete(); BL = (.80, .82, .85); OM = (.62, .65, .71); NR = (.030, .028, .030)
m.loft([(V3(0, .205, -.215), .035, .036), (V3(0, .220, -.175), .072, .072), (V3(0, .225, -.085), .088, .086, .090), (V3(0, .205, .010), .080, .070, .084), (V3(0, .200, .090), .066, .060, .070), (V3(0, .215, .145), .036, .040, .046)], 9, lambda u, k: OM if k < -.6 else BL, turn=.35)
m.loft([(V3(0, .215, -.205), .030, .028), (V3(0, .235, -.245), .032, .030), (V3(0, .250, -.270), .010, .010)], 6, flat(BL))
m.loft([(V3(0, .225, .08), .048, .056, .058, 0.0), (V3(0, .270, .140), .040, .044, .046, .7), (V3(0, .295, .170), .034, .034, .036, 1.0)], 7, lambda u, k: OM if k < -.6 else BL, 5)
T = V3(0, .305, .165); f = V3(0, -.30, .954); n_ = V3(0, .954, .30)
m.loft([(T + f * -.030, .024, .026), (T + f * .015, .042, .042, .036), (T + f * .055, .036, .036, .032), (T + f * .088, .022, .022, .022), (T + f * .104, .010, .009)], 8, lambda u, k: OM if k < -.6 else BL, 5, (1, 1), turn=.39)
for k in (-1, 1):
    o = T + f * .045 + n_ * .012 + V3(k * .034, 0, 0); m.loft([(o, .010, .009), (o + V3(k * .006, 0, .002), .005, .004)], 5, flat((.012, .010, .010)), 5, (1, 1), side=V3(0, 0, 1))
    oreille(m, T + n_ * .030 + f * .000 + V3(k * .018, 0, 0), (k * .20, 1.0, -.42), .135, .022, BL, NR)
    patte(m, k, True, (.036, .165, .095), (.034, .090, .085), (.034, 0, .105), .0125, BL, BL, OM, (.024, .034)); patte(m, k, False, (.052, .185, -.105), (.050, .085, -.170), (.050, 0, -.120), .0165, BL, BL, OM, (.034, .070))
m.done("Lievre")
bpy.ops.object.select_all(action='SELECT')
bpy.ops.export_scene.gltf(filepath=sys.argv[1], export_format='GLB', use_selection=True, export_yup=True, export_vertex_color='ACTIVE', export_animations=False)
