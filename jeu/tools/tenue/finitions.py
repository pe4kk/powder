"""finitions.py entree.glb sortie.glb : dernières retouches de models/human.glb, sans Blender (numpy seul). Lancé par fabrique.sh après make_outfit.py ; refuse un fichier déjà retouché.
- pantalon : le bas descend sur la chaussure, s'évase autour du collier et casse en plis au-dessus (avant : coupé net à mi-mollet) ;
- gants : doigts rembourrés entre les articulations ; COLOR.r creux, .g 1 tissu du dessus 0 cuir de la paume, .b sangle du poignet ; UV en mètres, à plat sur le dos de la main ;
- sac : bouts de sangle libres sous les boucles ; COLOR.r creux, .g matière (toile, sangle, plastique, mousse), .b souplesse au vent (0 à l'attache, 1 au bout)."""
import json, struct, sys, numpy as np
CT = {5126: np.float32, 5123: np.uint16, 5121: np.uint8, 5125: np.uint32}; NC = {'SCALAR': 1, 'VEC2': 2, 'VEC3': 3, 'VEC4': 4, 'MAT4': 16}
sm = lambda a, b, x: (lambda t: t * t * (3 - 2 * t))(np.clip((np.asarray(x, float) - a) / (b - a), 0, 1)); nz = lambda v: v / np.maximum(np.linalg.norm(v, axis=-1, keepdims=True), 1e-9)
b = open(sys.argv[1], 'rb').read(); n = struct.unpack('<I', b[12:16])[0]; g = json.loads(b[20:20 + n]); d = b[28 + n:]
if g['asset'].get('extras', {}).get('finitions'): sys.exit("déjà retouché : partir de la sortie de make_outfit.py")
def lit(i):
    a = g['accessors'][i]; v = g['bufferViews'][a['bufferView']]; t = CT[a['componentType']]; c = NC[a['type']]; assert not v.get('byteStride'); x = np.frombuffer(d, t, a['count'] * c, v.get('byteOffset', 0) + a.get('byteOffset', 0)).reshape(a['count'], c).copy()
    return x / {np.uint8: 255., np.uint16: 65535.}[t] if a.get('normalized') else x
AC = [lit(i) for i in range(len(g['accessors']))]; jn = [g['nodes'][j]['name'] for j in g['skins'][0]['joints']]; IB = AC[g['skins'][0]['inverseBindMatrices']].reshape(-1, 4, 4).transpose(0, 2, 1); org = {m: np.linalg.inv(IB[i])[:3, 3] for i, m in enumerate(jn)}
prims = {}; [prims.setdefault(m['name'], []).append(p) for m in g['meshes'] for p in m['primitives']]
def soude(V): return np.unique(np.round(V * 1e5).astype(int), axis=0, return_inverse=True)[1].ravel()
def normales(V, T, k): f = np.cross(V[T[:, 1]] - V[T[:, 0]], V[T[:, 2]] - V[T[:, 0]]); S = np.zeros((k.max() + 1, 3)); [np.add.at(S, k[T[:, i]], f) for i in range(3)]; return nz(S)[k]
def deforme(p, V2):
    """nouvelles places ; les normales tournent comme la surface, coutures comprises"""
    A = p['attributes']; V = AC[A['POSITION']]; T = AC[p['indices']].reshape(-1, 3).astype(int); k = soude(V); AC[A['NORMAL']] = nz(AC[A['NORMAL']] + normales(V2, T, k) - normales(V, T, k)).astype(np.float32); AC[A['POSITION']] = V2.astype(np.float32)

# ------------------------------------------------ bas du pantalon. Repère du collier de la chaussure (y : hauteur depuis la cheville, z : devant), rigide avec le tibia
TIBIA = {1: np.array([[.9945, .1048, 0, -.2134], [-.1047, .9939, .0357, -.0564], [.0037, -.0355, .9994, -.0138]]), -1: np.array([[.9945, -.1048, 0, .2134], [.1047, .9939, .0357, -.0564], [-.0037, -.0355, .9994, -.0138]])}
p = prims['Pantalon'][0]; V = AC[p['attributes']['POSITION']].astype(float); V2 = V.copy()
for s, M in TIBIA.items():
    k = np.where(V[:, 0] * s > 0)[0]; q = V[k] @ M[:, :3].T + M[:, 3]; az = np.arctan2(q[:, 0] * s, q[:, 2]); r = np.hypot(q[:, 0], q[:, 2]); dos = .5 - .5 * np.cos(az); y = q[:, 1]
    bas = np.interp(np.abs(az), np.linspace(0, np.pi, 9), [.092, .078, .066, .058, .055, .051, .048, .046, .045]); w = 1 - sm(0, 1, (y - bas) / (.27 - bas)); but = np.interp(np.abs(az), [0, .8, 1.6, 2.4, np.pi], [.004, -.016, -.034, -.050, -.056])      # où l'ourlet doit arriver
    y2 = y + (but - bas) * w; e = 1 - sm(-.05, .17, y2)
    r2 = r + e * np.interp(np.abs(az), [0, .7, 1.6, 2.4, np.pi], [.004, .009, .015, .022, .028]) + (1 - sm(.12, .26, y2)) * np.interp(np.abs(az), [0, 1.6, np.pi], [.0, .004, .012]) + sm(.03, .0, np.abs(az) - 1.57) * 0
    # cassure : le tissu se tasse sur la chaussure, plis surtout devant et sur les côtés, jamais deux fois pareils
    pl = sm(-.045, .0, y2) * (1 - sm(.12, .25, y2)); hz = lambda q: 1 - 2 * np.abs(np.sin(q))      # crêtes vives, creux larges : du tissu cassé, pas une vague
    u = y2 + .020 * np.sin(az * 1.7 + 1.9 * s) + .011 * np.sin(az * 4.3 + y2 * 26 + s); F = .5 + .5 * np.sin(az * 2.3 + y2 * 31 + 1.3 * s); G = .5 + .5 * np.sin(az * 3.1 - y2 * 22 + 4 + s)
    r2 += pl * (.0062 * hz(u * 47 + .5 * s) * F ** 1.3 + .0046 * hz(u * 71 + 1.7 * az + s) * G ** 1.6 + .0016 * np.sin(y2 * 150 + az * 7))
    r2 += .0014 * (1 - sm(0, .010, np.abs(y2 - but - .012)))      # ourlet cousu, un peu plus épais
    m = r2 / np.maximum(r, 1e-6); q2 = np.stack([q[:, 0] * m, y2, q[:, 2] * m], 1); V2[k] = (q2 - M[:, 3]) @ np.linalg.inv(M[:, :3]).T
deforme(p, V2); print('PANTALON', np.abs(V2 - V).max().round(3))

# ------------------------------------------------ gants
for p in prims['Gants']:
    A = p['attributes']; V = AC[A['POSITION']].astype(float); N = AC[A['NORMAL']].astype(float); s = '_l' if V[:, 0].mean() > 0 else '_r'; J = AC[A['JOINTS_0']].astype(int); W = AC[A['WEIGHTS_0']]
    lon = nz(org['middle_01' + s] - org['hand' + s]); tr = org['index_01' + s] - org['pinky_01' + s]; tr = nz(tr - lon * (tr @ lon)); dos = np.cross(lon, tr); dos *= np.sign(dos[1]); lo = (V - org['hand' + s]) @ lon; h = np.zeros(len(V)); dom = J[np.arange(len(V)), W.argmax(1)]; cr = AC[A['COLOR_0']][:, 0].astype(float)
    haut = N @ dos
    for f in ('index', 'middle', 'ring', 'pinky', 'thumb'):
        for i in (1, 2, 3):
            a = org[f'{f}_0{i}{s}']; q = org[f'{f}_0{i + 1}{s}'] if i < 3 else a + (a - org[f'{f}_02{s}']) * .9; L = np.linalg.norm(q - a); t = ((V - a) @ (q - a)) / L ** 2; k = (dom == jn.index(f'{f}_0{i}{s}')) & (t > -.1) & (t < 1.1); bosse = np.sin(np.pi * np.clip(t, 0, 1)) ** .7
            d_ = sm(-.15, .5, haut); h[k] += ((.0030 * bosse - .0010) * d_)[k]; cr[k] *= (1 - .45 * (1 - sm(0, .22, np.minimum(np.abs(t), np.abs(1 - t)))) * d_)[k]
    jo = np.min([np.linalg.norm(V - org[f'{f}_01{s}'], axis=1) for f in ('index', 'middle', 'ring', 'pinky')], 0); k = sm(.1, .6, haut); h += k * .0032 * np.exp(-(jo / .014) ** 2)      # coques des phalanges
    c = np.linalg.norm(V - org['hand' + s] - lo[:, None] * lon, axis=1); po = 1 - sm(.0105, .0125, np.abs(lo - .004)); pou = dom == jn.index('thumb_01' + s); po = po * ~pou; h += po * .0026; cr *= 1 - .5 * (np.abs(np.abs(lo - .004) - .0125) < .002) * ~pou      # sangle du poignet
    # manchette : rentrée sous la manche (elle perçait le tissu de la veste au-dessus du poignet)
    ax = nz(org['hand' + s] - org['lowerarm' + s]); q = V - org['hand' + s]; la = q @ ax; ray = q - la[:, None] * ax; bout = max(((x - org['hand' + s]) @ ax)[np.linalg.norm(np.cross(x - org['hand' + s], ax), axis=1) < .09].max() for x in [np.concatenate([AC[v['attributes']['POSITION']] for v in prims['Veste']]).astype(float)])
    ren = 1 - sm(bout - .020, bout - .002, la); print('manche', bout.round(4), 'gant', la.min().round(3), 'rayon', np.linalg.norm(ray, axis=1)[la < bout].max().round(3)); V0 = V; h *= 1 - ren
    deforme(p, V + N * h[:, None] - ray * (.24 * ren)[:, None]); zo = sm(-.12, .16, haut); AC[A['COLOR_0']] = np.stack([cr, zo, po, np.ones(len(V))], 1); lat = (V - org['hand' + s]) @ tr; AC[A['TEXCOORD_0']] = np.stack([lat + .6 * (V - org['hand' + s]) @ dos * (1 - zo), lo], 1).astype(np.float32); print('GANT', s, h.max().round(4), 'dos', dos.round(2))
    if 'TEXCOORD_1' in A: del A['TEXCOORD_1']

# ------------------------------------------------ sac : bouts de sangle, une bande à deux faces de 8 x 2 mailles, fixée sous sa boucle
p = prims['Sac'][0]; A = p['attributes']; C = AC[A['COLOR_0']].astype(float); C[:, 2] = 0; V = AC[A['POSITION']].astype(float); KS = [k for k in A]; X = {k: [AC[A[k]] if k != 'COLOR_0' else C] for k in KS}; I = [AC[p['indices']].ravel()]; tot = len(V)
def sangle(o, bas, dehors, L, l, sens=1.):
    global tot
    o, bas, dehors = np.array(o, float), nz(np.array(bas, float)), nz(np.array(dehors, float)); cote = np.cross(bas, dehors); m = 9; v = []; nn = []; uv = []; co = []
    for f in (1, -1):
        for i in range(m):
            t = i / (m - 1); pt = o + bas * L * t + dehors * (.004 + .010 * np.sin(t * 2.6) * t + f * .0012); tw = .25 * t * sens; nr = nz(dehors * np.cos(tw) + cote * np.sin(tw)); ct = nz(np.cross(bas, nr))
            for j in (-1, 0, 1): v.append(pt + ct * j * l / 2); nn.append(nr * f); uv.append((j * l / 2, L * t)); co.append((.75, 1 / 3, t, 1))
    F = [(k0 + i * 3 + j, k0 + i * 3 + j + 1, k0 + i * 3 + j + 4, k0 + i * 3 + j + 3) for k0 in (0, m * 3) for i in range(m - 1) for j in (0, 1)] ; v = np.array(v); nn = np.array(nn)
    for j in (0, 2):      # chants fermés : vue par la tranche, la sangle ne laisse pas voir le jour entre ses deux faces
        k0 = len(v); v = np.concatenate([v, v[j:m * 3:3], v[m * 3 + j::3][:m]]); d_ = nz(v[j:m * 3:3] - v[1:m * 3:3]); nn = np.concatenate([nn, d_, d_]); uv += [uv[j + 3 * i] for i in range(m)] * 2; co += [co[j + 3 * i] for i in range(m)] * 2; F += [(k0 + i, k0 + i + 1, k0 + m + i + 1, k0 + m + i) for i in range(m - 1)]
    T = []; v = np.array(v); nn = np.array(nn)
    for q in F:
        for t3 in ((q[0], q[1], q[2]), (q[0], q[2], q[3])): T.append(t3 if np.cross(v[t3[1]] - v[t3[0]], v[t3[2]] - v[t3[0]]) @ nn[t3[0]] > 0 else t3[::-1])
    i0 = np.argmin(np.linalg.norm(V - o, axis=1)); X['POSITION'].append(v); X['NORMAL'].append(nn); X['TEXCOORD_0'].append(np.array(uv)); X['COLOR_0'].append(np.array(co)); [X[k].append(np.repeat(AC[A[k]][i0:i0 + 1], len(v), 0)) for k in ('JOINTS_0', 'WEIGHTS_0')]; I.append(np.array(T).ravel() + tot); tot += len(v)
for s in (-1, 1): sangle((s * .147, 1.158, -.176), (s * .10, -1, -.12), (s, .1, -.25), .150 + .03 * s, .017, s); sangle((s * .135, 1.316, -.190), (s * .14, -1, -.10), (s, .1, -.35), .120 - .02 * s, .017, -s); sangle((s * .107, 1.222, .243), (s * .05, -1, .10), (s * .2, .1, 1), .130 + .02 * s, .018, s)
sangle((.0, 1.392, -.190), (.12, -1, -.05), (0, .05, -1), .055, .007)      # tirette de la grande fermeture
for k in KS: AC[A[k]] = np.concatenate(X[k]).astype({'JOINTS_0': AC[A[k]].dtype}.get(k, float if k == 'COLOR_0' else np.float32))
AC[p['indices']] = np.concatenate(I).astype(np.uint32)[:, None]; print('SAC', tot, 'sommets')

# ------------------------------------------------ écriture : un seul tampon refait, accesseurs renumérotés
bout = bytearray(); vues = []; accs = []; vu = {}
def ecrit(i, cible=None):
    if i in vu: return vu[i]
    a = dict(g['accessors'][i]); x = AC[i]
    if a.get('normalized'): t = CT[a['componentType']]; x = np.round(np.clip(x, 0, 1) * {np.uint8: 255, np.uint16: 65535}[t]).astype(t)
    elif x.dtype == np.uint32: a['componentType'] = 5125 if x.max() > 65534 else 5123; x = x.astype(CT[a['componentType']])
    else: x = x.astype(CT[a['componentType']])
    while len(bout) % 4: bout.append(0)
    vues.append({'buffer': 0, 'byteOffset': len(bout), 'byteLength': x.nbytes, **({'target': cible} if cible else {})}); bout.extend(x.tobytes()); a.pop('byteOffset', None); a.update(bufferView=len(vues) - 1, count=len(x))
    if 'min' in a: a['min'] = x.min(0).tolist(); a['max'] = x.max(0).tolist()
    accs.append(a); vu[i] = len(accs) - 1; return vu[i]
for m in g['meshes']:
    for p in m['primitives']: p['attributes'] = {k: ecrit(v, 34962) for k, v in p['attributes'].items()}; p['indices'] = ecrit(p['indices'], 34963)
for s in g['skins']: s['inverseBindMatrices'] = ecrit(s['inverseBindMatrices'])
assert not g.get('images') and not g.get('animations'); g['accessors'] = accs; g['bufferViews'] = vues; g['asset'].setdefault('extras', {})['finitions'] = 1
while len(bout) % 4: bout.append(0)
g['buffers'] = [{'byteLength': len(bout)}]; j = json.dumps(g, separators=(',', ':')).encode(); j += b' ' * (-len(j) % 4)
open(sys.argv[2], 'wb').write(struct.pack('<4sII', b'glTF', 2, 28 + len(j) + len(bout)) + struct.pack('<I4s', len(j), b'JSON') + j + struct.pack('<I4s', len(bout), b'BIN\0') + bytes(bout)); print('ecrit', sys.argv[2], len(bout) // 1024, 'ko')
