"""Vie des villages, de près : ce qui se trouve au pied des murs, sur les toits et les balcons, plus les entrées, devantures et voitures. Usage : python (avec bpy) make_decor.py models/decor.glb
Même repère, mêmes outils et mêmes matières que les gares (make_gares.py, lu ici jusqu'à son premier trait) : X à droite, Y en haut, Z vers l'extérieur ; z = 0 : la face du mur, y = 0 : la neige.
Posés par tools/place_decor.gd -> data/decor.bin ; dessinés par scripts/decor.gd ; volumes durs dans Decor.DUR : ce qui se touche doit rester dedans. « _l » : modèle simple pour le loin (objet.gdshader)."""
import os; exec(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "make_gares.py")).read().split("# -----")[0])
LAQUE = 12      # peinture unie, sans les panneaux des gares ; couleur KEY : la teinte de l'exemplaire
CUIR, OCRE, VERTS, CREME, BRAISE = (.10, .055, .03), (.40, .22, .07), (.035, .10, .06), (.62, .56, .45), (1.0, .62, .25)
TEXT = [(.52, .05, .05), (.05, .16, .40), (.62, .34, .04), (.05, .28, .22), (.60, .58, .54), (.30, .07, .28)]
def coussin(m, x0, x1, z0, z1, y, e, n=5, k=4, g=0.0, rond=.10, pente=0.0):
    """neige posée sur un dessus : bombée, irrégulière, arrondie au bord ; pente : montée vers le mur"""
    nx = max(n, 3); nz = max(k, 3); P = []
    for j in range(nz + 1):
        L = []
        for i in range(nx + 1):
            u, v = i / nx, j / nz; du = min(u, 1 - u) * (x1 - x0); dv = min(v, 1 - v) * (z1 - z0); f = min(1.0, min(du, dv) / rond); b = bruit(u * 7 + g * 3, v * 5 + g, g)
            h = e * (0.0 if f <= 0 else (.72 + .28 * math.sin(math.pi * u) * math.sin(math.pi * v)) * (1 + .22 * b)); d = (.02 + .025 * b) * (1 if f <= 0 else 0)
            L.append(V((x0 + u * (x1 - x0) + (d if u in (0, 1) else 0) * (1 if u else -1), y + h + pente * (1 - v), z0 + v * (z1 - z0) + (d if v in (0, 1) else 0) * (1 if v else -1))))
        P.append(L)
    for j in range(nz):
        for i in range(nx): m.quad(P[j][i], P[j + 1][i], P[j + 1][i + 1], P[j][i + 1], BLANC, NEIGE)
    return m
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
        x = -.96 + (i + .5 * (j % 2)) * .137 + r.uniform(-.012, .012); y = .04 + j * .122; q = r.uniform(.055, .070); d = r.uniform(-.03, .02); n = r.choice((5, 6, 3)); c = r.choice(((.48, .31, .17), (.40, .25, .14), (.55, .38, .22))); a0 = r.uniform(0, 6)
        P = [V((x + math.cos(a0 + k / n * math.tau) * q, y + math.sin(a0 + k / n * math.tau) * q, .44 + d)) for k in range(n)]; Q = [V((p.x, p.y, .30)) for p in P]
        for k in range(1, n - 1): m.tri(P[0], P[k], P[k + 1], c, TOILE)
        for k in range(n): m.quad(P[k], Q[k], Q[(k + 1) % n], P[(k + 1) % n], CUIR, POUTRE)
m.box((0, .56, .15), (2.0, 1.12, .30), CUIR, TOILE)
for x in (-1.02, 1.02): m.box((x, .60, .26), (.07, 1.35, .44), SAPIN2, POUTRE)
m.box((0, 1.27, .28), (2.24, .04, .62), SAPIN2, BOIS, Matrix.Rotation(.10, 3, 'X')); coussin(m, -1.13, 1.13, -.02, .60, 1.26, .26, 8, 4, 3.1, .18, .06); m.fini("Buches")
m = G()      # bac à fleurs de l'hiver : petit épicéa enneigé et branches (dur : 0,9 m sur 0,45, 0,5 de haut)
m.box((0, .24, .26), (.92, .50, .44), SAPIN, BOIS, bev=.012); m.box((0, .49, .26), (.98, .05, .50), SAPIN2, POUTRE); coussin(m, -.44, .44, .06, .46, .50, .09, 5, 4, 1.9, .10)
for k in range(6):      # étages du petit épicéa
    y = .62 + k * .17; q = .27 - k * .042; n = 9; A = V((0, y + .24, .26)); L = [V((math.cos(i / n * math.tau + k) * q * (1.16 if i % 2 else .84), y + (.0 if i % 2 else .045), .26 + math.sin(i / n * math.tau + k) * q * (1.16 if i % 2 else .84))) for i in range(n)]
    for i in range(n): a, b = L[i], L[(i + 1) % n]; m.tri(A, b, a, VERTS, TOILE); m.tri(V((0, y + .04, .26)), a, b, tuple(c * .5 for c in VERTS), TOILE); s = .62; d = V((0, .02, 0)); m.tri(A + d, A.lerp(b, s) + d, A.lerp(a, s) + d, BLANC, NEIGE) if (i + k) % 3 else None
m.fini("Bac")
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
        for i in range(n): m.quad(A[i], A[i + 1], B[i + 1], B[i], c, TOILE); m.quad(A[i], B[i], B[i + 1], A[i + 1], tuple(k * .6 for k in c) if c != KEY else KEY, TOILE)
m.fini("Linge")
m = G()      # table et deux chaises pliantes, neige dessus
m.cyl((0, 0, .52), (0, .70, .52), .02, ANTH, TOLE, 6); m.cyl((0, .70, .52), (0, .73, .52), .34, ANTH, TOLE, 14); m.tour((0, .73, .52), [(0, .19), (.17, .17), (.29, .10), (.33, 0)], BLANC, NEIGE, 14)
for s in (-1, 1):
    x = s * .66
    for z in (.36, .68): m.cyl((x - .17, 0, z), (x + .17, .46, z), .011, ANTH, TOLE, 5); m.cyl((x + .17 * s, .0, z), (x + .19 * s, .92, z), .011, ANTH, TOLE, 5)
    m.box((x, .45, .52), (.38, .03, .38), SAPIN, POUTRE); m.box((x + s * .19, .84, .52), (.03, .14, .38), SAPIN, POUTRE); coussin(m, x - .19, x + .19, .33, .71, .46, .14, 4, 4, s + 2.0, .12)
m.fini("TableBalcon")
m = G(); m.box((0, .15, .52), (.34, .34, .34), OCRE, BETON, bev=.03)      # petit sapin en pot, guirlande
for k in range(7):
    y = .30 + k * .19; q = .34 - k * .044; n = 9; A = V((0, y + .30, .52)); L = [V((math.cos(i / n * math.tau + k) * q * (1.15 if i % 2 else .85), y + (0 if i % 2 else .05), .52 + math.sin(i / n * math.tau + k) * q * (1.15 if i % 2 else .85))) for i in range(n)]
    for i in range(n): a, b = L[i], L[(i + 1) % n]; m.tri(A, b, a, VERTS, TOILE); m.tri(V((0, y + .05, .52)), a, b, tuple(c * .5 for c in VERTS), TOILE); d = V((0, .02, 0)); m.tri(A + d, A.lerp(b, .55) + d, A.lerp(a, .55) + d, BLANC, NEIGE) if (i + k) % 3 == 0 else None
    for i in range(0, n, 2): m.box(L[i], (.028, .028, .028), (1, .8, .4), LUMIERE)
m.fini("SapinPot")
m = G()      # parabole au mur
m.cyl((0, 0, 0), (0, 0, .28), .02, ZINC, GALVA, 6); R = Matrix.Rotation(-.45, 4, 'X'); m.pose(Matrix.Translation((0, .08, .32)) @ R @ Matrix.Rotation(math.pi / 2, 4, 'X')); m.tour((0, 0, 0), [(.36, .09), (.24, .03), (.0, .0)], CLAIR, TOLE, 16); m.tour((0, -.012, 0), [(.0, .0), (.24, .03), (.36, .09)], GRIS, TOLE, 16); m.pose(None)
m.cyl((0, -.05, .34), (0, .12, .78), .010, ZINC, GALVA, 5); m.box((0, .13, .78), (.07, .08, .10), GRIS, TOLE); m.fini("Parabole")
# ------------------------------------------------------------------ devant les maisons
m = G()      # chaise longue
for s in (-1, 1): m.tube([(s * .29, .06, .72), (s * .29, .34, -.15), (s * .29, .78, -.72)], .020, SAPIN, POUTRE, 5); m.cyl((s * .29, -.05, -.45), (s * .29, .42, -.25), .020, SAPIN, POUTRE, 5); m.cyl((s * .27, -.05, .45), (s * .27, .18, .38), .020, SAPIN, POUTRE, 5)
n = 8; P = [V((0, .10 + .02 + .66 * (k / n) ** 1.7 - .05 * math.sin(k / n * math.pi), .66 - 1.34 * k / n)) for k in range(n + 1)]
for a, b in zip(P, P[1:]):
    x = V((.26, 0, 0)); m.quad(a - x, a + x, b + x, b - x, KEY, TOILE); m.quad(a - x, b - x, b + x, a + x, KEY, TOILE)
m.fini("Transat")
m = G()      # ardoise du menu (écriture à la craie : traits)
for s in (-1, 1):
    R = Matrix.Rotation(-s * .20, 3, 'X'); o = V((0, .52, s * .11)); m.box(o, (.62, 1.05, .03), SAPIN2, POUTRE, R); m.box(o + R @ V((0, .02, s * .017)), (.52, .88, .006), (.03, .035, .035), LAQUE, R)
    for q in range(8): l = r.uniform(.14, .38); m.box(o + R @ V((-.21 + l / 2, .36 - q * .095, s * .0215)), (l, .018 if q else .045, .003), (.60, .60, .56) if q % 3 else (.62, .45, .20), LAQUE, R)
coussin(m, -.30, .30, -.05, .05, 1.03, .06, 5, 3, 1.1, .05); m.fini("Ardoise")
m = G()      # plan des pistes sous son petit toit (dur : 2,9 m sur 0,3)
for x in (-1.32, 1.32): m.box((x, 1.15, 0), (.17, 2.9, .17), SAPIN2, POUTRE, bev=.015)
m.box((0, 1.55, 0), (2.52, 1.62, .08), SAPIN, BOIS); m.box((0, 1.55, .045), (2.36, 1.48, .012), (.42, .56, .72), LAQUE); R0 = random.Random(8)
z = .053; cr = [(-1.16, 1.60), (-.86, 1.95), (-.62, 1.78), (-.30, 2.16), (-.02, 1.92), (.24, 2.22), (.52, 1.90), (.82, 2.06), (1.16, 1.70)]
for a, b in zip(cr, cr[1:]): m.quad(V((a[0], .84, z)), V((b[0], .84, z)), V((b[0], b[1], z)), V((a[0], a[1], z)), (.80, .84, .90), LAQUE)
for i in range(46): x = R0.uniform(-1.1, 1.1); y = R0.uniform(.90, 1.32 + .1 * math.sin(x * 4)); q = R0.uniform(.022, .040); m.tri(V((x - q, y, z + .002)), V((x + q, y, z + .002)), V((x, y + q * 2.6, z + .002)), (.09, .20, .14), LAQUE)
for i, c in enumerate(((.02, .30, .10), (.02, .17, .62), (.62, .03, .04), (.03, .03, .035), (.02, .17, .62), (.62, .03, .04), (.02, .30, .10))):      # quelques pistes, qui serpentent
    x, y = -.86 + i * .27, 1.95 - .10 * (i % 3); p = V((x, y, z + .004))
    for k in range(9): q = V((p.x + .07 * math.sin(k * 1.1 + i * 2) + .015 * (3 - i), p.y - .105, z + .004)); u = V((.013, 0, 0)); m.quad(q - u, q + u, p + u, p - u, c, LAQUE); p = q
for i in range(5): a = V((-.95 + i * .46, .95 + .05 * (i % 2), z + .006)); b = V((-.70 + i * .42, 1.80 + .06 * (i % 3), z + .006)); u = V((.005, 0, 0)); m.quad(a - u, a + u, b + u, b - u, SOMBRE, LAQUE)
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
    n, k = max(6, int(w * 2.5)), 5; P = []
    for j in range(k + 1):
        v = j / k
        P.append([V((-w / 2 - .03 + (w + .06) * i / n, y1 + (y0 - y1) * v + .03 + (0 if j == k else (.24 + .05 * bruit(i * .9, j * .8, g)) * (1.0 if 0 < i < n else .45)), -.02 + (d + .09 + .05 * bruit(i * .8, 2, g)) * v - (.04 if j == k else 0))) for i in range(n + 1)])
    for j in range(k):
        for i in range(n): m.quad(P[j][i], P[j + 1][i], P[j + 1][i + 1], P[j][i + 1], BLANC, NEIGE)
    for i, s in ((0, 1), (n, -1)):
        for j in range(k): q = [P[j][i], P[j + 1][i], V((P[j + 1][i].x, y1 + (y0 - y1) * (j + 1) / k, P[j + 1][i].z)), V((P[j][i].x, y1 + (y0 - y1) * j / k, P[j][i].z))]; m.p_face(q[::-s], BLANC, NEIGE)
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
def devanture(nom, g, col, stores):
    """vitrine de bois : porte à droite, deux grandes vitres éclairées, étagères, bandeau pour l'enseigne, store ou auvent (dur : 4,8 m sur 0,6)"""
    m = G(); R0 = random.Random(g); m.box((0, 1.50, -.02), (4.9, 3.3, .44), col, BOIS); m.box((0, 2.60, .22), (4.7, .50, .06), tuple(c * .62 for c in col), BOIS)
    for x, w in ((-1.55, 1.42), (-.02, 1.42)):
        m.box((x, 1.42, .20), (w, 1.70, .02), (1.0, .62, .26), LAQUE); m.box((x, .30, .30), (w + .1, .52, .22), tuple(c * .75 for c in col), BOIS)
        for y in (.86, 1.38, 1.84):      # étagères garnies
            m.box((x, y - .03, .26), (w - .06, .025, .10), SAPIN, POUTRE); u = -w / 2 + .12
            while u < w / 2 - .1: l = R0.uniform(.07, .19); h = R0.uniform(.10, .32); c = R0.choice(TEXT + [CREME, OCRE, CUIR]); m.box((x + u + l / 2, y - .015 + h / 2, .255), (l, h, .08), c, TOILE); u += l + R0.uniform(.02, .09)
        m.box((x, 2.20, .27), (w - .1, .03, .03), (.98, .82, .52), LUMIERE)
        for q in (-w / 2, 0, w / 2): m.box((x + q, 1.42, .335), (.06, 1.74, .05), col, POUTRE)
        for q in (.55, 2.29): m.box((x, q, .335), (w + .06, .07, .05), col, POUTRE)
        m.box((x, .60, .40), (w + .08, .05, .16), col, POUTRE); coussin(m, x - w / 2, x + w / 2, .33, .48, .62, .06, 6, 3, x + 3, .06)
    porte(m, 1.62, .92, 2.05, .06, .20, col, .6); m.box((1.62, .03, .62), (1.05, .08, .62), CUIR, TOILE)
    if stores:      # store de toile rayé, chargé de neige
        n = 16
        for i in range(n):
            x0, x1 = -2.4 + i * .30, -2.4 + (i + 1) * .30; c = KEY if i % 2 else (.70, .67, .60); A = [V((x0, 2.98, .22)), V((x1, 2.98, .22)), V((x1, 2.46, 1.18)), V((x0, 2.46, 1.18))]; m.quad(A[0], A[3], A[2], A[1], c, TOILE); m.quad(A[0], A[1], A[2], A[3], c, TOILE); B = [A[3], A[2], V((x1, 2.28, 1.19)), V((x0, 2.28, 1.19))]; m.quad(B[0], B[3], B[2], B[1], c, TOILE); m.quad(*B, c, TOILE)
        coussin(m, -2.38, 2.38, .20, .74, 2.74, .10, 12, 4, 2.0, .10, .30)
    else: auvent(m, 5.0, 2.86, 3.24, 1.15, g * .7)
    lanterne(m, 2.30, 2.30, .34); m.fini(nom)
devanture("Boutique0", 3, SAPIN, False); devanture("Boutique1", 11, (.16, .22, .20), True); devanture("Boutique2", 21, (.36, .10, .07), False)
# ------------------------------------------------------------------ voitures garées, sous la neige (dures : 1,8 m sur 4,3, 1,5 de haut)
def voiture(nom, g, L, H, neuve):
    m = G(); hw = .88; prof = [(-L / 2, .28), (-L / 2, .80), (-L / 2 + .10, .95), (-L * .36, 1.02 if H < 1.6 else H - .1), (-L * .28, H - .02), (L * .10, H), (L * .25, .98), (L / 2 - .12, .84), (L / 2, .66), (L / 2, .28)]
    def x_(y, H=H): return hw * (1.0 if y < 1.0 else 1.0 - .30 * (y - 1.0) / (H - .9))
    for i, ((z0, y0), (z1, y1)) in enumerate(zip(prof, prof[1:])):
        vit = i in (3, 5) and H < 1.6 or i in (2, 5) and H >= 1.6; q = [V((-x_(y0), y0, z0)), V((x_(y0), y0, z0)), V((x_(y1), y1, z1)), V((-x_(y1), y1, z1))]; m.p_face(q[::-1], VERRE if vit else KEY, VITRE if vit else LAQUE)
    for s in (-1, 1):
        pts = [V((s * x_(y), y, z)) for z, y in prof]; cz = V((s * hw, .5, 0))
        bas = [p for p in pts if p.y <= 1.021]; 
        q = [V((s * hw, .28, -L / 2)), V((s * hw, .28, L / 2)), V((s * hw, .66, L / 2)), V((s * hw, .84, L / 2 - .12)), V((s * hw, .98, L * .25)), V((s * hw, 1.0, -L * .36)), V((s * hw, .95, -L / 2 + .1)), V((s * hw, .80, -L / 2))]
        for k in range(1, 7): m.p_face([q[0], q[k], q[k + 1]][::s * -1], KEY, LAQUE)
        q = [V((s * hw, .98, L * .25)), V((s * x_(H), H, L * .10)), V((s * x_(H), H - .02, -L * .28)), V((s * hw, 1.0, -L * .36))]; m.p_face(q[::s], VERRE, VITRE)
        m.box((s * (hw - .10), 1.25, -L * .06), (.06, .56, .07), SOMBRE, LAQUE, Matrix.Rotation(s * .28, 3, 'Z')); m.box((s * (hw + .09), 1.02, L * .20), (.18, .12, .08), KEY, LAQUE)
        for z in (-L * .31, L * .31): m.cyl((s * (hw - .16), .24, z), (s * (hw + .015), .24, z), .32, GOMME, NOIR, 16); m.cyl((s * (hw - .02), .24, z), (s * (hw + .022), .24, z), .19, ZINC, GALVA, 10)
        m.box((s * .62, .68, L / 2 - .02), (.34, .14, .06), (.75, .78, .80), VITRE); m.box((s * .70, .78, -L / 2 - .005), (.20, .16, .04), (.45, .02, .02), LAQUE)
        m.box((s * .62, H + .02, -L * .09), (.05, .06, L * .34), SOMBRE, TOLE)
    m.box((0, .42, L / 2 + .01), (1.70, .20, .08), SOMBRE, LAQUE); m.box((0, .44, -L / 2 - .01), (1.70, .20, .08), SOMBRE, LAQUE); m.box((0, .56, L / 2 + .03), (.50, .11, .02), (.62, .62, .60), LAQUE)
    e = .10 if neuve else .30; hwt = x_(H)      # neige : sur le toit, le capot, le pare-brise ; plus la voiture est ancienne, moins on la voit
    coussin(m, -hwt - .02, hwt + .02, -L * .29, L * .11, H + .0, e, 6, 7, g, .28)
    n = 6; f = lambda u, z, y, d: V((u * x_(y) * .97, y + d + .02 * bruit(u * 3, z * 2, g), z)); R1 = [(L * .10, H, e * .85), (L * .175, (H + .98) / 2 + .02, e * .55), (L * .25, .98, e * .9), (L * .37, .91, e * 1.0), (L / 2 - .10, .84, e * .75), (L / 2 + .02, .70, .0)]
    if neuve: R1 = R1[2:]; R1[0] = (L * .25, .98, .01)
    for (z0, y0, d0), (z1, y1, d1) in zip(R1, R1[1:]):
        for i in range(n): u0, u1 = -1 + 2 * i / n, -1 + 2 * (i + 1) / n; k = lambda u: .25 if abs(u) > .99 else 1.0; m.quad(f(u0, z0, y0, d0 * k(u0)), f(u0, z1, y1, d1 * k(u0)), f(u1, z1, y1, d1 * k(u1)), f(u1, z0, y0, d0 * k(u1)), BLANC, NEIGE)
    for s in (-1, 1): coussin(m, s * hw - .28, s * hw + .28, -L / 2 - .1, L / 2 + .1, -.12, .30 if neuve else .48, 4, 9, g + s, .30)      # bourrelet au pied : elle n'a pas bougé depuis la dernière chute
    m.fini(nom)
    m = G(); m.box((0, .62, 0), (1.76, .74, L), KEY, LAQUE); m.box((0, 1.22, -L * .07), (1.44, .52, L * .46), VERRE_L, LAQUE); m.box((0, H + e * .4, -L * .09), (1.42, e * .9 + .1, L * .42), BLANC, NEIGE, bev=.05); m.box((0, .99, L * .36), (1.66, e * .8, L * .26), BLANC, NEIGE)
    for z in (-L * .31, L * .31): m.box((0, .24, z), (1.80, .52, .56), GOMME, NOIR)
    m.fini(nom + "_l", loin=True)
voiture("Voiture0", 1.0, 4.15, 1.46, False); voiture("Voiture1", 2.6, 4.45, 1.74, False); voiture("Voiture2", 4.1, 4.25, 1.50, True)
bpy.ops.object.select_all(action='SELECT')
bpy.ops.export_scene.gltf(filepath=sys.argv[-1], export_format='GLB', use_selection=True, export_yup=True, export_vertex_color='ACTIVE', export_animations=False)
