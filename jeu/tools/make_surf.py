"""Les snowboardeurs parmi les skieurs du domaine : corps et tenue du skieur un peu plus amples, bonnet ou casque, planche, fixations et boots souples construites ici.
Usage : 1) tests/banc.sh tools/bake_foule.gd DOSSIER/foule, puis git checkout tools/foule_pose.json   2) tests/banc.sh tools/bake_surf.gd DOSSIER/surf   3) python (avec bpy et scipy) tools/make_surf.py DOSSIER data/surf.bin data/surf_mouv.bin
surf.bin : même format que foule.bin (make_foule.py) ; surf_mouv.bin : même format que passants.bin (make_passants.py). Case de teinte + 32 : seulement avec le casque ; + 64 : seulement avec le bonnet."""
import sys, os, glob, json, subprocess, numpy as np
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__))); D, OUT, MOUV = sys.argv[-3:]; import make_foule as mf
NB = 26; info = json.load(open(D + '/surf/clips.json')); Z = np.array(info['zero']).reshape(NB, 3, 4); R = np.fromfile(D + '/surf/mouvements.bin', '<f4').reshape(-1, NB, 3, 4).astype(float); LIGNE = {}; n = 0
for c in info['clips']: LIGNE[c['nom']] = n; n += c['images'] + 1
R[:, 23:] = np.eye(3, 4)      # pas de bâtons
H = lambda m: np.concatenate([m, np.broadcast_to([0, 0, 0, 1.], m.shape[:-2] + (1, 4))], -2)
G = [R[LIGNE['glisse%d' % k]] for k in (0, 2, 1, 0)]      # droit, à gauche (talons), à droite (orteils) ; la quatrième pose ne sert pas. Dans foule.bin, la première pose penchée est celle de droite
G = [G[0], G[2], G[1], G[3]]
def suit(M, V, N, W):
    m = np.einsum('vb,brc->vrc', W, M); n = np.einsum('vrc,vc->vr', m[:, :, :3], N); return np.einsum('vrc,vc->vr', m[:, :, :3], V) + m[:, :, 3], n / np.maximum(np.linalg.norm(n, axis=1), 1e-9)[:, None]
def poids(f): b = open(f, 'rb').read(); n = np.frombuffer(b, '<u4', 1)[0]; return np.frombuffer(b, '<f4', n * 3, 4).reshape(-1, 3), np.frombuffer(b, '<f4', n * NB, 4 + n * 12).reshape(-1, NB).astype(float)
PW = {}
def pose(nm, V, N, I, C, W):
    W = W / W.sum(1, keepdims=True); mf.PART[nm] = (np.array([suit(g, V, N, W) for g in G]), I, C); PW[nm] = W
# ------------------------------------------------------------------ tissus et corps, repris du skieur
AMPLE = {'Veste': .009, 'Pantalon': .022, 'Capuche': .012, 'Col': .006, 'Sac': .012, 'Capuchesac': .010}
def soude(P): u, i = np.unique(np.round(P, 5), axis=0, return_inverse=True); return i.ravel()
for f in sorted(glob.glob(D + '/foule/*.bin')):
    nm = os.path.basename(f)[:-4]; k = nm.split('_')[0]
    if k[:3] in ('Ski', 'Bat', 'Cha', 'Tig'): continue
    X, I, C = mf.load(f); V, N = X[0, 0].copy(), X[0, 1]; P, W = poids(D + '/surf/' + nm + '.bin'); assert np.abs(P - V).max() < 1e-3, nm
    if k in AMPLE:      # plus ample : chaque point s'écarte du corps, moins à la taille et aux poignets
        i = soude(V); m = np.stack([np.bincount(i, N[:, q]) for q in range(3)], 1); m /= np.maximum(np.linalg.norm(m, axis=1), 1e-6)[:, None]; a = np.full(len(V), AMPLE[k])
        if k == 'Pantalon': a *= .05 + .95 * np.clip((.74 - V[:, 1]) / .22, 0, 1)      # rien sous le bas de la veste, qui sinon serait percé
        if k == 'Veste': a += .013 * np.clip(W[:, [0, 12, 15]].sum(1) * 1.5, 0, 1) - .006 * np.clip(W[:, [8, 11]].sum(1), 0, 1)
        V += m[i] * a[:, None]
    if k in ('Casque', 'Masque'): s, rgb = mf.tinte(nm, C); C = np.concatenate([rgb, 132. + s[:, None], C[:, 4:6]], 1)
    pose(nm, V, N, I, C, W)
for q in (0, 1):      # bonnet : laine, masque, sangle ; verre
    b = open(D + '/surf/bonnet%d.dat' % q, 'rb').read(); n, m = np.frombuffer(b, '<u4', 2); I = np.frombuffer(b, '<i4', m, 8).reshape(-1, 3); o = 8 + 4 * m; V, N = np.frombuffer(b, '<f4', n * 6, o).reshape(2, n, 3).astype(float); A = np.frombuffer(b, '<f4', n * 6, o + n * 24).reshape(n, 6).astype(float); C = np.zeros((n, 6)); W = np.zeros((n, NB)); W[:, 5] = 1; z = np.round(A[:, 0] * 5)
    if q: C[:, 3] = 100 + 64 + mf.LENS; C[:, :3] = .3
    else: C[:, 3] = 164 + np.where(z == 5, 13, np.where(z == 4, mf.TRIM, mf.FIX)); C[:, :3] = np.where((z == 5)[:, None], .35 + .65 * A[:, 1:2], np.where((z == 4)[:, None], .5, .022))
    pose('Bonnet_%d' % q, V, N, I, C, W)
# ------------------------------------------------------------------ pièces dures : V, faces, case et couleur par face ; repère de l'os
class Piece:
    def __init__(s): s.v, s.f, s.c = [], [], []; s.n = 0
    def grille(s, P, case, rgb, tour=False):
        """P : (rangs, points, 3) ; tour : fermé dans le sens des points ; case et rgb : valeurs ou fonctions (rang, point)"""
        a, b, _ = P.shape; s.v.append(P.reshape(-1, 3)); e = b if tour else b - 1
        for i in range(a - 1):
            for j in range(e):
                q = [i * b + j, i * b + (j + 1) % b, (i + 1) * b + (j + 1) % b, (i + 1) * b + j]; k = (case(i, j) if callable(case) else case, rgb(i, j) if callable(rgb) else rgb)
                s.f += [[s.n + q[0], s.n + q[1], s.n + q[2]], [s.n + q[0], s.n + q[2], s.n + q[3]]]; s.c += [k, k]
        s.n += a * b
        return s
    def pose(s, nm, os, vif=.75):
        V = np.concatenate(s.v); F = np.array(s.f); a = V[F]; n = np.cross(a[:, 1] - a[:, 0], a[:, 2] - a[:, 0]); ar = np.linalg.norm(n, axis=1); ok = ar > 1e-10; F, a, n, c = F[ok], a[ok], n[ok] / ar[ok, None], [k for k, o in zip(s.c, ok) if o]
        w = soude(a.reshape(-1, 3)); N = np.repeat(n, 3, 0); out = N.copy(); ordre = np.argsort(w); lim = np.flatnonzero(np.diff(w[ordre])) + 1
        for g in np.split(ordre, lim): d = N[g] @ N[g].T; out[g] = (d > vif) @ N[g]      # lisse, sauf les arêtes vives
        out /= np.linalg.norm(out, axis=1)[:, None]; C = np.zeros((len(out), 6)); C[:, 3] = 100 + np.repeat([k[0] for k in c], 3); C[:, :3] = np.repeat(np.array([np.broadcast_to(k[1], 3) for k in c], float), 3, 0)
        P = a.reshape(-1, 3) @ Z[os, :, :3].T + Z[os, :, 3]; W = np.zeros((len(P), NB)); W[:, os] = 1; I = np.arange(len(P)).reshape(-1, 3)[:, ::-1]; pose(nm, P, out @ Z[os, :, :3].T, I, C, W)
def bouche(P):      # referme un tube par ses bouts : le premier et le dernier rang ramenés vers leur milieu
    a, z = P[0].mean(0), P[-1].mean(0); return np.concatenate([np.broadcast_to(a, P[:1].shape), a + (P[:1] - a) * .75, P, z + (P[-1:] - z) * .75, np.broadcast_to(z, P[:1].shape)])
def tube(p, L, A, h, w):      # bande large de w et épaisse de h le long de p ; L : sa largeur, A : son dehors
    e = [(-1, 0), (-1, 1), (1, 1), (1, 0)]; return bouche(np.stack([p + L * (w / 2 * a) + A * (h * b) for a, b in e], 1))
# --- planche : 1,54 m, spatules relevées, ligne de cote, dessin à deux couleurs
DL = .77; zs = np.concatenate([[-.77, -.766, -.75, -.72, -.68, -.63], np.linspace(-.57, .57, 23), [.63, .68, .72, .75, .766, .77]]); large = lambda z: np.where(np.abs(z) < .60, .125 + .021 * (np.abs(z) / .60) ** 2, .146 * np.sqrt(np.clip(1 - (np.maximum(np.abs(z) - .60, 0) / .1705) ** 2.3, 0, 1)))
haut = lambda z: .058 * np.clip((np.abs(z) - .55) / .22, 0, 1) ** 1.7; us = np.array([-1, -.72, -.36, 0, .36, .72, 1.]); biais = lambda u: zs - .14 * u * np.clip(1 - (zs / .60) ** 2, 0, 1); g = lambda y, k: np.stack([np.stack([u * large(biais(u)) * k, haut(biais(u)) + y, biais(u)], 1) for u in us], 1)      # rangs en biais : les couleurs se coupent net
def dessin(i, j): return (zs[i] + zs[i + 1]) / 2
pl = Piece(); dess = lambda i, j: (mf.HELMET if abs(dessin(i, j) - .40) < .12 or dessin(i, j) < -.50 else mf.TRIM) if not abs(dessin(i, j) + .06) < .055 else mf.FIX
pl.grille(g(.0115, .985)[::-1], lambda i, j: dess(len(zs) - 2 - i, j), lambda i, j: .02 if dess(len(zs) - 2 - i, j) == mf.FIX else .85)
pl.grille(g(.0, 1.), lambda i, j: mf.HELMET if abs(zs[i] + .05) < .34 and 1 <= j <= 4 else mf.FIX, lambda i, j: .55 if abs(zs[i] + .05) < .34 and 1 <= j <= 4 else .035)
for sg in (0, -1): bord = np.stack([g(.0, 1.)[:, sg], g(.0115, .985)[:, sg]], 1); pl.grille(bord if sg == 0 else bord[::-1], mf.FIX, .30)
# --- fixations : embase, arceau, dossier, deux sangles ; repère du pied, semelle à y = 0
for s, (an, z0) in enumerate(((-99, -.26), (-75, .26))):
    a = np.radians(an); r = np.array([[np.cos(a), 0, np.sin(a)], [0, 1, 0], [-np.sin(a), 0, np.cos(a)]]); T = lambda P: P @ r.T + [0, .030, z0]; k = Piece()
    y = np.array([-.018, .0]); ov = lambda t, x, z: np.stack([x * np.sign(np.cos(t)) * np.abs(np.cos(t)) ** .6, 0 * t, z * np.sign(np.sin(t)) * np.abs(np.sin(t)) ** .6], 1); t = np.linspace(0, 2 * np.pi, 21)[:-1]
    pl.grille(T(bouche(np.stack([ov(t, .056, .125) + [0, q, 0] for q in y]))), mf.FIX, .030, tour=True)
    u = np.linspace(-1.35, 1.35, 13); arc = np.stack([.066 * np.sin(u), .035 + .055 * np.cos(u) ** 2, -.02 - .128 * np.cos(u)], 1); pl.grille(T(tube(arc, np.tile([0, 1., 0], (13, 1)), np.stack([np.sin(u), 0 * u, -np.cos(u)], 1), .010, .030)), mf.FIX, .045, tour=True)
    v = np.linspace(0, 1, 7); w = np.linspace(-1.05, 1.05, 8); dos = np.stack([np.stack([(.060 - .010 * q) * np.sin(w), np.full(8, .055 + .215 * q) - .035 * q * np.abs(w) ** 3, -.050 - (.098 - .012 * q) * np.cos(w) + .060 * q], 1) for q in v]); d2 = dos * [1.13, 1, 1] + [0, 0, -.012]
    pl.grille(T(d2), mf.TRIM, .55); pl.grille(T(dos)[::-1], mf.FIX, .03); pl.grille(T(np.stack([dos[-1], d2[-1]])), mf.FIX, .05); 
    for e in (0, -1): b_ = np.stack([dos[:, e], d2[:, e]], 1); pl.grille(T(b_ if e else b_[::-1]), mf.FIX, .05)
    for z1, h1, dz, lw, x1 in ((.030, .150, -.045, .045, .068), (.112, .082, .0, .034, .062)):      # cou-de-pied, orteils
        u = np.linspace(-1.5, 1.5, 13); c = np.stack([x1 * np.sign(u) * np.abs(np.sin(u)) ** .8, .012 + (h1 - .012) * np.cos(u) ** .7, z1 + dz * (1 - np.cos(u))], 1); A = np.stack([np.sin(u), np.cos(u), 0 * u], 1); L = np.tile([0, .35 if dz else .2, 1.], (13, 1)); L /= np.linalg.norm(L, axis=1)[:, None]
        pl.grille(T(tube(c, L, A, .009, lw))[:, ::-1], mf.FIX, .040, tour=True)
pl.pose('Planche_0', 22)
# --- boots souples : pied (repère du ski, semelle à y = 0,036) et tige qui suit le tibia
def tour(cx, cz, y, rx, rz, n=18, e=.8): t = np.linspace(0, 2 * np.pi, n + 1)[:-1]; f = lambda q: np.sign(q) * np.abs(q) ** e; return np.stack([cx + rx * f(np.cos(t)), np.full(n, y) if np.isscalar(y) else y(cz + rz * f(np.sin(t))), cz + rz * f(np.sin(t))], 1)
for s in (0, 1):
    k = Piece(); L = [tour(0, .012, .036, .048, .146), tour(0, .012, .043, .053, .152), tour(0, .012, .058, .054, .153), tour(0, .010, .062, .051, .149)]      # semelle, puis dessus du pied qui monte vers la tige
    for q in (.35, .65, .85, 1.): y0 = .062 + .098 * q; top = lambda z, q=q: .062 + (.045 + .053 * np.clip((.075 - z) / .11, 0, 1)) * np.sin(q * np.pi / 2); w = np.cos(q * np.pi / 2 * .72); L.append(tour(0, .010 - .040 * q ** 2, top, .051 * w ** .5, .149 * (1 - .45 * q ** 2)))
    k.grille(bouche(np.stack(L))[:, ::-1], mf.FIX, lambda i, j: .020 if i < 5 else .055, tour=True); k.pose('Chaussure%d_0' % s, 18 + s)
    k = Piece(); L = [tour(0, z, y, rx, rz) for y, z, rx, rz in ((-.055, .012, .050, .080), (-.020, .006, .053, .078), (.03, .002, .055, .072), (.09, .002, .057, .070), (.145, .004, .060, .072), (.150, .004, .054, .066))]
    k.grille(bouche(np.stack(L))[:, ::-1], mf.FIX, lambda i, j: .11 if 3 <= j <= 5 else .055, tour=True); k.pose('Tige%d_0' % s, 20 + s)
# ------------------------------------------------------------------ réduction et écriture
def plan(k, small=1.):
    p = {'Veste_0': 3700, 'Col_0': 420, 'Capuche_0': 900, 'Capuchesac_0': 1000, 'Sac_0': 1900, 'Pantalon_0': 3000, 'Gants_0': 520, 'Gants_1': 520, 'Cagoule_0': 200, 'Casque_0': 800, 'Masque_0': 300, 'Masque_1': 160, 'Bonnet_0': 900, 'Bonnet_1': 160, 'Planche_0': 2200 if k == 1 else 1500, 'Chaussure0_0': 240, 'Chaussure1_0': 240, 'Tige0_0': 200, 'Tige1_0': 200}
    return {a: max(12, int(w * k * (.93 if k < 1 else 1) * (1 if a[:3] in ('Ves', 'Pan', 'Cap', 'Sac', 'Col') else small))) for a, w in p.items()}
FAR = {'Casque_0': 60, 'Bonnet_0': 70, 'Gants_0': 14, 'Gants_1': 14, 'Capuche_0': 24, 'Sac_0': 60, 'Masque_0': 16, 'Pantalon_0': 120, 'Veste_0': 170, 'Planche_0': 60, 'Chaussure0_0': 20, 'Chaussure1_0': 20, 'Tige0_0': 16, 'Tige1_0': 16}
mf.ecrit(OUT, ((plan(1.), True), (plan(.26, .9), True), (FAR, False)))
# ------------------------------------------------------------------ mouvements, par rapport à la pose « droit » de surf.bin ; make_passants.py retrouve les os de chaque sommet
E = D + '/os'; os.makedirs(E, exist_ok=True); [os.remove(f) for f in glob.glob(E + '/*')]
for nm, (X, I, C) in mf.PART.items(): open(E + '/%s.bin' % nm, 'wb').write(np.uint32(len(PW[nm])).tobytes() + X[0, 0].astype('<f4').tobytes() + PW[nm].astype('<f4').tobytes())
inv = np.linalg.inv(H(G[0])); l = [c for c in info['clips'] if c['nom'][:6] != 'glisse']; b = np.array([len(l), NB], '<u4').tobytes()
for c in l: m = np.einsum('ibrk,bkc->ibrc', H(R[LIGNE[c['nom']]:LIGNE[c['nom']] + c['images'] + 1]), inv)[:, :, :3]; b += np.uint32(len(m)).tobytes() + m.astype('<f4').tobytes()
open(E + '/mouvements.bin', 'wb').write(b); cou = (H(G[0][5:6]) @ np.append(Z[5, :, 3], 1.))[0, :3]; json.dump({'clips': l, 'cou': [round(float(v), 4) for v in cou]}, open(E + '/clips.json', 'w'))
subprocess.run([sys.executable, os.path.join(os.path.dirname(os.path.abspath(__file__)), 'make_passants.py'), E, OUT, MOUV], check=True)
