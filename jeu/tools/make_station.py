"""Objets de la station à facettes, modélisés dans Blender. Usage : python (avec bpy) make_station.py models/station.glb
Z haut, avant = -Y (donc +Z dans Godot). La couleur (1,0,1) est remplacée dans le jeu par la teinte de l'exemplaire."""
import bpy, bmesh, sys, math, random, json, os
from mathutils import Vector, Matrix
bpy.ops.wm.read_factory_settings(use_empty=True)
mat = bpy.data.materials.new("station"); KEY = (1.0, 0.0, 1.0)
STEEL, DARK, WHITE, GLASS = (.40, .43, .46), (.045, .05, .06), (.80, .83, .87), (.05, .10, .15)
SNOW = (.86, .90, .96); WOOD = (.20, .105, .055); RED = (.55, .03, .035); BLUE = (.03, .13, .50)
class M:
    def __init__(s): s.p = []
    def bm(s, bm, col, mt=Matrix()):
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        bmesh.ops.triangulate(bm, faces=bm.faces[:], ngon_method='EAR_CLIP')      # profils concaves (arches) : découpe exacte
        for f in bm.faces:
            v = [mt @ x.co for x in f.verts]
            for i in range(1, len(v) - 1): s.p.append((v[0], v[i], v[i + 1], col))
        bm.free(); return s
    def box(s, c, d, col, rot=(0, 0, 0), bev=0.0, top=1.0):
        bm = bmesh.new(); bmesh.ops.create_cube(bm, size=1)
        for v in bm.verts:
            k = top if v.co.z > 0 else 1.0; v.co = Vector((v.co.x * d[0] * k, v.co.y * d[1] * k, v.co.z * d[2]))
        if bev: bmesh.ops.bevel(bm, geom=bm.edges[:], offset=bev, segments=1, affect='EDGES')
        r = Matrix.Rotation(rot[2], 4, 'Z') @ Matrix.Rotation(rot[1], 4, 'Y') @ Matrix.Rotation(rot[0], 4, 'X')
        return s.bm(bm, col, Matrix.Translation(c) @ r)
    def rod(s, a, b, r, col, n=6, r2=None):
        a, b = Vector(a), Vector(b); bm = bmesh.new()
        bmesh.ops.create_cone(bm, cap_ends=True, segments=n, radius1=r, radius2=r if r2 is None else r2, depth=(b - a).length)
        return s.bm(bm, col, Matrix.Translation((a + b) / 2) @ (b - a).to_track_quat('Z', 'Y').to_matrix().to_4x4())
    def ball(s, c, r, col, sub=1, sc=(1, 1, 1)):
        bm = bmesh.new(); bmesh.ops.create_icosphere(bm, subdivisions=sub, radius=r)
        return s.bm(bm, col, Matrix.Translation(c) @ Matrix.Diagonal((*sc, 1)))
    def limb(s, rings, col, n=7, side=Vector((1, 0, 0)), turn=0.0):
        """membre d'un seul tenant : (centre, demi-largeur, demi-épaisseur) d'un bout à l'autre"""
        bm = bmesh.new(); R = []; P = [Vector(r[0]) for r in rings]
        for i, (c, a, b) in enumerate(rings):
            t = (P[min(i + 1, len(P) - 1)] - P[max(i - 1, 0)]).normalized(); u = (side - t * side.dot(t)).normalized(); w = t.cross(u)
            R.append([bm.verts.new(P[i] + u * math.cos(turn + k / n * math.tau) * a + w * math.sin(turn + k / n * math.tau) * b) for k in range(n)])
        for A, B in zip(R, R[1:]):
            for k in range(n): bm.faces.new((A[k], A[(k + 1) % n], B[(k + 1) % n], B[k]))
        bm.faces.new(R[0]); bm.faces.new(R[-1]); return s.bm(bm, col)
    def poly(s, pts, y0, y1, col):
        """profil dans le plan XZ extrudé selon Y"""
        bm = bmesh.new(); vs = [bm.verts.new((x, y0, z)) for x, z in pts]; f = bm.faces.new(vs)
        r = bmesh.ops.extrude_face_region(bm, geom=[f]); [setattr(v.co, 'y', y1) for v in r['geom'] if isinstance(v, bmesh.types.BMVert)]
        return s.bm(bm, col)
    def tube(s, pts, r, col, n=6, coude=0.0, pas=4):
        """tube d'un seul tenant qui suit des points ; coude : rayon des angles arrondis"""
        P = [Vector(q) for q in pts]; Q = [P[0]]
        for a, b, c in zip(P, P[1:], P[2:]):
            if coude <= 0: Q.append(b); continue
            u = b + (a - b).normalized() * min(coude, (a - b).length * .49); v = b + (c - b).normalized() * min(coude, (c - b).length * .49)
            Q += [u.lerp(b, k / pas).lerp(b.lerp(v, k / pas), k / pas) for k in range(pas + 1)]
        Q.append(P[-1]); d = (Q[-1] - Q[0]).normalized(); side = Vector((1, 0, 0)) if abs(d.x) < .8 else Vector((0, 1, 0)); return s.limb([(q, r, r) for q in Q], col, n, side)
    def coque(s, rings, col, n=36, e=5.0):
        """caisse arrondie : anneaux (z, demi-largeur, demi-longueur) en superellipse ; col : couleur, ou fonction (angle 0..1, hauteur) -> couleur ou None (pas de face)"""
        R = []; f = lambda v: math.copysign(abs(v) ** (2 / e), v); D = [Vector((f(math.cos(k / 2000 * math.tau)), f(math.sin(k / 2000 * math.tau)))) for k in range(2001)]
        L = [0.0]      # points répartis sur tout le tour, un peu plus serrés dans les angles : un pan plat sans sommets faisait des reflets en triangles
        for i in range(2000): d = D[i + 1] - D[i]; g = D[(i + 2) % 2000] - D[(i + 1) % 2000]; L.append(L[-1] + d.length + .45 * (d.angle(g) if d.length > 1e-9 and g.length > 1e-9 else 0))
        U = []; i = 0
        for k in range(n):
            while L[i + 1] < k / n * L[-1]: i += 1
            U.append(D[i])
        for z, a, b in rings: R.append([Vector((q.x * a, q.y * b, z)) for q in U])
        for A, B in zip(R, R[1:]):
            for k in range(n):
                l = (k + 1) % n; c = col((A[k] + A[l] + B[k] + B[l]) / 4) if callable(col) else col
                if c: s.p += [(A[k], A[l], B[l], c), (A[k], B[l], B[k], c)]
        return s
    def done(s, name, lisse=False):
        """lisse : arêtes de moins de 40 degrés adoucies (tubes et coques ronds), les autres restent nettes"""
        V = []; F = []; C = []
        for a, b, c, k in s.p: n = len(V); V += [a, b, c]; F.append((n, n + 1, n + 2)); C += [k] * 3
        me = bpy.data.meshes.new(name); me.from_pydata([tuple(v) for v in V], [], F); me.materials.append(mat)
        ca = me.color_attributes.new("Col", 'BYTE_COLOR', 'CORNER')
        for i, k in enumerate(C): ca.data[i].color = (*k, 1)
        me.color_attributes.active_color = ca
        if lisse:
            bm = bmesh.new(); bm.from_mesh(me); bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=.0004); bm.to_mesh(me); bm.free(); me.shade_smooth(); me.set_sharp_from_angle(angle=math.radians(40))
        o = bpy.data.objects.new(name, me); bpy.context.collection.objects.link(o); print(name, len(me.polygons))

JACK = [(.40, .09, .03), (.025, .08, .24), (.60, .30, .035), (.03, .19, .16), (.19, .05, .15), (.05, .22, .34), (.66, .60, .49), (.22, .24, .27)]        # palette du monde ; le rouge vif est réservé au joueur
SEAT = json.load(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), 'assis.json'))); SP = [Vector(SEAT['p'][i:i + 3]) for i in range(0, len(SEAT['p']), 3)]
def seated(m, x, k, r):
    """skieur assis sur un siège (câble à l'origine) : le corps du joueur, plié (tools/make_foule.py)"""
    j = JACK[k % 8]; p = DARK if r.random() < .6 else tuple(c * .5 for c in JACK[(k + 3) % 8]); h = JACK[(k * 5 + 2) % 8] if r.random() < .5 else WHITE; t = JACK[(k * 3 + 1) % 8]; q = 1 if r.random() < .8 else .8; o = Vector((x, 0, -2.325))
    tone = {1: j, 2: t, 3: p, 4: p, 5: h, 6: t if r.random() < .5 else BLUE}; a = r.uniform(-.12, .12); R = Matrix.Rotation(a, 3, 'Z')
    for i, (c, s) in enumerate(zip(SEAT['c'], SEAT['s'])):
        T = [R @ ((SP[3 * i + n] + Vector((0, 0, 2.325))) * q) + o for n in (0, 1, 2)]; m.p.append((T[0], T[2], T[1], tuple(u * v for u, v in zip(tone.get(s, (1, 1, 1)), c))))
ALU, GOMME = (.58, .60, .62), (.028, .030, .034)
def pince(m):
    """attache débrayable sur le câble : corps, ressort, galets de roulement"""
    m.box((0, 0, -.02), (.11, .46, .15), STEEL, bev=.03); m.rod((.10, -.16, .02), (.10, .16, .02), .045, DARK, 8); m.box((0, 0, .075), (.09, .30, .05), DARK, bev=.015)
    for y in (-.17, .17): m.rod((-.13, y, .06), (-.075, y, .06), .065, GOMME, 10); m.rod((-.10, y, .06), (.02, y, .06), .018, STEEL, 6)
def chair(name, n, riders, seed):
    """siège débrayable : suspente courbe, cadre d'un seul tube cintré, coques individuelles, garde-corps à mousse et repose-pieds"""
    m = M(); w = n * .52; r = random.Random(seed); h = w / 2 + .05; pince(m)
    m.limb([((0, 0, -.05), .035, .055), ((0, .10, -.28), .035, .055), ((0, .24, -.62), .036, .056), ((0, .34, -1.02), .038, .058), ((0, .36, -1.40), .042, .062)], KEY, 8)
    m.box((0, .36, -1.42), (.34, .13, .13), DARK, bev=.03); m.box((0, .36, -1.42), (.62, .075, .075), STEEL, bev=.02)
    m.tube([(-h, -.24, -2.435), (-h, .27, -2.435), (-h, .36, -1.45), (h, .36, -1.45), (h, .27, -2.435), (h, -.24, -2.435)], .033, KEY, 8, .17)      # cadre
    m.tube([(-h, .20, -2.44), (h, .20, -2.44)], .026, STEEL); m.tube([(-h, -.12, -2.44), (h, -.12, -2.44)], .026, STEEL); m.tube([(-h, .335, -1.86), (h, .335, -1.86)], .020, STEEL)
    for i in range(n):      # une coque par personne : assise creusée, bord avant roulé, dossier galbé ; envers de couleur, garniture noire
        x = (i - (n - 1) / 2) * .52; k = .235
        prof = [(-.285, -2.385), (-.262, -2.345), (-.20, -2.328), (0, -2.338), (.13, -2.335), (.185, -2.29), (.215, -2.18), (.245, -2.02), (.272, -1.86), (.290, -1.80)]
        for a, b in ((-k, -k * .62), (-k * .62, k * .62), (k * .62, k)):      # trois bandes : les bords remontent un peu
            for (y0, z0), (y1, z1) in zip(prof, prof[1:]):
                up = lambda q: .014 if abs(q) > k * .9 else 0.0; nz = Vector((0, -(z1 - z0), y1 - y0)).normalized()
                A, B, C, D = [Vector((x + q, y, z)) + nz * up(q) for q, y, z in ((a, y0, z0), (b, y0, z0), (b, y1, z1), (a, y1, z1))]
                m.p += [(A, B, C, GOMME), (A, C, D, GOMME)]; E = -nz * .045; m.p += [(A + E, C + E, B + E, KEY), (A + E, D + E, C + E, KEY)]
        for q in (-1, 1):
            for (y0, z0), (y1, z1) in zip(prof, prof[1:]):
                nz = Vector((0, -(z1 - z0), y1 - y0)).normalized(); A, B = [Vector((x + q * k, y, z)) + nz * .014 for y, z in ((y0, z0), (y1, z1))]; E = -nz * .059; f = [(A, A + E, B + E, KEY), (A, B + E, B, KEY)]; m.p += f if q > 0 else [(a, c, b, t) for a, b, c, t in f]
        for (y, z), e in ((prof[0], Vector((0, .010, -.044))), (prof[-1], Vector((0, .044, -.008)))):
            A, B = Vector((x - k, y, z + .008)), Vector((x + k, y, z + .008)); m.p += [(A, A + e, B + e, DARK), (A, B + e, B, DARK), (A, B + e, A + e, DARK), (A, B, B + e, DARK)]
    m.tube([(-h, .33, -1.92), (-h, -.30, -1.97), (-h + .03, -.40, -2.01), (h - .03, -.40, -2.01), (h, -.30, -1.97), (h, .33, -1.92)], .021, STEEL, 8, .07)      # garde-corps baissé
    for q in (-1, 1): m.rod((q * h - .035, .33, -1.92), (q * h + .035, .33, -1.92), .045, DARK, 8)
    for i in range(n): x = (i - (n - 1) / 2) * .52; m.rod((x - .17, -.40, -2.01), (x + .17, -.40, -2.01), .034, GOMME, 8)
    for i in range(0, n, 2):      # une fourche pour deux : tige et repose-pieds
        x = (i + .5 - (n - 1) / 2) * .52; m.tube([(x, -.40, -2.01), (x, -.47, -2.40), (x, -.53, -2.80)], .019, STEEL, 6); m.tube([(x - .40, -.52, -2.77), (x - .12, -.53, -2.80), (x + .12, -.53, -2.80), (x + .40, -.52, -2.77)], .021, STEEL, 6)
        for q in (-.26, .26): m.rod((x + q - .11, -.525, -2.787), (x + q + .11, -.525, -2.787), .030, GOMME, 6)
    for i in riders: seated(m, (i - (n - 1) / 2) * .52, r.randrange(8), r)
    m.done(name, True)
chair("Siege4_0", 4, [], 1); chair("Siege4_1", 4, [0, 1, 3], 2); chair("Siege4_2", 4, [1, 2], 5)
chair("Siege6_0", 6, [], 1); chair("Siege6_1", 6, [0, 1, 2, 4, 5], 7); chair("Siege6_2", 6, [1, 2, 3], 9)
def far_chair(name, n, riders):
    m = M(); w = n * .52; m.rod((0, 0, 0), (0, .36, -1.45), .05, STEEL, 3); m.box((0, 0, -2.37), (w, .5, .1), KEY); m.box((0, .25, -2.05), (w, .08, .56), KEY); m.box((0, -.42, -2.35), (w * .9, .04, .5), STEEL)
    for i in riders:
        x = (i - (n - 1) / 2) * .52; m.box((x, .06, -2.0), (.4, .26, .55), JACK[(i * 3 + 1) % 8]); m.box((x, .02, -1.6), (.24, .26, .25), WHITE if i % 2 else JACK[i]); m.box((x, -.40, -2.5), (.34, .2, .6), DARK); m.box((x, -.5, -2.85), (.28, 1.6, .03), BLUE)
    m.done(name)
far_chair("Siege4_l0", 4, []); far_chair("Siege4_l1", 4, [0, 1, 3]); far_chair("Siege6_l0", 6, []); far_chair("Siege6_l1", 6, [0, 1, 2, 4, 5])
def ski(m, x, y, z, h, lean, tilt, col, w=1.0, n=4):
    """un ski debout, talon en bas : ligne de cotes, spatule relevée ; lean : penché vers l'arrière, tilt : de côté"""
    R = Matrix.Translation((x, y, z)) @ Matrix.Rotation(tilt, 4, 'Y') @ Matrix.Rotation(-lean, 4, 'X')
    cot = [(0, .050, .0), (.06, .056, .0), (.30, .043, .0), (.50, .039, .0), (.72, .048, .0), (.88, .060, .004), (.945, .052, .026), (.98, .036, .049), (1.0, .012, .062)]
    pts = [(R @ Vector((0, -c * h / 1.7, t * h)), a * w * 1.38, (.010 if .2 < t < .8 else .006) * 1.41) for t, a, c in cot]; m.limb(pts, col, n, Vector((1, 0, 0)), math.pi / 4)
    clair = sum(col) > 1.0; dec = (.05, .055, .065) if clair else (.72, .74, .76)      # décor du dessus : une bande en spatule, une au talon
    for t0, t1, k in ((.66, .86, .55), (.08, .24, .5), (.885, .915, .8)):
        A, B, C, D = [R @ Vector((q * .045 * w * k, -.0125, t * h)) for q, t in ((-1, t0), (1, t0), (1, t1), (-1, t1))]; m.p += [(A, B, C, dec), (A, C, D, dec)]
    for t, d, e in ((.40, .055, .15), (.56, .045, .10)): q = R @ Vector((0, -.030, t * h)); m.box(q, (.066 * w, d, e), DARK, (-lean, tilt, 0))      # talonnière et butée
def cabine(name, w, l, z0, z1, n, porte, loin=False):
    """caisse arrondie de cabine moderne : ossature sombre, grandes vitres en retrait, bas de caisse et toit de couleur, porte coulissante côté quai, porte-skis dehors"""
    m = M(); H = z1 - z0; a, b = w / 2, l / 2; v0, v1 = z0 + H * .30, z1 - H * .13
    ring = [(z0, .80, .80), (z0 + .05, .90, .90), (z0 + .16, .97, .97), (v0 - .05, 1.0, 1.0), (v0, 1.0, 1.0), (v0 + .001, 1.0, 1.0), ((v0 + v1) / 2, .995, .995), (v1, .955, .965), (v1 + .001, .955, .965), (z1 - H * .06, .90, .92), (z1 - .03, .74, .78), (z1, .50, .56), (z1 + .01, .0, .0)]
    def teinte(c):
        if c.z < z0 + .10: return DARK
        if v0 < c.z < v1:      # montants : aux angles, au milieu des longs côtés, de part et d'autre de la porte
            coin = min(abs(abs(c.x) / a - .88), 9) < .09 and abs(c.y) / b > .70
            return GOMME if coin else (None if not loin else VITRE)
        return KEY
    m.coque([(z, a * k, b * q) for z, k, q in ring], teinte, n, 5.0)
    if loin: m.rod((0, 0, 0), (0, 0, z1), .05, STEEL, 4); m.done(name, True); return
    k = .972; m.coque([(v0 - .04 + (v1 - v0 + .08) * t, a * k * (1 - .05 * t * t), b * k * (1 - .042 * t * t)) for t in (0, .2, .4, .6, .8, 1)], VITRE, n, 5.0)      # vitres, 3 cm derrière l'ossature
    for z, q in ((v0, 1.006), (v1, .962)): m.coque([(z - .030, a * q, b * q), (z - .030, a * q * 1.004, b * q * 1.004), (z + .030, a * q * 1.004, b * q * 1.004), (z + .030, a * q * .985, b * q * .985)], GOMME, n, 5.0)      # joints
    m.coque([(z0 + .17, a * .985, b * .985), (z0 + .17, a * 1.012, b * 1.012), (z0 + .24, a * 1.018, b * 1.018), (z0 + .31, a * 1.012, b * 1.012), (z0 + .31, a * .985, b * .985)], GOMME, n, 5.0)      # bourrelet de protection
    for q in (-porte / 2, 0, porte / 2): m.box((a * 1.0, q, (z0 + .2 + v1) / 2), (.022, .045 if q else .030, v1 - z0 - .2), GOMME)      # porte à deux vantaux
    m.box((a * .99, 0, v1 + .05), (.05, porte + .5, .07), ALU, bev=.015); m.box((-a, 0, (v0 + v1) / 2), (.02, .05, v1 - v0), GOMME)
    m.tube([(-a * .5, b * .97, v0 + .30), (a * .5, b * .97, v0 + .30)], .02, ALU, 6); m.tube([(-a * .5, -b * .97, v0 + .30), (a * .5, -b * .97, v0 + .30)], .02, ALU, 6)
    m.box((0, 0, z1 + .02), (.62, .80, .06), DARK, bev=.02); m.coque([(z1 - .012, a * .60, b * .66), (z1 + .045, a * .56, b * .62), (z1 + .075, a * .44, b * .50), (z1 + .08, 0, 0)], SNOW, 24, 3.0)      # reste de neige sur le toit
    return m
VITRE = (.040, .095, .17)
m = cabine("Cabine", 1.86, 2.02, -3.40, -1.40, 40, .92); pince(m)
m.limb([((0, 0, -.05), .04, .06), ((0, .02, -.40), .04, .06), ((0, .02, -1.10), .045, .065), ((0, 0, -1.30), .06, .08)], STEEL, 8); m.box((0, 0, -1.31), (.20, .95, .07), DARK, bev=.02)
for q in (-.36, .36): m.rod((0, q, -1.31), (0, q, -1.40), .05, GOMME, 8)
r = random.Random(4)
for q in (-1, 1):      # porte-skis sur les vantaux : deux gouttières, quelques paires
    y = q * .72
    for z in (-3.02, -2.35): m.box((1.00, y, z), (.12, .34, .045), ALU, bev=.012)
    for i in range(3):
        if r.random() < .7: ski(m, 1.00, y - .10 + i * .10, -3.02, r.uniform(1.55, 1.72), .02, 0, JACK[r.randrange(8)], .8)
m.done("Cabine", True)
cabine("Cabine_l0", 1.86, 2.02, -3.40, -1.40, 16, .92, True)
# benne de téléphérique : grande cabine rouge, vitrée tout autour, suspendue à un long bras articulé
m = cabine("Benne", 2.66, 4.86, -5.68, -3.06, 48, 1.7); m.box((0, 0, .12), (.34, 3.4, .26), STEEL, bev=.06)
for y in (-1.45, -.95, -.45, .45, .95, 1.45): m.rod((-.10, y, .10), (.10, y, .10), .19, GOMME, 14); m.rod((-.13, y, .10), (.13, y, .10), .06, ALU, 8)
for q in (-1, 1):
    m.limb([((q * .24, q * .0 + .10, .12), .07, .12), ((q * .24, .05, -1.4), .06, .10), ((q * .24, 0, -2.85), .08, .13)], STEEL, 8); m.rod((q * .10, .10, .12), (q * .32, .10, .12), .13, DARK, 12)
    m.tube([(q * .24, .95, -2.98), (q * .24, 0, -1.9), (q * .24, -.95, -2.98)], .035, STEEL, 6)
m.box((0, 0, -2.99), (1.3, 2.7, .12), DARK, bev=.03)
for z in (-.6, -1.2, -1.8, -2.4): m.rod((-.24, .06, z), (.24, .06, z), .022, STEEL, 6)      # échelle de service
m.done("Benne", True)
# perche de téléski : enrouleur, corde, rondelle
m = M(); m.box((0, 0, -.02), (.09, .26, .12), STEEL, bev=.02); m.rod((-.09, 0, -.24), (.09, 0, -.24), .15, DARK, 14); m.rod((-.10, 0, -.24), (.10, 0, -.24), .05, ALU, 8); m.rod((0, 0, -.36), (0, .07, -1.55), .008, GOMME, 4); m.rod((0, .07, -1.5), (0, .10, -2.44), .017, STEEL, 6)
m.rod((0, .07, -2.42), (0, .13, -2.46), .165, GOMME, 16, .15); m.rod((0, .10, -2.40), (0, .10, -2.30), .035, DARK, 8, .02); m.done("Perche", True)
# pylône : fût de hauteur 1 étiré, puis tête
m = M(); m.rod((0, 0, 0), (0, 0, 1), .48, KEY, 10, .34); m.done("Fut")
for nm, g in (("Tete", 2.9), ("TetePerche", 1.1)):
    m = M(); m.box((0, 0, .15), (g * 2 + .9, .42, .40), KEY, bev=.06); m.box((0, 0, .38), (g * 2 + .7, .36, .07), SNOW, bev=.02)
    for s in (-1, 1):
        m.box((s * g, 0, -.20), (.16, 2.6, .22), DARK, bev=.04)
        for k in range(5): m.rod((s * g - .06, (k - 2) * .52, -.32), (s * g + .06, (k - 2) * .52, -.32), .17, STEEL, 8)
        m.rod((s * g, -.3, .3), (s * g * .55, -.3, 1.05), .05, STEEL)
    m.rod((-g * .55, -.3, 1.05), (g * .55, -.3, 1.05), .05, STEEL); m.box((0, .5, -1.2), (.4, .05, 2.6), STEEL); m.done(nm)
m = M(); m.rod((0, 0, -.3), (0, 0, 2.1), .78, KEY, 8); m.rod((0, 0, 2.1), (0, 0, 2.3), .78, SNOW, 8, .5); m.done("Matelas")
# gare : toit galbé, vitrage, piliers ; le câble arrive par l'avant (-Y) à 5 m de haut
m = M()
prof = [(-4.3, 4.0), (-4.6, 4.7), (-4.1, 6.1), (-2.4, 7.1), (2.4, 7.1), (4.1, 6.1), (4.6, 4.7), (4.3, 4.0)]
m.poly(prof, -7, 9, KEY); m.poly([(-4.68, 5.0), (-4.18, 6.25), (-2.45, 7.28), (2.45, 7.28), (4.18, 6.25), (4.68, 5.0), (4.35, 6.0), (2.4, 7.05), (-2.4, 7.05), (-4.35, 6.0)], -7.15, 9.15, SNOW)
m.poly([(-3.2, 4.3), (-3.4, 5.0), (-2.2, 6.2), (2.2, 6.2), (3.4, 5.0), (3.2, 4.3)], -7.05, -6.0, DARK)
for y in (-3.5, 5.5): m.box((0, y, 2), (1.1, 1.3, 4.4), STEEL, bev=.12)
for sx in (-1, 1): m.box((sx * 4.62, 1, 4.75), (.12, 14.5, .30), WHITE)
# grande roue visible dessous, train de pneus, vitrage latéral, quai et portillons, poste de conduite
m.rod((0, -2.2, 3.60), (0, -2.2, 3.95), 2.9, DARK, 20); m.rod((0, -2.2, 3.45), (0, -2.2, 3.62), 2.45, STEEL, 20); m.rod((0, -2.2, 3.2), (0, -2.2, 3.5), .55, (.85, .42, .03), 10)
for a in range(6): m.box((1.35 * math.cos(a * math.pi / 3), -2.2 + 1.35 * math.sin(a * math.pi / 3), 3.42), (1.9, .16, .08), WHITE, (0, 0, a * math.pi / 3))
for sx in (-1, 1):
    for k in range(9): m.rod((sx * 2.86, -5.8 + k * 1.35, 3.62), (sx * 3.10, -5.8 + k * 1.35, 3.62), .24, DARK, 8)
    for k in range(5): m.box((sx * 4.46, -4.9 + k * 2.9, 5.35), (.10, 2.3, .62), GLASS, (0, sx * -.33, 0))
    m.box((sx * 4.4, 1, 4.02), (.5, 15.6, .10), WHITE)
for k in range(4):
    x = -4.6 - k * .62; m.rod((x, -5.6, -.2), (x, -5.6, 1.15), .055, STEEL, 6); m.box((x - .28, -5.6, .85), (.46, .05, .10), (.85, .42, .03))
for sx in (-1, 1): m.rod((sx * 7.0, -8.5, .95), (sx * 7.0, -3.0, .95), .04, STEEL, 5); [m.rod((sx * 7.0, y, -.3), (sx * 7.0, y, .95), .04, STEEL, 5) for y in (-8.5, -5.75, -3.0)]
m.box((0, 2.2, 1.55), (2.5, 3.0, 2.9), WHITE, bev=.08); m.box((0, 2.2, 1.95), (2.54, 2.5, 1.0), GLASS); m.box((0, 2.2, 1.95), (2.0, 3.04, 1.0), GLASS); m.box((0, 2.2, .35), (2.56, 3.06, .5), KEY); m.done("Gare")
m = M(); m.box((0, 0, 1.45), (3.0, 3.4, 3.1), WOOD, bev=.06); m.box((0, -1.72, 1.75), (2.4, .06, 1.1), GLASS); m.box((-1.52, 0, 1.75), (.06, 2.4, 1.1), GLASS); m.box((1.52, 0, 1.75), (.06, 2.4, 1.1), GLASS)
m.box((0, -.2, 3.12), (3.8, 4.4, .22), WOOD, (.08, 0, 0)); m.box((0, -.2, 3.36), (3.9, 4.5, .30), SNOW, (.08, 0, 0), .10); m.done("Cabane")
# balisage : jalon de 2 m, bord droit avec haut orange ; disque de piste
for nm, topc in (("JalonG", KEY), ("JalonD", (.98, .30, .01))): m = M(); m.rod((0, 0, -.4), (0, 0, 1.35), .055, KEY, 6); m.rod((0, 0, 1.35), (0, 0, 1.55), .058, WHITE, 6); m.rod((0, 0, 1.55), (0, 0, 2.15), .058, topc, 6); m.done(nm)
m = M(); m.poly([(-.95, .55), (0, -.35), (0, .12), (-.95, 1.0)], -.10, .10, (1.0, .42, .02)); m.poly([(0, -.35), (.95, .55), (.95, 1.0), (0, .12)], -.10, .10, (1.0, .42, .02)); m.done("Chevron")
m = M(); m.rod((0, 0, -.4), (0, 0, 1.5), .035, (.02, .02, .025), 5); m.poly([(.03, .85), (.72, 1.15), (.03, 1.45)], -.012, .012, (1.0, .13, .02)); m.done("Fanion")
m = M(); m.rod((0, 0, -.4), (0, 0, 1.75), .045, WOOD, 6); m.rod((0, .045, 2.15), (0, -.02, 2.15), .50, (.86, .87, .88), 20); m.rod((0, -.01, 2.15), (0, -.05, 2.15), .44, KEY, 20); m.done("Disque")
m = M(); m.rod((0, 0, -.4), (0, 0, 2.6), .06, WOOD, 6); m.done("Poteau")
m = M(); m.poly([(-1.1, -.17), (.95, -.17), (1.2, 0), (.95, .17), (-1.1, .17)], -.03, .03, KEY); m.done("Fleche")
# slalom : porte géante (deux piquets + panneau), arches de départ et d'arrivée, filet
m = M()
for s in (-.55, .55): m.rod((s, 0, -.3), (s, 0, 2.35), .034, KEY, 6)
m.box((0, 0, 1.62), (1.08, .02, .80), KEY); m.box((0, 0, 1.62), (1.08, .026, .12), WHITE); m.done("Porte")
def arch(name, w, col):
    m = M(); pr = [(-w / 2 - .55, 0), (-w / 2 - .45, 3.0), (-w / 2 + .6, 4.35), (w / 2 - .6, 4.35), (w / 2 + .45, 3.0), (w / 2 + .55, 0), (w / 2 - .35, 0), (w / 2 - .4, 2.75), (w / 2 - .95, 3.45), (-w / 2 + .95, 3.45), (-w / 2 + .4, 2.75), (-w / 2 + .35, 0)]
    m.poly(pr, -.45, .45, col); m.box((0, -.47, 3.9), (w - 1.6, .03, .62), WHITE); m.box((0, .47, 3.9), (w - 1.6, .03, .62), WHITE); m.done(name)
arch("Depart", 7, BLUE); arch("Arrivee", 14, RED)
m = M(); [m.box((0, 0, z), (6, .025, .16), (.90, .16, .03)) for z in (.30, .62, .94, 1.26)]; [m.box((x, 0, .75), (.05, .02, 1.1), (.90, .16, .03)) for x in (-2, -1, 0, 1, 2)]; [m.rod((x, 0, -.3), (x, 0, 1.5), .035, (.02, .10, .45), 5) for x in (-3, 3)]; m.done("Filet")
# main gantée, manchette et bâton pour la vue à la première personne (origine : le poing ; avant = -Y)
for nm, s in (("MainG", -1), ("MainD", 1)):
    m = M(); g = (.05, .052, .065); m.box((0, .008, 0), (.076, .070, .104), g, (.1, 0, 0), .020, .94)      # paume, quatre doigts repliés sur la poignée, pouce par-dessus
    for i in range(4): m.box((s * -.002, -.040 - .003 * (i == 1), .036 - .0245 * i), (.080 - .006 * (i == 3), .046, .0225), (.062, .064, .080), (.1, 0, s * .05), .008)
    m.box((s * -.030, -.036, .056), (.032, .072, .026), g, (.05, 0, s * .45), .010)
    m.limb([((0, .020, -.004), .036, .046), ((s * .004, .065, -.012), .036, .042), ((s * .010, .105, -.018), .050, .054), ((s * .014, .140, -.024), .053, .057)], (.09, .092, .105), 8, Vector((1, 0, 0)))      # poignet et manchette
    m.limb([((s * .012, .125, -.022), .046, .050), ((s * .022, .20, -.036), .056, .060), ((s * .045, .36, -.075), .064, .068), ((s * .085, .56, -.145), .074, .078), ((s * .11, .70, -.20), .078, .082)], (.36, .022, .032), 9)      # manche d'une seule pièce
    m.rod((0, -.014, -.06), (0, -.030, .066), .016, DARK, 7, .017); m.rod((0, -.030, .064), (0, -.032, .076), .023, (.62, .06, .07), 8, .019); m.rod((0, -.012, -.05), (0, .30, -1.02), .009, (.62, .06, .07), 6, .007); m.rod((0, .285, -.97), (0, .29, -.985), .045, DARK, 7); m.done(nm)
# ---- vie de la station. LAMP est remplacé dans le jeu par une lumière chaude (shaders/objet.gdshader)
LAMP = (1.0, 1.0, 0.0); DWOOD = (.30, .16, .08)
m = M(); m.box((0, 0, .15), (.34, .34, .42), (.30, .31, .33), bev=.03); m.rod((0, 0, 0), (0, 0, 3.7), .055, DARK, 6, .042); m.rod((0, 0, 3.55), (0, -.62, 3.86), .030, DARK, 5); m.box((0, -.62, 3.60), (.24, .24, .34), LAMP, top=.8); m.box((0, -.62, 3.80), (.36, .36, .07), DARK, bev=.02); m.box((0, -.62, 3.88), (.33, .33, .10), SNOW, bev=.035); m.rod((0, -.62, 3.80), (0, -.62, 3.90), .03, DARK, 5); m.box((0, 0, 3.73), (.13, .13, .07), SNOW, bev=.02); m.done("Lampadaire")
# porte-skis : deux chevalets d'acier galvanisé, traverse de bois à encoches de caoutchouc, barre basse ; skis par paires, semelle contre semelle, et bâtons pendus par la dragonne
m = M(); r = random.Random(3); BARRE = 1.02
for q in (-1.48, 1.48):
    m.tube([(q, -.46, -.25), (q, -.40, .02), (q, .10, BARRE + .10), (q, .52, .02), (q, .58, -.25)], .030, ALU, 8, .16); m.tube([(q, -.25, .33), (q, .37, .33)], .020, ALU, 6)
m.box((0, .10, BARRE), (3.06, .10, .13), DWOOD, bev=.012); m.tube([(-1.48, -.25, .33), (1.48, -.25, .33)], .022, ALU, 6); m.limb([((-1.5, .10, BARRE + .075), .062, .030), ((-.6, .10, BARRE + .080), .066, .042), ((.5, .10, BARRE + .076), .060, .030), ((1.5, .10, BARRE + .078), .062, .036)], SNOW, 8, Vector((0, 1, 0)))
for i in range(10): m.rod((-1.36 + i * .302, .05, BARRE - .01), (-1.36 + i * .302, -.115, BARRE + .02), .015, GOMME, 6)
for i in range(9):
    if r.random() < .20: continue
    x = -1.21 + i * .302 + r.uniform(-.03, .03); h = r.uniform(1.58, 1.84); c = JACK[r.randrange(8)]; lean = .19 + r.uniform(-.02, .02); t = r.uniform(-.035, .035)      # le talon devant, le haut contre la traverse
    ski(m, x - .008, -.215, .02, h, lean, t, c); R = M(); ski(R, 0, 0, 0, h, 0, 0, tuple(k * .8 for k in c)); T = Matrix.Translation((x + .008, -.200, .02)) @ Matrix.Rotation(t, 4, 'Y') @ Matrix.Rotation(-lean, 4, 'X') @ Matrix.Rotation(math.pi, 4, 'Z')
    m.p += [(T @ a, T @ b, T @ d, k) for a, b, d, k in R.p]
    if r.random() < .65:
        for q in (-1, 1): a = Vector((x + .151 + q * .022, -.10, BARRE + .10)); b = Vector((x + .151 + q * .05, -.16, .06)); m.rod(a, b, .0075, (.62, .06, .07) if i % 3 else ALU, 5); m.rod(a, a + (b - a) * .10, .017, GOMME, 6); m.rod(b + (a - b) * .05, b + (a - b) * .06, .040, DARK, 8)
m.done("Ratelier", True)
m = M(); m.box((0, 0, .74), (1.75, .78, .07), DWOOD); m.box((-.3, 0, .80), (.9, .74, .06), SNOW, bev=.02)
for s in (-1, 1):
    m.box((0, s * .72, .44), (1.75, .28, .06), DWOOD); m.box((.35 * s, s * .72, .49), (.8, .25, .05), SNOW, bev=.018)
    for x in (-.62, .62): m.box((x, s * .40, .38), (.09, .09, .92), DWOOD, (s * .62, 0, 0))
m.rod((0, 0, .1), (0, 0, 2.55), .03, WOOD, 6)
bm = bmesh.new(); tip = bm.verts.new((0, 0, 2.62)); R = [bm.verts.new((1.45 * math.cos(i * math.tau / 8), 1.45 * math.sin(i * math.tau / 8), 2.12)) for i in range(8)]; Q = [bm.verts.new((v.co.x * .99, v.co.y * .99, 1.96)) for v in R]
fa = [bm.faces.new((tip, R[i], R[(i + 1) % 8])) for i in range(8)]; fb = [bm.faces.new((R[i], Q[i], Q[(i + 1) % 8], R[(i + 1) % 8])) for i in range(8)]
for i, f in enumerate(fa): a, b, c = [v.co.copy() for v in f.verts]; m.p += [(a, b, c, KEY if i % 2 else (.82, .80, .74)), (a, c, b, (.30, .28, .25))]
for i, f in enumerate(fb): a, b, c, d = [v.co.copy() for v in f.verts]; k = KEY if i % 2 else (.82, .80, .74); m.p += [(a, b, c, k), (a, c, d, k), (a, c, b, k), (a, d, c, k)]
bm.free(); up = Vector((0, 0, .05))
for i in range(8):
    a, b = [Vector((1.05 * math.cos(j * math.tau / 8), 1.05 * math.sin(j * math.tau / 8), 2.27)) for j in (i, i + 1)]; m.p.append((Vector((0, 0, 2.70)), a + up, b + up, SNOW))
m.done("Table")
m = M(); r = random.Random(9); ORANGE = (.75, .23, .03)
m.ball((0, 0, .34), .42, SNOW, 2, (1, 1, .92)); m.ball((0, 0, .92), .30, SNOW, 2, (1, 1, .95)); m.ball((0, 0, 1.34), .21, SNOW, 2)
m.rod((0, -.18, 1.35), (0, -.46, 1.31), .035, ORANGE, 6, .004); m.limb([((0, 0, 1.12), .235, .235), ((0, 0, 1.19), .215, .215)], KEY, 9); m.box((.12, -.24, 1.02), (.09, .04, .30), KEY, (.12, .15, 0)); m.rod((0, 0, 1.50), (0, .02, 1.72), .15, KEY, 8, .11); m.rod((0, 0, 1.485), (0, 0, 1.52), .22, KEY, 9)
for s in (-1, 1): m.ball((s * .075, -.185, 1.41), .026, DARK, 1); m.rod((s * .24, 0, .98), (s * .70, -.08, 1.22), .016, WOOD, 4, .010); m.rod((s * .56, -.05, 1.15), (s * .66, .04, 1.32), .010, WOOD, 4, .006)
for z in (.80, .93, 1.05): m.ball((0, -.29, z), .026, DARK, 1)
m.done("Bonhomme")
bpy.ops.object.select_all(action='SELECT')
bpy.ops.export_scene.gltf(filepath=sys.argv[-1], export_format='GLB', use_selection=True, export_yup=True, export_vertex_color='ACTIVE', export_animations=False)
