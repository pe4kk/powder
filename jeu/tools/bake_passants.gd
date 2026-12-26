extends SceneTree
# bake_passants.gd -- DOSSIER : les gens de la station bougent avec le corps des autres skieurs (data/foule.bin). Ici on compose leurs mouvements (marche, conversation,
# skis sur l'épaule, déchausser…) sur le skieur du joueur, et on écrit pour chaque image la place de chaque os par rapport à la pose « droit » de foule.bin.
# make_passants.py en tire data/passants.bin. Repère : +X gauche, +Y haut, +Z devant ; côté 0 = droite, 1 = gauche.
const SQUEL := ["pelvis", "spine_01", "spine_02", "spine_03", "neck_01", "head", "upperarm_r", "lowerarm_r", "hand_r", "upperarm_l", "lowerarm_l", "hand_l", "thigh_r", "calf_r", "foot_r", "thigh_l", "calf_l", "foot_l"]
const DUR := ["Chaussure0", "Chaussure1", "Tige0", "Tige1", "Ski0", "Ski1", "Baton0", "Baton1"]      # pièces rigides : os 18 à 25
const SEMELLE := 0.036           # dessous de la chaussure dans le repère du ski
const TALON := Vector3(0, 0.036, -0.13)
const POINTE := Vector3(0, 0.036, 0.15)
var b: SkierBody; var inv: Transform3D

## une pose : bassin, buste, tête, pieds, mains, skis, bâtons
class P:
	var h := Vector3(0, 1.075, -0.03); var hr := Basis(); var tr := Basis(); var tt := Basis()
	var p: Array[Transform3D] = [Transform3D(Basis(), Vector3(-0.115, -SEMELLE, 0)), Transform3D(Basis(), Vector3(0.115, -SEMELLE, 0))]
	var m: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]                # poignets
	var c: Array[Vector3] = [Vector3(-0.5, -0.2, -0.8), Vector3(0.5, -0.2, -0.8)]      # de quel côté vont les coudes
	var k: Array[Transform3D] = [Transform3D(Basis.from_scale(Vector3.ZERO), Vector3(0, -0.5, 0)), Transform3D(Basis.from_scale(Vector3.ZERO), Vector3(0, -0.5, 0))]      # skis (à rien : il n'en a pas)
	var bt: Array[Transform3D] = [Transform3D(), Transform3D()]         # bâtons
	var tenu := [1.0, 1.0]                                              # le poing serre le bâton
	var vu := 1.0                                                       # bâtons visibles
	var genou := [0.10, 0.10]
	func copie() -> P: return entre(self, self, 0.0)
	static func entre(a: P, z: P, u: float) -> P:
		var o := P.new(); o.h = a.h.lerp(z.h, u); o.hr = _b(a.hr, z.hr, u); o.tr = _b(a.tr, z.tr, u); o.tt = _b(a.tt, z.tt, u); o.vu = z.vu if u > 0.5 else a.vu
		for s in 2:
			o.p[s] = _t(a.p[s], z.p[s], u); o.m[s] = a.m[s].lerp(z.m[s], u); o.c[s] = a.c[s].lerp(z.c[s], u); o.k[s] = _t(a.k[s], z.k[s], u); o.bt[s] = _t(a.bt[s], z.bt[s], u)
			o.tenu[s] = lerpf(a.tenu[s], z.tenu[s], u); o.genou[s] = lerpf(a.genou[s], z.genou[s], u)
		return o
	static func _b(a: Basis, z: Basis, u: float) -> Basis: return Basis(a.get_rotation_quaternion().slerp(z.get_rotation_quaternion(), u))
	static func _t(a: Transform3D, z: Transform3D, u: float) -> Transform3D:
		if a.basis.x == Vector3.ZERO or z.basis.x == Vector3.ZERO: return a if u < 0.5 else z
		return Transform3D(_b(a.basis, z.basis, u), a.origin.lerp(z.origin, u))

static func rx(a: float) -> Basis: return Basis(Vector3.RIGHT, a)
static func ry(a: float) -> Basis: return Basis(Vector3.UP, a)
static func rz(a: float) -> Basis: return Basis(Vector3.BACK, a)
static func sg(s: int) -> float: return -1.0 if s == 0 else 1.0
static func ss(a: float, z: float, x: float) -> float: return smoothstep(a, z, x)
## bosse douce : monte entre a et b, redescend entre c et d
static func tenue(a: float, b_: float, c: float, d: float, t: float) -> float: return smoothstep(a, b_, t) * (1.0 - smoothstep(c, d, t))
## bâton qui pointe vers d, poignée en o
static func baton(o: Vector3, d: Vector3) -> Transform3D:
	var y := -d.normalized(); var x := (Vector3.RIGHT - y * y.x).normalized(); return Transform3D(Basis(x, y, x.cross(y)), o)

func epaule(q: P, s: int) -> Vector3: return q.h + q.tr * Vector3(sg(s) * b.dims.shoulder.x, b.dims.shoulder.y, b.dims.shoulder.z)
## main d'un bras qui pend : angle vers l'avant, écart, pli du coude
func bras(q: P, s: int, th: float, ec: float, pli: float) -> void:
	var S := epaule(q, s); var u := Vector3(sg(s) * sin(ec), -cos(ec) * cos(th), sin(th)); var f := Vector3(sg(s) * sin(ec * 0.35), -cos(th + pli), sin(th + pli))
	q.m[s] = S + q.tr * u.normalized() * b.dims.upper + q.tr * f.normalized() * b.dims.fore; q.c[s] = q.tr * Vector3(sg(s) * 0.35, -0.1, -1.0)

func applique(q: P) -> void:
	var lt: float = b.dims.thigh; var ls: float = b.dims.shin; var reach := (lt + ls) * 0.992; var h := q.h
	for i in 4:                                              # une jambe ne s'étire pas : le bassin descend
		for s in 2:
			var A: Vector3 = q.p[s] * Vector3(0, b.dims.ankle + 0.075, -0.045); var H := h + q.hr * Vector3(sg(s) * 0.115, -0.01, 0); var d := H.distance_to(A)
			if d > reach: h.y -= (d - reach) * 1.05
	for s in 2: q.m[s].y += h.y - q.h.y
	q.h = h; var M := b.m2s; var sk := b.sk; var hr := M.basis.orthonormalized() * q.hr; var tr := M.basis.orthonormalized() * q.tr; var tt := M.basis.orthonormalized() * q.tt
	var pp := sk.get_bone_parent(b.bi["pelvis"]); var pinv := sk.get_bone_global_pose(pp).affine_inverse() if pp >= 0 else Transform3D()
	sk.set_bone_pose_position(b.bi["pelvis"], pinv * (M * h)); b._set_q("pelvis", hr * (b.rest["pelvis"] as Transform3D).basis)
	var qh := hr.get_rotation_quaternion(); var qt := tr.get_rotation_quaternion(); var qn := tt.get_rotation_quaternion()
	for e in [["spine_01", 0.4], ["spine_02", 0.75], ["spine_03", 1.0]]: b._set_q(e[0], Basis(qh.slerp(qt, e[1])) * (b.rest[e[0]] as Transform3D).basis)
	b._set_q("neck_01", Basis(qt.slerp(qn, 0.5)) * (b.rest["neck_01"] as Transform3D).basis); b._set_q("head", Basis(qn) * (b.rest["head"] as Transform3D).basis)
	for s in 2:
		var e := "_r" if s == 0 else "_l"; var S := M.affine_inverse() * b._gpose("upperarm" + e).origin; var W := S + (q.m[s] - S).limit_length((b.dims.upper + b.dims.fore) * 0.99); var E := b._elbow(S, W, q.c[s])
		b._aim("upperarm" + e, "lowerarm" + e, M * E, Vector3.FORWARD, M.basis * q.c[s]); b._aim("lowerarm" + e, "hand" + e, M * W, Vector3.BACK, M.basis * -q.c[s])
		b._set_q("hand" + e, b._gpose("lowerarm" + e).basis * (b.rest["lowerarm" + e] as Transform3D).basis.inverse() * (b.rest["hand" + e] as Transform3D).basis)
		b._leg(s, M * q.p[s], M.basis * (q.p[s].basis * Vector3(sg(s) * q.genou[s], 0, 1))); b.skis[s].transform = q.p[s]
		b.poles[s].transform = q.bt[s]
		if q.tenu[s] > 0.01:
			var libre := q.bt[s]; b._grip(s, q.tenu[s]); b.poles[s].transform = P._t(libre, b.poles[s].transform, q.tenu[s])

func releve(q: P) -> Array[Transform3D]:
	var o: Array[Transform3D] = []
	for n in SQUEL: o.append(inv * b.sk.get_bone_global_pose(b.bi[n]))
	for s in 2: o.append(b.skis[s].transform)
	for s in 2: o.append(b.skis[s].transform * b.cuffs[s].transform)
	for s in 2: o.append(q.k[s] if q != null else b.skis[s].transform)
	for s in 2: o.append(b.poles[s].transform if q == null or q.vu > 0.5 else Transform3D(Basis.from_scale(Vector3.ONE * 0.0), b.poles[s].transform.origin))
	return o

# ------------------------------------------------------------------ poses de base
## debout, pieds dans la neige ; t en tours (0..1) : il passe d'une jambe sur l'autre, regarde autour, respire
func debout(t: float, regard := 0.45) -> P:
	var q := P.new(); var w := sin(t * TAU); var r := sin(t * TAU * 3.0)
	q.p[0] = Transform3D(ry(-0.22), Vector3(-0.13, -SEMELLE, 0.03)); q.p[1] = Transform3D(ry(0.16), Vector3(0.12, -SEMELLE, -0.03))
	q.h = Vector3(-0.035 * w, 1.075 - 0.012 * absf(w), -0.035 + 0.006 * r); q.hr = ry(0.05 * w) * rz(-0.035 * w) * rx(0.02)
	q.tr = ry(0.08 * sin(t * TAU + 0.6)) * rz(0.030 * w) * rx(0.065 + 0.010 * r); q.tt = ry(regard * (0.7 * sin(t * TAU + 0.4) + 0.3 * sin(t * TAU * 2.0 + 1.9))) * rx(0.08 + 0.05 * sin(t * TAU * 2.0))
	for s in 2: bras(q, s, 0.07 + 0.03 * sin(t * TAU * 3.0 + s), 0.20, 0.30 + 0.05 * w * sg(s)); q.bt[s] = Transform3D(Basis(), q.m[s])
	q.vu = 0.0; q.tenu = [0.0, 0.0]
	return q

## skis aux pieds, appuyé sur ses bâtons
func debout_skis(t: float) -> P:
	var q := debout(t); var w := sin(t * TAU); q.vu = 1.0; q.tenu = [1.0, 1.0]
	for s in 2:
		q.p[s] = Transform3D(Basis(), Vector3(sg(s) * 0.125, 0, 0.03 * sg(s))); q.k[s] = q.p[s]; q.genou[s] = 0.05
		var tip := Vector3(sg(s) * (0.42 if s == 0 else 0.38), 0.02, 0.40 if s == 0 else 0.30); var o := Vector3(sg(s) * 0.33 - 0.02 * w, 1.12, 0.26 + 0.015 * w)
		q.bt[s] = baton(tip - (tip - o).normalized() * 1.17, tip - o); q.m[s] = q.bt[s].origin + Vector3(0, -0.01, -0.09); q.c[s] = Vector3(sg(s) * 0.6, -0.55, -0.6)
	q.h = Vector3(-0.03 * w, 1.075, -0.045); q.tr = ry(0.06 * w) * rz(0.02 * w) * rx(0.10); q.hr = rz(-0.02 * w) * rx(0.03)
	return q

## skis sur l'épaule droite, une main devant ; les deux bâtons dans l'autre
func porte(q: P, bal: float) -> void:
	var F := Transform3D(q.tr, q.h); var r := ry(-0.10) * rx(0.26 + bal * 0.03)
	for s in 2: q.k[s] = F * Transform3D(r * rz(-PI / 2.0 if s == 0 else PI / 2.0), Vector3(-0.245 - 0.004 * sg(s), 0.655, -0.16))
	var g := F * Vector3(-0.245, 0.655 - 0.115, 0.30); q.m[0] = g; q.c[0] = q.tr * Vector3(-0.55, -0.75, -0.2); q.vu = 1.0; q.tenu = [0.0, 1.0]
	var d := Vector3(0.10, -0.62, -0.72); q.bt[1] = baton(q.m[1], d); q.bt[0] = baton(q.m[1] + Vector3(-0.035, -0.02, 0.075), d + Vector3(-0.06, 0.02, 0.0))

## un pas ; L : longueur du cycle (deux pas), t : 0..1
func marche(t: float, L: float, ample := 1.0) -> P:
	var q := P.new(); var D := 0.62
	for s in 2:
		var f := fposmod(t + 0.5 * s, 1.0); var a := 0.0; var z := 0.0; var y := 0.0; var piv := 0.0      # piv : 0 talon, 1 pointe
		if f < D:
			var u := f / D; z = L * D * (0.5 - u); a = -0.20 * ample * (1.0 - ss(0.0, 0.16, u)) + 0.40 * ample * pow(ss(0.66, 1.0, u), 1.3); piv = 0.0 if u < 0.4 else 1.0
		else:
			var u := (f - D) / (1.0 - D); var m := -L * (1.0 - D); var u2 := u * u; var u3 := u2 * u
			z = -L * D * 0.5 * (2.0 * u3 - 3.0 * u2 + 1.0) + m * (u3 - 2.0 * u2 + u) + L * D * 0.5 * (3.0 * u2 - 2.0 * u3) + m * (u3 - u2); a = lerpf(0.40, -0.20, ss(0.0, 0.9, u)) * ample; y = (0.055 + 0.03 * ample) * sin(PI * u) * (1.0 - 0.35 * u); piv = 1.0 - ss(0.1, 0.9, u)
		var R := ry(sg(s) * 0.10) * rx(a); var pv := TALON.lerp(POINTE, piv); var off := (ry(sg(s) * 0.10) * pv) - R * pv
		q.p[s] = Transform3D(R, Vector3(sg(s) * 0.105, y - SEMELLE, z - 0.01) + off)
	var c := cos(t * TAU); var mid := cos((t - 0.31) * TAU); var mid2 := cos((t - 0.31) * TAU * 2.0)
	q.h = Vector3(-0.030 * mid, 1.058 + 0.016 * mid2, -0.03); q.hr = ry(0.10 * c * ample) * rz(-0.04 * mid) * rx(0.05)
	q.tr = ry(-0.09 * c * ample) * rz(0.030 * mid) * rx(0.10 + 0.015 * mid2); q.tt = ry(-0.03 * c) * rx(0.10)
	for s in 2:
		var th := -0.36 * c * sg(s) * -1.0 * ample; bras(q, s, th - 0.02, 0.19, 0.34 + 0.30 * maxf(0.0, th)); q.bt[s] = Transform3D(Basis(), q.m[s])
	q.vu = 0.0; q.tenu = [0.0, 0.0]
	return q

# ------------------------------------------------------------------ mouvements : [nom, secondes, images par seconde, boucle, pose(t en secondes)]
const L_MARCHE := 1.22           # mètres par cycle : lus par scripts/passants.gd (PAS)
var clips := []
func _liste() -> void:
	var c := clips
	c.append(["marche", 1.12, 22, true, func(t): return marche(t / 1.12, L_MARCHE)])
	c.append(["marche_porte", 1.16, 22, true, func(t):
		var q := marche(t / 1.16, L_MARCHE, 0.92); var ph := cos((t / 1.16 - 0.31) * TAU * 2.0); q.tr = q.tr * rz(0.05); bras(q, 1, 0.16 * cos(t / 1.16 * TAU) + 0.05, 0.22, 0.45); porte(q, ph); return q])
	c.append(["debout", 9.0, 7, true, func(t): return debout(t / 9.0)])
	c.append(["debout_porte", 9.0, 7, true, func(t):
		var q := debout(t / 9.0, 0.35); q.tr = q.tr * rz(0.05); bras(q, 1, 0.10, 0.22, 0.45); porte(q, 0.4 * sin(t / 9.0 * TAU)); return q])
	c.append(["debout_skis", 9.0, 7, true, func(t): return debout_skis(t / 9.0)])
	c.append(["parle", 7.0, 12, true, func(t):                     # une main puis les deux dessinent la descente
		var q := debout(t / 7.0, 0.15); var a := tenue(0.3, 0.9, 2.6, 3.3, t); var z := tenue(3.3, 3.9, 5.4, 6.2, t); var F := Transform3D(q.tr, q.h); var v := sin(t * 5.2); var v2 := sin(t * 4.1 + 1.0)
		q.m[0] = q.m[0].lerp(F * Vector3(-0.20 - 0.09 * v, 0.33 + 0.07 * v2, 0.36), maxf(a, z)); q.m[1] = q.m[1].lerp(F * Vector3(0.18 + 0.07 * v2, 0.27 + 0.06 * v, 0.35), z)
		for s in 2: q.c[s] = q.c[s].lerp(q.tr * Vector3(sg(s) * 0.55, -0.8, -0.35), maxf(a, z) if s == 0 else z)
		q.tt = ry(0.22 * sin(t / 7.0 * TAU)) * rx(0.05 + 0.06 * sin(t * 6.3) * maxf(a, z)); q.tr = q.tr * ry(0.10 * v2 * z); return q])
	c.append(["ecoute", 7.0, 8, true, func(t):                     # mains sur les hanches, hoche la tête
		var q := debout(t / 7.0, 0.12); var F := Transform3D(q.hr, q.h)
		for s in 2: q.m[s] = F * Vector3(sg(s) * 0.215, 0.085, 0.07); q.c[s] = Vector3(sg(s) * 1.0, -0.15, -0.25)
		q.tt = ry(0.15 * sin(t / 7.0 * TAU)) * rx(0.07 + 0.09 * sin(t * TAU * 1.25) * tenue(1.5, 2.0, 3.6, 4.2, t)); return q])
	c.append(["rit", 7.0, 12, true, func(t):                       # écoute, rit, se redresse
		var q := debout(t / 7.0, 0.15); var r := tenue(2.4, 2.8, 4.2, 5.0, t); q.tr = q.tr * rx(-0.10 * r + 0.035 * r * sin(t * 17.0)); q.tt = q.tt * rx(-0.22 * r)
		for s in 2: bras(q, s, 0.10 + 0.25 * r, 0.20, 0.35 + 0.9 * r); q.bt[s] = Transform3D(Basis(), q.m[s])
		return q])
	c.append(["chausse", 10.0, 10, true, _chausse])
	c.append(["assis", 8.0, 9, true, _assis.bind(0)])
	c.append(["assis_boit", 8.0, 10, true, _assis.bind(1)])
	c.append(["patine", 1.7, 14, true, _patine])
	c.append(["pietine", 0.95, 20, true, func(t):
		var q := debout(0.0, 0.0); var f: float = t / 0.95
		for s in 2: var u := fposmod(f + 0.5 * s, 1.0); var up := sin(PI * u / 0.5) if u < 0.5 else 0.0; q.p[s] = Transform3D(ry(sg(s) * 0.12) * rx(0.10 * up), Vector3(sg(s) * 0.12, 0.065 * up - SEMELLE, 0.0)); bras(q, s, 0.05 + 0.10 * sin(f * TAU) * sg(s), 0.20, 0.35)
		q.h = Vector3(0.030 * sin(f * TAU), 1.060, -0.03); q.tt = rx(0.06); return q])
	c.append(["ecart", 0.80, 24, true, func(t):                    # pas de côté vers la gauche, 0,46 m par cycle
		var q := debout(0.0, 0.0); var f: float = t / 0.80
		for s in 2:
			var u := fposmod(f + (0.0 if s == 1 else 0.5), 1.0); var x := 0.0; var y := 0.0      # le pied gauche part, le droit suit
			if u < 0.42: var w := ss(0.0, 1.0, u / 0.42); x = lerpf(-0.29 * 0.46, 0.29 * 0.46, w); y = 0.07 * sin(PI * u / 0.42)
			else: x = 0.46 * 0.58 * (0.5 - (u - 0.42) / 0.58)
			q.p[s] = Transform3D(ry(sg(s) * 0.08), Vector3(sg(s) * 0.155 + x, y - SEMELLE, 0.0)); bras(q, s, 0.12, 0.34, 0.6)
		q.h = Vector3(0.015 * sin(f * TAU), 1.035, -0.04); q.tr = rx(0.10); return q])
	c.append(["dechausse", 8.4, 14, false, _dechausse])
	c.append(["siege", 1.0, 2, true, func(_t): return null])         # assis sur le télésiège : pose du skieur du joueur
	c.append(["droit", 1.0, 2, true, func(_t): return null])         # la pose de foule.bin : on passe de la glisse aux gens sans rien voir changer

func _chausse(t: float) -> P:                                      # penché sur ses fixations, il tape du talon, se relève
	var q := debout_skis(0.0); var z := q.copie(); var fix := Vector3(-0.17, 0.27, 0.13); var bat := [baton(Vector3(-0.52, 1.13, 0.32), Vector3(0.02, -1, 0.05)), baton(Vector3(-0.60, 1.12, 0.22), Vector3(-0.03, -1, 0.02))]
	var v := sin(t * 5.0); z.h = Vector3(-0.02, 0.74, -0.30); z.hr = rx(0.55); z.tr = ry(-0.12) * rx(1.12 + 0.02 * v); z.tt = ry(-0.10) * rx(0.85)
	z.m = [fix + Vector3(-0.03, 0.03 * v, 0.02), fix + Vector3(0.11, 0.05 - 0.02 * v, 0.05)]; z.c = [Vector3(-0.8, 0.2, -0.3), Vector3(0.9, 0.3, -0.2)]
	q.m[0] = q.h + Vector3(-0.27, 0.03, 0.10); q.m[1] = q.h + Vector3(0.27, 0.03, 0.10)
	for o in [q, z]: o.tenu = [0.0, 0.0]; o.bt = [bat[0], bat[1]] as Array[Transform3D]
	var o := P.entre(q, z, tenue(0.4, 1.7, 5.2, 6.4, t)); var k := tenue(6.8, 7.05, 7.05, 7.3, t) + tenue(7.5, 7.75, 7.75, 8.0, t)      # deux coups de talon
	o.p[0].origin.y += 0.09 * k; o.k[0] = o.p[0]; o.h.x += 0.04 * tenue(6.6, 6.9, 7.8, 8.2, t); o.tt = o.tt * rx(0.35 * tenue(6.4, 6.8, 7.8, 8.3, t))
	return o

const BANC := 0.50               # dessus du banc (tools/make_station.py, « Table »)
func _assis(t: float, boit: int) -> P:
	var q := P.new(); var w := sin(t / 8.0 * TAU); q.h = Vector3(0.012 * w, BANC + 0.115, 0.0); q.hr = rx(-0.10); q.tr = ry(0.10 * w) * rx(0.17); q.vu = 0.0; q.tenu = [0.0, 0.0]
	q.p = [Transform3D(ry(-0.12) * rx(0.0), Vector3(-0.15, -SEMELLE, 0.40)), Transform3D(ry(0.10), Vector3(0.14, -SEMELLE, 0.47))] as Array[Transform3D]; q.genou = [0.05, 0.05]
	q.m = [Vector3(-0.17, 0.86, 0.43), Vector3(0.16, 0.86, 0.46)] as Array[Vector3]; q.c = [Vector3(-0.9, -0.5, -0.2), Vector3(0.9, -0.5, -0.2)] as Array[Vector3]
	q.tt = ry(0.30 * sin(t / 8.0 * TAU + 0.8)) * rx(0.12)
	if boit == 1:
		var k := tenue(1.2, 2.1, 3.0, 3.9, t); q.m[0] = q.m[0].lerp(q.h + q.tr * Vector3(-0.075, 0.66, 0.27), k); q.tt = q.tt * rx(-0.28 * tenue(1.9, 2.3, 2.8, 3.4, t))
	else:
		var k := tenue(0.8, 1.4, 2.6, 3.3, t); var v := sin(t * 5.0); q.m[1] = q.m[1].lerp(q.h + q.tr * Vector3(0.22 + 0.06 * v, 0.42 + 0.05 * v, 0.34), k); q.tt = q.tt * rx(0.06 * sin(t * 6.0) * k)
	for s in 2: q.bt[s] = Transform3D(Basis(), q.m[s])
	return q

const V_PATINE := 0.95           # m/s
func _patine(t: float) -> P:                                      # file d'attente : une petite poussée des deux bâtons, il glisse
	var q := debout_skis(0.0); var T := 1.7; var push := ss(0.25, 0.95, t); var pl := ss(0.12, 0.26, t) * (1.0 - ss(0.95, 1.08, t)); var c := tenue(0.15, 0.8, 0.95, 1.6, t)
	q.h = Vector3(0, 1.075 - 0.05 * c, -0.045 - 0.05 * c); q.tr = rx(0.10 + 0.34 * c); q.hr = rx(0.03 + 0.12 * c); q.tt = rx(0.06 + 0.08 * c)
	for s in 2:
		var z := 0.34 - V_PATINE * clampf(t - 0.22, 0.0, 0.78); if t > 1.0: z = lerpf(z, 0.34, ss(1.0, T, t))
		var tip := Vector3(sg(s) * 0.36, 0.0 + 0.10 * (1.0 - pl) * sin(PI * clampf((t - 1.0) / (T - 1.0 + 0.2), 0.0, 1.0)), z); var o := Vector3(sg(s) * 0.30, 1.10 - 0.16 * push * (1.0 - ss(1.1, T, t)), z + lerpf(0.02, 0.30, push * (1.0 - ss(1.0, T, t))))
		q.bt[s] = baton(tip - (tip - o).normalized() * 1.17, tip - o); q.m[s] = q.bt[s].origin + Vector3(0, -0.01, -0.09); q.p[s].origin.z = 0.0; q.k[s] = q.p[s]
	return q

## il plante ses bâtons, se penche, sort un pied puis l'autre, relève les skis, les pose sur l'épaule, reprend les bâtons
func _dechausse(t: float) -> P:
	var bat := [baton(Vector3(-0.50, 1.13, 0.30), Vector3(0.02, -1, 0.05)), baton(Vector3(-0.58, 1.12, 0.20), Vector3(-0.03, -1, 0.02))]
	var a := debout_skis(0.0); var pl := a.copie(); pl.bt = [bat[0], bat[1]] as Array[Transform3D]; pl.m = [Vector3(-0.47, 1.10, 0.24), Vector3(-0.30, 1.08, 0.24)] as Array[Vector3]; pl.tr = ry(-0.35) * rx(0.14); pl.tt = ry(-0.4) * rx(0.2)
	var bas := pl.copie(); bas.h = Vector3(-0.01, 0.78, -0.29); bas.hr = rx(0.50); bas.tr = rx(1.10); bas.tt = rx(0.85); bas.m = [Vector3(-0.17, 0.22, 0.02), Vector3(0.17, 0.22, 0.02)] as Array[Vector3]; bas.c = [Vector3(-0.9, 0.2, -0.2), Vector3(0.9, 0.2, -0.2)] as Array[Vector3]; bas.tenu = [0.0, 0.0]
	var mi := bas.copie(); mi.h = Vector3(0.03, 0.96, -0.22); mi.hr = rx(0.25); mi.tr = rx(0.55); mi.tt = rx(0.55); mi.m = [Vector3(-0.28, 0.80, 0.18), Vector3(0.30, 0.80, 0.18)] as Array[Vector3]
	var recul := -0.30; var p0 := Transform3D(ry(-0.12), Vector3(-0.13, -SEMELLE, recul)); var p1 := Transform3D(ry(0.10), Vector3(0.13, -SEMELLE, recul - 0.04))
	var der := mi.copie(); der.p = [p0, p1] as Array[Transform3D]; der.h = Vector3(0, 0.76, -0.62); der.hr = rx(0.52); der.tr = rx(1.05); der.tt = rx(0.75); der.m = [Vector3(-0.10, 0.20, 0.13), Vector3(0.10, 0.20, 0.13)] as Array[Vector3]
	var fin := debout(0.0, 0.0); fin.h.z += recul; fin.p = [p0, p1] as Array[Transform3D]
	var deb := fin.copie(); deb.tr = rx(0.12); deb.tt = rx(0.25)
	for s in 2:                                                      # skis dressés devant lui, dos à dos
		deb.k[s] = Transform3D(rx(-1.32) * rz(-PI / 2.0 if s == 0 else PI / 2.0), Vector3(-0.05 - 0.004 * sg(s), 0.86, 0.14)); deb.m[s] = Vector3(-0.05 + sg(s) * 0.075, 1.02 - 0.16 * s, 0.10); deb.c[s] = Vector3(sg(s) * 0.8, -0.6, -0.2)
	var ep := debout_fin(recul, false); var z := debout_fin(recul, true); ep.bt = [bat[0], bat[1]] as Array[Transform3D]; deb.bt = ep.bt.duplicate(); ep.vu = 1.0; deb.vu = 1.0; ep.tenu = [0.0, 0.0]; var va := ep.copie(); va.m[1] = Vector3(-0.44, 1.05, 0.22); va.c[1] = Vector3(0.7, -0.6, 0.0); va.tr = va.tr * ry(-0.55) * rx(0.10); va.h.x -= 0.03
	# les skis suivent le corps quand il pivote pour attraper ses bâtons
	var rot := va.tr * ep.tr.inverse()
	for s in 2: va.k[s] = Transform3D(rot * ep.k[s].basis, va.h + rot * (ep.k[s].origin - ep.h)); va.k[s].basis = va.k[s].basis.orthonormalized()
	va.m[0] = va.h + rot * (ep.m[0] - ep.h)
	var o: P
	if t < 0.9: o = P.entre(a, pl, ss(0.0, 0.9, t)); o.tenu = [1.0, 1.0]
	elif t < 2.0: o = P.entre(pl, bas, ss(0.9, 2.0, t)); o.tenu = [1.0 - ss(0.9, 1.1, t), 1.0 - ss(0.9, 1.1, t)]
	elif t < 2.5: o = P.entre(bas, bas, 0.0); o.m[0].y += 0.02 * sin(t * 14.0); o.m[1].y += 0.02 * cos(t * 14.0)
	elif t < 4.0:
		o = P.entre(bas, mi, ss(2.5, 3.1, t))
		for s in 2:
			var u := ss(0.0, 1.0, clampf((t - 2.7 - 0.62 * s) / 0.62, 0.0, 1.0)); o.p[s] = P._t(pl.p[s], der.p[s], u); o.p[s].origin.y += 0.13 * sin(PI * u); o.k[s] = pl.k[s]
		o.h.z += lerpf(0.0, -0.25, ss(2.8, 3.9, t)); o.h.x += 0.05 * sin((t - 2.7) / 1.24 * PI * 2.0) * tenue(2.7, 2.9, 3.8, 3.95, t)
	elif t < 4.9: var ici := mi.copie(); ici.p = der.p.duplicate(); ici.h.z -= 0.25; o = P.entre(ici, der, ss(4.0, 4.9, t)); o.k = pl.k.duplicate()
	elif t < 5.9:
		var u := ss(4.9, 5.9, t); o = P.entre(der, deb, u)
		for s in 2: o.k[s] = P._t(pl.k[s], deb.k[s], u); o.m[s] = o.k[s] * (Vector3(sg(s) * 0.06, 0.06, 0.10).lerp(deb.k[s].affine_inverse() * deb.m[s], u))
	elif t < 6.9:
		var u := ss(5.9, 6.9, t); o = P.entre(deb, ep, u)
		for s in 2: o.k[s].origin.y += 0.10 * sin(PI * u)
		o.m[1] = (o.k[1] * (deb.k[1].affine_inverse() * deb.m[1])).lerp(ep.m[1], ss(0.45, 1.0, u))
	elif t < 7.6: o = P.entre(ep, va, ss(6.9, 7.6, t))
	else: o = P.entre(va, z, ss(7.6, 8.4, t)); o.tenu = [0.0, ss(7.6, 7.8, t)]; o.bt[1] = baton(o.m[1], Vector3(0.0, -1.0, 0.0).lerp(Vector3(0.10, -0.62, -0.72), ss(7.7, 8.4, t))); o.bt[0] = o.bt[1].translated(Vector3(-0.035, -0.02, 0.075))
	# il finit 30 cm derrière sa place de départ : la suite repart de là (RECUL dans scripts/passants.gd)
	return o
func debout_fin(recul: float, bt: bool) -> P:
	var q := debout(0.0, 0.35); q.tr = q.tr * rz(0.05); bras(q, 1, 0.10, 0.22, 0.45)
	if bt: porte(q, 0.0)
	else: var m1 := q.m[1]; porte(q, 0.0); q.m[1] = m1
	q.h.z += recul
	for s in 2: q.p[s].origin.z += recul; q.m[s].z += recul; q.k[s].origin.z += recul; q.bt[s].origin.z += recul
	return q

func _initialize() -> void:
	var out: String = OS.get_cmdline_user_args()[0]; DirAccess.make_dir_recursive_absolute(out); SkierBody._fin = false; b = SkierBody.new(); root.add_child(b); await process_frame; inv = b.m2s.affine_inverse()
	b.pose(0.42, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 1, 0.0); var ici := releve(null); var zero: Array[Transform3D] = []      # la pose « droit » telle qu'elle était quand foule.bin a été fait (tools/bake_foule.gd)
	for e in JSON.parse_string(FileAccess.get_file_as_string("res://tools/foule_pose.json")): zero.append(Transform3D(Basis(Vector3(e[0], e[4], e[8]), Vector3(e[1], e[5], e[9]), Vector3(e[2], e[6], e[10])), Vector3(e[3], e[7], e[11])))
	for i in 26: passe.append(zero[i] * ici[i].affine_inverse())
	_peau(out); _liste()
	var f := FileAccess.open(out + "/mouvements.bin", FileAccess.WRITE); f.store_32(clips.size()); f.store_32(SQUEL.size() + DUR.size()); var js := []
	for c in clips:
		var n: int = maxi(2, roundi(c[1] * c[2])); js.append({"nom": c[0], "duree": c[1], "images": n, "boucle": c[3]}); f.store_32(n + 1)
		for i in n + 1:
			var t: float = c[1] * i / n; if c[3] and i == n: t = 0.0
			var q: P = null
			if c[0] == "siege": b.tr_sit = 1.0; b.pose(0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 1, 0.0); b.tr_sit = 0.0
			elif c[0] == "droit": b.pose(0.42, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 1, 0.0)
			else: q = c[4].call(t); applique(q)
			var r := releve(q)
			for k in r.size():
				var m := r[k] * zero[k].affine_inverse()
				for row in 3: f.store_float(m.basis.x[row]); f.store_float(m.basis.y[row]); f.store_float(m.basis.z[row]); f.store_float(m.origin[row])
	var j := FileAccess.open(out + "/clips.json", FileAccess.WRITE); j.store_string(JSON.stringify({"clips": js, "cou": [zero[5].origin.x, zero[5].origin.y, zero[5].origin.z]})); print("PASSANTS ", js.map(func(e): return "%s %d" % [e.nom, e.images])); quit()

## sommets de la pose « droit », pièce par pièce, avec leurs os (4) et leurs poids
func _peau(out: String) -> void:
	var idx := {}; for i in SQUEL.size(): idx[SQUEL[i]] = i
	for mi in b.meshes:
		if mi.skin == null or String(mi.name).begins_with("Human"): continue
		var m := []; var os := []
		for i in mi.skin.get_bind_count():
			var bn := b.bi.get(mi.skin.get_bind_name(i), mi.skin.get_bind_bone(i)) as int; m.append(inv * b.sk.get_bone_global_pose(bn) * mi.skin.get_bind_pose(i)); var g := bn
			while g >= 0 and not idx.has(b.sk.get_bone_name(g)): g = b.sk.get_bone_parent(g)
			os.append(idx.get(b.sk.get_bone_name(g), 0) if g >= 0 else 0)
		for s in mi.mesh.get_surface_count():
			var a := mi.mesh.surface_get_arrays(s); var V: PackedVector3Array = a[Mesh.ARRAY_VERTEX]; var B: PackedInt32Array = a[Mesh.ARRAY_BONES]; var W: PackedFloat32Array = a[Mesh.ARRAY_WEIGHTS]; var n := B.size() / V.size(); var v := PackedVector3Array(); var w := PackedFloat32Array(); w.resize(V.size() * 26)
			for i in V.size():
				var p := Vector3.ZERO; var tw := 0.0
				for q in n: var g := W[i * n + q]; if g > 0.0: p += (m[B[i * n + q]] as Transform3D) * V[i] * g; tw += g; w[i * 26 + os[B[i * n + q]]] += g
				v.append(p / maxf(tw, 1e-6))
			_ecrit(out + "/%s_%d.bin" % [mi.name, s], v, w)
	for s in 2:
		var l := [["Chaussure", b.skis[s].get_child(1), 18 + s], ["Tige", b.skis[s].get_child(2), 20 + s], ["Ski", b.skis[s].get_child(0), 22 + s]]
		for e in l: _dur(out + "/%s%d" % [e[0], s], e[1], b.skis[s].transform * (e[1] as Node3D).transform, e[2])
		_dur(out + "/Baton%d" % s, b.poles[s].get_child(0) if b.poles[s].get_child_count() > 0 else b.poles[s], b.poles[s].transform, 24 + s)
func _dur(nm: String, n: MeshInstance3D, t: Transform3D, os: int) -> void:
	for s in n.mesh.get_surface_count():
		var v := PackedVector3Array(); for q: Vector3 in n.mesh.surface_get_arrays(s)[Mesh.ARRAY_VERTEX]: v.append(t * q)
		var w := PackedFloat32Array(); w.resize(v.size() * 26); for i in v.size(): w[i * 26 + os] = 1.0
		_ecrit("%s_%d.bin" % [nm, s], v, w)
var passe: Array[Transform3D] = []      # de la pose d'aujourd'hui à celle de foule.bin, os par os
func _ecrit(nm: String, v: PackedVector3Array, w: PackedFloat32Array) -> void:
	for i in v.size():
		var p := Vector3.ZERO; var tw := 0.0
		for k in 26: var g := w[i * 26 + k]; if g > 0.0: p += passe[k] * v[i] * g; tw += g
		v[i] = p / maxf(tw, 1e-6)
	var f := FileAccess.open(nm, FileAccess.WRITE); f.store_32(v.size()); f.store_buffer(v.to_byte_array()); f.store_buffer(w.to_byte_array())
