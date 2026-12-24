"""Rochers taillés dans des bancs de schiste. Usage : python make_roches.py data [style]   (pip install bpy scikit-image) ; style 3 : celui du jeu ; 1, réaliste, et 2, lisible, ont été essayés le 2026-12-24
Écrit data/roches.bin (quatre blocs, quatre finesses : sommets, normales, ombre propre et neige) et data/roches_sdf.f16 (volume de collision), relus par rocks.gd.
Hauteur = Y, rayon du bloc 1, neige du sol vers y = 0,12. La neige posée dessus fait partie du bloc : on marche sur ce qu'on voit."""
import bpy, bmesh, math, sys, os, struct
import numpy as np
from mathutils import Vector, Matrix
from mathutils.bvhtree import BVHTree
from scipy.ndimage import gaussian_filter, distance_transform_edt, map_coordinates
from skimage.measure import marching_cubes
STEP, LO, NN = 0.064, np.array([-1.76, -1.04, -1.76]), (56, 47, 56)      # repris dans scripts/rocks.gd
# blocs : [demi-largeurs, hauteur, penchant, pointe, éclats voisins…] ; taille : nombre de bancs, coins tombés, retrait ; neige : épaisseur
BLOCS = [
    dict(seed=3, corps=[((0, 0), (.86, .72), 1.00, (.26, .06), .34), ((.72, .30), (.46, .44), .52, (.28, .10), .42)], banc=(58, 20)),
    dict(seed=11, corps=[((0, 0), (.66, .58), 1.50, (.20, .02), .20), ((-.62, .12), (.50, .42), .84, (.16, .05), .30), ((.34, -.48), (.40, .34), .56, (.20, 0), .36)], banc=(62, 70)),
    dict(seed=23, corps=[((0, 0), (1.12, .66), .70, (.34, .10), .50), ((-.74, .36), (.48, .46), .58, (.22, 0), .42)], banc=(38, 200)),
    dict(seed=37, corps=[((0, 0), (.88, .62), 1.12, (.24, .05), .36), ((.22, -.62), (.46, .40), .50, (.28, 0), .40), ((-.70, -.10), (.36, .38), .62, (.18, .06), .34)], banc=(50, 310))]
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
        S = STYLES[st]; f = open(os.path.join(D, 'roches.bin'), 'wb'); vol = []
        for b in BLOCS:
            vide(); Ts, plein = roche(b, *S['taille']); r = np.random.default_rng(1)
            Ns = neige(Ts[0], S['neige'], S['pente'], (220, 70, 18, 0))
            if isinstance(Ns, tuple): Ns = [Ns] * 4
            T = np.concatenate([Ts[0], Ns[0][0]]); B = arbre(T); BC = arbre(np.concatenate([plein, Ns[0][0]]))
            for T0, (Tn, Nn) in zip(Ts, Ns):
                nr = np.repeat(normales(T0), 3, 0); P = np.concatenate([T0.reshape(-1, 3), Tn.reshape(-1, 3)]); N = np.concatenate([nr, Nn.reshape(-1, 3)]); c = np.concatenate([T0.mean(1).repeat(3, 0), Tn.mean(1).repeat(3, 0)])
                ao = ombre(P * .9 + c * .1, N, B, r); g = np.concatenate([np.zeros(len(T0) * 3), np.ones(len(Tn) * 3)])
                if not len(Tn) and len(Ns[0][0]):      # de très loin, plus de second maillage : la neige est une couleur des faces qu'elle couvre
                    BN = arbre(Ns[0][0]); w = r.dirichlet(np.ones(3), 24); k = np.array([np.mean([BN.ray_cast(Vector(q - np.array([0, .12, 0])), Vector((0, 1, 0)), .45)[0] is not None for q in w @ t]) for t in T0]); g = np.repeat(((k > .45) & (normales(T0)[:, 1] > .1)) * 1.0, 3)
                P = P.reshape(-1, 3, 3)[:, ::-1].reshape(-1, 3); N = N.reshape(-1, 3, 3)[:, ::-1].reshape(-1, 3); ao = ao.reshape(-1, 3)[:, ::-1].ravel()      # face avant de Godot : sens horaire
                ecrit(f, P, N, ao, g, np.concatenate([np.zeros(len(T0) * 3), np.ones(len(Tn) * 3)]), T0 is Ts[0])
            Q = np.stack(np.meshgrid(*[LO[i] + STEP * np.arange(NN[i]) for i in range(3)], indexing='ij'), -1).reshape(-1, 3); d = np.array([BC.find_nearest(Vector(q))[3] for q in Q])
            w = np.abs(tours(Q, plein)) > .5
            if len(Ns[0][0]): w |= np.abs(tours(Q, Ns[0][0])) > .5
            d[w] *= -1; vol.append(d.astype('<f2')); print('style', st, 'bloc', b['seed'], [len(t) for t in Ts], [len(t[0]) for t in Ns], 'bornes', T.min((0, 1)).round(2), T.max((0, 1)).round(2), 'dedans %.1f %%' % (100 * w.mean()))
        f.close(); np.concatenate(vol).tofile(os.path.join(D, 'roches_sdf.f16'))
