"""Rochers taillés dans des bancs de schiste. Usage : python make_roches.py data [style]   (pip install bpy scikit-image) ; style 3 : celui du jeu ; 1, réaliste, et 2, lisible, ont été essayés le 2026-12-24
Écrit data/roches.bin (quatre blocs, quatre finesses : sommets, normales, ombre propre et neige) et data/roches_sdf.f16 (volume de collision), relus par rocks.gd ; à la suite, quatre grands massifs (rayon de plus de 3,2 m), et leur volume plus fin dans data/roches_grands.f16.
Hauteur = Y, rayon du bloc 1, neige du sol vers y = 0,12. La neige posée dessus fait partie du bloc : on marche sur ce qu'on voit. À faire suivre de make_roches_loin.py data, qui refait la finesse vue entre 36 et 200 m."""
import bpy, bmesh, math, sys, os, struct
import numpy as np
from mathutils import Vector, Matrix
from mathutils.bvhtree import BVHTree
from scipy.ndimage import gaussian_filter, distance_transform_edt, map_coordinates
from skimage.measure import marching_cubes
STEP, LO, NN = 0.064, np.array([-1.76, -1.04, -1.76]), (56, 47, 56)      # repris dans scripts/rocks.gd
STEP2, NN2 = 0.044, (81, 67, 81)      # les massifs : mailles de 45 cm pour un bloc de 10 m
FINESSES, MANTEAU = (4000, 440, 110, 34), (500, 90, 24, 0)
FINESSES1, MANTEAU1 = (620, 200, 56, 20), (170, 60, 16, 0)      # les blocs
# blocs : [demi-largeurs, hauteur, penchant, pointe, éclats voisins…] ; taille : nombre de bancs, coins tombés, retrait ; neige : épaisseur
BLOCS = [      # mêmes écritures que les massifs, plus bas : un ou deux morceaux trapus, gros bancs, peu de cassures
    dict(seed=203, banc=(16, 20), pas=.27, corps=[((0, 0), (.88, .72), .98, (.18, .05), 6), ((.66, .30), (.46, .44), .54, (.18, .08), 5)]),
    dict(seed=211, banc=(24, 70), pas=.25, corps=[((0, 0), (.70, .62), 1.36, (.12, .02), 6), ((-.56, .12), (.50, .44), .80, (.10, .05), 5), ((.34, -.46), (.42, .36), .54, (.14, 0), 5)]),
    dict(seed=223, banc=(10, 200), pas=.21, corps=[((0, 0), (1.12, .74), .70, (.20, .08), 7), ((-.70, .36), (.50, .48), .56, (.14, 0), 5)]),
    dict(seed=237, banc=(20, 310), pas=.26, corps=[((0, 0), (.86, .66), 1.10, (.16, .05), 6), ((.22, -.60), (.48, .42), .54, (.16, 0), 5), ((-.66, -.10), (.40, .40), .62, (.12, .06), 5)])]
# grands blocs (rayon de plus de 3,2 m) : à cette taille, une seule pierre fait un pavé lisse. Ce sont des massifs : plusieurs aiguilles pointues, débitées en bancs et en joints, dont des morceaux manquent.
# corps : [centre, demi-largeurs, hauteur, penchant, côtés] ; banc : inclinaison et direction des bancs (degrés) ; pas : épaisseur moyenne d'un banc
GRANDS = [
    dict(seed=103, banc=(28, 20), pas=.115, corps=[((0, 0), (.80, .62), 1.10, (.20, .04), 7), ((.62, .20), (.46, .46), .70, (.22, .10), 6), ((-.58, .22), (.48, .40), .62, (.14, -.06), 6), ((.12, -.52), (.54, .36), .48, (.16, -.04), 6)]),
    dict(seed=112, banc=(38, 70), pas=.105, corps=[((0, .02), (.62, .56), 1.58, (.12, .02), 7), ((-.40, .20), (.48, .42), 1.05, (.08, .05), 6), ((.40, -.26), (.46, .40), .84, (.14, -.04), 6), ((-.14, -.52), (.52, .34), .56, (.10, -.06), 6), ((.56, .40), (.36, .36), .50, (.16, .08), 5)]),
    dict(seed=123, banc=(20, 200), pas=.095, corps=[((-.10, 0), (1.05, .60), .76, (.22, .08), 8), ((.60, -.10), (.50, .46), .92, (.20, .04), 6), ((-.78, .22), (.44, .46), .56, (.14, 0), 6), ((.10, .48), (.62, .36), .44, (.20, .08), 6)]),
    dict(seed=137, banc=(33, 310), pas=.110, corps=[((0, 0), (.74, .58), 1.26, (.16, .05), 7), ((.30, -.50), (.52, .42), .70, (.16, 0), 6), ((-.60, -.06), (.44, .46), .88, (.12, .06), 6), ((.56, .30), (.44, .42), .56, (.18, .06), 5)])]
STYLES = {1: dict(taille=(7, 6, .34), neige=.055, pente=.72), 2: dict(taille=(3, 1, .22), neige=.15, pente=.60), 3: dict(taille=(6, 4, .30), neige=.105, pente=.64)}

def vide(): bpy.ops.wm.read_factory_settings(use_empty=True)
def objet(bm, nom):
    me = bpy.data.meshes.new(nom); bm.to_mesh(me); bm.free(); o = bpy.data.objects.new(nom, me); bpy.context.scene.collection.objects.link(o); return o
def coque(pts):
    bm = bmesh.new(); vs = [bm.verts.new(p) for p in pts]; bmesh.ops.convex_hull(bm, input=vs)
    bmesh.ops.delete(bm, geom=[v for v in bm.verts if not v.link_faces], context='VERTS'); bmesh.ops.recalc_face_normals(bm, faces=bm.faces); return bm
def eclat(r, c, w, h, pen, pointe, n=6):
    """pyramide tronquée de travers : base anguleuse, arête sommitale en biseau. Repère Blender (Z haut)"""
    c = Vector((c[0], c[1], 0)); pen = Vector((pen[0], pen[1], 0)); rot = r.uniform(0, 6.28); pts = []
    for z, q in ((-.62, 1.0), (r.uniform(.28, .42), r.uniform(.82, .94)), (r.uniform(.60, .72), r.uniform(.50, .64))):
        for i in range(n):
            a = rot + 2 * math.pi * (i + r.uniform(-.24, .24)) / n; pts.append(c + Vector((w[0] * q * math.cos(a), w[1] * q * math.sin(a), h * z)) + pen * h * z)
    a = r.uniform(0, 6.28); e = Vector((math.cos(a) * w[0], math.sin(a) * w[1], 0)) * pointe * .8
    pts += [c + Vector((0, 0, h)) + pen * h + e, c + Vector((0, 0, h * r.uniform(.82, .94))) + pen * h - e, c + Vector((0, 0, h * r.uniform(.72, .86))) + pen * h + Vector((e.y, -e.x, 0))]
    return coque(pts)
def bool_(a, b, op):
    m = a.modifiers.new('b', 'BOOLEAN'); m.object = b; m.operation = op; m.solver = 'MANIFOLD'; bpy.context.view_layer.objects.active = a
    dg = bpy.context.evaluated_depsgraph_get(); me = bpy.data.meshes.new_from_object(a.evaluated_get(dg)); a.modifiers.clear(); a.data = me; bpy.data.objects.remove(b)
def taille(bm, p, n):
    """garde ce qui est derrière le plan (p, n) et referme"""
    g = bmesh.ops.bisect_plane(bm, geom=bm.verts[:] + bm.edges[:] + bm.faces[:], dist=1e-5, plane_co=p, plane_no=n, clear_outer=True); e = [x for x in g['geom_cut'] if isinstance(x, bmesh.types.BMEdge)]
    if e: bmesh.ops.contextual_create(bm, geom=e)
def roche(b, bancs, coupes, recul):
    """chaque éclat est débité en bancs parallèles, plus ou moins en retrait : des marches franches, toutes dans le même sens, comme du schiste ; puis quelques coins tombés"""
    r = np.random.default_rng(b['seed']); o = None; pl, az = map(math.radians, b['banc']); nb = Vector((math.sin(pl) * math.cos(az), math.sin(pl) * math.sin(az), math.cos(pl))); j1 = nb.cross(Vector((math.sin(az + .4), math.cos(az), .2))).normalized(); j2 = nb.cross(j1)
    for k, c in enumerate(b['corps']):
        h = eclat(r, *c); t = [v.co.dot(nb) for v in h.verts]; lo, hi = min(t), max(t); n = bancs if k == 0 else max(2, bancs // 2); u = np.cumsum(r.uniform(.5, 1.6, n)); u = np.concatenate([[0], u / u[-1]]); m = sum((v.co for v in h.verts), Vector()) / len(h.verts)
        for i in range(n):
            q = h.copy(); a, e = lo + (hi - lo) * u[i], lo + (hi - lo) * u[i + 1]
            if i > 0: taille(q, nb * (a - .03), -(nb + Vector(r.normal(0, .02, 3))).normalized())
            if i < n - 1: taille(q, nb * e, (nb + Vector(r.normal(0, .02, 3))).normalized())
            for d in (j1, -j1, j2, -j2):
                x = (d + Vector(r.normal(0, .10, 3))).normalized(); z = [v.co.dot(x) for v in q.verts]
                if z and r.random() < .75: taille(q, x * (max(z) - (max(z) - min(z)) * float(r.uniform(0, recul))), x)
            if len(q.faces) < 4: q.free(); continue
            bmesh.ops.recalc_face_normals(q, faces=q.faces); q = objet(q, 'q')
            if o is None: o = q
            else: bool_(o, q, 'UNION')
        # peu de bancs : un socle garde la base large, sinon le bloc a l'air posé sur sa pointe
        if k == 0 and bancs < 4: q = h.copy(); taille(q, Vector((0, 0, .13 + .10 * r.random())), Vector((nb.x * .30, nb.y * .30, 1)).normalized()); bmesh.ops.recalc_face_normals(q, faces=q.faces); bool_(o, objet(q, 'socle'), 'UNION')
        h.free()
    for i in range(coupes):
        R = np.random.default_rng(b['seed'] * 100 + i); bm = bmesh.new(); bm.from_mesh(o.data); F = [f for f in bm.faces if f.calc_center_median().z > .05]; A = np.array([f.calc_area() * (.35 + max(0, f.calc_center_median().z)) for f in F]); f = F[R.choice(len(F), p=A / A.sum())]
        v = [x.co for x in f.verts]; wt = R.dirichlet(np.ones(len(v))); p = sum((x * float(t) for x, t in zip(v, wt)), Vector()); n = f.normal.copy(); bm.free()
        ax = [(a + Vector(R.normal(0, .07, 3))).normalized() for a in (nb, j1, j2)]; ax = [a if a.dot(n) + a.z * .25 > 0 else -a for a in ax]; q = p - n * float(R.uniform(.05, .15)); L = [float(x) for x in R.uniform((.35, .5, .5), (.8, 1.1, 1.1))]
        c = coque([q + ax[0] * (a * L[0]) + ax[1] * (e * L[1]) + ax[2] * (d * L[2]) for a in (0, 1) for e in (0, 1) for d in (0, 1)]); bool_(o, objet(c, 'c'), 'DIFFERENCE')
    bm = bmesh.new(); bm.from_mesh(o.data); bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=.012); bmesh.ops.dissolve_limit(bm, angle_limit=math.radians(4), verts=bm.verts, edges=bm.edges)
    # morceaux détachés trop petits : enlevés
    bmesh.ops.triangulate(bm, faces=bm.faces); bmesh.ops.dissolve_degenerate(bm, dist=.004, edges=bm.edges); bmesh.ops.triangulate(bm, faces=bm.faces)
    vus = set(); iles = []
    for f in bm.faces:
        if f in vus: continue
        pile = [f]; ile = []; vus.add(f)
        while pile:
            g = pile.pop(); ile.append(g)
            for e in g.edges:
                for h in e.link_faces:
                    if h not in vus: vus.add(h); pile.append(h)
        iles.append(ile)
    iles.sort(key=lambda l: -sum(f.calc_area() for f in l)); print('  îlots', [round(sum(f.calc_area() for f in l), 2) for l in iles][:6])
    for ile in iles[1:]: bmesh.ops.delete(bm, geom=ile, context='FACES')
    o = objet(bm, 'fini'); out = []
    for q in (1.0, .40, .12, .045):      # finesses : la même pierre, de moins en moins de faces
        if q < 1: md = o.modifiers.new('d', 'DECIMATE'); md.ratio = q
        me = bpy.data.meshes.new_from_object(o.evaluated_get(bpy.context.evaluated_depsgraph_get())); o.modifiers.clear(); bm = bmesh.new(); bm.from_mesh(me); bmesh.ops.triangulate(bm, faces=bm.faces); bm.normal_update()
        T = np.array([[[v.co.x, v.co.z, -v.co.y] for v in f.verts] for f in bm.faces]); bas = np.array([f.normal.z < -.5 and f.calc_center_median().z < -.25 for f in bm.faces]); bm.free(); out.append(T[~bas])      # vers Y haut ; le dessous n'est jamais vu
        if q == 1: plein = T
    return out, plein
def massif(b, faces):
    """grand bloc : volume calculé point par point (repère du jeu, Y haut), puis mailles simplifiées. Rend les finesses et le volume plein"""
    r = np.random.default_rng(b['seed']); s = .026; ax = [np.arange(-1.74, 1.74, s), np.arange(-.62, 1.90, s), np.arange(-1.74, 1.74, s)]; P = np.stack(np.meshgrid(*ax, indexing='ij'), -1).astype('f4')
    pl, az = map(math.radians, b['banc']); nb = np.array([math.sin(pl) * math.cos(az), math.cos(pl), math.sin(pl) * math.sin(az)]); j1 = np.cross(nb, (math.sin(az + .4), .2, math.cos(az))); j1 /= np.linalg.norm(j1); j2 = np.cross(nb, j1); C = P @ nb; A = P @ j1; E = P @ j2; tout = np.full(C.shape, 9.0, 'f4')
    onde = lambda k: sum(np.sin(P @ r.normal(0, k, 3) + r.uniform(0, 6.28)) for _ in range(3)) / 3
    C += .02 * onde(2.2); A += .03 * onde(2.5); E += .03 * onde(2.5)
    fins = np.cumsum(r.uniform(.5, 1.5, 256) * b['pas'] * .34) - 2.2; gf = r.uniform(-1, 1, 256)      # feuillets, dans chaque banc
    for (cx, cz), (wx, wz), h, (px, pz), n in b['corps']:
        d = np.full(C.shape, -9.0, 'f4'); y = P[..., 1]; X = P[..., 0] - cx - px * y; Z = P[..., 2] - cz - pz * y; rot = r.uniform(0, 6.28)
        for i in range(n):      # deux pentes par côté : un pied presque droit, puis un pan qui monte à la crête ; les pans ne se rejoignent pas en un seul point
            a = rot + 2 * math.pi * (i + r.uniform(-.28, .28)) / n; c, q = math.cos(a), math.sin(a); w = 1 / math.hypot(c / wx, q / wz) * r.uniform(.84, 1.04); v = X * c + Z * q
            t = math.radians(r.uniform(4, 12)); d = np.maximum(d, (v - w) * math.cos(t) + y * math.sin(t)); hh = h * r.uniform(.94, 1.22); t = math.atan2(w * r.uniform(.86, 1.0), hh * .92); d = np.maximum(d, v * math.cos(t) + (y - hh) * math.sin(t))
        lim = np.concatenate([[-9], np.cumsum(r.uniform(.45, 1.75, 60) * b['pas']) - 1.9]); k = np.searchsorted(lim, C); g = r.uniform(-.070, .050, 64) * np.where(np.arange(64) % 2, 1, .4); f = np.minimum(C - lim[k - 1], np.append(lim, 9)[k] - C); haut = np.clip((h * 1.02 - y) / (.66 * h), .16, 1) * min(1, (wx + wz) / 1.05); rel = g[k] * haut      # près de la pointe, un banc en retrait ferait un chapeau, un bloc tombé une tige : la pointe reste d'une pièce, feuilletée
        q = np.searchsorted(fins, C); rel = rel + gf[q % 256] * .015 * (.5 + .5 * haut)
        for U, m in ((A, .34), (E, .30)):      # joints : chaque banc a les siens
            u = U / (m * r.uniform(.7, 1.5, 64)[k]) + r.uniform(0, 1, 64)[k]; e = np.floor(u).astype(int); f = np.minimum(f, np.abs(u - np.round(u)) * m); H = r.uniform(-1, 1, (64, 64)); w = H[k, e & 63]; rel = rel + w * .032 * haut - (w > .74) * .100 * np.clip((haut - .60) * 4, 0, 1)
        d = d - rel + np.clip(1 - f / .022, 0, 1) * .020; tout = np.minimum(tout, d)
    out = []
    for q, u in zip(faces, (1, 1, 4, 4)):      # de loin, on repart d'un volume grossi : les mailles fines ne se simplifient pas assez
        W = tout if u == 1 else gaussian_filter(tout, 1.6)[::u, ::u, ::u] - .012; v, f, _, _ = marching_cubes(W, 0.0); v = v * s * u + np.array([a[0] for a in ax]); v = np.stack([v[:, 0], -v[:, 2], v[:, 1]], 1); bm = bmesh.new(); vs = [bm.verts.new(p) for p in v]; bm.verts.index_update()
        for t in f:
            try: bm.faces.new([vs[i] for i in t])
            except ValueError: pass
        bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=.004 * u); bmesh.ops.recalc_face_normals(bm, faces=bm.faces); vus = set(); iles = []
        for t in bm.faces:
            if t in vus: continue
            pile = [t]; ile = []; vus.add(t)
            while pile:
                a = pile.pop(); ile.append(a)
                for e in a.edges:
                    for h in e.link_faces:
                        if h not in vus: vus.add(h); pile.append(h)
            iles.append(ile)
        iles.sort(key=len)
        for i in iles[:-1]: bmesh.ops.delete(bm, geom=i, context='FACES')
        o = objet(bm, 'massif'); md = o.modifiers.new('d', 'DECIMATE'); md.ratio = q / len(o.data.polygons); me = bpy.data.meshes.new_from_object(o.evaluated_get(bpy.context.evaluated_depsgraph_get())); bpy.data.objects.remove(o); bm = bmesh.new(); bm.from_mesh(me); bmesh.ops.triangulate(bm, faces=bm.faces); bm.normal_update()
        if bm.calc_volume(signed=True) < 0: bmesh.ops.reverse_faces(bm, faces=bm.faces); bm.normal_update()      # recalc_face_normals retourne parfois tout le bloc : la carte n'en dessinait plus que des éclats du fond (un massif sur quatre, jusqu'au 2026-12-31)
        T = np.array([[[v.co.x, v.co.z, -v.co.y] for v in f.verts] for f in bm.faces]); bas = np.array([f.calc_center_median().z < -.42 or f.normal.z < -.5 and f.calc_center_median().z < -.25 for f in bm.faces]); bm.free(); out.append(T[~bas])
        if not len(out) > 1: plein = T
    return out, plein, lambda Q: map_coordinates(tout, [(Q[:, i] - ax[i][0]) / s for i in range(3)], order=1, mode='nearest') < 0
def arbre(T): return BVHTree.FromPolygons([tuple(p) for p in T.reshape(-1, 3)], [(3 * i, 3 * i + 1, 3 * i + 2) for i in range(len(T))])
def neige(T, ep, pente, faces):
    """manteau posé sur les replats : arrondi, aminci au bord, un peu débordant"""
    B = arbre(T); s = .045; g = np.arange(-1.7, 1.7 + 1e-6, s); ys = np.arange(-.3, 1.9, s); n = len(g); Z = np.full((n, n), -1.0)
    for i, x in enumerate(g):
        for j, z in enumerate(g):
            h = B.ray_cast(Vector((x, 2.5, z)), Vector((0, -1, 0)))
            if h[0] is not None: Z[i, j] = h[0].y
    ok = Z > -.2; m = np.where(ok, Z, 0); w = gaussian_filter(ok.astype(float), 1.4); zs = gaussian_filter(m, 1.4) / np.maximum(w, .05); gx, gz = np.gradient(np.where(ok, zs, zs), s); ny = 1 / np.sqrt(1 + gx ** 2 + gz ** 2)
    saut = np.maximum(np.abs(np.gradient(np.where(ok, Z, -.6), s)[0]), np.abs(np.gradient(np.where(ok, Z, -.6), s)[1])); bord = distance_transform_edt(ok & (saut < 2.6)) * s
    d = ep * np.clip((ny - pente) / .16, 0, 1.25) * np.clip(bord / (.06 + ep), 0, 1) ** .5 * ok; d = gaussian_filter(d, .8)
    X, Y, W = np.meshgrid(np.arange(n), ys, np.arange(n), indexing='ij'); zz = Z[X, W]; dd = d[X, W]
    V = ((Y < zz + dd) & (Y > zz - .11 - .5 * dd) & (dd > ep * .22)).astype(float); V = gaussian_filter(V, 1.05)
    if V.max() < .5: return np.zeros((0, 3, 3)), np.zeros((0, 3, 3))
    v, f, _, _ = marching_cubes(V, .42); v = v * s + np.array([g[0], ys[0], g[0]]); f = f[:, ::-1]
    bm = bmesh.new(); vs = [bm.verts.new(p) for p in v]
    for t in f:
        try: bm.faces.new([vs[i] for i in t])
        except ValueError: pass
    o = objet(bm, 'neige'); out = []
    for k in faces:
        if k == 0: out.append((np.zeros((0, 3, 3)), np.zeros((0, 3, 3)))); continue
        md = o.modifiers.new('d', 'DECIMATE'); md.ratio = min(1.0, k / max(1, len(f))); dg = bpy.context.evaluated_depsgraph_get(); me = bpy.data.meshes.new_from_object(o.evaluated_get(dg)); o.modifiers.clear()
        bm = bmesh.new(); bm.from_mesh(me); bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        cache = [q for q in bm.faces if all((B.ray_cast(x.co + Vector((0, 3, 0)), Vector((0, -1, 0)))[0] or Vector((0, -9, 0))).y > x.co.y + .03 for x in q.verts)]; bmesh.ops.delete(bm, geom=cache, context='FACES')      # dessous caché dans la pierre
        bmesh.ops.triangulate(bm, faces=bm.faces); bm.normal_update(); out.append((np.array([[tuple(x.co) for x in q.verts] for q in bm.faces]).reshape(-1, 3, 3), np.array([[tuple(x.normal) for x in q.verts] for q in bm.faces]).reshape(-1, 3, 3))); bm.free()
    return out
def ombre(P, N, B, r):
    """part de ciel vue depuis chaque sommet, sol compris"""
    d = r.normal(size=(40, 3)); d /= np.linalg.norm(d, axis=1)[:, None]; out = np.zeros(len(P))
    for i, (p, n) in enumerate(zip(P, N)):
        e = np.where((d @ n)[:, None] < 0, -d, d); a = e @ n; k = 0.0; q = Vector(p + n * .012)
        for v, c in zip(e, a):
            h = B.ray_cast(q, Vector(v), 1.1); k += c * ((min(1, h[3] / 1.1) * .8 if h[0] is not None else 1.0) if v[1] > -.05 or p[1] > .9 else .8)
        out[i] = k / a.sum()
    return out
def normales(T): n = np.cross(T[:, 1] - T[:, 0], T[:, 2] - T[:, 0]); return n / np.maximum(np.linalg.norm(n, axis=1), 1e-9)[:, None]
def tours(P, T):
    s = np.zeros(len(P))
    for a, b, c in T:
        A, B, C = a - P, b - P, c - P; la, lb, lc = (np.linalg.norm(x, axis=1) for x in (A, B, C))
        s += 2 * np.arctan2(np.einsum('ij,ij->i', A, np.cross(B, C)), la * lb * lc + (A * B).sum(1) * lc + (B * C).sum(1) * la + (C * A).sum(1) * lb)
    return s / (4 * np.pi)

def ecrit(f, P, N, ao, g, doux, fin):
    """un modèle : sommets partagés (trois à cinq fois moins de calculs à l'écran) ; la pierre est à facettes, dont la carte retrouve la pente, le manteau de neige garde sa normale arrondie (doux)"""
    k = np.concatenate([np.round(P * 500), np.round(ao * 3 * fin)[:, None], g[:, None], doux[:, None], np.round(N * 20) * doux[:, None]], 1).astype(int); _, inv, nb = np.unique(k, axis=0, return_inverse=True, return_counts=True); inv = inv.ravel()
    m = lambda x: np.stack([np.bincount(inv, x[:, i]) / nb for i in range(x.shape[1])], 1); n = m(N); n /= np.maximum(np.linalg.norm(n, axis=1), 1e-9)[:, None]
    f.write(struct.pack('<II', len(nb), len(inv))); f.write(m(P).astype('<f4').tobytes()); f.write(n.astype('<f4').tobytes()); f.write(m(np.stack([ao, g, doux, g * 0 + 1], 1)).astype('<f4').tobytes()); f.write(inv.astype('<i4').tobytes())

if __name__ == '__main__':
    D = sys.argv[1]
    for st in [int(sys.argv[2]) if len(sys.argv) > 2 else 3]:
        S = STYLES[st]; f = open(os.path.join(D, 'roches.bin'), 'wb'); vol, vol2 = [], []
        for b in BLOCS + GRANDS:
            vide(); gros = b in GRANDS; r = np.random.default_rng(1); dans = None
            Ts, plein, dans = massif(b, FINESSES if gros else FINESSES1)
            Ns = neige(Ts[0], .06 if gros else .085, S['pente'], MANTEAU if gros else MANTEAU1)
            if isinstance(Ns, tuple): Ns = [Ns] * 4
            T = np.concatenate([Ts[0], Ns[0][0]]); B = arbre(T); BC = arbre(np.concatenate([plein, Ns[0][0]]))
            for T0, (Tn, Nn) in zip(Ts, Ns):
                nr = np.repeat(normales(T0), 3, 0); P = np.concatenate([T0.reshape(-1, 3), Tn.reshape(-1, 3)]); N = np.concatenate([nr, Nn.reshape(-1, 3)]); c = np.concatenate([T0.mean(1).repeat(3, 0), Tn.mean(1).repeat(3, 0)])
                ao = ombre(P * .9 + c * .1, N, B, r); g = np.concatenate([np.zeros(len(T0) * 3), np.ones(len(Tn) * 3)])
                if not len(Tn) and len(Ns[0][0]):      # de très loin, plus de second maillage : la neige est une couleur des faces qu'elle couvre
                    BN = arbre(Ns[0][0]); w = r.dirichlet(np.ones(3), 24); k = np.array([np.mean([BN.ray_cast(Vector(q - np.array([0, .12, 0])), Vector((0, 1, 0)), .45)[0] is not None for q in w @ t]) for t in T0]); g = np.repeat(((k > .45) & (normales(T0)[:, 1] > .1)) * 1.0, 3)
                P = P.reshape(-1, 3, 3)[:, ::-1].reshape(-1, 3); N = N.reshape(-1, 3, 3)[:, ::-1].reshape(-1, 3); ao = ao.reshape(-1, 3)[:, ::-1].ravel()      # face avant de Godot : sens horaire
                ecrit(f, P, N, ao, g, np.concatenate([np.zeros(len(T0) * 3), np.ones(len(Tn) * 3)]), T0 is Ts[0])
            pas, nn = (STEP2, NN2) if gros else (STEP, NN); Q = np.stack(np.meshgrid(*[LO[i] + pas * np.arange(nn[i]) for i in range(3)], indexing='ij'), -1).reshape(-1, 3); d = np.array([BC.find_nearest(Vector(q))[3] for q in Q])
            w = dans(Q)
            if len(Ns[0][0]): w |= np.abs(tours(Q, Ns[0][0])) > .5
            d[w] *= -1; (vol2 if gros else vol).append(d.astype('<f2')); print('style', st, 'bloc', b['seed'], [len(t) for t in Ts], [len(t[0]) for t in Ns], 'bornes', T.min((0, 1)).round(2), T.max((0, 1)).round(2), 'dedans %.1f %%' % (100 * w.mean()))
        f.close(); np.concatenate(vol).tofile(os.path.join(D, 'roches_sdf.f16')); np.concatenate(vol2).tofile(os.path.join(D, 'roches_grands.f16'))
