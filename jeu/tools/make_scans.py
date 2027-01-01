"""Rochers d'Ultra, d'après de vraies pierres scannées. Usage : python tools/make_scans.py data DOSSIER   (pip install bpy libigl)
DOSSIER : scans « mountainside » et « boulder_01 » de Poly Haven (domaine public, CC0), au format gltf 2k, un sous-dossier chacun (https://api.polyhaven.com/files/mountainside donne les adresses).
Écrit data/scans.bin (huit rochers, quatre finesses), data/scans_sdf.f16 et data/scans_grands.f16 (volumes de collision, mêmes grilles que make_roches.py), data/scans_col.webp et data/scans_nor.webp (pente en rouge et vert, creux en bleu).
Mêmes règles que make_roches.py : Y en haut, rayon 1, neige du sol vers y = 0,12 ; 0 à 3 : blocs, 4 à 7 : grands rochers. Relus par rocks.gd. À la suite : import, puis tests/roches.gd -- --scans."""
import bpy, bmesh, sys, os, struct, math
import numpy as np, igl
from mathutils import Matrix, Vector
from mathutils.bvhtree import BVHTree
from scipy.ndimage import map_coordinates, distance_transform_edt, gaussian_filter
from skimage.measure import marching_cubes
from PIL import Image
STEP, LO, NN, STEP2, NN2 = 0.064, np.array([-1.76, -1.04, -1.76]), (56, 47, 56), 0.044, (81, 67, 81)      # comme make_roches.py
M, B = 'mountainside', 'boulder_01'
# 0 à 3, une pierre entière : côté (degrés), hauteur du milieu, demi-largeur, bascule, roulis
SEULS = [(0, .22, .98, 12, 8), (130, .34, 1.0, 62, -14), (215, .16, 1.05, -25, 80), (80, .36, 1.0, 90, 30)]
# 4 à 7, des falaises : chaque corps est taillé par des pans de la grande pierre, comme un cristal ; on ne garde d'un pan que ce qui est derrière tous les autres, les arêtes se ferment donc d'elles-mêmes.
# corps : centre, rayon, hauteur, premier côté, nombre de côtés, pente des côtés (degrés), pente et direction du dessus
GRANDS = [
    [((0, 0), .74, .96, 10, 5, 14, 34, 200), ((.58, .24), .50, .58, 50, 4, 16, 28, 250), ((-.52, .36), .52, .50, 80, 5, 18, 22, 140)],
    [((0, .02), .62, 1.34, 25, 5, 11, 46, 160), ((-.42, .20), .52, .86, 70, 4, 12, 36, 220), ((.44, -.30), .50, .62, 5, 5, 16, 30, 120)],
    [((-.16, 0), .82, .66, 40, 5, 20, 24, 190), ((.60, -.12), .58, .80, 15, 4, 14, 38, 250), ((-.10, .56), .52, .40, 60, 5, 18, 20, 130)],
    [((0, 0), .70, 1.12, 55, 4, 12, 40, 230), ((.30, -.50), .52, .64, 20, 5, 16, 30, 150), ((-.58, -.04), .48, .80, 35, 4, 13, 34, 200)]]
LARGE, HAUTE = .78, .97      # corps resserrés : deux fois moins de place au sol, il faut pouvoir skier entre
PAN, RELIEF = 1.0, .85      # demi-largeur d'un pan, en rayons ; force de son relief
NET = (.19, .96), (.08, .90)      # partie nette de la photo : largeur, hauteur depuis le bas
FACES = {M: (7000, 1900, 320, 80), B: (2600, 800, 200, 50)}

def charge(dos, a):
    bpy.ops.wm.read_factory_settings(use_empty=True); bpy.ops.import_scene.gltf(filepath=f'{dos}/{a}/{a}.gltf'); o = [x for x in bpy.context.scene.objects if x.type == 'MESH']
    assert len(o) == 1; o = o[0]; o.data.transform(o.matrix_world); o.matrix_world = Matrix(); bpy.context.view_layer.objects.active = o
    bm = bmesh.new(); bm.from_mesh(o.data); bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-4); bmesh.ops.triangulate(bm, faces=bm.faces); bm.to_mesh(o.data); bm.free(); o.data.materials.clear(); return o
def finesse(o, n, u0):
    """la même pierre en n faces : sommets (Y en haut), normale arrondie, place dans la photo, par coin de face"""
    md = o.modifiers.new('d', 'DECIMATE'); md.ratio = min(1, n / len(o.data.polygons)); me = bpy.data.meshes.new_from_object(o.evaluated_get(bpy.context.evaluated_depsgraph_get())); o.modifiers.clear()
    bm = bmesh.new(); bm.from_mesh(me); bmesh.ops.triangulate(bm, faces=bm.faces); bm.normal_update(); uv = bm.loops.layers.uv.active; y = lambda v: (v.x, v.z, -v.y)
    P = np.array([[y(l.vert.co) for l in f.loops] for f in bm.faces]); N = np.array([[y(l.vert.normal) for l in f.loops] for f in bm.faces]); U = np.array([[tuple(l[uv].uv) for l in f.loops] for f in bm.faces]); bm.free()
    U[..., 1] = 1 - U[..., 1]; U[..., 0] = (U[..., 0] + u0) * .5; return P, N, U
def rot(ax, d): return np.array(Matrix.Rotation(math.radians(d), 3, ax))
def normales(P):
    q = P.reshape(-1, 3); n = np.repeat(np.cross(P[:, 1] - P[:, 0], P[:, 2] - P[:, 0]), 3, 0); _, i = np.unique(np.round(q * 20000).astype(int), axis=0, return_inverse=True); i = i.ravel(); n = np.stack([np.bincount(i, n[:, k]) for k in range(3)], 1)[i]
    return (n / np.maximum(np.linalg.norm(n, axis=1), 1e-12)[:, None]).reshape(P.shape)
class Pan:
    """la grande pierre vue comme un mur : avancée z en chaque point (x, y) du plan moyen"""
    N = 160
    def __init__(s, lods, boite):
        m, l = boite; k = 2 * PAN / l[0]; s.forme = l[0] / l[1]; s.t = [(P - m) * k for P, _, _ in lods]; A = s.t[0].reshape(-1, 3); c = np.linalg.lstsq(np.c_[A[:, :2], np.ones(len(A))], A[:, 2], rcond=None)[0]
        s.pente = c[:2]
        for T in s.t: T[..., 2] = (T[..., 2] - T[..., :2] @ c[:2] - c[2]) * RELIEF
        V = arbre(s.t[0]); g = np.linspace(-PAN, PAN, s.N); s.h = np.full((s.N, s.N), np.nan)
        for i, x in enumerate(g):
            for j, y in enumerate(g):
                q = V.ray_cast(Vector((x, y, 9)), Vector((0, 0, -1)))[0]
                if q is not None: s.h[i, j] = q.z
        _, (a, b) = distance_transform_edt(np.isnan(s.h), return_indices=True); s.h = s.h[a, b]
    def plie(s, x, y, x0=None, y0=None):
        """place dans la partie nette de la photo (NET) : au-delà, la pierre continue en miroir ; rend aussi le sens des deux axes. x0, y0 : le point qui choisit le côté du miroir (milieu de la face)"""
        out = []; x0, y0 = x if x0 is None else x0, y if y0 is None else y0
        for v, v0, (a, b), z in ((x, x0, NET[0], 1.0), (y, y0, NET[1], s.forme)):
            u, u0 = (.5 + w / (2 * PAN) * z for w in (v, v0)); k = np.floor((u0 - a) / (b - a)); t = (u - a) / (b - a) - k; d = k % 2 == 1; out += [(a + (b - a) * np.where(d, 1 - t, t) - .5) * 2 * PAN / z, np.where(d, -1.0, 1.0)]
        return out
    def devant(s, x, y):
        x, _, y, _ = s.plie(x, y); return map_coordinates(s.h, [(x + PAN) / (2 * PAN) * (s.N - 1), (y + PAN) / (2 * PAN) * (s.N - 1)], order=1, mode='nearest')
def corps(c):
    """plans d'un corps : repère (droite, haut, dehors) et point"""
    (cx, cz), r, h, cap, n, pente, dessus, vers = c; cx, cz, r, h = cx * LARGE, cz * LARGE, r * LARGE, h * HAUTE; out = []; g = np.random.default_rng(int(cap * 7 + n))
    for i in range(n):
        a = cap + 360 * i / n + g.uniform(-13, 13); R = rot('Y', a) @ rot('X', -(pente + g.uniform(-5, 7))) @ rot('Z', g.uniform(-9, 9)); e = math.radians(a); d = r * g.uniform(.82, 1.06); out.append((R, np.array([cx + math.sin(e) * d, g.uniform(-.1, .15), cz + math.cos(e) * d]), 1.0))
    out.append((rot('Y', vers) @ rot('X', -(90 - dessus)) @ rot('Z', g.uniform(-20, 20)), np.array([cx, h * .84, cz]), .45)); return out      # le dessus, moins creusé
def derriere(Q, plans, pan, sauf=-1):
    """de combien un point est à l'intérieur de ce corps (négatif : dehors)"""
    d = np.full(len(Q), 9.0)
    for i, (R, t, k) in enumerate(plans):
        if i != sauf: q = (Q - t) @ R; d = np.minimum(d, pan.devant(q[:, 0], q[:, 1]) * k - q[:, 2])
    return d
def falaise(C, pan):
    """volume taillé par les pans, puis sa surface en plusieurs finesses : [sommets, axe du pan, place dans la photo, droite du pan] ; et le volume (fonction : dedans ?)"""
    L = [corps(c) for c in C]; s = .021; ax = [np.arange(-1.72, 1.72, s), np.arange(-.60, 1.68, s), np.arange(-1.72, 1.72, s)]; Q = np.stack(np.meshgrid(*ax, indexing='ij'), -1); W = np.max([derriere(Q.reshape(-1, 3), p, pan) for p in L], 0).reshape(Q.shape[:3]); W[:, 0] = np.minimum(W[:, 0], -.01)
    v, t, _, _ = marching_cubes(gaussian_filter(W, .6), 0.0); v = v * s + np.array([a[0] for a in ax]); bm = bmesh.new(); vs = [bm.verts.new(p) for p in v]
    for f in t:
        try: bm.faces.new([vs[i] for i in f])
        except ValueError: pass
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces); iles = []; vus = set()
    for f in bm.faces:
        if f in vus: continue
        pile = [f]; ile = []; vus.add(f)
        while pile:
            g = pile.pop(); ile.append(g)
            for e in g.edges:
                for h in e.link_faces:
                    if h not in vus: vus.add(h); pile.append(h)
        iles.append(ile)
    for i in sorted(iles, key=len)[:-1]: bmesh.ops.delete(bm, geom=i, context='FACES')
    if bm.calc_volume(signed=True) < 0: bmesh.ops.reverse_faces(bm, faces=bm.faces)
    me = bpy.data.meshes.new('f'); bm.to_mesh(me); bm.free(); o = bpy.data.objects.new('f', me); bpy.context.scene.collection.objects.link(o); out = []
    for n in FACES[M]:
        md = o.modifiers.new('d', 'DECIMATE'); md.ratio = n / len(me.polygons); x = bpy.data.meshes.new_from_object(o.evaluated_get(bpy.context.evaluated_depsgraph_get())); o.modifiers.clear(); bm = bmesh.new(); bm.from_mesh(x); bmesh.ops.triangulate(bm, faces=bm.faces); P = np.array([[tuple(k.co) for k in f.verts] for f in bm.faces]); bm.free()
        P = P[P[:, :, 1].max(1) > -.57]; P = P[P[:, :, 1].min(1) > -.60 + .02]; c = P.mean(1); k = np.cross(P[:, 1] - P[:, 0], P[:, 2] - P[:, 0]); k /= np.maximum(np.linalg.norm(k, axis=1), 1e-12)[:, None]; T = [q for p in L for q in p]; qui = np.argmax([derriere(c, p, pan) for p in L], 0); d0 = np.cumsum([0] + [len(p) for p in L]); e = np.full((len(T), len(c)), 9.0)
        for j, (R, t, z) in enumerate(T): q = (c - t) @ R; w = (j >= d0[qui]) & (j < d0[qui + 1]); e[j, w] = (np.abs(pan.devant(q[:, 0], q[:, 1]) * z - q[:, 2]) - .10 * (k @ R[:, 2]))[w]      # le pan le plus proche, et qui regarde du même côté
        j = e.argmin(0); R = np.array([x[0] for x in T])[j]; t = np.array([x[1] for x in T])[j]; q = np.einsum('fvi,fij->fvj', P - t[:, None], R); m = q.mean(1, keepdims=True); x, sx, y, sy = pan.plie(q[..., 0], q[..., 1], m[..., 0], m[..., 1])
        U = np.stack([(x + PAN) / (2 * PAN), .5 - y / (2 * PAN) * pan.forme], -1); U = np.clip(U, .003, .997); U[..., 0] *= .5
        out.append([P, np.repeat(R[:, None, :, 2], 3, 1), U, np.concatenate([np.repeat(R[:, None, :, 0], 3, 1) * sx[..., :1, None], np.repeat((sx * sy)[..., :1, None], 3, 1)], -1)])
    bpy.data.objects.remove(o); return out, lambda Q: np.max([derriere(Q, p, pan) for p in L], 0) > 0
def seul(lods, boite, p):
    cap, y, w, bascule, roulis = p; m, l = boite; R = rot('Y', cap) @ rot('X', -bascule) @ rot('Z', roulis); k = 2 * w / max(l[0], l[2]); return [[(P - m) * k @ R.T + np.array([0, y, 0]), N @ R.T, U] for P, N, U in lods]
def rayons(n, r): d = r.normal(size=(n, 3)); return d / np.linalg.norm(d, axis=1)[:, None]
def arbre(T): return BVHTree.FromPolygons([tuple(p) for p in T.reshape(-1, 3)], [(3 * i, 3 * i + 1, 3 * i + 2) for i in range(len(T))])
def dehors(T, V, n, dedans, r):
    """faces qu'on peut voir de l'extérieur, au-dessus du pied : un rayon au moins s'échappe"""
    c = T.mean(1); k = np.cross(T[:, 1] - T[:, 0], T[:, 2] - T[:, 0]); k /= np.maximum(np.linalg.norm(k, axis=1), 1e-12)[:, None]; out = np.zeros(len(T), bool); D = rayons(n, r); D[:, 1] = np.abs(D[:, 1]) - .25
    for i in range(len(T)):
        if T[i, :, 1].max() < -.50: continue
        for sens in (1, -1):
            q = Vector(c[i] + k[i] * .006 * sens); e = D[(D @ k[i]) * sens > .05]
            if any(V.ray_cast(q, Vector(v), 4.0)[0] is None for v in e): out[i] = True; break
    return out
def ciel(P, N, V, r):
    D = rayons(40, r); out = np.zeros(len(P))
    for i, (p, n) in enumerate(zip(P, N)):
        e = D * np.sign(D @ n)[:, None]; a = e @ n; q = Vector(p + n * .015); k = 0
        for v, c in zip(e, a): h = V.ray_cast(q, Vector(v), 1.0); k += c * (1.0 if h[0] is None else min(1, h[3]) * .8)
        out[i] = k / a.sum()
    return out
def ecrit(f, P, N, U, ao, droite=None):
    P, N, U = (x[:, ::-1].reshape(-1, x.shape[-1]) for x in (P, N, U)); ao = ao.reshape(-1, 3)[:, ::-1].ravel()      # face avant de Godot : sens horaire
    _, pr, inv = np.unique(np.concatenate([np.round(P * 4000), np.round(U * 8192), np.round(N * 50) * (droite is not None)] + ([np.round(droite[:, ::-1].reshape(-1, 4) * 50)] if droite is not None else []), 1).astype(int), axis=0, return_index=True, return_inverse=True); inv = inv.ravel(); n = len(pr); nb = np.bincount(inv)
    m = np.stack([np.bincount(inv, N[:, i]) for i in range(3)], 1); m /= np.maximum(np.linalg.norm(m, axis=1), 1e-9)[:, None]
    p, u = P.reshape(-1, 3, 3), U.reshape(-1, 3, 2); e1, e2 = p[:, 1] - p[:, 0], p[:, 2] - p[:, 0]; a, b = u[:, 1] - u[:, 0], u[:, 2] - u[:, 0]; de = a[:, 0] * b[:, 1] - b[:, 0] * a[:, 1]; de = np.where(np.abs(de) < 1e-12, 1e-12, de)[:, None]
    t, bi = (np.repeat(x / np.maximum(np.linalg.norm(x, axis=1), 1e-12)[:, None], 3, 0) for x in ((e1 * b[:, 1:] - e2 * a[:, 1:]) / de, (e2 * a[:, :1] - e1 * b[:, :1]) / de)); t, bi = (np.stack([np.bincount(inv, x[:, i]) for i in range(3)], 1) for x in (t, -bi))      # v descend : la pente verte de la photo monte
    t -= m * (t * m).sum(1)[:, None]; t /= np.maximum(np.linalg.norm(t, axis=1), 1e-9)[:, None]; sg = np.where((np.cross(m, t) * bi).sum(1) < 0, -1.0, 1.0)
    if droite is not None: t, sg = np.split(droite[:, ::-1].reshape(-1, 4)[pr], [3], 1); sg = sg[:, 0]; m = N[pr]      # un pan : photo prise de face, pente donnée dans le repère du pan
    f.write(struct.pack('<II', n, len(inv)))
    for x in (P[pr], m, np.concatenate([t, sg[:, None]], 1), U[pr], np.stack([np.bincount(inv, ao) / nb] * 3 + [np.ones(n)], 1)): f.write(x.astype('<f4').tobytes())
    f.write(inv.astype('<i4').tobytes())
def deface(dos, pan):
    """la grande pierre photographiée de face, sans lumière : couleur, et pente vraie (forme et grain réunis)"""
    bpy.ops.wm.read_factory_settings(use_empty=True); bpy.ops.import_scene.gltf(filepath=f'{dos}/{M}/{M}.gltf'); S = bpy.context.scene; o = [x for x in S.objects if x.type == 'MESH'][0]; b = np.array([o.matrix_world @ Vector(c) for c in o.bound_box]); m = (b.min(0) + b.max(0)) / 2; l = np.ptp(b, 0)
    S.render.engine = 'CYCLES'; S.cycles.samples = 16; S.cycles.use_denoising = False; S.cycles.max_bounces = 0; S.render.resolution_x = S.render.resolution_y = 2048; S.view_settings.view_transform = 'Raw'; S.render.image_settings.file_format = 'OPEN_EXR'; S.render.image_settings.color_depth = '32'; S.render.film_transparent = True
    c = bpy.data.cameras.new('c'); c.type = 'ORTHO'; c.ortho_scale = max(l[0], l[2]); k = bpy.data.objects.new('c', c); S.collection.objects.link(k); S.camera = k; k.location = (m[0], m[1] - 20, m[2]); k.rotation_euler = (math.pi / 2, 0, 0); S.render.pixel_aspect_x = 1; S.render.pixel_aspect_y = l[2] / l[0] if l[2] > l[0] else 1
    if l[2] < l[0]: S.render.pixel_aspect_x = l[0] / l[2]
    nt = o.data.materials[0].node_tree; sortie = [n for n in nt.nodes if n.type == 'OUTPUT_MATERIAL'][0]; P = [n for n in nt.nodes if n.type == 'BSDF_PRINCIPLED'][0]; em = nt.nodes.new('ShaderNodeEmission'); nt.links.new(em.outputs[0], sortie.inputs[0]); out = []
    for quoi in ('Base Color', 'Normal', 'Roughness'):
        src = P.inputs[quoi].links[0].from_socket
        if quoi == 'Roughness': 
            while src.node.type != 'TEX_IMAGE': src = [i for i in src.node.inputs if i.links][0].links[0].from_socket
        nt.links.new(src, em.inputs[0]); S.render.filepath = f'/tmp/_face_{len(out)}.exr'
        if quoi == 'Normal':      # une émission ne rend que du positif
            a = nt.nodes.new('ShaderNodeVectorMath'); a.operation = 'MULTIPLY_ADD'; a.inputs[1].default_value = a.inputs[2].default_value = (.5, .5, .5); nt.links.new(src, a.inputs[0]); nt.links.new(a.outputs[0], em.inputs[0])
        bpy.ops.render.render(write_still=True); im = bpy.data.images.load(S.render.filepath, check_existing=False); im.colorspace_settings.name = 'Non-Color'; x = np.array(im.pixels[:], 'f4').reshape(2048, 2048, 4)[::-1]; plein = x[..., 3] > .9; _, q = distance_transform_edt(~plein, return_indices=True); out.append((x[..., :3] / np.maximum(x[..., 3:], 1e-3))[q[0], q[1]])
    c, n, arm = out; n = n * 2 - 1; n = np.stack([n[..., 0], n[..., 2], -n[..., 1]], -1); z = np.maximum(n[..., 2], .12); gx, gy = (-n[..., 0] / z - pan.pente[0]) * RELIEF, (-n[..., 1] / z - pan.pente[1]) * RELIEF; w = np.sqrt(1 + gx ** 2 + gy ** 2); return c, np.stack([-gx / w * .5 + .5, -gy / w * .5 + .5, arm[..., 0]], -1)
def photos(D, dos, pan):
    lit = lambda a, k: np.asarray(Image.open(f'{dos}/{a}/textures/{a}_{k}_2k.jpg').convert('RGB')).astype('f4') / 255; cb = lit(B, 'diff') ** 2.2; nb = lit(B, 'nor_gl'); nb[..., 2] = lit(B, 'arm')[..., 0]; cm, nm = deface(dos, pan); cols = []
    for c in (np.clip(cm, 0, 1), cb): g = c @ np.array([.3, .55, .15], 'f4'); c = g[..., None] * .38 + c * .62; c[..., 1] = np.minimum(c[..., 1], (c[..., 0] + c[..., 2]) * .495); cols.append(c * .17 / g.mean())      # ni mousse ni herbe à cette altitude ; même clarté pour les deux pierres
    Image.fromarray((np.clip(np.concatenate(cols, 1), 0, 1) ** (1 / 2.2) * 255 + .5).astype('u1')).save(f'{D}/scans_col.webp', quality=88, method=6); Image.fromarray((np.clip(np.concatenate([nm, nb], 1), 0, 1) * 255 + .5).astype('u1')).save(f'{D}/scans_nor.webp', quality=92, method=6)

if __name__ == '__main__':
    D, dos = sys.argv[1:3]; lods = {}; boites = {}
    for j, a in enumerate((M, B)):
        o = charge(dos, a); q = np.array([tuple(v.co) for v in o.data.vertices])[:, [0, 2, 1]] * (1, 1, -1); boites[a] = ((q.min(0) + q.max(0)) / 2, np.ptp(q, 0)); lods[a] = [finesse(o, n, j) for n in (FACES[a] if a == B else (9000,))]; print(a, len(o.data.polygons), [len(x[0]) for x in lods[a]], flush=True)
    pan = Pan(lods[M], boites[M])
    if 'photos' in sys.argv: photos(D, dos, pan); sys.exit()
    f = open(f'{D}/scans.bin', 'wb'); vol, vol2 = [], []
    for k in range(8):
        r = np.random.default_rng(5); nb = []; dans = None
        if k < 4: L = seul(lods[B], boites[B], SEULS[k])
        else:
            L, dans = falaise(GRANDS[k - 4], pan)
        T = L[0][0]; V = arbre(T)
        for e, (P, N, U, *droite) in enumerate(L):
            W = V if e == 0 else arbre(P); q = P.reshape(-1, 3); g = dehors(P, W, (160, 120, 90, 90)[e], None, r); P, N, U = P[g], N[g], U[g]; n = normales(P); nb.append(len(P))
            _, pr, inv = np.unique(np.round(P.reshape(-1, 3) * 2000).astype(int), axis=0, return_index=True, return_inverse=True); ao = ciel(P.reshape(-1, 3)[pr], n.reshape(-1, 3)[pr], W, r)[inv.ravel()]; ecrit(f, P, N, U, ao, droite[0][g] if droite else None)
        gros = k > 3; pas, nn = (STEP2, NN2) if gros else (STEP, NN); Q = np.stack(np.meshgrid(*[LO[i] + pas * np.arange(nn[i]) for i in range(3)], indexing='ij'), -1).reshape(-1, 3)
        d = np.array([V.find_nearest(Vector(q))[3] for q in Q]); w = dans(Q) if dans else igl.fast_winding_number(T.reshape(-1, 3).astype('f8'), np.arange(len(T) * 3).reshape(-1, 3).astype('i8'), Q.astype('f8')) > .5
        d[w] *= -1; (vol2 if gros else vol).append(d.astype('<f2')); h = T.reshape(-1, 3); print('rocher', k, nb, 'bornes', h.min(0).round(2), h.max(0).round(2), 'rayon', np.hypot(h[:, 0], h[:, 2]).max().round(2), 'dedans %.1f %%' % (100 * w.mean()), flush=True)
    f.close(); np.concatenate(vol).tofile(f'{D}/scans_sdf.f16'); np.concatenate(vol2).tofile(f'{D}/scans_grands.f16'); photos(D, dos, pan)
