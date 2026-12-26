"""Gares de télésiège et de télécabine, cabanes et bouts de téléski. Usage : python (avec bpy) make_gares.py models/gares.glb
Écrit directement dans le repère de Godot : X à droite, Y en haut, Z vers la ligne, origine au sol de la gare (y = 0,25 : la neige ; 5,25 : le câble).
LES COLLISIONS NE SONT PAS ICI (Station._hard) : tout ce qui se touche doit rester dans ces volumes. Ce qui dépasse est à plus de 2,5 m du sol ou de moins de 10 cm.
UV = (matière + 0,5) / 16, jour (0 au fond d'un creux, 1 à ciel ouvert, calculé ici) ; lus par shaders/gare.gdshader. Les modèles « _l » (loin, et partout en Très légère) passent par objet.gdshader, comme avant."""
import bpy, bmesh, sys, math, random
from mathutils import Vector, Matrix
from mathutils.bvhtree import BVHTree
bpy.ops.wm.read_factory_settings(use_empty=True)
mat = bpy.data.materials.new("gare"); V = Vector
TEINTE, TOLE, GALVA, NOIR, BETON, BOIS, POUTRE, VITRE, NEIGE, LUMIERE, GRILLE, TOILE = range(12)      # matières ; TEINTE : la couleur multiplie celle de la gare
KEY = (1.0, 0.0, 1.0); BL = (1, 1, 1)
CLAIR, GRIS, ANTH, SOMBRE = (.62, .64, .66), (.33, .35, .37), (.075, .082, .092), (.030, .033, .038)
ZINC, FONTE, GOMME = (.47, .49, .51), (.10, .105, .115), (.022, .023, .026)
CIMENT, SAPIN, SAPIN2, VERRE, BLANC = (.40, .395, .38), (.43, .245, .135), (.285, .160, .088), (.040, .085, .15), (.86, .90, .96)
SAPIN_L, SAPIN2_L, VERRE_L, CLAIR_L = (.235, .125, .068), (.155, .083, .045), (.030, .070, .125), (.43, .45, .47)      # de loin, sans matières : teintes moyennes
JAUNE, ROUGE, BLEU = (.72, .42, .03), (.42, .035, .03), (.03, .09, .26)
class G:
    def __init__(s): s.p = []; s.T = None
    def tri(s, a, b, c, col, m):
        if s.T: a, b, c = s.T @ a, s.T @ b, s.T @ c
        if (b - a).cross(c - a).length > 1e-9: s.p.append((a, b, c, col, m))
    def quad(s, a, b, c, d, col, m): s.tri(a, b, c, col, m); s.tri(a, c, d, col, m)
    def p_face(s, q, col, m): s.tri(*q[:3], col, m); s.tri(q[0], q[2], q[3], col, m) if len(q) > 3 else None
    def pose(s, t): s.T = t; return s
    def box(s, c, d, col, m, rot=None, bev=0.0, sans=""):
        """boîte de centre c et de côtés d ; bev : arêtes cassées ; sans : faces inutiles parmi x X y Y z Z (minuscule : côté négatif)"""
        c = V(c); h = V(d) / 2; R = rot or Matrix.Identity(3); P = lambda x, y, z: c + R @ V((x, y, z))
        def face(q): n = (q[1] - q[0]).cross(q[2] - q[0]); s.p_face(q if n.dot(sum(q, V()) / len(q) - c) > 0 else q[::-1], col, m)
        if bev <= 0:
            for ax, nm in enumerate("xyz"):
                for sg in (-1, 1):
                    if (nm if sg < 0 else nm.upper()) in sans: continue
                    u, w = (ax + 1) % 3, (ax + 2) % 3; q = []
                    for a, b in ((-1, -1), (1, -1), (1, 1), (-1, 1)): v = [0, 0, 0]; v[ax] = sg * h[ax]; v[u] = a * h[u]; v[w] = b * h[w]; q.append(P(*v))
                    face(q)
            return s
        for ax in range(3):
            u, w = (ax + 1) % 3, (ax + 2) % 3
            for sg in (-1, 1):
                q = []
                for a, b in ((-1, -1), (1, -1), (1, 1), (-1, 1)): v = [0, 0, 0]; v[ax] = sg * h[ax]; v[u] = a * (h[u] - bev); v[w] = b * (h[w] - bev); q.append(P(*v))
                face(q)
            for a in (-1, 1):      # arêtes parallèles à ax
                for b in (-1, 1):
                    q = []
                    for l, k in ((-1, 0), (1, 0), (1, 1), (-1, 1)): v = [0, 0, 0]; v[ax] = l * (h[ax] - bev); v[u] = a * (h[u] - (bev if k else 0)); v[w] = b * (h[w] - (0 if k else bev)); q.append(P(*v))
                    face(q)
        for a in (-1, 1):
            for b in (-1, 1):
                for e in (-1, 1):
                    q = [P(a * h.x, b * (h.y - bev), e * (h.z - bev)), P(a * (h.x - bev), b * h.y, e * (h.z - bev)), P(a * (h.x - bev), b * (h.y - bev), e * h.z)]
                    face(q)
        return s
    def cyl(s, a, b, r, col, m, n=8, r2=None, bouts=True):
        a, b = V(a), V(b); t = (b - a).normalized(); u = t.orthogonal().normalized(); w = t.cross(u); r2 = r if r2 is None else r2
        A = [a + (u * math.cos(k / n * math.tau) + w * math.sin(k / n * math.tau)) * r for k in range(n)]; B = [b + (u * math.cos(k / n * math.tau) + w * math.sin(k / n * math.tau)) * r2 for k in range(n)]
        for k in range(n):
            l = (k + 1) % n; s.quad(A[k], A[l], B[l], B[k], col, m)
            if bouts and 0 < k < n - 1: s.tri(B[0], B[k], B[k + 1], col, m); s.tri(A[0], A[k + 1], A[k], col, m)
        return s
    def tour(s, c, prof, col, m, n=32, a0=0.0, a1=math.tau):
        """tour de potier autour de la verticale : prof = [(rayon, hauteur)…], de haut en bas vu du dehors"""
        c = V(c); R = [[c + V((math.cos(a0 + (a1 - a0) * k / n) * r, y, math.sin(a0 + (a1 - a0) * k / n) * r)) for k in range(n + 1)] for r, y in prof]
        for A, B in zip(R, R[1:]):
            for k in range(n): s.quad(A[k], A[k + 1], B[k + 1], B[k], col, m)
        return s
    def tube(s, pts, r, col, m, n=6):
        P = [V(p) for p in pts]; R = []; u = None
        for i, p in enumerate(P):
            t = (P[min(i + 1, len(P) - 1)] - P[max(i - 1, 0)]).normalized(); u = t.orthogonal().normalized() if u is None else (u - t * u.dot(t)).normalized(); w = t.cross(u)
            R.append([p + (u * math.cos(k / n * math.tau) + w * math.sin(k / n * math.tau)) * r for k in range(n)])
        for A, B in zip(R, R[1:]):
            for k in range(n): l = (k + 1) % n; s.quad(A[k], A[l], B[l], B[k], col, m)
        for k in range(1, n - 1): s.tri(R[0][0], R[0][k + 1], R[0][k], col, m); s.tri(R[-1][0], R[-1][k], R[-1][k + 1], col, m)
        return s
    def ipe(s, a, b, h, l, col, m, up=V((0, 1, 0))):
        """poutrelle en I de a à b : hauteur h, ailes l"""
        a, b = V(a), V(b); t = (b - a).normalized(); x = up.cross(t).normalized(); y = t.cross(x); R = Matrix((x, y, t)).transposed(); c = (a + b) / 2; L = (b - a).length; e = h * .09
        s.box(c, (h * .07, h - 2 * e, L), col, m, R, sans="yY")
        for q in (-1, 1): s.box(c + y * q * (h / 2 - e / 2), (l, e, L), col, m, R)
        return s
    def boulons(s, pts, axe, r, col=ZINC):
        axe = V(axe)
        for p in pts: s.cyl(V(p), V(p) + axe * r * 1.4, r * 1.1, col, GALVA, 5, r * .8)
    def fini(s, nom, loin=False, lisse=38.0, occ=None):
        """soude, adoucit les arêtes peu marquées, calcule le jour de chaque coin et range le modèle"""
        C = lambda v: (v.x, -v.z, v.y); vs = []; F = []
        for a, b, c, _, _ in s.p: n = len(vs); vs += [C(a), C(b), C(c)]; F.append((n, n + 1, n + 2))
        me = bpy.data.meshes.new(nom); me.from_pydata(vs, [], F); me.materials.append(mat); ca = me.color_attributes.new("Col", 'BYTE_COLOR', 'CORNER'); uv = me.uv_layers.new(name="UV")
        if not loin:
            q = s.p + (occ or []); T = BVHTree.FromPolygons([p for t in q for p in t[:3]], [(3 * i, 3 * i + 1, 3 * i + 2) for i in range(len(q))]); rnd = random.Random(5); D = []; memo = {}
            for i in range(40): z = 1 - 2 * (i + .5) / 40; a = i * 2.399963; r = math.sqrt(1 - z * z); D.append(V((r * math.cos(a), z, r * math.sin(a))))
        for i, (a, b, c, col, m) in enumerate(s.p):
            nr = (b - a).cross(c - a).normalized()
            for k, p in enumerate((a, b, c)):
                j = 1.0
                if not loin:
                    cle = (round(p.x, 2), round(p.y, 2), round(p.z, 2), round(nr.x, 1), round(nr.y, 1), round(nr.z, 1)); j = memo.get(cle)
                    if j is None:
                        o = p + nr * .02 + ((a + b + c) / 3 - p) * .04; tot = vu = 0.0
                        for d in D:      # le ciel compte plus que le sol, mais la neige renvoie presque autant
                            w = nr.dot(d)
                            if w <= .02: continue
                            w *= .75 + .25 * d.y; tot += w; h = T.ray_cast(o, d, 5.0)
                            vu += w * (1.0 if h[0] is None else .55 * min(1.0, h[3] / 5.0) ** 1.5)
                        j = memo[cle] = vu / tot
                ca.data[3 * i + k].color = (*col, 1); uv.data[3 * i + k].uv = ((m + .5) / 16, 1 - j)
        me.color_attributes.active_color = ca
        if not loin:
            bm = bmesh.new(); bm.from_mesh(me); bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=.0005); bm.to_mesh(me); bm.free(); me.shade_smooth(); me.set_sharp_from_angle(angle=math.radians(lisse))
        o = bpy.data.objects.new(nom, me); bpy.context.collection.objects.link(o); print(nom, len(me.polygons), flush=True); return s
def bruit(x, z, g=0):
    """bruit doux, -1 à 1"""
    return (math.sin(x * 1.7 + g) + math.sin(z * 1.3 + g * 2.1 + x * .6) + math.sin(z * 2.9 - x * 2.2 + g * .7) * .6) / 2.6

# ------------------------------------------------------------------ ce que les deux sortes de gare partagent
Z0, Z1 = -9.0, 6.85
def pied(m, z, beton):
    """pied central (volume dur : 1,16 x 1,36 m jusqu'à 4,2 m), qui porte la charpente"""
    if beton:
        m.box((0, 1.45, z), (1.04, 4.1, 1.24), CIMENT, BETON, bev=.09); m.box((0, 0.10, z), (1.16, 1.1, 1.36), CIMENT, BETON, bev=.03)
        m.box((0, 3.55, z), (1.16, .12, 1.36), ZINC, GALVA); m.box((0, 4.55, z), (.62, 1.95, .74), GRIS, TOLE, bev=.02)
        m.boulons([(x, 3.61, z + q) for x in (-.48, .48) for q in (-.56, 0, .56)], (0, 1, 0), .035)
        for q in (-.42, .42): m.box((q, 3.90, z), (.03, .62, 1.10), ZINC, GALVA)
        for q in (-.42, .42): m.box((0, 3.90, z + q), (1.02, .62, .03), ZINC, GALVA)
    else:
        m.box((0, 0.02, z), (1.16, 1.0, 1.36), CIMENT, BETON, bev=.03); m.box((0, .55, z), (1.08, .06, 1.28), ZINC, GALVA)
        m.boulons([(x, .58, z + q) for x in (-.46, .46) for q in (-.55, -.18, .18, .55)], (0, 1, 0), .036)
        m.box((0, 2.9, z), (.62, 4.7, .76), GRIS, TOLE, bev=.025)
        for x in (-1, 1): m.box((x * .40, .82, z), (.22, .50, .03), GRIS, TOLE)
        for q in (-1, 1): m.box((0, .82, z + q * .47), (.03, .50, .20), GRIS, TOLE)
        for y in (2.45, 4.05): m.box((0, y, z), (.72, .07, .86), ZINC, GALVA)
        m.boulons([(x, 2.485, z + q) for x in (-.31, .31) for q in (-.38, .38)], (0, 1, 0), .028)
def matelas(m, z):
    """housses de protection autour d'un pied, sanglées"""
    for sx, sz, l in ((1, 0, 1.16), (-1, 0, 1.16), (0, 1, .98), (0, -1, .98)):
        for y in (.72, 1.66): m.box((sx * .49, y, z + sz * .59), (.17 if sx else l, .92, 1.20 if sx else .17), BLEU, TOILE, bev=.05)
        for y in (.42, 1.02, 1.36, 1.96): m.box((sx * .575, y, z + sz * .678), (.012 if sx else l * .9, .05, 1.1 if sx else .012), SOMBRE, NOIR)
def mecanique(m, coque):
    """sous le toit : longerons, traverses, grande roue couchée au bout du câble, chemin de roulement, train de pneus, moteur"""
    r = random.Random(2); haut = 5.93
    for x in (-1.12, 1.12): m.ipe((x, haut, -8.75), (x, haut, 6.55), .36, .20, FONTE if coque else GRIS, TOLE)
    for z in (-8.5, -5.5, -3.2, 0.0, 3.5, 6.3): m.ipe((-4.02, 6.22 if coque else 6.0, z), (4.02, 6.22 if coque else 6.0, z), .24, .16, GRIS, TOLE)
    n = 48; pr = [(2.86, .09), (2.97, .09), (2.97, .045), (2.88, .02), (2.88, -.02), (2.97, -.045), (2.97, -.09), (2.80, -.09), (2.74, -.05), (2.74, .05), (2.86, .09)]
    m.tour((0, 5.24, 0), pr, FONTE, TOLE, n)
    for k in range(8):      # rayons soudés, avec leur nervure
        a = k / 8 * math.tau; R = Matrix.Rotation(-a, 3, 'Y'); c = V((math.cos(a), 0, math.sin(a))); m.box(V((0, 5.24, 0)) + c * 1.60, (2.32, .13, .17), CLAIR, TOLE, R); m.box(V((0, 5.34, 0)) + c * .95, (1.0, .12, .03), CLAIR, TOLE, R)
    m.tour((0, 5.24, 0), [(.0, .16), (.50, .16), (.55, .10), (.55, -.12), (.42, -.20), (.0, -.20)], GRIS, TOLE, 20); m.boulons([(math.cos(k / 8 * math.tau) * .42, 5.40, math.sin(k / 8 * math.tau) * .42) for k in range(8)], (0, 1, 0), .035)
    m.cyl((0, 5.3, 0), (0, 5.95, 0), .20, FONTE, TOLE, 14); m.box((0, 6.05, 0), (1.5, .50, 1.35), ANTH, TOLE, bev=.05)      # réducteur
    m.cyl((0, 6.14, -.75), (0, 6.14, -2.05), .30, JAUNE if not coque else BLEU, TOLE, 14)
    for k in range(6): m.cyl((0, 6.14, -.95 - k * .17), (0, 6.14, -1.0 - k * .17), .33, ANTH, TOLE, 10)      # ailettes du moteur
    arc = [(2.9 * math.cos(a / 14 * math.pi), 2.9 * math.sin(-a / 14 * math.pi)) for a in range(15)]; voie = [(2.9, 6.7), (2.9, 3.5)] + arc + [(-2.9, 3.5), (-2.9, 6.7)]
    for e, y, w in ((.20, 5.40, .035), (-.20, 5.40, .035), (.0, 5.50, .025)):
        P = [V((x + (e if z >= 0 else 0) * (1 if x > 0 else -1), y, z)) if z >= 0 else V((x * (1 + e / 2.9), y, z * (1 + e / 2.9))) for x, z in voie]; m.tube(P, w, ZINC, GALVA, 5)
    P = [(sx * 2.9, 0.35 + k * .47, 0) for sx in (-1, 1) for k in range(14)] + [(2.9 * math.cos(a), -2.9 * math.sin(a), -a) for a in [(k + .5) / 19 * math.pi for k in range(19)]]
    for x, z, a in P:      # pneus d'entraînement : l'axe est vers la roue
        d = V((math.copysign(1, x), 0, 0)) if z >= 0 else V((x, 0, z)).normalized(); c = V((x, 5.66, z)); m.cyl(c - d * .055, c + d * .055, .20, GOMME, NOIR, 9); m.cyl(c - d * .065, c + d * .065, .105, CLAIR, TOLE, 5); m.cyl(c - d * .30, c + d * .02, .028, ZINC, GALVA, 3, None, False)
    for sx in (-1, 1):
        m.box((sx * 2.60, 5.66, 3.40), (.07, .16, 6.7), GRIS, TOLE)      # longeron qui tient les pneus
        for z in (.6, 3.5, 6.3): m.box((sx * 2.60, 5.92, z), (.06, .40, .10), GRIS, TOLE); m.box((sx * 3.12, 5.72, z), (.05, .74, .08), ZINC, GALVA)
        for k in range(4): z = 5.35 + k * .44; m.cyl((sx * 2.9 - .05, 4.99, z), (sx * 2.9 + .05, 4.99, z), .19, FONTE, TOLE, 14); m.cyl((sx * 2.9 - .06, 4.99, z), (sx * 2.9 + .06, 4.99, z), .07, ZINC, GALVA, 8)      # galets sous le câble, à l'entrée
        m.box((sx * 2.72, 4.99, 6.0), (.05, .16, 1.75), GRIS, TOLE); m.box((sx * 2.72, 5.32, 6.3), (.05, .60, .12), GRIS, TOLE)
    # passerelle de visite entre les deux brins, et son garde-corps
    m.box((0, 4.30, 5.35), (.90, .05, 2.6), ZINC, GRILLE)
    for sx in (-1, 1):
        m.box((sx * .47, 4.34, 5.35), (.03, .14, 2.6), ZINC, GALVA)
        for y in (4.85, 5.32): m.cyl((sx * .47, y, 4.10), (sx * .47, y, 6.62), .020, ZINC, GALVA, 5)
        for z in (4.12, 5.35, 6.60): m.cyl((sx * .47, 4.3, z), (sx * .47, 5.75 if z != 5.35 else 5.32, z), .022, ZINC, GALVA, 5)
def feu(m, p, vert=True):
    """petit feu à deux couleurs, face à +Z"""
    x, y, z = p; m.box((x, y, z), (.20, .42, .12), SOMBRE, NOIR, bev=.015)
    for q, c in ((.10, (.9, .05, .03) if not vert else (.10, .012, .010)), (-.10, (.06, .85, .22) if vert else (.010, .06, .02))): m.cyl((x, y + q, z + .05), (x, y + q, z + .075), .062, c, LUMIERE if (q < 0) == vert else NOIR, 10); m.box((x, y + q + .075, z + .10), (.15, .012, .09), SOMBRE, NOIR)
def panneau(m, c, w, h, rot, genre):
    """panneau de consigne sobre : cadre, fond, pictogramme ou lignes de texte ; face à +Z avant rotation"""
    R = rot; c = V(c); P = lambda x, y, z=0.0: c + R @ V((x, y, z)); m.box(c, (w, h, .025), ZINC, GALVA, R); m.box(P(0, 0, .014), (w - .04, h - .04, .006), CLAIR, TOLE, R)
    if genre == "texte":
        m.box(P(0, h * .40, .019), (w - .04, h * .15, .004), BLEU, TOLE, R); r = random.Random(int(h * 100))
        for k in range(7): l = (w - .16) * r.uniform(.55, 1.0); m.box(P(-(w - .16 - l) / 2, h * (.24 - k * .105), .019), (l, .018, .004), GRIS, TOLE, R)
    else:      # disque bleu et silhouette de siège
        m.cyl(P(0, .06 * h, .016), P(0, .06 * h, .022), min(w, h) * .36, BLEU, TOLE, 18); k = min(w, h)
        for x, y, a, b in ((-.02, .02, .20, .035), (.10, .12, .035, .22), (-.13, -.05, .035, .16), (.0, .26, .025, .16)): m.box(P(x * k, (y + .02) * k, .025), (a * k, b * k, .005), CLAIR, TOLE, R)
        m.box(P(0, -.42 * h, .019), (w * .7, .02, .004), GRIS, TOLE, R)
def filet(m, a, b, h, col=(.30, .115, .05), pas=.13):
    """filet à mailles entre deux points du sol : fils croisés, vrais trous"""
    a, b = V(a), V(b); t = (b - a).normalized(); L = (b - a).length; n = t.cross(V((0, 1, 0))); e = .006
    for i in range(1, int(h / pas)): y = i * pas; c = V((0, y, 0)); [m.quad(*(q if s > 0 else reversed(q)), col, TOILE) for s in (1, -1) for q in [(a + c + V((0, -e, 0)), b + c + V((0, -e, 0)), b + c + V((0, e, 0)), a + c + V((0, e, 0)))]]
    for i in range(1, int(L / pas)): c = a + t * i * pas; [m.quad(*(q if s > 0 else reversed(q)), col, TOILE) for s in (1, -1) for q in [(c - t * e, c + t * e, c + t * e + V((0, h, 0)), c - t * e + V((0, h, 0)))]]
def congere(m, hx, hz, c, h, l, g=0, n=5):
    """neige soufflée au pied d'un volume rectangulaire"""
    P = []; c = V(c)
    for (x0, z0), (x1, z1) in (((-1, 1), (1, 1)), ((1, 1), (1, -1)), ((1, -1), (-1, -1)), ((-1, -1), (-1, 1))):
        for k in range(n): u = k / n; P.append((x0 + (x1 - x0) * u, z0 + (z1 - z0) * u))
    R = []
    for i, (x, z) in enumerate(P):
        a = math.atan2(z * hz, x * hx); w = 1 + .45 * bruit(x * 3 + hx, z * 3, g); H = h * (1 + .55 * bruit(x * 4, z * 4, g + 1)); q = V((x * hx, 0, z * hz)); d = V((math.copysign(1, x) if abs(x) > .99 else 0, 0, math.copysign(1, z) if abs(z) > .99 else 0)).normalized()
        R.append([c + q - d * .05 + V((0, H, 0)), c + q + d * l * w * .16 + V((0, H * .90, 0)), c + q + d * l * w * .5 + V((0, H * .38, 0)), c + q + d * l * w + V((0, -.02, 0)), c + q + d * l * w * 2.1 + V((0, -.95, 0))])
    for i in range(len(R)):
        A, B = R[i], R[(i + 1) % len(R)]
        for k in range(4): m.quad(B[k], A[k], A[k + 1], B[k + 1], BLANC, NEIGE)
def mur(m, o, t, larg, y0, y1, trous, col, ma, lattes=.0, fond=V((0, 0, 0))):
    """mur plan : o = pied gauche vu du dehors, t = direction ; trous = [(u0, u1, v0, v1, genre)] ; fenêtres et porte creusées de 9 cm, encadrées"""
    t = V(t); n = t.cross(V((0, 1, 0))); o = V(o); P = lambda u, v, w=0.0: o + t * u + V((0, v, 0)) + n * w; R = Matrix((t, V((0, 1, 0)), n)).transposed(); X = sorted({0.0, larg} | {q for h in trous for q in h[:2]}); Y = sorted({y0, y1} | {q for h in trous for q in h[2:4]})
    for a, b in zip(X, X[1:]):
        for c, d in zip(Y, Y[1:]):
            if not any(h[0] <= (a + b) / 2 <= h[1] and h[2] <= (c + d) / 2 <= h[3] for h in trous): m.quad(P(a, c), P(b, c), P(b, d), P(a, d), col, ma)
    if lattes:      # couvre-joints
        k = lattes / 2
        while k < larg - .03:
            v = [(y0, y1)]
            for h in trous:
                if h[0] - .09 < k < h[1] + .09: v = [q for a, b in v for q in ((a, min(b, h[2] - .07)), (max(a, h[3] + .07), b)) if q[1] - q[0] > .05]
            for a, b in v: m.box(P(k, (a + b) / 2, .011), (.045, b - a, .022), col, ma, R, sans="z")
            k += lattes
    for a, b, c, d, g in trous:
        e = .09
        for q in ((P(a, c), P(a, c, -e), P(a, d, -e), P(a, d)), (P(b, c, -e), P(b, c), P(b, d), P(b, d, -e)), (P(a, d, -e), P(b, d, -e), P(b, d), P(a, d)), (P(a, c), P(b, c), P(b, c, -e), P(a, c, -e))): m.quad(*q, ANTH, TOLE)
        cad = ANTH if g != "porte" else SAPIN2
        for u, v, w, h in ((a - .03, (c + d) / 2, .06, d - c + .12), (b + .03, (c + d) / 2, .06, d - c + .12)): m.box(P(u, v, .012), (w, h, .05), cad, TOLE, R, sans="z")
        for v in (c - .03, d + .03): m.box(P((a + b) / 2, v, .012), (b - a, .06, .05), cad, TOLE, R, sans="z")
        if g == "porte":
            m.quad(P(a, c, -e), P(b, c, -e), P(b, d, -e), P(a, d, -e), SAPIN2, BOIS); m.box(P((a + b) / 2, d - .42, -e + .012), ((b - a) * .56, .52, .03), ANTH, TOLE, R, sans="z"); m.box(P((a + b) / 2, d - .42, -e + .03), ((b - a) * .44, .42, .008), VERRE, VITRE, R, sans="z")
            m.box(P(b - .10, c + 1.0, -e + .02), (.05, .16, .02), ZINC, GALVA, R); m.cyl(P(b - .10, c + 1.02, -e + .06), P(b - .22, c + 1.02, -e + .06), .012, ZINC, GALVA, 6)
        elif g == "volet":      # guichet fermé : lames
            for k in range(int((d - c) / .085)): m.box(P((a + b) / 2, c + .045 + k * .085, -e + .03), (b - a, .072, .03), GRIS, TOLE, R @ Matrix.Rotation(.35, 3, 'X'), sans="xXz")
            m.quad(P(a, c, -e), P(b, c, -e), P(b, d, -e), P(a, d, -e), SOMBRE, TOLE)
        else:
            m.quad(P(a, c, -e), P(b, c, -e), P(b, d, -e), P(a, d, -e), VERRE, VITRE); k = max(1, round((b - a) / .85))
            for i in range(1, k): m.box(P(a + (b - a) * i / k, (c + d) / 2, -e + .02), (.045, d - c, .04), ANTH, TOLE, R, sans="yYz")
            m.box(P((a + b) / 2, c - .045, .045), (b - a + .16, .03, .11), ZINC, GALVA, R)
            m.box(P((a + b) / 2, c - .018, .045), (b - a + .10, .032, .085), BLANC, NEIGE, R, bev=.012)
def coins(m, hx, hz, y0, y1, col, ma, e=.11):
    for x in (-1, 1):
        for z in (-1, 1): m.box((x * (hx - e / 2 + .025), (y0 + y1) / 2, z * (hz - e / 2 + .025)), (e, y1 - y0, e), col, ma)

# ------------------------------------------------------------------ gare moderne : grand capot de tôle aux arêtes rondes
def profil(d=0.0, vitre=True):
    """demi-coupe du capot, de la lèvre du bas au faîte ; d : retrait vers l'intérieur. Reste à moins de 8 cm du toit solide."""
    P = [(4.26, 3.98), (4.40, 3.99), (4.52, 4.06), (4.60, 4.18), (4.645, 4.40), (4.66, 4.72), (4.66, 5.00)]
    P += [(4.655, 5.04), (4.60, 5.06), (4.575, 5.10), (4.37, 5.80), (4.375, 5.85), (4.40, 5.88)] if vitre else [(4.65, 5.06), (4.632, 5.16), (4.595, 5.30), (4.49, 5.62), (4.425, 5.80), (4.395, 5.88)]
    P += [(4.31, 6.02), (4.19, 6.19), (4.02, 6.34), (3.79, 6.48), (3.49, 6.635), (3.10, 6.80), (2.65, 6.97), (2.10, 7.09), (1.40, 7.16), (.70, 7.19), (0, 7.20)]
    if d == 0: return P
    out = []
    for i, p in enumerate(P):
        a, b = P[max(i - 1, 0)], P[min(i + 1, len(P) - 1)]; t = V((b[0] - a[0], b[1] - a[1])).normalized(); n = (t[1], -t[0]) if i < len(P) - 1 else (0, 1); out.append((max(0.0, p[0] - n[0] * d), p[1] - n[1] * d))
    return out
def tourne(P): return [(x, y) for x, y in P] + [(-x, y) for x, y in reversed(P[:-1])]
def neige_toit(m, haut, z0, z1, larg, nx=24, nz=26, ep=.13, onde=1.0):
    """couverture de neige : haut(x) = dessus de la tôle ; bords irréguliers, arrondis, un peu de surplomb au bout"""
    R = []
    for j in range(nz + 1):
        v = j / nz; z = z0 + (z1 - z0) * v; L = []; g, d = [larg + onde * (.24 * bruit(q * 5, z * .9, 3) + .05 * bruit(q, z * 2.2, 8)) for q in (-1, 1)]
        for i in range(nx + 1):
            u = i / nx * 2 - 1; u = math.copysign(1 - (1 - abs(u)) ** 1.35, u); x = g * u if u < 0 else d * u; f = min(1.0, (1 - abs(u)) * 14, min(v, 1 - v) * 40); e = ep * math.sqrt(max(0.0, 1 - (1 - f) ** 2)) * (1 + .30 * bruit(x * 1.1, z * .8, 1)); L.append(V((x, haut(abs(x)) + e - .012 + (0 if f > 0 else -.02), z)))
        R.append(L)
    for A, B in zip(R, R[1:]):
        for i in range(nx): m.quad(A[i], B[i], B[i + 1], A[i + 1], BLANC, NEIGE)
def lit(P):
    Q = sorted(P)
    def f(x):
        for a, b in zip(Q, Q[1:]):
            if a[0] <= x <= b[0]: return a[1] + (b[1] - a[1]) * (x - a[0]) / max(1e-6, b[0] - a[0])
        return Q[-1][1]
    return f
def capot():
    m = G(); ext = tourne(profil()); zs = [Z0 + (Z1 - Z0) * k / 8 for k in range(9)]; N = len(ext); H = len(profil())
    def rang(z, d): return [V((x, y, z)) for x, y in tourne(profil(d))]
    bouts = [(math.sin(a) * .30, .30 * (1 - math.cos(a))) for a in (0, .4, .8, 1.2, math.pi / 2)]; va, vb = -7.0, 5.2      # la bande vitrée s'arrête avant les bouts ronds
    plein = lambda z, d=0.0: [V((x, y, z)) for x, y in tourne(profil(d, False))]
    R = [(plein(Z0 + .15 - s, d), 0) for s, d in reversed(bouts[1:])] + [(plein(Z0 + .15), 0), (plein((Z0 + va) / 2), 0), (plein(va), 0)] + [(rang(va + (vb - va) * k / 6, 0), 1) for k in range(7)] + [(plein(vb), 0), (plein((vb + Z1) / 2), 0)] + [(plein(Z1 + s, d), 0) for s, d in bouts]
    for (A, u), (B, w) in zip(R, R[1:]):
        for i in range(N - 1):
            j = min(i, N - 2 - i); c, ma = (ANTH, TOLE) if j < 6 else (BL, TEINTE)
            if u + w and 6 < j < 12: c, ma = (VERRE, VITRE) if j == 9 and u * w else (SOMBRE, NOIR)
            m.quad(A[i], A[i + 1], B[i + 1], B[i], c, ma)
    # dessous et dedans : doublure sombre et couples
    I = tourne([(4.18, 4.02), (4.30, 4.45), (4.36, 5.0), (4.20, 5.8), (3.95, 6.22), (3.3, 6.62), (2.2, 6.95), (0, 7.08)]); za, zb = Z0 + .1, Z1 + .22
    for k in range(8):
        a, b = za + (zb - za) * k / 8, za + (zb - za) * (k + 1) / 8
        for (x0, y0), (x1, y1) in zip(I, I[1:]): m.quad(V((x1, y1, a)), V((x0, y0, a)), V((x0, y0, b)), V((x1, y1, b)), GRIS, TOLE)
    for k in range(9):
        z = za + .2 + (zb - za - .4) * k / 8
        for (x0, y0), (x1, y1) in zip(I, I[1:]):
            a, b = V((x0, y0, z)), V((x1, y1, z)); n = V((b.y - a.y, -(b.x - a.x), 0)).normalized() * -.12; w = V((0, 0, .035))
            m.quad(a + n - w, a + n + w, b + n + w, b + n - w, ZINC, GALVA); m.quad(a - w, a + n - w, b + n - w, b - w, ZINC, GALVA); m.quad(a + n + w, a + w, b + w, b + n + w, ZINC, GALVA)
    for sx in (-1, 1):
        q = [V((sx * 4.26, 3.98, Z0 + .1)), V((sx * 4.18, 4.02, Z0 + .1)), V((sx * 4.18, 4.02, Z1 + .22)), V((sx * 4.26, 4.10, Z1 + .22))]; m.quad(*(q if sx < 0 else reversed(q)), ANTH, TOLE)
        for k in range(9): z = -6.98 + k * 1.52; m.box((sx * 4.475, 5.45, z), (.05, .76, .07), SOMBRE, NOIR, Matrix.Rotation(sx * .285, 3, 'Z'))      # montants de la bande vitrée
        for a, b in ((-8.5, -7.2), (5.4, 6.6)):      # ouïes d'aération
            for k in range(6): y = 5.16 + k * .115; m.box((sx * (4.625 - k * .041), y, (a + b) / 2), (.05, .075, b - a), ANTH, TOLE, Matrix.Rotation(sx * -.45, 3, 'Z'))
        m.box((sx * 4.665, 4.88, -1.05), (.022, .05, 15.4), SOMBRE, NOIR)      # bourrelet du bas
        m.cyl((sx * 4.36, 5.92, Z0 + .3), (sx * 4.36, 5.92, Z1 - .1), .035, ANTH, TOLE, 6)      # gouttière
    # façades : tour plein, grande ouverture devant ; derrière, fermée avec une trappe et des ouïes
    F = tourne(profil(.30, False)); n = len(F); ou = [(3.95, 4.28)] + [(3.46 + .49 * math.cos(a / 8 * math.pi / 2), 5.32 + .48 * math.sin(a / 8 * math.pi / 2)) for a in range(9)] + [(0, 5.80)]
    def sur(P, k):      # k-ième point à égale distance le long d'une ligne
        L = [0.0]; [L.append(L[-1] + math.dist(a, b)) for a, b in zip(P, P[1:])]; t = k * L[-1]
        for i in range(len(P) - 1):
            if t <= L[i + 1] + 1e-9: f = (t - L[i]) / max(1e-9, L[i + 1] - L[i]); return (P[i][0] + (P[i + 1][0] - P[i][0]) * f, P[i][1] + (P[i + 1][1] - P[i][1]) * f)
        return P[-1]
    D = profil(.30, False); O = [sur(ou, i / 40) for i in range(41)]; D = [sur(D, i / 40) for i in range(41)]; zf = Z1 + .30
    for i in range(len(D) - 1):
        for sx in (-1, 1):
            q = [V((sx * D[i][0], D[i][1], zf)), V((sx * D[i + 1][0], D[i + 1][1], zf)), V((sx * O[i + 1][0], O[i + 1][1], zf)), V((sx * O[i][0], O[i][1], zf))]; m.quad(*(q if sx > 0 else reversed(q)), BL, TEINTE)
            a, b = [V((sx * O[j][0], O[j][1], zf)) for j in (i, i + 1)]; w = V((0, 0, -.26)); q = [a, b, b + w, a + w]; m.quad(*(q if sx > 0 else reversed(q)), ANTH, TOLE)
    zb = Z0 - .15
    for i in range(1, n - 1): m.tri(V((F[0][0], F[0][1], zb)), V((F[i][0], F[i][1], zb)), V((F[i + 1][0], F[i + 1][1], zb)), BL, TEINTE)
    m.box((-2.2, 4.98, zb - .01), (1.0, 1.55, .035), ANTH, TOLE, bev=.012); m.box((-1.80, 4.95, zb - .035), (.04, .20, .03), ZINC, GALVA)
    for k in range(9): m.box((1.6, 4.55 + k * .12, zb - .012), (2.0, .075, .04), ANTH, TOLE, Matrix.Rotation(.5, 3, 'X'))
    for z, sg in ((zf, 1), (zb, -1)): m.box((0, 6.30, z + sg * .008), (6.3, .56, .016), SOMBRE, NOIR); [m.box((0, 6.30 + q * .285, z + sg * .012), (6.34, .025, .03), ZINC, GALVA) for q in (-1, 1)]      # bandeau du nom
    for z in (-6.25, -3.55): m.box((0, 4.06, z), (8.3, .05, 2.55), ZINC if z < -5 else GRIS, GALVA)      # plancher technique à l'arrière
    for k in range(8): m.box((0, 4.02, -7.4 + k * .72), (8.3, .05, .05), ANTH, TOLE)
    m.box((2.6, 4.02, -6.3), (.95, .03, .95), ANTH, TOLE, bev=.01)
    neige_toit(m, lit(profil()), Z0 + .0, Z1 + .20, 3.62)
    mecanique(m, True); pied(m, 3.5, False); pied(m, -5.5, True); echelle(m); return m
def echelle(m):
    """échelle de service derrière le pied du fond ; elle commence à 2,7 m : on passe dessous"""
    for x in (-.24, .24): m.cyl((x, 2.7, -6.42), (x, 4.1, -6.42), .024, ZINC, GALVA, 6)
    for k in range(5): m.cyl((-.24, 2.85 + k * .28, -6.42), (.24, 2.85 + k * .28, -6.42), .015, ZINC, GALVA, 5)
    for y in (2.95, 3.9): [m.cyl((x, y, -6.42), (x, y, -6.10), .016, ZINC, GALVA, 5) for x in (-.24, .24)]

# ------------------------------------------------------------------ gare à pinces fixes : la grande roue à l'air libre, sous un auvent de charpente
TOIT = [(4.64, 4.96), (4.15, 6.17), (2.43, 7.19), (0, 7.19)]
def auvent():
    m = G(); T = tourne(TOIT); B = tourne([(4.52, 4.93), (4.05, 6.09), (2.39, 7.07), (0, 7.07)]); za, zb = -9.1, 7.1; n = 6
    for k in range(n):
        a, b = za + (zb - za) * k / n, za + (zb - za) * (k + 1) / n
        for i in range(len(T) - 1):
            p, q = T[i], T[i + 1]; m.quad(V((*p, a)), V((*q, a)), V((*q, b)), V((*p, b)), BL, TEINTE); p, q = B[i], B[i + 1]; m.quad(V((*q, a)), V((*p, a)), V((*p, b)), V((*q, b)), SAPIN, POUTRE)
    for z, sg in ((za, -1), (zb, 1)):      # planche de rive
        for i in range(len(T) - 1):
            p, q, r, s = V((*T[i], z)), V((*T[i + 1], z)), V((*B[i + 1], z)), V((*B[i], z)); m.quad(*((p, q, r, s) if sg > 0 else (s, r, q, p)), SAPIN2, POUTRE)
            t = V((T[i + 1][0] - T[i][0], T[i + 1][1] - T[i][1], 0)); m.box((p + q + r + s) / 4 + V((0, -.05, -sg * .03)), (t.length, .26, .05), SAPIN2, POUTRE, Matrix.Rotation(math.atan2(t.y, t.x), 3, 'Z'))
    for sx in (-1, 1): m.box((sx * 4.58, 4.93, -1), (.10, .05, 16.2), ANTH, TOLE)
    for z in (-8.7, -5.5, -2.3, .7, 3.5, 6.7):      # fermes de bois : arbalétriers, entrait, potelets
        for i in range(len(B) - 1):
            p, q = V((*B[i], z)), V((*B[i + 1], z)); t = q - p; u = V((-t.y, t.x, 0)).normalized(); u = -u if u.y > 0 else u; m.box((p + q) / 2 + u * .11, (t.length + .05, .22, .14), SAPIN2, POUTRE, Matrix.Rotation(math.atan2(t.y, t.x), 3, 'Z'))
        m.box((0, 6.30, z), (7.3, .22, .16), SAPIN2, POUTRE)
        for sx in (-1, 1): m.box((sx * 1.9, 6.62, z), (.14, .55, .13), SAPIN2, POUTRE); m.box((sx * 3.92, 5.45, z), (.13, 1.5, .13), SAPIN2, POUTRE); m.box((sx * 3.86, 6.08, z), (.22, .20, .18), FONTE, TOLE)
    for x, y in ((4.22, 5.25), (3.2, 6.45), (1.2, 6.92)):      # pannes
        for sx in (-1, 1): m.box((sx * x, y, -1), (.11, .16, 15.9), SAPIN2, POUTRE)
    for sx in (-1, 1): m.box((sx * 3.98, 4.74, -1), (.10, .34, 15.6), SAPIN2, POUTRE)
    # pignons bardés, au-dessus du passage
    for z, sg in ((6.95, 1), (-8.95, -1)):
        P = [(3.95, 5.82), (4.12, 6.08), (2.41, 7.09), (-2.41, 7.09), (-4.12, 6.08), (-3.95, 5.82)]
        for i in range(1, 5):
            a, b, c = [V((*P[j], z)) for j in (0, i, i + 1)]; m.tri(*((a, b, c) if sg > 0 else (a, c, b)), SAPIN, BOIS); a, b, c = [q - V((0, 0, sg * .05)) for q in (a, b, c)]; m.tri(*((a, c, b) if sg > 0 else (a, b, c)), SAPIN2, BOIS)
        x = -3.75
        while x < 3.8: h = min(7.05, 6.08 + max(0.0, 4.12 - abs(x)) * .59); m.box((x, (5.82 + h) / 2, z + sg * .010), (.045, h - 5.82, .022), SAPIN, BOIS); x += .30
        m.box((0, 5.80, z), (7.95, .16, .14), SAPIN2, POUTRE); m.box((0, 6.34, z + sg * .045), (6.0, .60, .05), SOMBRE, NOIR, bev=.012); [m.box((0, 6.34 + q * .305, z + sg * .06), (6.04, .025, .04), ZINC, GALVA) for q in (-1, 1)]
    # portique d'acier : traverse sur chaque pied et jambes de force
    for z in (3.5, -5.5):
        m.box((0, 5.62, z), (4.6, .34, .40), GRIS, TOLE, bev=.02)
        for sx in (-1, 1): m.cyl((sx * .30, 4.15, z), (sx * 2.0, 5.50, z), .085, GRIS, TOLE, 8); m.box((sx * 3.1, 5.80, z), (1.9, .22, .24), GRIS, TOLE)
    neige_toit(m, lit([(a, b) for a, b in TOIT]), za - .03, zb + .04, 3.84, nz=30, ep=.12, onde=.55); mecanique(m, False); pied(m, 3.5, False); pied(m, -5.5, False); echelle(m); return m

# ------------------------------------------------------------------ au sol : poste de conduite, portillons, barrières (volumes durs de Station._hard)
def poste(m, bas):
    hx, hz, z = 1.25, 1.50, -2.2; m.pose(Matrix.Translation((0, 0, z))); ma, c = (BOIS, SAPIN) if bas else (BOIS, SAPIN2)
    m.box((0, -.15, 0), (2.52, 1.2, 3.02), CIMENT, BETON, bev=.02); fen = "vitre" if bas else "volet"; y0, y1 = .45, 2.72
    mur(m, (-hx, 0, hz), (1, 0, 0), 2 * hx, y0, y1, [(.20, 2.30, 1.28, 2.36, "vitre")], c, ma, .28); mur(m, (hx, 0, -hz), (-1, 0, 0), 2 * hx, y0, y1, [(.55, 1.95, 1.40, 2.30, fen)], c, ma, .28)
    mur(m, (hx, 0, hz), (0, 0, -1), 2 * hz, y0, y1, [(.20, 1.55, 1.28, 2.36, "vitre"), (1.92, 2.78, .47, 2.42, "porte")], c, ma, .28); mur(m, (-hx, 0, -hz), (0, 0, 1), 2 * hz, y0, y1, [(1.25, 2.80, 1.28, 2.36, "vitre")], c, ma, .28)
    coins(m, hx, hz, y0, y1, ANTH, TOLE); m.box((0, 2.80, 0), (2.49, .16, 3.12), ANTH, TOLE); m.box((0, 2.92, 0), (2.49, .10, 3.20), ZINC, GALVA, bev=.02)      # pas de débord sur les côtés : les sièges à six passent à 1,255 m de l'axe
    m.box((hx + .02, .36, -.85), (.10, .06, .95), ZINC, GRILLE); m.box((hx + .06, 2.60, -.85), (.07, .10, .16), (1, .9, .7), LUMIERE); m.box((-.75, 2.58, hz + .05), (.24, .14, .09), SOMBRE, NOIR)      # seuil, lampe, haut-parleur
    m.pose(None); panneau(m, (-.95, .92, -.665), .42, .56, Matrix.Identity(3), "texte"); congere(m, 1.27, 1.52, (0, .22, z), .22, .55, 2 if bas else 7)
def barriere(m, x, a, b, h, ouvert, g):
    """main courante en tube, deux lisses, filet"""
    for z in [a + (b - a) * k / 3 for k in range(4)]: m.cyl((x, -.4, z), (x, h, z), .028, ZINC, GALVA, 7); m.box((x, .27, z), (.14, .02, .14), ZINC, GALVA)
    for y in (h, h * .55): m.cyl((x, y, a - .06), (x, y, b + .06), .026, ZINC, GALVA, 7)
    filet(m, (x, .15, a), (x, .15, b), h - .2)
    for k in range(6): z = a + (b - a) * (k + .5) / 6; m.box((x, h + .032, z), (.05, .022 + .01 * bruit(z, g), (b - a) / 6 * (.80 + .15 * bruit(z * 3, 1))), BLANC, NEIGE, bev=.008)
def sol(bas):
    m = G(); poste(m, bas); matelas(m, 3.5)
    for z in (3.5, -5.5): congere(m, .58, .68, (0, .22, z), .16, .45, z)
    if bas:
        panneau(m, (0, 2.62, 4.02), .60, .62, Matrix.Identity(3), "siege"); feu(m, (.55, 2.62, 3.98)); m.box((.42, 2.62, 3.92), (.3, .05, .05), ZINC, GALVA)
    else: panneau(m, (0, 2.62, 4.02), .56, .60, Matrix.Identity(3), "siege")      # rappel de lever le garde-corps
    return m

# barrières et portillons à part, chacun autour de sa propre origine : Station._cotes les pose sur la neige et les incline avec elle (dans la gare d'un seul bloc, une sur deux flottait)
def a_part(m, o):
    m.p = [(a - V(o), b - V(o), c - V(o), col, ma) for a, b, c, col, ma in m.p]; return m
def cote():
    m = G(); barriere(m, 7.0, 3.0, 8.5, .97, True, 7.0); return a_part(m, (7.0, 0, 5.75))
def seuil(bas):
    m = G()
    if bas:      # portillons à main libre : bornes, lecteurs, bras
        for k in range(5):
            x = -4.56 - k * .60; m.box((x, .60, 5.6), (.13, 1.06, .20), CLAIR, TOLE, bev=.03); m.box((x, .10, 5.6), (.20, .10, .24), ANTH, TOLE); m.box((x, 1.09, 5.6), (.14, .10, .21), SOMBRE, NOIR, bev=.02); m.cyl((x, 1.00, 5.70), (x, 1.00, 5.712), .020, (.06, .85, .22), LUMIERE, 10); m.box((x, .82, 5.702), (.09, .13, .010), SOMBRE, VITRE)
            if k < 4:
                for y in (.72, .92): m.cyl((x - .07, y, 5.6), (x - .50, y, 5.6), .018, ZINC, GALVA, 6)
                m.cyl((x - .50, .72, 5.6), (x - .50, .92, 5.6), .018, ZINC, GALVA, 6)
    else:      # en haut : barrière qui ferme le côté, rappel de lever le garde-corps
        for x in (-4.55, -5.75, -6.95): m.cyl((x, -.4, 5.6), (x, 1.10, 5.6), .030, ZINC, GALVA, 7)
        for y in (1.10, .62): m.cyl((-4.5, y, 5.6), (-7.0, y, 5.6), .026, ZINC, GALVA, 7)
        filet(m, (-7.0, .15, 5.6), (-4.5, .15, 5.6), .95); panneau(m, (-5.75, .85, 5.64), .56, .42, Matrix.Identity(3), "texte")
    return a_part(m, (-5.75, 0, 5.6))
def cote_l():
    m = G(); m.cyl((0, .97, -2.8), (0, .97, 2.8), .035, ZINC, 0, 4); [m.cyl((0, -.3, z), (0, .97, z), .035, ZINC, 0, 4) for z in (-2.75, 0, 2.75)]; return m
def cote_o():
    m = G(); [m.box((0, y, 0), (.045, .045, 5.6), GRIS, 0) for y in (.53, .97)]; [m.box((0, .3, z), (.045, 1.3, .045), GRIS, 0) for z in (-2.75, -.92, .92, 2.75)]; return m
def seuil_l(bas):
    m = G()
    if bas: [m.box((1.19 - k * .60, .56, 0), (.14, 1.16, .20), CLAIR, 0) for k in range(5)]
    else: m.cyl((1.25, 1.1, 0), (-1.25, 1.1, 0), .035, ZINC, 0, 4); [m.cyl((x, -.3, 0), (x, 1.1, 0), .035, ZINC, 0, 4) for x in (1.2, -1.2)]
    return m
def seuil_o(bas):
    m = G()
    if bas: [m.box((1.19 - k * .60, .56, 0), (.10, 1.10, .16), GRIS, 0) for k in range(5)]
    else: [m.box((0, y, 0), (2.5, .045, .045), GRIS, 0) for y in (.62, 1.10)]; [m.box((x, .3, 0), (.045, 1.5, .045), GRIS, 0) for x in (1.2, 0, -1.2)]
    return m

# ------------------------------------------------------------------ cabane du personnel (volume dur : 3,1 x 3,5 m, toit à 3,51 m)
def cabane(module):
    m = G(); hx, hz = 1.50, 1.70; c, ma = ((SAPIN, BOIS) if not module else (CLAIR, TOLE)); la = .29 if not module else .0; y0, y1 = .42, 2.96
    m.box((0, -.1, 0), (3.08, 1.12, 3.48), CIMENT, BETON, bev=.02)
    mur(m, (-hx, 0, hz), (1, 0, 0), 2 * hx, y0, y1, [(.35, 1.65, 1.25, 2.30, "vitre"), (1.95, 2.80, .46, 2.42, "porte")], c, ma, la); mur(m, (hx, 0, -hz), (-1, 0, 0), 2 * hx, y0, y1, [(.9, 2.1, 1.45, 2.25, "volet")], c, ma, la)
    mur(m, (hx, 0, hz), (0, 0, -1), 2 * hz, y0, y1, [(.55, 2.05, 1.25, 2.30, "vitre")], c, ma, la); mur(m, (-hx, 0, -hz), (0, 0, 1), 2 * hz, y0, y1, [(1.35, 2.85, 1.25, 2.30, "vitre")], c, ma, la)
    coins(m, hx, hz, y0, y1, SAPIN2 if not module else ANTH, BOIS if not module else TOLE)
    if module:      # bas de paroi en bois, joints de panneaux
        for s, ax in ((1, 0), (-1, 0), (1, 1), (-1, 1)): m.box((0, .62, s * (hz + .012)) if ax else (s * (hx + .012), .62, 0), (2.8, .40, .03) if ax else (.03, .40, 3.2), SAPIN, POUTRE)
    R = Matrix.Rotation(.08, 3, 'X'); o = V((0, 3.10, .2)); P = lambda x, y, z: o + R @ V((x, y, z))
    m.box(P(0, 0, 0), (3.80, .05, 4.40), SAPIN, POUTRE, R); m.box(P(0, .07, 0), (3.84, .09, 4.44), ANTH, TOLE, R)      # sous-face, bac acier
    for k in range(7): m.box(P(-1.65 + k * .55, -.08, 0), (.09, .13, 4.30), SAPIN2, POUTRE, R)      # chevrons
    for z in (-2.21, 2.21): m.box(P(0, -.01, z), (3.86, .20, .035), SAPIN2, POUTRE, R)
    for x in (-1, 1): m.box(P(x * 1.92, -.01, 0), (.035, .20, 4.44), SAPIN2, POUTRE, R)
    n = 12; K = []
    for j in range(n + 1):
        L = []
        for i in range(n + 1):
            u, v = i / n * 2 - 1, j / n * 2 - 1; f = min(1.0, (1 - abs(u)) * 6, (1 - abs(v)) * 7); e = .30 * math.sqrt(max(0.0, 1 - (1 - f) ** 2)) * (1 + .12 * bruit(u * 4, v * 4, 4)); L.append(P(u * (1.93 + .05 * bruit(v * 5, u, 2)), .11 + e, v * (2.24 + .06 * bruit(u * 5, v, 6))))
        K.append(L)
    for A, B in zip(K, K[1:]):
        for i in range(n): m.quad(A[i], B[i], B[i + 1], A[i + 1], BLANC, NEIGE)
    r = random.Random(8)      # stalactites au bord bas
    for k in range(13): x = -1.8 + k * .30 + r.uniform(-.09, .09); h = r.uniform(.05, .26); q = P(x, -.10, 2.23); m.cyl(q, q - V((0, h, 0)), .016, (.62, .74, .84), VITRE, 5, .002, False)
    m.cyl((-1.60, 2.2, -1.25), (-1.60, 3.95, -1.25), .062, ZINC, GALVA, 10); m.cyl((-1.60, 2.25, -1.25), (-1.45, 2.25, -1.25), .062, ZINC, GALVA, 8); m.cyl((-1.60, 3.95, -1.25), (-1.60, 4.02, -1.25), .12, ANTH, TOLE, 10, .03)      # conduit du poêle, contre le mur
    m.cyl((1.56, 2.3, -1.45), (1.56, 4.5, -1.45), .016, ZINC, GALVA, 5); [m.cyl((1.38, 4.2 + k * .12, -1.45), (1.74, 4.2 + k * .12, -1.45), .008, ZINC, GALVA, 4) for k in range(3)]      # antenne radio
    m.box((.60, 2.62, 1.78), (.10, .14, .12), (1, .9, .7), LUMIERE); m.box((.875, .40, 1.86), (1.0, .06, .34), ZINC, GRILLE)      # lampe, marche
    q = Matrix.Rotation(.10, 3, 'Z'); m.cyl((-.55, .42, 1.84), (-.42, 1.45, 1.76), .015, SAPIN, POUTRE, 6); m.box((-.57, .30, 1.86), (.30, .34, .03), ROUGE, TOLE, q)      # pelle à neige
    panneau(m, (-1.30, 1.75, 1.73), .24, .34, Matrix.Identity(3), "texte"); congere(m, 1.54, 1.74, (0, .16, 0), .26, .7, 3); return m

# ------------------------------------------------------------------ bouts de téléski : origine au milieu de la poulie, mât en z = -2,1 (Station.MAT)
def teleski(moteur):
    m = G(); R = 1.09; m.tour((0, 0, 0), [(R - .07, .075), (R, .075), (R, .04), (R - .065, .015), (R - .065, -.015), (R, -.04), (R, -.075), (R - .16, -.075), (R - .19, 0), (R - .16, .06), (R - .07, .075)], FONTE, TOLE, 36)
    for k in range(6): a = k / 6 * math.tau; q = Matrix.Rotation(-a, 3, 'Y'); c = V((math.cos(a), 0, math.sin(a))); m.box(c * .55, (.78, .07, .10), CLAIR, TOLE, q); m.box(c * .42 + V((0, .06, 0)), (.50, .07, .02), CLAIR, TOLE, q)
    m.tour((0, 0, 0), [(0, .15), (.20, .15), (.23, .11), (.23, -.10), (.15, -.15), (0, -.15)], GRIS, TOLE, 16); m.boulons([(math.cos(k / 6 * math.tau) * .16, .15, math.sin(k / 6 * math.tau) * .16) for k in range(6)], (0, 1, 0), .02); m.cyl((0, .1, 0), (0, .42, 0), .085, FONTE, TOLE, 12)
    for x in (-.15, .15): m.box((x, .55, -.80), (.05, .30, 3.1), BL, TEINTE)      # potence : deux flancs, semelles
    for y in (.40, .70): m.box((0, y, -.80), (.40, .028, 3.1), BL, TEINTE)
    for z in (.45, -.35, -1.15, -1.95): m.box((0, .55, z), (.26, .28, .025), GRIS, TOLE)
    m.box((0, .745, -.80), (.38, .07, 3.0), BLANC, NEIGE, bev=.03)
    for x in (-.17, .17): m.box((x, -.12, -1.55), (.03, .20, 1.35), GRIS, TOLE, Matrix.Rotation(-.86, 3, 'X'))      # jambe de force
    m.box((0, .33, -2.1), (.86, .05, .86), ZINC, GALVA); m.box((0, -.62, -2.1), (.86, .06, .86), ZINC, GALVA); m.boulons([(x, .355, -2.1 + z) for x in (-.36, .36) for z in (-.36, .36)], (0, 1, 0), .028); m.boulons([(x, -.65, -2.1 + z) for x in (-.36, .36) for z in (-.36, .36)], (0, -1, 0), .028)
    if moteur:      # moteur sous capot, ouïes, câble électrique, coffret, petite passerelle
        m.box((0, 1.10, -1.75), (.95, .72, 1.55), BL, TEINTE, bev=.06); m.box((0, .76, -1.75), (1.02, .05, 1.62), ANTH, TOLE)
        for sx in (-1, 1):
            for k in range(7): m.box((sx * .478, .90 + k * .06, -1.95), (.03, .035, .85), ANTH, TOLE, Matrix.Rotation(sx * -.5, 3, 'Z'))
            m.box((sx * .482, 1.12, -1.20), (.02, .12, .05), ZINC, GALVA)
        K = [[V((u * (.50 + .02 * bruit(v * 3, u)), 1.455 + .11 * math.sqrt(max(0, 1 - (1 - min(1, (1 - abs(u)) * 3, (1 - abs(v)) * 4)) ** 2)), -1.75 + v * .80)) for u in [i / 4 - 1 for i in range(9)]] for v in [j / 4 - 1 for j in range(9)]]
        for A, B in zip(K, K[1:]):
            for i in range(8): m.quad(A[i], B[i], B[i + 1], A[i + 1], BLANC, NEIGE)
        m.cyl((0, .42, 0), (0, .80, 0), .20, ANTH, TOLE, 14); m.cyl((0, .62, -.1), (0, .62, -1.0), .07, FONTE, TOLE, 10)
        m.box((0, -.95, -1.60), (.42, .58, .18), GRIS, TOLE, bev=.02); m.box((.12, -.95, -1.50), (.03, .10, .02), SOMBRE, NOIR); m.tube([(-.12, -.66, -1.60), (-.14, -.2, -1.66), (-.24, .3, -1.72), (-.24, .8, -1.80)], .018, GOMME, NOIR, 5)
        m.box((.80, .74, -2.1), (.62, .04, 1.3), ZINC, GRILLE); [m.cyl((1.09, .74, z), (1.09, 1.72, z), .018, ZINC, GALVA, 5) for z in (-2.72, -2.1, -1.48)]; [m.cyl((1.09, y, -2.74), (1.09, y, -1.46), .016, ZINC, GALVA, 5) for y in (1.25, 1.72)]
    else:      # tension : contrepoids de béton pendu derrière le mât, poulie de renvoi
        m.box((0, -.62, -2.86), (.66, 1.0, .46), CIMENT, BETON, bev=.03); m.cyl((0, -.12, -2.86), (0, .52, -2.86), .014, SOMBRE, NOIR, 5); m.box((0, -.10, -2.86), (.14, .05, .30), ZINC, GALVA); m.cyl((-.05, .50, -2.72), (.05, .50, -2.72), .16, FONTE, TOLE, 14); m.box((0, .60, -2.55), (.30, .18, .60), BL, TEINTE)
        for sx in (-1, 1): m.cyl((sx * .37, .2, -2.62), (sx * .37, -1.35, -2.62), .02, ZINC, GALVA, 6)
    feu(m, (0, .18, .72), True) if moteur else None
    for x in (-.20, .20): m.cyl((x, -.7, -2.56), (x, -1.15, -2.56), .018, ZINC, GALVA, 5)
    return m

# ------------------------------------------------------------------ de loin (et partout en Très légère) : couleurs de station.glb, sans matières
def loin(auv, bas):
    m = G(); K = (KEY, 0); A = [(4.26, 3.98), (4.66, 4.6), (4.66, 5.05), (4.38, 5.85), (4.02, 6.34), (3.1, 6.80), (0, 7.20)] if not auv else TOIT; T = tourne(A); z0, z1 = Z0 - .13, Z1 + .28
    for i in range(len(T) - 1):
        j = min(i, len(T) - 2 - i); p, q = T[i], T[i + 1]; c = KEY if auv or j > 2 else (ANTH if j < 2 else VERRE_L); a, b, d, e = V((*p, z0)), V((*q, z0)), V((*q, z1)), V((*p, z1)); m.quad(a, b, d, e, c, 0); f = V((0, -.10, 0)) if auv else V((0, -.02, 0)); m.quad(b + f, a + f, e + f, d + f, SAPIN2_L if auv else FONTE, 0)
    N = tourne([(3.66, 6.42), (3.60, 6.62), (3.1, 6.90), (2.4, 7.14), (0, 7.30)] if not auv else [(3.95, 6.22), (3.90, 6.38), (2.43, 7.29), (0, 7.30)])
    for (x0, y0), (x1, y1) in zip(N, N[1:]): m.quad(V((x0, y0, z0)), V((x1, y1, z0)), V((x1, y1, z1)), V((x0, y0, z1)), BLANC, 0)
    c = SAPIN_L if auv else KEY; F = [(4.0, 5.82)] + [p for p in A if p[1] > 5.82]; P = tourne(F)
    for z, s in ((z1, 1), (z0, -1)) if not auv else ((6.95, 1), (-8.95, -1)):
        Q = P if s > 0 or auv else tourne(A)
        for i in range(1, len(Q) - 1): t = [V((*Q[0], z)), V((*Q[i], z)), V((*Q[i + 1], z))]; m.tri(*(t if s > 0 else reversed(t)), c, 0); m.tri(*([q - V((0, 0, s * .06)) for q in (t if s < 0 else reversed(t))]), FONTE, 0)
        m.box((0, 6.32, z + s * .01), (6.2, .58, .03), SOMBRE, 0)
    if not auv: m.box((0, 4.05, -5.9), (8.3, .05, 6.0), GRIS, 0)
    m.tour((0, 5.24, 0), [(0, .09), (2.97, .09), (2.97, -.09), (0, -.09)], FONTE, 0, 16); m.box((0, 5.95, -1.0), (2.4, .36, 15.4), FONTE, 0)
    for z in (3.5, -5.5): m.box((0, 2.6, z), (.70, 6.0, .84), (.33, .35, .37) if z > 0 or auv else CIMENT, 0); m.box((0, 5.62 if auv else 6.1, z), (8.0, .28, .22), GRIS, 0)
    for sx in (-1, 1):
        m.box((sx * 2.9, 5.62, 3.4), (.16, .42, 6.6), GOMME, 0)
        if auv: m.box((sx * 3.98, 4.74, -1), (.10, .34, 15.6), SAPIN2_L, 0)
    c = SAPIN_L if bas else SAPIN2_L; m.box((0, 1.1, -2.2), (2.5, 3.24, 3.0), c, 0); m.box((0, 2.85, -2.2), (2.49, .26, 3.16), ANTH, 0); m.box((0, 1.82, -2.2), (2.53, 1.05, 2.4), VERRE_L, 0); m.box((0, 1.82, -2.2), (2.0, 1.05, 3.03), VERRE_L, 0); m.box((0, 1.2, 3.5), (1.14, 1.8, 1.34), BLEU, 0)
    return m
def ombre(auv):
    """ce qui projette l'ombre du grand modèle : la même enveloppe, 12 cm en retrait (sinon elle se ferait de l'ombre à elle-même), et les pieds"""
    m = G(); A = [(4.14, 4.05), (4.50, 4.40), (4.53, 5.0), (4.24, 5.80), (3.70, 6.38), (3.0, 6.70), (2.0, 6.96), (0, 7.06)] if not auv else [(4.40, 4.98), (3.98, 6.05), (2.38, 7.03), (0, 7.03)]; T = tourne(A); z0, z1 = (Z0 - .03, Z1 + .18) if not auv else (-9.0, 7.0)
    for p, q in zip(T, T[1:]): a, b, d, e = V((*p, z0)), V((*q, z0)), V((*q, z1)), V((*p, z1)); m.quad(a, b, d, e, GRIS, 0); m.quad(b, a, e, d, GRIS, 0)
    for z, s in ((z1, 1), (z0, -1)):
        P = T if s < 0 and not auv else tourne([(3.9, 5.84)] + [p for p in A if p[1] > 5.85])
        for i in range(1, len(P) - 1): a = [V((*P[j], z)) for j in (0, i, i + 1)]; m.tri(*a, GRIS, 0); m.tri(*reversed(a), GRIS, 0)
    for z in (3.5, -5.5): m.box((0, 2.4, z), (.56, 5.6, .70), GRIS, 0)
    m.tour((0, 5.24, 0), [(2.74, .06), (2.90, .06), (2.90, -.06), (2.74, -.06), (2.74, .06)], GRIS, 0, 16); m.box((0, 5.95, -1.0), (2.2, .3, 15.2), GRIS, 0)
    if auv: [m.box((sx * 3.98, 4.74, -1), (.06, .28, 15.5), GRIS, 0) for sx in (-1, 1)]
    return m
def ombre_sol(bas):
    m = G(); m.box((0, 1.2, -2.2), (2.38, 3.3, 2.88), GRIS, 0); m.box((0, 2.88, -2.2), (2.43, .14, 3.08), GRIS, 0); m.box((0, 1.0, 3.5), (1.06, 2.0, 1.26), GRIS, 0)
    return m
def cabane_l(module):
    m = G(); m.box((0, 1.35, 0), (3.02, 3.4, 3.42), SAPIN_L if not module else CLAIR_L, 0); m.box((0, -.1, 0), (3.08, 1.1, 3.48), CIMENT, 0)
    m.box((-.5, 1.77, 0), (1.3, 1.05, 3.46), VERRE_L, 0); m.box((0, 1.77, .4), (3.06, 1.05, 1.5), VERRE_L, 0); m.box((.875, 1.44, 1.70), (.86, 1.96, .06), SAPIN2_L, 0)
    R = Matrix.Rotation(.08, 3, 'X'); o = V((0, 3.10, .2)); m.box(o, (3.86, .20, 4.44), SAPIN2_L, 0, R); m.box(o + R @ V((0, .25, 0)), (3.84, .32, 4.42), BLANC, 0, R, bev=.10); m.cyl((-1.60, 2.2, -1.25), (-1.60, 4.0, -1.25), .062, ZINC, 0, 5); return m
def matelas_fut():
    """housses autour d'un pylône ou d'un mât (un seul modèle, de près et de loin, avec objet.gdshader)"""
    m = G()
    for a, b in ((-.3, 1.05), (1.09, 2.12)): m.tour((0, 0, 0), [(.66, b), (.79, b - .06), (.79, a + .06), (.72, a)], KEY, 0, 9)
    for y in (.55, 1.62): m.tour((0, 0, 0), [(.797, y + .03), (.797, y - .03)], SOMBRE, 0, 9)
    m.tour((0, 0, 0), [(.36, 2.20), (.72, 2.12)], BLANC, 0, 9); return m
def teleski_l(moteur):
    m = G(); m.tour((0, 0, 0), [(1.02, .07), (1.09, .07), (1.09, -.07), (.92, -.07), (1.02, .07)], FONTE, 0, 18); [m.box((0, 0, 0), (1.95, .07, .12), GRIS, 0, Matrix.Rotation(k * math.pi / 3, 3, 'Y')) for k in range(3)]; m.cyl((0, -.15, 0), (0, .45, 0), .19, GRIS, 0, 8)
    m.box((0, .55, -.80), (.36, .32, 3.1), KEY, 0); m.box((0, .745, -.80), (.36, .07, 3.0), BLANC, 0); m.box((0, -.12, -1.55), (.34, .18, 1.35), GRIS, 0, Matrix.Rotation(-.86, 3, 'X'))
    if moteur: m.box((0, 1.10, -1.75), (.95, .72, 1.55), KEY, 0); m.box((0, 1.51, -1.75), (.98, .11, 1.58), BLANC, 0); m.box((0, 1.08, -1.95), (.97, .42, .85), ANTH, 0); m.box((0, -.95, -1.60), (.42, .58, .18), GRIS, 0)
    else: m.box((0, -.62, -2.86), (.66, 1.0, .46), CIMENT, 0); m.cyl((0, -.12, -2.86), (0, .52, -2.86), .02, SOMBRE, 0, 4)
    return m
capot_ = capot(); auvent_ = auvent(); ref = [t for t in capot_.p if t[4] in (TEINTE, TOLE)]
capot_.fini("Capot"); auvent_.fini("Auvent"); sol(True).fini("SolBas", occ=ref); sol(False).fini("SolHaut", occ=ref)
cote().fini("Barriere"); seuil(True).fini("SeuilBas"); seuil(False).fini("SeuilHaut")
cote_l().fini("Barriere_l", True); cote_o().fini("Barriere_o", True)
for b in (False, True): n = "SeuilBas" if b else "SeuilHaut"; seuil_l(b).fini(n + "_l", True); seuil_o(b).fini(n + "_o", True)
cabane(False).fini("Cabane0"); cabane(True).fini("Cabane1"); teleski(True).fini("TKBas"); teleski(False).fini("TKHaut")
for a in (0, 1):
    for b in (0, 1): loin(a, b).fini("Gare%d%d_l" % (a, b), True)
ombre(0).fini("Capot_o", True); ombre(1).fini("Auvent_o", True); ombre_sol(True).fini("SolBas_o", True); ombre_sol(False).fini("SolHaut_o", True)
for k in (0, 1): cabane_l(k).fini("Cabane%d_l" % k, True)
matelas_fut().fini("Matelas", True); teleski_l(True).fini("TKBas_l", True); teleski_l(False).fini("TKHaut_l", True)
bpy.ops.object.select_all(action='SELECT')
bpy.ops.export_scene.gltf(filepath=sys.argv[-1], export_format='GLB', use_selection=True, export_yup=True, export_vertex_color='ACTIVE', export_animations=False)
