extends "res://tools/bake_passants.gd"
# bake_surf.gd -- DOSSIER : poses et mouvements des snowboardeurs, composés sur le skieur du joueur avec les outils de bake_passants.gd ; make_surf.py en tire data/surf.bin (il glisse) et data/surf_mouv.bin
# (assis dans la neige, file, planche sous le bras…). Regular seulement : pied gauche devant, poitrine vers -X, planche le long de Z ; le goofy est son reflet dans un miroir (crowd.gd).
# Os 18 à 21 : chaussures et tiges ; 22 : la planche.
const ENTRAXE := 0.26            # des fixations au milieu de la planche
const DESSUS := 0.030            # dessus de l'embase des fixations
const AVANT := deg_to_rad(-75.0) # pied avant ouvert de 15°, pied arrière de -9°
const ARRIERE := deg_to_rad(-99.0)
const DEMI := 0.125

## planche sur la carre, a > 0 vers les orteils (-X) : elle tourne autour de cette carre, posée dans la neige
static func carre(a: float) -> Transform3D:
	var e := -signf(a) * DEMI; var r := rz(a); return Transform3D(r, Vector3(e, 0, 0) - r * Vector3(e, 0, 0) + Vector3(0, -0.012 * absf(sin(a)), 0))
static func pied(pl: Transform3D, s: int) -> Transform3D: return pl * Transform3D(ry(AVANT if s == 1 else ARRIERE), Vector3(0, DESSUS - SEMELLE, (0.0 if s == -1 else sg(s)) * ENTRAXE))
func sur(q: P, pl: Transform3D) -> void:
	q.k = [pl, pl] as Array[Transform3D]; for s in 2: q.p[s] = pied(pl, s)
	q.vu = 0.0; q.tenu = [0.0, 0.0]; q.genou = [0.0, 0.0]
func mains(q: P, g: Vector3, d: Vector3) -> void:      # dans le repère du buste : gauche, droite
	var F := Transform3D(q.tr, q.h); q.m = [F * d, F * g] as Array[Vector3]; for s in 2: q.c[s] = q.tr * Vector3(sg(s) * 0.35, -0.75, -0.55); q.bt[s] = Transform3D(Basis(), q.m[s])

## il glisse : k = 1 sur les orteils (virage à droite), -1 sur les talons, 0 entre les deux, plus grand
func glisse(k: int) -> P:
	var q := P.new()
	if k == 0:
		sur(q, Transform3D()); q.h = Vector3(0.045, 0.86, -0.02); q.hr = ry(deg_to_rad(-74)) * rx(0.12); q.tr = ry(deg_to_rad(-60)) * rx(0.26); q.tt = ry(deg_to_rad(-12)) * rx(0.10); mains(q, Vector3(0.45, 0.10, 0.22), Vector3(-0.44, 0.12, 0.10))
	elif k > 0:      # talons levés, genoux et bassin poussés vers la neige, buste plus droit
		sur(q, carre(0.74)); q.h = Vector3(-0.47, 0.75, -0.03); q.hr = rz(0.46) * ry(deg_to_rad(-80)) * rx(-0.06); q.tr = rz(0.36) * ry(deg_to_rad(-68)) * rx(0.08); q.tt = rz(0.14) * ry(deg_to_rad(-22)) * rx(0.08); mains(q, Vector3(0.48, 0.12, 0.16), Vector3(-0.50, 0.20, 0.04))
	else:            # assis dans le vide, bras devant
		sur(q, carre(-0.66)); q.h = Vector3(0.47, 0.60, -0.03); q.hr = rz(-0.20) * ry(deg_to_rad(-66)) * rx(0.42); q.tr = rz(-0.16) * ry(deg_to_rad(-48)) * rx(0.50); q.tt = rz(-0.05) * ry(deg_to_rad(8)) * rx(0.12); mains(q, Vector3(0.38, 0.20, 0.34), Vector3(-0.42, 0.16, 0.26))
	return q

## assis dans la neige, face à la vallée, planche en travers sur la carre arrière ; repère couché sur la pente
func assis_neige(t: float) -> P:
	var q := P.new(); var w := sin(t * TAU); var r := sin(t * TAU * 3.0); var pl := carre(-0.80); pl.origin += Vector3(-0.06, -0.03, 0); sur(q, pl)
	q.h = Vector3(0.66, 0.085, 0.0); q.hr = ry(deg_to_rad(-90)) * rx(-0.22); q.tr = ry(deg_to_rad(-90) + 0.05 * w) * rx(0.10 + 0.012 * r + 0.02 * w); q.genou = [0.16, 0.16]
	q.tt = ry(deg_to_rad(-90) + 0.55 * (0.7 * sin(t * TAU + 0.5) + 0.3 * sin(t * TAU * 2.0 + 1.9))) * rx(0.10 + 0.05 * w)
	q.m = [Vector3(0.27, 0.475, -0.21), Vector3(0.25, 0.475, 0.20)] as Array[Vector3]; q.c = [Vector3(0.3, -0.35, -1.0), Vector3(0.3, -0.35, 1.0)] as Array[Vector3]
	return q

## debout, seul le pied avant attaché, l'autre posé sur la planche
func un_pied(t: float) -> P:
	var q := P.new(); var w := sin(t * TAU); var r := sin(t * TAU * 3.0); sur(q, Transform3D()); q.p[0] = Transform3D(ry(deg_to_rad(-62)), Vector3(-0.01, 0.012 - SEMELLE, -0.02))
	q.h = Vector3(0.02 + 0.010 * w, 1.055 - 0.006 * absf(w), 0.10 + 0.020 * w); q.hr = ry(deg_to_rad(-52)) * rx(0.03) * rz(-0.03 * w); q.tr = ry(deg_to_rad(-38) + 0.06 * w) * rx(0.09 + 0.01 * r); q.tt = ry(deg_to_rad(-12) + 0.45 * (0.7 * sin(t * TAU + 0.4) + 0.3 * sin(t * TAU * 2.0 + 1.9))) * rx(0.10)
	for s in 2: bras(q, s, 0.08 + 0.03 * sin(t * TAU * 3.0 + s), 0.20, 0.35); q.bt[s] = Transform3D(Basis(), q.m[s])
	return q

## il pousse du pied arrière, côté orteils, à 0,95 m/s
func pousse(t: float) -> P:
	var T := 1.7; var q := un_pied(0.0); var a := ss(0.0, 0.25, t); var c := tenue(0.05, 0.40, 0.80, 1.5, t); var z := 0.16 - V_PATINE * clampf(t - 0.25, 0.0, 0.62); var y := 0.0
	if t < 0.25: z = lerpf(-0.10, 0.16, a); y = 0.09 * sin(PI * t / 0.25)
	elif t > 0.87: var u := ss(0.87, T, t); z = lerpf(0.16 - V_PATINE * 0.62, -0.10, u); y = 0.10 * sin(PI * u)
	var lever := 0.45 * tenue(0.70, 0.88, 0.95, 1.35, t); q.p[0] = Transform3D(ry(deg_to_rad(-38)) * rx(lever), Vector3(-0.235, y - SEMELLE + 0.13 * sin(lever), z))
	q.h = Vector3(-0.03 - 0.03 * c, 0.985 - 0.045 * c, 0.13 + 0.05 * c); q.hr = ry(deg_to_rad(-46)) * rx(0.10 + 0.05 * c); q.tr = ry(deg_to_rad(-34)) * rx(0.20 + 0.10 * c); q.tt = ry(deg_to_rad(-8)) * rx(0.14)
	for s in 2: bras(q, s, 0.15 + 0.35 * (c - 0.4) * -sg(s), 0.42, 0.55); q.bt[s] = Transform3D(Basis(), q.m[s])
	return q

## planche sous le bras droit, contre le corps, fixations dehors
func sous_bras(q: P, bal: float) -> void:
	var a := q.tr.z; a.y = 0.0; var F := Transform3D(ry(atan2(a.x, a.z)), q.h); var pl := F * Transform3D(rx(-0.13 + 0.02 * bal) * rz(0.10 + PI / 2.0), Vector3(-0.285, -0.035, 0.06)); q.k = [pl, pl] as Array[Transform3D]
	q.m[0] = pl * Vector3(-0.150, 0.055, -0.02); q.c[0] = q.tr * Vector3(-0.55, 0.0, -0.9); q.tr = q.tr * rz(-0.04)

func _porte(f: Callable) -> Callable: return func(t): var q: P = f.call(t); sous_bras(q, 0.0); return q

## il défait ses fixations, recule d'un pas, ramasse la planche et la cale sous son bras. Il finit à 35 cm côté talons, tourné d'un quart de tour (SURF_RECUL dans scripts/passants.gd)
const SURF_RECUL := 0.36
func fin_dechausse() -> P:
	var q := debout(0.0, 0.35); sous_bras(q, 0.0); var T := Transform3D(ry(-PI / 2.0), Vector3(SURF_RECUL, 0, 0)); q.h = T * q.h; q.hr = T.basis * q.hr; q.tr = T.basis * q.tr; q.tt = T.basis * q.tt
	for s in 2: q.p[s] = T * q.p[s]; q.m[s] = T * q.m[s]; q.c[s] = T.basis * q.c[s]; q.k[s] = T * q.k[s]; q.bt[s] = Transform3D(Basis(), q.m[s])
	return q
func _dechausse_surf(t: float) -> P:
	var a := glisse(0); var bas := a.copie(); var f := ry(-PI / 2.0); bas.h = Vector3(0.27, 0.62, 0.0); bas.hr = f * rx(0.55); bas.tr = f * rx(1.02); bas.tt = f * rx(0.80); bas.m = [Vector3(-0.10, 0.20, -0.24), Vector3(-0.10, 0.20, 0.18)] as Array[Vector3]; bas.c = [Vector3(-0.3, 0.2, -1.0), Vector3(-0.3, 0.2, 1.0)] as Array[Vector3]
	var z := fin_dechausse(); var leve := z.copie(); leve.k = a.k.duplicate(); leve.h = Vector3(0.40, 1.00, 0.0); leve.tr = f * rx(0.35); leve.tt = f * rx(0.45); for s in 2: leve.m[s] = Vector3(0.12, 0.92, sg(s) * 0.26)
	var der := leve.copie(); der.h = Vector3(0.52, 0.60, 0.0); der.hr = f * rx(0.55); der.tr = f * rx(1.05); der.tt = f * rx(0.80); der.m = [Vector3(0.13, 0.10, -0.12), Vector3(0.13, 0.10, 0.12)] as Array[Vector3]; der.c = bas.c.duplicate()
	var deb := z.copie(); var pl := Transform3D(rx(0.0) * rz(-PI / 2.0 + 0.15), Vector3(0.08, 0.86, 0.0)); deb.k = [pl, pl] as Array[Transform3D]; deb.tr = f * rx(0.14); deb.tt = f * rx(0.30); deb.m = [pl * Vector3(-0.13, -0.04, -0.17), pl * Vector3(-0.13, -0.04, 0.17)] as Array[Vector3]; deb.c = [Vector3(0.4, -0.5, -1.0), Vector3(0.4, -0.5, 1.0)] as Array[Vector3]
	var o: P
	if t < 1.2: o = P.entre(a, bas, ss(0.0, 1.2, t))
	elif t < 2.4: o = P.entre(bas, bas, 0.0); for s in 2: o.m[s].y += 0.02 * sin(t * 13.0 + s); o.m[s].z += 0.03 * sin(t * 3.0)
	elif t < 4.0:
		o = P.entre(bas, leve, ss(2.4, 3.9, t))
		for s in 2: var u := ss(0.0, 1.0, clampf((t - 2.6 - 0.65 * s) / 0.65, 0.0, 1.0)); o.p[s] = P._t(a.p[s], leve.p[s], u); o.p[s].origin.y += 0.15 * sin(PI * u)
		o.k = a.k.duplicate()
	elif t < 5.0: o = P.entre(leve, der, ss(4.0, 5.0, t)); o.k = a.k.duplicate()
	elif t < 6.2:
		var u := ss(5.0, 6.2, t); o = P.entre(der, deb, u)
		for s in 2: o.k[s] = P._t(a.k[s], pl, u); o.m[s] = o.k[s] * Vector3(lerpf(0.13, -0.13, 0.0) * (1.0 - 2.0 * u), -0.04 * u, sg(s) * lerpf(0.12, 0.17, u))
	else: o = P.entre(deb, z, ss(6.2, 7.6, t))
	return o

func _liste() -> void:
	var c := clips
	for k in 3: c.append(["glisse%d" % k, 1.0, 2, true, func(_t): return glisse([0, 1, -1][k])])
	c.append(["droit", 1.0, 2, true, func(_t): return glisse(0)])
	c.append(["assis_neige", 9.0, 8, true, func(t): return assis_neige(t / 9.0)])
	c.append(["debout_skis", 9.0, 7, true, func(t): return un_pied(t / 9.0)])
	c.append(["patine", 1.7, 14, true, pousse])
	c.append(["dechausse", 7.6, 14, false, _dechausse_surf])
	c.append(["siege", 1.0, 2, true, func(_t):
		var q := P.new(); var pl := Transform3D(ry(deg_to_rad(48)), Vector3(-0.085, 0.0, -0.17)); sur(q, pl); q.p[0] = Transform3D(ry(-0.12), Vector3(-0.13, 0.012 - SEMELLE, -0.12)); q.h = BASSIN_ + Vector3(0, 0, 0); q.hr = rx(-0.20); q.tr = rx(0.02); q.tt = rx(0.10)
		q.m = [Vector3(-0.15, 0.66, -0.12), Vector3(0.15, 0.66, -0.10)] as Array[Vector3]; q.c = [Vector3(-0.9, -0.5, -0.4), Vector3(0.9, -0.5, -0.4)] as Array[Vector3]; return q])
	for e in [["marche_porte", 1.16, 22, func(t): return marche(t / 1.16, L_MARCHE, 0.92)], ["debout_porte", 9.0, 7, func(t): return debout(t / 9.0, 0.35)]]: c.append([e[0], e[1], e[2], true, _porte(e[3])])
	var base := []; base.assign(clips); clips = []; super(); var l := clips; clips = base      # pas de côté et demi-tours de bake_passants.gd, planche sous le bras
	for e in l: if e[0] in ["pietine", "ecart"]: clips.append([e[0], e[1], e[2], e[3], _porte(e[4])])
const BASSIN_ := SkierBody.BASSIN

func _initialize() -> void:
	var out: String = OS.get_cmdline_user_args()[0]; DirAccess.make_dir_recursive_absolute(out); b = SkierBody.new(); root.add_child(b); await process_frame; inv = b.m2s.affine_inverse()
	b.pose(0.42, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 1, 0.0); var zero := releve(null); for i in 26: passe.append(Transform3D())
	_peau(out); _liste(); _bonnet(out)
	var js := []; var f := FileAccess.open(out + "/mouvements.bin", FileAccess.WRITE)
	for c in clips:
		var n: int = maxi(2, roundi(c[1] * c[2])); js.append({"nom": c[0], "duree": c[1], "images": n, "boucle": c[3]})
		for i in n + 1:
			var t: float = c[1] * i / n; if c[3] and i == n: t = 0.0
			var q: P = c[4].call(t); applique(q); var r := releve(q)
			for k in 26:
				var m := r[k] * zero[k].affine_inverse()
				for row in 3: f.store_float(m.basis.x[row]); f.store_float(m.basis.y[row]); f.store_float(m.basis.z[row]); f.store_float(m.origin[row])
	var pose := []; for k in 26: var t := zero[k]; pose.append([t.basis.x.x, t.basis.y.x, t.basis.z.x, t.origin.x, t.basis.x.y, t.basis.y.y, t.basis.z.y, t.origin.y, t.basis.x.z, t.basis.y.z, t.basis.z.z, t.origin.z])
	var j := FileAccess.open(out + "/clips.json", FileAccess.WRITE); j.store_string(JSON.stringify({"clips": js, "zero": pose})); print("SURF ", js.map(func(e): return "%s %d" % [e.nom, e.images])); quit()

## le bonnet de casques.gd, tel qu'il est sur la tête : même format que bake_foule.gd (une seule pose), pour make_surf.py
func _bonnet(out: String) -> void:
	b.pose(0.42, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 1, 0.0); var T := inv * b._gpose("head") * b._pose_tete; var m := Casques.forme("Bonnet")
	for s in m.get_surface_count():
		var a := m.surface_get_arrays(s); var V := PackedVector3Array(); var N := PackedVector3Array(); var C: PackedColorArray = a[Mesh.ARRAY_COLOR] if a[Mesh.ARRAY_COLOR] != null else PackedColorArray(); var o := PackedFloat32Array()
		for v: Vector3 in a[Mesh.ARRAY_VERTEX]: V.append(T * v)
		for v: Vector3 in a[Mesh.ARRAY_NORMAL]: N.append((T.basis * v).normalized())
		for i in V.size(): var c := C[i] if C.size() > i else Color(1, 1, 1); for x in [c.r, c.g, c.b, float(s), 0.0, 0.0]: o.append(x)
		var f := FileAccess.open(out + "/bonnet%d.dat" % s, FileAccess.WRITE); f.store_32(V.size()); f.store_32(a[Mesh.ARRAY_INDEX].size()); f.store_buffer(a[Mesh.ARRAY_INDEX].to_byte_array()); f.store_buffer(V.to_byte_array()); f.store_buffer(N.to_byte_array()); f.store_buffer(o.to_byte_array())
