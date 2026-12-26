"""Vie des villages, de près : ce qui se trouve au pied des murs, sur les toits et les balcons, plus les entrées, devantures et voitures. Usage : python (avec bpy) make_decor.py models/decor.glb
Même repère, mêmes outils et mêmes matières que les gares (make_gares.py, lu ici jusqu'à son premier trait) : X à droite, Y en haut, Z vers l'extérieur ; z = 0 : la face du mur, y = 0 : la neige.
Posés par tools/place_decor.gd -> data/decor.bin ; dessinés par scripts/decor.gd ; volumes durs dans Decor.DUR : ce qui se touche doit rester dedans. « _l » : modèle simple pour le loin (objet.gdshader)."""
import os; exec(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "make_gares.py")).read().split("# -----")[0])
LAQUE = 12      # peinture unie, sans les panneaux des gares ; couleur KEY : la teinte de l'exemplaire
CUIR, OCRE, VERTS, CREME, BRAISE = (.10, .055, .03), (.40, .22, .07), (.035, .10, .06), (.62, .56, .45), (1.0, .62, .25)
TEXT = [(.40, .055, .05), (.055, .12, .27), (.48, .27, .07), (.06, .16, .14), (.55, .54, .50), (.09, .095, .11)]
VITRINE = 13      # ce qui est derrière la vitre d'une devanture
def pas(a, b, n, rond, fin):
    """découpe de a à b : serrée dans l'arrondi des bords, large au milieu"""
    rond = min(rond, (b - a) * .45); B = [0, .12, .45, 1.0] if fin else [0, .3, 1.0]; g = [a + rond * q for q in B]; d = [b - rond * q for q in B][::-1]; k = max(1, n - 2); return g + [g[-1] + (d[0] - g[-1]) * i / k for i in range(1, k)] + d
def coussin(m, x0, x1, z0, z1, y, e, n=5, k=4, g=0.0, rond=.10, pente=0.0, fond=None):
    """neige posée sur un dessus : bombée, irrégulière, au bord rond ; pente : montée vers le mur ; fond(x, z) : hauteur de ce qu'il y a dessous"""
    X = pas(x0, x1, n, rond, x1 - x0 > .6); Z = pas(z0, z1, k, rond, z1 - z0 > .6); P = []
    for z in Z:
        L = []
        for x in X:
            u, v = (x - x0) / (x1 - x0), (z - z0) / (z1 - z0); f = min(1.0, min(x - x0, x1 - x, z - z0, z1 - z) / min(rond, (x1 - x0) * .45, (z1 - z0) * .45)); f = 1 - (1 - f) * (1 - f); b = bruit(x * 2.6 + g * 3, z * 2.6 + g, g)
            h = e * math.sqrt(max(0.0, f)) * (.80 + .20 * math.sin(math.pi * u) * math.sin(math.pi * v)) * (1 + .20 * b); q = .02 + .02 * b
            L.append(V((x + (-q if u < 1e-6 else q if u > 1 - 1e-6 else 0), (fond(x, z) if fond else y + pente * (1 - v)) + h, z + (-q if v < 1e-6 else q if v > 1 - 1e-6 else 0))))
        P.append(L)
    for A, B in zip(P, P[1:]):
        for i in range(len(X) - 1): m.quad(A[i], B[i], B[i + 1], A[i + 1], BLANC, NEIGE)
    return m
def lisse_neige(s, nom, **o):
    """fini(), puis plus aucune arête vive dans la neige : elle est ronde, jamais à facettes"""
    G.fini0(s, nom, **o)
    if o.get("loin"): return s
    me = bpy.data.objects[nom].data; uv = me.uv_layers[0].data; ng = [int(uv[p.loop_start].uv[0] * 16) == NEIGE for p in me.polygons]; bon = {}
    for p in me.polygons:
        for e in p.edge_keys: bon[e] = bon.get(e, True) and ng[p.index]
    for e in me.edges:
        if bon.get(e.key): e.use_edge_sharp = False
    return s
G.fini0 = G.fini; G.fini = lisse_neige
def voile(m, a, b, c, d, col, dos=None, e=.005):
    """tissu vu des deux côtés : deux peaux à un cheveu l'une de l'autre (sur les mêmes points, la soudure en supprimerait une)"""
    n = (V(c) - V(a)).cross(V(d) - V(b)).normalized() * e; m.quad(a + n, b + n, c + n, d + n, col, TOILE); m.quad(a - n, d - n, c - n, b - n, dos or col, TOILE)
def petit_sapin(m, x, y0, z, H, R, g, lampes=False):
    """jeune épicéa : rameaux étroits qui retombent, en couronnes serrées et inégales, un peu de neige sur le dessus"""
    q0 = random.Random(g); m.cyl((x, y0 - .05, z), (x, y0 + H * .9, z), .018, CUIR, POUTRE, 5, .006); nc = 11
    for k in range(nc):
        u = k / nc; n = 9 if u < .5 else (7 if u < .8 else 5)
        for i in range(n):
            a = (i + .5 * (k % 2) + q0.uniform(-.3, .3)) / n * math.tau; l = R * (1 - u) ** .85 * q0.uniform(.72, 1.12) + .03; y = y0 + H * (.10 + .84 * u) + q0.uniform(-.02, .02); d = V((math.cos(a), 0, math.sin(a))); t = V((-d.z, 0, d.x)); w = l * .30 + .012
            A = V((x, y + l * .28, z)); M = V((x, y + l * .10, z)) + d * l * .55; E = V((x, y - l * .22, z)) + d * l; c = tuple(v * q0.uniform(.75, 1.25) for v in (.052, .088, .042)); f = tuple(v * .55 for v in c)
            for s in (-1, 1): B = M + t * s * w - V((0, .05 * l + .01, 0)); m.p_face([A, M, B][::-s], c, TOILE); m.p_face([M, E, B][::-s], c, TOILE); m.p_face([A - V((0, .02, 0)), B - V((0, .004, 0)), E - V((0, .004, 0))][::-s], f, TOILE)
            if q0.random() < .45: h = V((0, .012, 0)); m.p_face([M - t * w * .55 + h, A.lerp(M, .45) + h, M + t * w * .55 + h], BLANC, NEIGE); m.p_face([M + t * w * .55 + h, E.lerp(M, .25) + h, M - t * w * .55 + h], BLANC, NEIGE)
            if lampes and i % 3 == k % 3: m.box(E, (.022, .022, .022), (1, .8, .4), LUMIERE)
def ski(m, a, b, l, col, av):
    """ski de a (talon) à b (spatule), large de l ; av : vers où regarde la semelle"""
    a, b, av = V(a), V(b), V(av).normalized(); t = (b - a).normalized(); x = t.cross(av).normalized(); av = x.cross(t); q = []
    for s, w, h in ((0, .8, .02), (.12, 1.0, 0), (.5, .82, 0), (.86, 1.05, 0), (.95, .8, .025), (1.0, .25, .07)): c = a + (b - a) * s + av * h; q.append((c - x * l * w / 2, c + x * l * w / 2, c - x * l * w / 2 - av * .014, c + x * l * w / 2 - av * .014))
    for i, (p, r) in enumerate(zip(q, q[1:])):
        c = col if i != 2 else SOMBRE; m.quad(p[0], p[1], r[1], r[0], tuple(k * .55 for k in col), LAQUE); m.quad(p[2], r[2], r[3], p[3], c, LAQUE); m.quad(p[0], r[0], r[2], p[2], SOMBRE, TOLE); m.quad(p[1], p[3], r[3], r[1], SOMBRE, TOLE)
    c = a + (b - a) * .47 - av * .04; R = Matrix((x, t, av)).transposed(); m.box(c, (.07, .30, .05), SOMBRE, TOLE, R); m.box(c + t * .11 - av * .03, (.075, .06, .05), GRIS, TOLE, R)
def baton(m, a, b, col): a, b = V(a), V(b); m.cyl(a, b, .008, col, TOLE, 5, bouts=False); m.cyl(b - (b - a).normalized() * .12, b, .016, SOMBRE, NOIR, 5); t = (b - a).normalized(); m.cyl(a + t * .07, a + t * .08, .038, SOMBRE, NOIR, 7)
def planche_ski(m, a, b, l, col, av):
    a, b, av = V(a), V(b), V(av).normalized(); t = (b - a).normalized(); x = t.cross(av).normalized(); av = x.cross(t); P = []
    for s, w, h in ((0, .35, .05), (.04, .78, .02), (.14, 1.0, 0), (.5, .86, 0), (.86, 1.0, 0), (.96, .78, .02), (1.0, .35, .05)): c = a + (b - a) * s + av * h; P.append((c - x * l * w / 2, c + x * l * w / 2))
    for i, (p, r) in enumerate(zip(P, P[1:])): m.quad(p[0], p[1], r[1], r[0], tuple(k * .5 for k in col), LAQUE); d = av * -.014; m.quad(p[0] + d, r[0] + d, r[1] + d, p[1] + d, col if i % 2 else tuple(min(1, k * 1.5) for k in col), LAQUE)
    R = Matrix((x, t, av)).transposed()
    for s in (.33, .67): m.box(a + (b - a) * s - av * .05, (.12, .10, .08), SOMBRE, NOIR, R)
r = random.Random(4)
# ------------------------------------------------------------------ toits (y = 0 : dessus de la neige)
m = G(); PI = (.30, .285, .265)      # souche en pierre crépie, couronne, dalle sur quatre dés, mitron ; coiffée de neige (dure : 1,1 m de côté, jusqu'à 1,95 m)
m.box((0, .45, 0), (1.14, 2.1, 1.14), CREME, BETON, bev=.02, sans="yY"); m.box((0, 1.46, 0), (1.26, .12, 1.26), PI, BETON, bev=.02)
for x in (-1, 1):
    for z in (-1, 1): m.box((x * .44, 1.62, z * .44), (.20, .22, .20), PI, BETON)
m.box((0, 1.60, 0), (.86, .16, .86), SOMBRE, NOIR); m.box((0, 1.78, 0), (1.46, .10, 1.46), PI, BETON, bev=.02)
coussin(m, -.74, .74, -.74, .74, 1.82, .34, 6, 6, 1.3, .30)
for s in range(4): a = s * math.pi / 2; c, q = math.cos(a), math.sin(a); R = Matrix.Rotation(-a, 3, 'Y'); m.box(V((0, .34, 0)) + V((c, 0, q)) * .60, (.09, .16, 1.24), ZINC, GALVA, R)      # solin de zinc au ras de la neige
m.fini("Souche")
m = G()      # sorties d'air : deux tuyaux coiffés et un petit chapeau
for x, h, rr in ((-.28, .62, .075), (.22, .44, .055)): m.cyl((x, -.5, 0), (x, h, 0), rr, ZINC, GALVA, 9); m.tour((x, h, 0), [(.0, .15), (rr * 2.1, .06), (rr * 2.1, .035), (rr, .05)], ZINC, GALVA, 9); m.tour((x, h, 0), [(.0, .20), (rr * 1.2, .16), (rr * 2.0, .07)], BLANC, NEIGE, 9)
m.fini("Events")
m = G()      # caisson de ventilation des grands immeubles
m.box((0, .30, 0), (1.5, 1.3, 1.0), CLAIR, TOLE, bev=.03)
for q in range(6): m.box((0, .18 + q * .11, .515), (1.2, .025, .06), ANTH, TOLE, Matrix.Rotation(.6, 3, 'X'))
m.box((0, .45, .503), (1.24, .72, .004), SOMBRE, NOIR); m.tube([(.75, .55, 0), (1.05, .55, 0), (1.12, .48, 0), (1.12, -.3, 0)], .15, ZINC, GALVA, 9); coussin(m, -.78, .78, -.53, .53, .95, .24, 5, 4, 2.2, .22)
m.fini("Caisson")
m = G()      # antenne râteau et mât
m.cyl((0, -.6, 0), (0, 2.05, 0), .022, ZINC, GALVA, 6); m.cyl((-.62, 1.92, 0), (.62, 1.92, 0), .011, ZINC, GALVA, 5)
for q in range(9): x = -.58 + q * .145; l = .30 - q * .014; m.cyl((x, 1.92, -l), (x, 1.92, l), .006, ZINC, GALVA, 4)
for q in (-1, 1): m.cyl((-.62, 1.92, 0), (-.62, 1.92 + q * .22, 0), .006, ZINC, GALVA, 4)
m.cyl((0, 1.45, 0), (.0, 1.45, .42), .010, ZINC, GALVA, 5); m.tour((0, 1.45, .44), [(.0, .02), (.12, 0)], CLAIR, TOLE, 8)
m.fini("Antenne")


# ------------------------------------------------------------------ au pied des murs
m = G()      # skis et bâtons appuyés contre le mur (dur : 1,9 m sur 0,45)
for i in range(5):
    x = -.80 + i * .40 + r.uniform(-.05, .05); h = r.uniform(1.55, 1.85); c = TEXT[r.randrange(6)]; z = r.uniform(.34, .42); p = r.uniform(-.05, .05); ski(m, (x, -.06, z), (x + p, h, .07), .085, c, (0, 0, -1)); ski(m, (x + .10, -.06, z + .02), (x + .10 + p, h - .01, .09), .085, c, (0, 0, -1))
    if i % 2 == 0: baton(m, (x + .21, -.08, z), (x + .24, 1.15, .03), TEXT[(i + 1) % 6]); baton(m, (x + .24, -.08, z + .05), (x + .20, 1.13, .04), TEXT[(i + 1) % 6])
planche_ski(m, (.98, -.05, .40), (1.0, 1.50, .08), .27, TEXT[2], (0, 0, -1)); m.fini("SkisMur")
m = G()      # banc de rondins fendus, coussin de neige d'un côté, l'autre balayé (dur : 1,8 m sur 0,5, 0,46 de haut)
m.box((0, .43, .34), (1.8, .07, .40), SAPIN, POUTRE, bev=.012); m.box((0, .78, .10), (1.8, .20, .05), SAPIN, POUTRE, Matrix.Rotation(-.15, 3, 'X'), .01)
for x in (-.68, .68): m.box((x, .16, .34), (.12, .52, .34), SAPIN2, POUTRE); m.box((x, .55, .12), (.09, .66, .06), SAPIN2, POUTRE, Matrix.Rotation(-.12, 3, 'X'))
coussin(m, -.90, .25, .15, .54, .465, .15, 6, 4, .7, .12); coussin(m, -.90, .90, .07, .14, .885, .05, 6, 3, 2.7, .04); m.fini("Banc")
m = G()      # bûches rangées sous leur neige (dur : 2,1 m sur 0,5, 1,25 de haut)
for j in range(9):
    for i in range(15 - j % 2):
        x = -.96 + (i + .5 * (j % 2)) * .137 + r.uniform(-.014, .014); y = .04 + j * .122 + r.uniform(-.008, .008); q = r.uniform(.062, .078); d = r.uniform(-.05, .02); a0 = r.uniform(0, 6); t = r.uniform(.62, 1.05); c = tuple(k * t for k in r.choice(((.36, .245, .145), (.31, .225, .15), (.40, .26, .14))))
        s_ = r.choice((8, 8, 5, 4, 4)); ar = [a0 + k / 8 * math.tau for k in range(8)] if s_ == 8 else [a0 + k / 5 * (math.pi if s_ == 5 else math.pi * .62) for k in range(6)]; o = V((0, 0, 0)) if s_ == 8 else V((-math.cos(a0 + (1.57 if s_ == 5 else .97)), -math.sin(a0 + (1.57 if s_ == 5 else .97)), 0)) * q * (.42 if s_ == 5 else .62)      # rondin entier, fendu en deux ou en quatre
        P = [V((x + math.cos(a) * q, y + math.sin(a) * q, .44 + d)) + o for a in ar] + ([V((x, y, .44 + d)) + o] if s_ == 4 else []); n = len(P); Q = [V((p.x, p.y, .30)) for p in P]
        for k in range(1, n - 1): m.tri(P[0], P[k], P[k + 1], c, TOILE)
        for k in range(n): m.quad(P[k], Q[k], Q[(k + 1) % n], P[(k + 1) % n], (.075, .06, .05) if s_ == 8 or k < 5 else c, POUTRE)
m.box((0, .56, .15), (2.0, 1.12, .30), CUIR, TOILE)
for x in (-1.02, 1.02): m.box((x, .60, .26), (.07, 1.35, .44), SAPIN2, POUTRE)
m.box((0, 1.27, .28), (2.24, .04, .62), SAPIN2, BOIS, Matrix.Rotation(.10, 3, 'X')); coussin(m, -1.13, 1.13, -.02, .60, 1.26, .26, 8, 4, 3.1, .18, .06); m.fini("Buches")
m = G()      # bac à fleurs de l'hiver : petit épicéa enneigé et branches (dur : 0,9 m sur 0,45, 0,5 de haut)
m.box((0, .24, .26), (.92, .50, .44), SAPIN, BOIS, bev=.012); m.box((0, .49, .26), (.98, .05, .50), SAPIN2, POUTRE); coussin(m, -.44, .44, .06, .46, .50, .09, 5, 4, 1.9, .10)
petit_sapin(m, 0, .55, .26, 1.0, .33, 3); m.fini("Bac")
m = G()      # poubelles en bois, deux trappes, un toit de neige (dur : 1,5 m sur 0,75, 1,25 de haut)
m.box((0, .58, .38), (1.5, 1.30, .74), SAPIN2, BOIS, bev=.01)
for x, c in ((-.37, BLEU), (.37, JAUNE)): m.box((x, .55, .765), (.62, 1.02, .03), SAPIN, BOIS); m.box((x, .92, .785), (.36, .16, .02), SOMBRE, NOIR); m.box((x, 1.02, .79), (.38, .03, .03), c, LAQUE); m.cyl((x + .24, .45, .80), (x + .24, .62, .80), .012, ZINC, GALVA, 5)
m.box((0, 1.27, .40), (1.66, .06, .92), ANTH, TOLE, Matrix.Rotation(.08, 3, 'X')); coussin(m, -.82, .82, -.04, .85, 1.28, .24, 7, 5, 4.4, .20, .05); m.fini("Poubelles")
m = G()      # luges de bois et pelle à neige contre le mur (dur : 1,1 m sur 0,4)
for x, lean, c in ((-.30, .22, SAPIN), (.12, .27, SAPIN2)):
    R = Matrix.Rotation(-lean, 3, 'X'); o = V((x, 0, .40)); f = lambda a, b, d: o + R @ V((a, b, d))
    for q in (-.17, .17): m.tube([f(q, .0, .02), f(q, .75, .02), f(q, .92, .0), f(q, 1.0, -.09)], .017, c, POUTRE, 5); m.box(f(q, .42, -.05), (.03, .70, .03), c, POUTRE, R)
    for q in range(5): m.box(f(-.12 + q * .06, .45, -.075), (.045, .78, .014), c, POUTRE, R)
m.cyl((.52, .20, .36), (.60, 1.38, .06), .016, SAPIN, POUTRE, 6); m.box((.51, .10, .40), (.42, .46, .03), BLEU, LAQUE, Matrix.Rotation(-.25, 3, 'X'), .01); m.cyl((.53, 1.38, .06), (.67, 1.38, .06), .016, SOMBRE, NOIR, 6); m.fini("Luges")
m = G()      # vélo oublié, sous la neige (dur : 1,7 m sur 0,35, 1 m de haut)
for x in (-.52, .52):
    for k in range(18):
        a, b = [V((x + math.cos(q / 18 * math.tau) * .33, .24 + math.sin(q / 18 * math.tau) * .33, .28)) for q in (k, k + 1)]; m.cyl(a, b, .018, GOMME, NOIR, 5, bouts=False)
        if k % 3 == 0: m.cyl((x, .24, .28), a, .003, ZINC, GALVA, 3, bouts=False)
        if 2 <= k <= 6: u = V((0, .035, 0)); w = V((0, 0, .035)); m.quad(a + u - w, a + u + w, b + u + w, b + u - w, BLANC, NEIGE); m.quad(a + w, b + w, b + u + w, a + u + w, BLANC, NEIGE); m.quad(a - w, a + u - w, b + u - w, b - w, BLANC, NEIGE)
for a, b in (((-.52, .24), (-.20, .72)), ((-.20, .72), (.34, .78)), ((-.12, .22), (.36, .68)), ((-.52, .24), (-.12, .22)), ((-.12, .22), (-.23, .82)), ((.52, .24), (.33, .90))): m.cyl((*a, .28), (*b, .28), .017, TEXT[0], LAQUE, 6)
m.tube([(.36, .92, .06), (.31, .93, .28), (.36, .92, .50)], .013, SOMBRE, NOIR, 5); m.box((-.24, .84, .28), (.26, .05, .13), SOMBRE, NOIR, bev=.015); coussin(m, -.38, -.10, .20, .36, .865, .11, 4, 3, .4, .07); m.fini("Velo")
m = G()      # bac à sel et sa pelle (dur : 0,95 m sur 0,6, 0,8 de haut)
m.box((0, .30, .34), (.92, .76, .58), JAUNE, LAQUE, bev=.05); m.box((0, .70, .35), (.98, .09, .64), JAUNE, LAQUE, bev=.03); coussin(m, -.48, .48, .04, .66, .74, .20, 5, 4, 5.1, .16); m.box((0, .45, .64), (.30, .10, .01), ANTH, LAQUE); m.fini("BacSel")
# ------------------------------------------------------------------ balcons (y = 0 : dessus du plancher, z = 0 : le mur, garde-corps à z = 1,05)
m = G()
for i in range(3): c = TEXT[(i * 2 + 1) % 6]; x = -.25 + i * .25; ski(m, (x, 0, .30), (x + .03, 1.72 - .07 * i, .06), .085, c, (0, 0, -1)); ski(m, (x + .10, 0, .32), (x + .12, 1.71 - .07 * i, .07), .085, c, (0, 0, -1))
m.fini("SkisBalcon")
m = G()      # serviette et combinaison qui sèchent sur la rambarde
for x0, x1, h, c, u in ((-.62, -.12, .62, KEY, 1), (.02, .42, .50, TEXT[4], 2)):
    n = 5; P = [[V((x0 + (x1 - x0) * i / n, .99 + dy, dz + .015 * math.sin(i * 1.9 + u + dy * 5))) for i in range(n + 1)] for dy, dz in ((-.42, .93), (0, .96), (.035, 1.06), (.0, 1.155), (-h * .5, 1.16), (-h, 1.155))]
    for A, B in zip(P, P[1:]):
        for i in range(n): voile(m, A[i], A[i + 1], B[i + 1], B[i], c)
m.fini("Linge")
m = G()      # table et deux chaises pliantes, neige dessus
m.cyl((0, 0, .52), (0, .70, .52), .02, ANTH, TOLE, 6); m.cyl((0, .70, .52), (0, .73, .52), .34, ANTH, TOLE, 14); m.tour((0, .73, .52), [(0, .19), (.17, .17), (.29, .10), (.33, 0)], BLANC, NEIGE, 14)
for s in (-1, 1):
    x = s * .66
    for z in (.36, .68): m.cyl((x - .17, 0, z), (x + .17, .46, z), .011, ANTH, TOLE, 5); m.cyl((x + .17 * s, .0, z), (x + .19 * s, .92, z), .011, ANTH, TOLE, 5)
    m.box((x, .45, .52), (.38, .03, .38), SAPIN, POUTRE); m.box((x + s * .19, .84, .52), (.03, .14, .38), SAPIN, POUTRE); coussin(m, x - .19, x + .19, .33, .71, .46, .14, 4, 4, s + 2.0, .12)
m.fini("TableBalcon")
m = G(); m.box((0, .15, .52), (.34, .34, .34), OCRE, BETON, bev=.03)      # petit sapin en pot, guirlande
petit_sapin(m, 0, .32, .52, 1.25, .36, 9, True); m.fini("SapinPot")
m = G()      # parabole au mur
m.cyl((0, 0, 0), (0, 0, .28), .02, ZINC, GALVA, 6); R = Matrix.Rotation(-.45, 4, 'X'); m.pose(Matrix.Translation((0, .08, .32)) @ R @ Matrix.Rotation(math.pi / 2, 4, 'X')); m.tour((0, 0, 0), [(.36, .09), (.24, .03), (.0, .0)], CLAIR, TOLE, 16); m.tour((0, -.012, 0), [(.0, .0), (.24, .03), (.36, .09)], GRIS, TOLE, 16); m.pose(None)
m.cyl((0, -.05, .34), (0, .12, .78), .010, ZINC, GALVA, 5); m.box((0, .13, .78), (.07, .08, .10), GRIS, TOLE); m.fini("Parabole")
# ------------------------------------------------------------------ devant les maisons
m = G()      # chaise longue
for s in (-1, 1): m.tube([(s * .29, .06, .72), (s * .29, .34, -.15), (s * .29, .78, -.72)], .020, SAPIN, POUTRE, 5); m.cyl((s * .29, -.05, -.45), (s * .29, .42, -.25), .020, SAPIN, POUTRE, 5); m.cyl((s * .27, -.05, .45), (s * .27, .18, .38), .020, SAPIN, POUTRE, 5)
n = 8; P = [V((0, .10 + .02 + .66 * (k / n) ** 1.7 - .05 * math.sin(k / n * math.pi), .66 - 1.34 * k / n)) for k in range(n + 1)]
for a, b in zip(P, P[1:]):
    x = V((.26, 0, 0)); voile(m, a - x, a + x, b + x, b - x, KEY)
m.fini("Transat")
m = G()      # ardoise du menu (écriture à la craie : traits)
for s in (-1, 1):
    R = Matrix.Rotation(-s * .20, 3, 'X'); o = V((0, .52, s * .11)); m.box(o, (.62, 1.05, .03), SAPIN2, POUTRE, R); m.box(o + R @ V((0, .02, s * .017)), (.52, .88, .006), (.03, .035, .035), LAQUE, R)
    for q in range(8): l = r.uniform(.14, .38); m.box(o + R @ V((-.21 + l / 2, .36 - q * .095, s * .0215)), (l, .018 if q else .045, .003), (.60, .60, .56) if q % 3 else (.62, .45, .20), LAQUE, R)
coussin(m, -.30, .30, -.05, .05, 1.03, .06, 5, 3, 1.1, .05); m.fini("Ardoise")
m = G()      # plan des pistes sous son petit toit (dur : 2,9 m sur 0,3)
for x in (-1.32, 1.32): m.box((x, 1.15, 0), (.17, 2.9, .17), SAPIN2, POUTRE, bev=.015)
m.box((0, 1.55, 0), (2.52, 1.62, .08), SAPIN, BOIS); m.box((0, 1.55, .045), (2.36, 1.48, .012), (.20, .33, .50), LAQUE); R0 = random.Random(8); z = .053
def crete(x, base, amp, g): return base + amp * (.55 * abs(math.sin(x * 2.3 + g)) + .30 * abs(math.sin(x * 5.1 + g * 2.3)) + .15 * abs(math.sin(x * 11.7 + g * 3.1)))
for couche, (base, amp, c0, c1, g) in enumerate(((1.80, .34, (.42, .50, .60), (.30, .39, .50), 1.1), (1.52, .52, (.74, .78, .84), (.46, .54, .66), 2.4), (1.18, .34, (.80, .83, .87), (.56, .63, .73), 4.0))):      # trois plans de crêtes, versant clair et versant d'ombre
    n = 48; z += .0012; H = [(-1.16 + 2.32 * i / n, crete(-1.16 + 2.32 * i / n, base, amp, g)) for i in range(n + 1)]
    for (x0, y0), (x1, y1) in zip(H, H[1:]): d = .10 + .16 * R0.random(); m.quad(V((x0, .84, z)), V((x1, .84, z)), V((x1, y1, z)), V((x0, y0, z)), c0, LAQUE); m.quad(V((x0, y0 - d, z + .0006)), V((x1, y1 - d * .6, z + .0006)), V((x1, y1, z + .0006)), V((x0, y0, z + .0006)), c1 if y1 < y0 else c0, LAQUE)
z += .002
for i in range(150): x = R0.uniform(-1.12, 1.12); y = R0.uniform(.86, 1.16 + .16 * math.sin(x * 3.1 + 1)); q = R0.uniform(.010, .017); m.tri(V((x - q, y, z)), V((x + q, y, z)), V((x, y + q * 3.4, z)), R0.choice(((.06, .13, .09), (.09, .17, .12))), LAQUE)
for i in range(13):      # pistes fines, qui serpentent et se rejoignent
    c = ((.02, .24, .09), (.02, .13, .50), (.50, .03, .04), (.03, .03, .035))[(i * 7 + i // 3) % 4]; x = -1.0 + i * .165; y = 1.78 + .10 * math.sin(i * 1.9); xb = (-.72, -.05, .62)[i * 3 // 13]; p = V((x, y, z + .001)); nb = 16
    for k in range(1, nb + 1): u = k / nb; q = V((x + (xb - x) * u ** 1.6 + .035 * math.sin(u * 9 + i * 2) * (1 - u), y + (.90 - y) * u, z + .001)); t = (q - p).normalized(); n_ = V((-t.y, t.x, 0)) * .0065; m.quad(p + n_, p - n_, q - n_, q + n_, c, LAQUE); p = q
for a, b in (((-.72, .92), (-.88, 1.80)), ((-.68, .92), (-.38, 1.86)), ((-.05, .92), (.02, 1.90)), ((.0, .92), (.34, 1.78)), ((.62, .92), (.60, 1.84)), ((.66, .92), (.98, 1.72))): a, b = V((*a, z + .002)), V((*b, z + .002)); u = V((.0035, 0, 0)); m.quad(a - u, a + u, b + u, b - u, SOMBRE, LAQUE); [m.box(q, (.030, .022, .002), (.50, .30, .05), LAQUE) for q in (a, b)]
m.box((0, .855, z), (2.32, .07, .003), (.60, .61, .60), LAQUE)      # légende : pastilles et lignes trop petites pour être lues
for i in range(12): m.box((-1.08 + i * .19, .855, z + .002), (.024, .024, .002), ((.02, .24, .09), (.02, .13, .50), (.50, .03, .04), (.03, .03, .035))[i % 4], LAQUE); m.box((-1.0 + i * .19, .855, z + .002), (.09, .008, .002), GRIS, LAQUE)
m.box((-.82, 2.215, z), (.56, .075, .003), (.05, .10, .24), LAQUE); m.box((-.82, 2.215, z + .002), (.44, .020, .002), (.70, .71, .70), LAQUE)
for s in (-1, 1): m.box((0, 2.66, s * .26), (3.16, .05, .62), SAPIN2, BOIS, Matrix.Rotation(s * .45, 3, 'X')); 
P = [(-.56, 2.56), (-.50, 2.70), (-.22, 2.90), (0, 2.98), (.24, 2.89), (.50, 2.68), (.56, 2.55)]
for (a, b), (c, d) in zip(P, P[1:]):
    for i in range(6): x0, x1 = -1.60 + i * 3.2 / 6, -1.60 + (i + 1) * 3.2 / 6; f = lambda x, z, y: V((x, y + .025 * bruit(x * 2, z * 3, 2), z)); m.quad(f(x0, a, b), f(x0, c, d), f(x1, c, d), f(x1, a, b), BLANC, NEIGE)
for s in (-1, 1): q = [V((s * 1.60, b, a)) for a, b in P]; [m.p_face([q[0], q[k], q[k + 1]][::s], BLANC, NEIGE) for k in range(1, 6)]
m.fini("PlanPistes")
m = G()      # poubelle de station : anneau, sac, piquet
m.cyl((0, -.3, 0), (0, 1.05, 0), .035, SAPIN2, POUTRE, 7); m.tour((0, 0, .24), [(.19, .92), (.20, .95), (.20, .90), (.175, .35), (.0, .33)], ANTH, TOILE, 12); m.tour((0, 0, .24), [(.205, .97), (.205, .91)], ZINC, GALVA, 14); m.box((0, 1.10, .18), (.44, .035, .56), SAPIN, POUTRE); coussin(m, -.21, .21, -.09, .45, 1.115, .13, 4, 4, 3.9, .12); m.fini("Corbeille")
# ------------------------------------------------------------------ entrées et devantures (plaquées au mur : elles cachent ce qu'il y a derrière)
def lanterne(m, x, y, z): m.box((x, y + .20, z * .5), (.03, .03, z), SOMBRE, TOLE); m.box((x, y, z), (.13, .22, .13), (1, 1, .5), LUMIERE); m.box((x, y + .13, z), (.18, .03, .18), SOMBRE, TOLE); [m.box((x + a * .065, y, z + b * .065), (.014, .24, .014), SOMBRE, TOLE) for a in (-1, 1) for b in (-1, 1)]
def auvent(m, w, y0, y1, d, g, poteaux=False):
    """petit toit en pente devant l'entrée, planches dessous, neige dessus"""
    a = math.atan2(y1 - y0, d); L = math.hypot(d, y1 - y0); R = Matrix.Rotation(a, 3, 'X'); c = V((0, (y0 + y1) / 2, d / 2)); m.box(c, (w, .06, L), SAPIN2, BOIS, R); m.box((0, y0 - .02, d), (w + .04, .15, .05), SAPIN2, POUTRE)
    for i in range(max(3, int(w / .7))): x = -w / 2 + .1 + i * (w - .2) / (max(3, int(w / .7)) - 1); m.box(V((x, 0, 0)) + c - V((0, .09, 0)), (.08, .13, L * .97), SAPIN, POUTRE, R)
    coussin(m, -w / 2 - .04, w / 2 + .04, -.02, d + .08, y0 + .03, .27, max(6, int(w * 2.2)), 5, g, .17, y1 - y0)
    if poteaux:
        for x in (-w / 2 + .12, w / 2 - .12): m.box((x, y0 / 2 - .15, d - .10), (.13, y0 + .3, .13), SAPIN2, POUTRE, bev=.012); m.box((x, y0 - .30, d - .42), (.08, .08, .72), SAPIN2, POUTRE, Matrix.Rotation(-.75, 3, 'X'))
def porte(m, x, w, h, y, z, col, vitre=.5):
    m.box((x, y + h / 2, z), (w + .20, h + .12, .10), SAPIN2, POUTRE); m.box((x, y + h / 2 - .02, z + .055), (w, h - .04, .03), col, BOIS)
    if vitre: m.box((x, y + h * (1 - vitre / 2) - .16, z + .072), (w - .26, h * vitre - .16, .012), VERRE, VITRE); m.box((x, y + h * (1 - vitre / 2) - .16, z + .080), (.035, h * vitre - .16, .02), col, POUTRE)
    m.cyl((x + w * .38, y + 1.0, z + .07), (x + w * .38, y + 1.0, z + .13), .022, ZINC, GALVA, 8); m.box((x, y + .13, z + .073), (w - .1, .22, .008), ZINC, GALVA)
def marches(m, w, n, d0):
    for i in range(n): y = (n - i) * .17; m.box((0, y / 2 - .30, d0 + i * .32), (w, y + .60 - .001, .36 if i else .5), CIMENT, BETON, bev=.015)
m = G()      # perron de chalet : trois marches balayées, porte de bois, auvent sur poteaux, lanterne (dur : 1,9 m sur 1,5)
m.box((0, 1.45, .02), (2.1, 2.9, .28), SAPIN, BOIS); marches(m, 1.6, 3, .34); porte(m, 0, .96, 2.05, .51, .19, (.16, .045, .035), .42); auvent(m, 2.5, 2.66, 3.12, 1.45, 1.4, True); lanterne(m, .74, 2.05, .26); m.box((0, .53, .40), (.80, .03, .42), CUIR, TOILE)
coussin(m, -1.25, -.80, .20, 1.30, -.10, .52, 4, 6, 2.4, .22); coussin(m, .80, 1.25, .20, 1.30, -.10, .46, 4, 6, 5.2, .22); m.fini("Perron")
m = G()      # hall d'immeuble : portes vitrées, bandeau, paillasson, éclairage (dur : 3,2 m sur 0,5)
m.box((0, 1.45, .0), (3.6, 3.1, .60), ANTH, TOLE, bev=.02); m.box((0, 1.22, .305), (3.16, 2.34, .02), SOMBRE, NOIR)
for i in range(4): x = -1.17 + i * .78; m.box((x, 1.22, .32), (.70, 2.24, .015), VERRE, VITRE); m.box((x + .39, 1.22, .335), (.06, 2.34, .05), GRIS, TOLE)
for x in (-.06, .06): m.cyl((x, .85, .39), (x, 1.45, .39), .015, ZINC, GALVA, 6)
m.box((0, 2.32, .345), (3.0, .06, .02), (.95, .80, .55), LUMIERE); m.box((0, 2.62, .72), (3.7, .16, .95), GRIS, TOLE, bev=.02); coussin(m, -1.85, 1.85, .24, 1.20, 2.70, .30, 10, 5, .9, .26); m.box((0, .015, .85), (2.2, .05, 1.0), SOMBRE, NOIR)
m.box((-1.55, .30, .55), (.34, .62, .34), GRIS, BETON, bev=.02); coussin(m, -1.72, -1.38, .38, .72, .61, .12, 4, 4, 1.0, .1); m.fini("Hall")
PAIN, CROUTE, POT, PAILLE = (.42, .24, .10), (.30, .15, .055), (.35, .10, .05), (.36, .26, .13)
def rayon(m, R0, sorte, x, y, w, h):
    """une étagère garnie : pains et bocaux, lainages et chaussures, livres et vaisselle ; des trous, des hauteurs, des tons sourds"""
    u = -w / 2 + .10; z = .262
    while u < w / 2 - .12:
        q = R0.random(); t = R0.uniform(.7, 1.1); c = lambda k: tuple(min(1, v * t) for v in k)
        if q < .16: u += R0.uniform(.06, .16); continue
        if sorte == 0:
            if q < .50: l = .13; m.cyl((x + u + .05, y, z), (x + u + .05, y + .12, z), .046, c(R0.choice((POT, OCRE, CREME, (.10, .13, .06)))), VITRINE, 8); m.cyl((x + u + .05, y + .12, z), (x + u + .05, y + .145, z), .049, c(CREME), VITRINE, 8)
            elif q < .80: l = .27; [m.tour((x + u + .07 + .11 * k, y - .005, z), [(.0, .085), (.035, .075), (.055, .04), (.05, .0)], c(R0.choice((PAIN, CROUTE))), VITRINE, 8) for k in range(2)]
            else: l = .30; m.box((x + u + .13, y + .05, z), (.25, .10, .09), c(PAILLE), VITRINE, bev=.012); [m.cyl((x + u + .05 + .05 * k, y + .06, z), (x + u + .03 + .06 * k, y + min(.30, h - .08), z - .01), .018, c(PAIN), VITRINE, 6) for k in range(4)]
        elif sorte == 1:
            if q < .62: l = .27; [m.box((x + u + .12, y + .022 + .042 * k, z), (.23 - .01 * (k % 2), .038, .09), c(R0.choice((TEXT[0], TEXT[1], TEXT[3], CREME, OCRE, GRIS))), VITRINE, bev=.010) for k in range(R0.randint(2, 5))]
            elif q < .85: l = .17; b = c(R0.choice((TEXT[0], TEXT[1], CREME, TEXT[3]))); m.tour((x + u + .07, y, z), [(.0, .15), (.045, .135), (.062, .08), (.062, .03)], b, VITRINE, 9); m.tour((x + u + .07, y, z), [(.066, .045), (.066, .0)], c(CREME), VITRINE, 9); m.tour((x + u + .07, y + .14, z), [(.0, .05), (.026, .03), (.0, .0)], c(CREME), VITRINE, 7)
            else: l = .22; m.box((x + u + .10, y + .05, z), (.19, .10, .09), c(CUIR), VITRINE, bev=.02); m.box((x + u + .06, y + .14, z), (.10, .12, .085), c(CUIR), VITRINE, bev=.02)
        else:
            if q < .66:
                l = 0
                for k in range(R0.randint(4, 9)): e = R0.uniform(.018, .042); H = R0.uniform(.15, .24); m.box((x + u + l + e / 2, y + H / 2, z), (e * .94, H, .09), c(R0.choice((TEXT[0], TEXT[1], TEXT[3], CREME, OCRE, GRIS, CUIR, PAILLE))), VITRINE); l += e
                l += .03
            elif q < .84: l = .19; H = .20; m.box((x + u + .08, y + H / 2, z + .02), (.15, H, .014), c(R0.choice((CREME, TEXT[1], TEXT[0]))), VITRINE, Matrix.Rotation(-.15, 3, 'X')); m.box((x + u + .08, y + H * .62, z + .032), (.10, H * .35, .004), c(R0.choice((GRIS, OCRE, PAILLE))), VITRINE, Matrix.Rotation(-.15, 3, 'X'))
            else: l = .17; m.tour((x + u + .07, y, z), [(.0, .13), (.02, .12), (.05, .09), (.058, .05), (.035, .0)], c(R0.choice((CREME, TEXT[3], POT))), VITRINE, 9)
        u += l + R0.uniform(.02, .07)
def devanture(nom, g, col, stores, sorte):
    """vitrine de bois : porte à droite, deux grandes vitres éclairées, étagères, bandeau pour l'enseigne, store ou auvent (dur : 4,8 m sur 0,6)"""
    m = G(); R0 = random.Random(g); m.box((0, 1.50, -.02), (4.9, 3.3, .44), col, BOIS); m.box((0, 2.60, .22), (4.7, .50, .06), tuple(c * .62 for c in col), BOIS)
    for x, w in ((-1.55, 1.42), (-.02, 1.42)):
        m.box((x, 1.42, .20), (w, 1.70, .02), (.30, .205, .125), VITRINE); m.box((x, .30, .30), (w + .1, .52, .22), tuple(c * .75 for c in col), BOIS)
        for y, h in ((.62, .42), (1.06, .40), (1.48, .38), (1.88, .30)):      # étagères garnies
            m.box((x, y - .03, .26), (w - .06, .022, .10), CUIR, VITRINE); rayon(m, R0, sorte, x, y - .018, w, h)
        m.box((x, 2.20, .27), (w - .1, .03, .03), (.98, .82, .52), LUMIERE)
        for q in (-w / 2, 0, w / 2): m.box((x + q, 1.42, .335), (.06, 1.74, .05), col, POUTRE)
        for q in (.55, 2.29): m.box((x, q, .335), (w + .06, .07, .05), col, POUTRE)
        m.box((x, .60, .40), (w + .08, .05, .16), col, POUTRE); coussin(m, x - w / 2, x + w / 2, .33, .48, .62, .06, 6, 3, x + 3, .06)
    porte(m, 1.62, .92, 2.05, .06, .20, col, .6); m.box((1.62, .03, .62), (1.05, .08, .62), CUIR, TOILE)
    if stores:      # store de toile rayé, chargé de neige
        n = 16
        for i in range(n):
            x0, x1 = -2.4 + i * .30, -2.4 + (i + 1) * .30; c = KEY if i % 2 else (.70, .67, .60); A = [V((x0, 2.98, .22)), V((x1, 2.98, .22)), V((x1, 2.46, 1.18)), V((x0, 2.46, 1.18))]; voile(m, *A, c); B = [A[3], A[2], V((x1, 2.28, 1.19)), V((x0, 2.28, 1.19))]; voile(m, *B, c)
        coussin(m, -2.38, 2.38, .20, .74, 2.74, .10, 12, 4, 2.0, .10, .30)
    else: auvent(m, 5.0, 2.86, 3.24, 1.15, g * .7)
    lanterne(m, 2.30, 2.30, .34); m.fini(nom)
devanture("Boutique0", 3, SAPIN, False, 0); devanture("Boutique1", 11, (.14, .19, .17), True, 1); devanture("Boutique2", 21, (.26, .085, .06), False, 2)
# ------------------------------------------------------------------ voitures garées, sous la neige (dures : 1,8 m sur 4,3, 1,5 de haut)
def loft(m, R, f, axe):
    """peau tendue entre des tranches de même nombre de points ; f(tranche, bande) -> (couleur, matière) ; axe : hauteur du cœur, pour savoir où est le dehors"""
    for i, (A, B) in enumerate(zip(R, R[1:])):
        for j in range(len(A) - 1):
            q = [A[j], A[j + 1], B[j + 1], B[j]]; c = sum(q, V()) / 4; n = (q[2] - q[0]).cross(q[3] - q[1]); m.p_face(q if n.dot(c - V((0, axe, c.z * .55))) > 0 else q[::-1], *f(i, j))
def voiture(nom, g, L, H, neuve):
    """carrosserie ronde : caisse, pavillon vitré, passages de roue, phares ; puis la neige, épaisse, qui en suit les formes"""
    m = G(); haut = H > 1.6; T = [(-.500, .76, .50, .56), (-.492, .83, .70, .80), (-.47, .865, .84, .93), (-.40, .885, .90, .98), (-.20, .90, .90, .985), (.05, .90, .89, .98), (.22, .89, .87, .965), (.32, .88, .84, .925), (.42, .85, .78, .855), (.475, .80, .69, .76), (.500, .72, .52, .58)]
    def dessus(z):
        u = z / L
        for (a, _, _, ya), (b, _, _, yb) in zip(T, T[1:]):
            if u <= b: return ya + (yb - ya) * max(0, (u - a) / (b - a))
        return T[-1][3]
    R = [[V((k * w * p, y, z * L)) for k, p, y in ((-1, .90, .24), (-1, .985, .36), (-1, 1.0, .5 * (s_ + .36)), (-1, .975, s_), (-1, .86, t - .015), (-1, .45, t + .012), (0, 0, t + .02), (1, .45, t + .012), (1, .86, t - .015), (1, .975, s_), (1, 1.0, .5 * (s_ + .36)), (1, .985, .36), (1, .90, .24))] for z, w, s_, t in T]
    loft(m, R, lambda i, j: ((SOMBRE, NOIR) if j in (0, 11) else (KEY, LAQUE)), .5)
    for k, B in ((-1, R[0]), (1, R[-1])):      # bouts
        c = V((0, .42, B[0].z)); [m.p_face([c, a, b][::k * -1], KEY if .3 < (a.y + b.y) / 2 else SOMBRE, LAQUE) for a, b in zip(B, B[1:])]
    zr, zf = (-.485, .19) if haut else (-.455, .20); C = [(zr, .80, .76, .93), (zr + (.05 if haut else .13), .82, .66, H - .06), (-.20, .83, .67, H), (-.04, .83, .66, H - .01), (.035, .83, .64, H - .055), (zf + .03, .80, .74, .945)]      # pavillon : z, largeur en bas, en haut, hauteur
    P = [[V((k * x, y, z * L)) for k, x, y in ((-1, b, .90), (-1, h_ + (b - h_) * .12, t - .07 if t > 1.0 else t - .01), (-1, h_ * .90, t - .01), (-1, h_ * .5, t + .012), (0, 0, t + .018), (1, h_ * .5, t + .012), (1, h_ * .90, t - .01), (1, h_ + (b - h_) * .12, t - .07 if t > 1.0 else t - .01), (1, b, .90))] for z, b, h_, t in C]
    loft(m, P, lambda i, j: (VERRE, VITRE) if j in (0, 7) or (i in (0, 4) and 2 <= j <= 5) else (KEY, LAQUE), 1.0)
    for s in (-1, 1):
        for z in (-.23, -.02): a, b = [V((s * x, y, z * L)) for x, y in ((.845, .92), (.685, H - .06))]; m.cyl(a, b, .030, SOMBRE, LAQUE, 5)      # montants
        for z in (-.30, .31):      # roues dans leur passage
            z *= L; w = .885 if z > 0 else .89; m.cyl((s * (w - .10), .33, z), (s * (w + .012), .33, z), .385, SOMBRE, NOIR, 20); m.cyl((s * (w - .10), .28, z), (s * (w + .020), .28, z), .315, GOMME, NOIR, 20); m.cyl((s * w, .28, z), (s * (w + .027), .28, z), .20, GRIS, GALVA, 14)
            for q in range(5): a = q / 5 * math.tau; m.box((s * (w + .028), .28 + math.sin(a) * .11, z + math.cos(a) * .11), (.008, .055, .13), SOMBRE, NOIR, Matrix.Rotation(-a, 3, 'X'))
        for z in (-.215, .015, .195): m.box((s * .893, .63, z * L), (.012, .50, .010), SOMBRE, NOIR)      # joints de portes, poignées, rétroviseurs
        for z in (-.175, .05): m.box((s * .905, .80, z * L), (.02, .025, .16), SOMBRE, TOLE, bev=.005)
        m.box((s * .97, .99, .155 * L), (.17, .12, .09), KEY, LAQUE, bev=.03); m.box((s * .60, .66, .4855 * L), (.34, .11, .10), (.62, .65, .68), VITRE, Matrix.Rotation(s * .22, 3, 'Y') @ Matrix.Rotation(-.35, 3, 'X'), .02); m.box((s * .69, .74, -.4905 * L), (.22, .17, .06), (.26, .015, .015), LAQUE, Matrix.Rotation(-s * .22, 3, 'Y'), .015)
    m.box((0, .43, .502 * L), (1.10, .16, .05), SOMBRE, NOIR, bev=.015); m.box((0, .40, -.503 * L), (1.36, .13, .05), SOMBRE, NOIR, bev=.015); m.box((0, .50, .509 * L), (.50, .105, .015), (.58, .58, .56), LAQUE); m.box((0, .62, -.505 * L), (.50, .105, .015), (.58, .58, .56), LAQUE)
    e = .09 if neuve else .26; toit = lambda x, z: H - .02 - .5 * max(0, abs(x) - .45) ** 2 - .30 * max(0, abs(z / L + .13) - .13)
    coussin(m, -.70, .70, C[1][0] * L - .03, .045 * L, 0, e, 7, 9, g, .20, fond=toit)
    capot = lambda x, z: dessus(z) - .02 - .16 * max(0, abs(x) - .55); coussin(m, -.82, .82, (zf - .005) * L, .488 * L, 0, e * .85, 7, 7, g + 1.7, .19, fond=capot)
    if not neuve:      # pare-brise et lunette sous la neige, plus mince
        for (za, _, _, ya), (zb, _, _, yb) in ((C[4], C[5]), (C[1], C[0])): lo, hi = sorted((za, zb)); coussin(m, -.72, .72, lo * L - .05, hi * L + .05, 0, .11, 6, 5, g + za, .14, fond=lambda x, z: ya + (yb - ya) * min(1, max(0, (z / L - za) / (zb - za))) - .035 * abs(x))
        if not haut: pass
    for s in (-1, 1): coussin(m, s * .95 - .46, s * .95 + .46, -L / 2 - .35, L / 2 + .35, -.16, .20 if neuve else .32, 6, 14, g + s, .44)      # bourrelet au pied : elle n'a pas bougé depuis la dernière chute
    m.fini(nom)
    m = G(); m.box((0, .62, 0), (1.76, .74, L), KEY, LAQUE); m.box((0, 1.22, -L * .07), (1.44, .52, L * .46), VERRE_L, LAQUE); m.box((0, H + e * .4, -L * .09), (1.42, e * .9 + .1, L * .42), BLANC, NEIGE, bev=.05); m.box((0, .99, L * .36), (1.66, e * .8, L * .26), BLANC, NEIGE)
    for z in (-L * .31, L * .31): m.box((0, .24, z), (1.80, .52, .56), GOMME, NOIR)
    m.fini(nom + "_l", loin=True)
voiture("Voiture0", 1.0, 4.15, 1.46, False); voiture("Voiture1", 2.6, 4.45, 1.74, False); voiture("Voiture2", 4.1, 4.25, 1.50, True)
bpy.ops.object.select_all(action='SELECT')
bpy.ops.export_scene.gltf(filepath=sys.argv[-1], export_format='GLB', use_selection=True, export_yup=True, export_vertex_color='ACTIVE', export_animations=False)
