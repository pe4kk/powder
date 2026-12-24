extends SceneTree
# corps.gd [--filtre=mot] [--detail=2] [--planche=fichier] : le skieur passe toutes ses poses et tous ses passages d'une pose à l'autre, sans image.
# Signale : main loin de ce qu'elle tient, pied hors de la chaussure, coude, genou, poignet, cou ou hanche pliés au-delà du possible, bras ou bâton à travers le corps, les skis ou la neige, skis croisés, à-coups.
# --planche : enregistre les poses pour tests/planche.gd, qui les dessine de face, de profil et de dos.
var m; var s: Skier; var b: SkierBody; var hf: HeightField; var out := {}; var pires := {}; var clichés := []; var avant := {}; var ici := Vector2.ZERO; var cap := 0.0; var nom := ""; var tt := 0.0; var filtre := ""
const DT := 1.0 / 60.0
const Z := {"steer": 0.0, "tuck": 0.0, "brake": 0.0, "push": 0.0, "jump": false, "flip": 0.0}

func _initialize() -> void:
	m = load("res://main.tscn").instantiate(); root.add_child(m); await process_frame; await process_frame; m.set_process(false); m.menu.close(); s = m.skier; b = m.body; hf = m.core; m.monde.save = false; filtre = String(m.args.get("filtre", ""))
	var l: Dictionary = m.chrono.lines.filter(func(q): return q.name == "Cachette")[0]; var p: PackedVector2Array = l.p; var k := 0; var best := 9.0
	for i in range(4, p.size() - 6): var g := hf.normal(p[i].x, p[i].y, 4.0); var e := absf(g.y - 0.965) + 4.0 * absf(hf.bumpy(p[i].x, p[i].y)); if e < best: best = e; k = i
	ici = p[k]; var d := p[k + 1] - p[k]; cap = atan2(d.x, d.y)
	_poses(); _reel()
	print("CORPS bilan : ", " ; ".join(pires.keys().map(func(q): return "%s %.0f %% des images" % [q, 100.0 * pires[q][0] / maxf(1.0, n)])) if not pires.is_empty() else "CORPS bilan : rien à signaler", " ; ", n, " images")
	for q in pires: print("CORPS pire %s : %.3f, %s" % [q, pires[q][1], pires[q][2]])
	if m.args.has("planche"): var f := FileAccess.open(m.args.planche, FileAccess.WRITE); f.store_var(clichés); f.close(); print("CORPS clichés : ", " | ".join(clichés.map(func(q): return q.nom)))
	quit()

# ---------------------------------------------------------------- poses fabriquées : l'état du skieur est imposé, le corps suit
func _poses() -> void:
	var sol := {"grounded": true, "vit": 14.0, "tuck": 0.0, "brake": 0.0, "lean": 0.0, "carve": 0.0, "grab": 0.0, "grab_kind": 0, "spin_v": 0.0, "flip": 0.0, "flip_way": 0, "eta": 0.0, "big": false, "switch": false, "wobble": 0.0, "compress": 0.0, "push": 0.0, "plant": 1.0, "plant_side": 1, "spin": 0.0}
	var air := sol.duplicate(); air.grounded = false; air.eta = 1.2; air.big = true
	var E := func(base: Dictionary, plus: Dictionary) -> Dictionary: var o := base.duplicate(); o.merge(plus, true); return o
	_joue("debout", [[0.6, E.call(sol, {"vit": 0.0})]]); _joue("glisse", [[0.6, sol]])
	_joue("schuss", [[1.2, E.call(sol, {"tuck": 1.0, "vit": 24.0})], [0.8, sol]])
	_joue("frein", [[1.0, E.call(sol, {"brake": 1.0})], [0.6, sol]])
	for sg in [-1.0, 1.0]:
		for tk in [0.0, 1.0]: _joue("virage %s%s" % ["gauche" if sg < 0 else "droite", " schuss" if tk > 0.5 else ""], [[1.0, E.call(sol, {"lean": sg * 0.75, "carve": 1.0, "tuck": tk})], [0.8, E.call(sol, {"lean": -sg * 0.75, "carve": 1.0, "tuck": tk})]])
	_joue("saut préparé", [[0.5, E.call(sol, {"compress": 1.0})], [0.5, air]])
	_joue("déséquilibre", [[0.8, E.call(sol, {"wobble": 1.0})]]); _joue("déséquilibre schuss", [[0.8, E.call(sol, {"wobble": 1.0, "tuck": 1.0})]])
	_joue("en arrière", [[1.0, E.call(sol, {"switch": true})], [0.8, E.call(sol, {"switch": true, "lean": 0.6, "carve": 1.0})], [0.8, E.call(sol, {"switch": true, "brake": 1.0})]])
	for tk in [0.0, 1.0]:
		var t := " schuss" if tk > 0.5 else ""
		_joue("vol" + t, [[0.3, E.call(sol, {"tuck": tk})], [0.8, E.call(air, {"tuck": tk})], [0.5, E.call(sol, {"tuck": tk, "compress": -0.7})]])
		for sg in [-1.0, 1.0]: _joue("rotation %s%s" % ["gauche" if sg > 0 else "droite", t], [[0.2, sol], [0.8, E.call(air, {"spin_v": sg * 7.0, "tuck": tk})]])
		for g in 8:
			var nm := "grab %s%s" % [Skier.GRABS[g], t]
			_joue(nm, [[0.25, E.call(sol, {"tuck": tk})], [0.2, E.call(air, {"tuck": tk})], [0.7, E.call(air, {"grab": 1.0, "grab_kind": g, "tuck": tk})], [0.3, E.call(air, {"tuck": tk, "eta": 0.2})]])
			for sg in [-1.0, 1.0]: _joue("%s rotation %s" % [nm, "gauche" if sg > 0 else "droite"], [[0.2, sol], [0.3, E.call(air, {"spin_v": sg * 7.0, "tuck": tk})], [0.6, E.call(air, {"grab": 1.0, "grab_kind": g, "tuck": tk, "spin_v": sg * 7.0})]])
			_joue(nm + " en arrière", [[0.25, E.call(sol, {"switch": true, "tuck": tk * 0.3})], [0.2, E.call(air, {"tuck": tk * 0.3, "sw0": true})], [0.6, E.call(air, {"grab": 1.0, "grab_kind": g, "tuck": tk * 0.3, "sw0": true})]])
			for fw in [-1, 1]: _joue("%s salto %s" % [nm, "avant" if fw > 0 else "arrière"], [[0.2, sol], [1.1, E.call(air, {"flip_way": fw, "tour": fw * TAU, "grab": 1.0, "grab_kind": g, "tuck": tk})]])
		for fw in [-1, 1]:
			_joue("salto %s%s" % ["avant" if fw > 0 else "arrière", t], [[0.2, sol], [1.1, E.call(air, {"flip_way": fw, "tour": fw * TAU, "tuck": tk})], [0.4, E.call(sol, {"compress": -0.6})]])
			_joue("cork %s%s" % ["avant" if fw > 0 else "arrière", t], [[0.2, sol], [1.1, E.call(air, {"flip_way": fw, "tour": fw * TAU, "tuck": tk, "spin_v": 7.0})]])
	_joue("vol frein", [[0.2, sol], [0.7, E.call(air, {"brake": 1.0})]])
	for g in 8: _joue("grab %s frein" % Skier.GRABS[g], [[0.2, sol], [0.7, E.call(air, {"brake": 1.0, "grab": 1.0, "grab_kind": g})]])

func _joue(n_: String, etapes: Array) -> void:
	if filtre != "" and not n_.contains(filtre): return
	nom = n_; tt = 0.0; avant = {}; s.place(ici.x, ici.y, cap); s.crash_t = 0.0; m._air = 0.0; m._cork = 0.0; b.tr_grab = 0.0; b.tr_spin = 0.0; b.tr_tuck = 0.0; b.tr_open = 0.0; b.tr_arch = 0.0; m._up = hf.normal(ici.x, ici.y); m.crouch = 0.3
	var v := {}; var y0 := s.pos.y; var fini := etapes[0][1] as Dictionary; for q in fini: v[q] = fini[q]
	for q in ["tuck", "brake", "lean", "carve", "grab", "wobble", "compress", "push", "spin_v"]: v[q] = 0.0
	if fini.switch: b.tr_back = 1.0
	else: b.tr_back = 0.0
	for r in etapes.size():
		var c: Dictionary = etapes[r][1]; var T: float = etapes[r][0]; var t := 0.0
		while t < T:
			t += DT; tt += DT; s.t += DT
			for q in c:
				if q == "grab_kind" and c.grab < 0.5: continue             # le ski est relâché : même main jusqu'au bout
				if not c[q] is float: v[q] = c[q]
				elif q in ["tuck"]: v[q] += (c[q] - v[q]) * minf(1.0, DT * 6.0)
				elif q in ["grab"]: v[q] = move_toward(v[q], c[q], DT * 6.5)
				elif q in ["spin_v"]: v[q] = move_toward(v[q], c[q], DT * 34.0)
				elif q in ["eta"]: v[q] = maxf(0.05, c[q] - (t if c[q] > 0.5 else 0.0) * 0.6)
				elif q in ["compress"]: v[q] += (c[q] - v[q]) * minf(1.0, DT * 5.0)
				elif q != "tour": v[q] += (c[q] - v[q]) * minf(1.0, DT * 8.0)
			for q in ["grounded", "tuck", "brake", "lean", "carve", "grab", "grab_kind", "spin_v", "flip_way", "eta", "big", "wobble", "compress", "push", "plant", "plant_side"]: s.set(q, v[q])
			s.switch = v.switch and v.grounded; s._sw0 = c.get("sw0", false); s.flip = c.tour * t / T if c.has("tour") and t < T - DT else 0.0; s.spin = 0.0 if v.grounded else s.spin + v.spin_v * DT; s.yaw = cap + (0.0 if v.grounded else s.spin)
			var g := hf.normal(ici.x, ici.y); var f := Vector3(sin(cap), 0, cos(cap)); s.vel = (f - g * f.dot(g)).normalized() * v.vit; s.normal = g; s.pos.y = y0 + (0.0 if v.grounded else 1.6)
			m._sync_view(1.0); m._update_body(DT); _mesure()
			if absf(t - T) < DT * 0.51 or (c.has("tour") and (absf(t - T * 0.25) < DT * 0.5 or absf(t - T * 0.5) < DT * 0.5 or absf(t - T * 0.75) < DT * 0.5)): _cliché()

# ---------------------------------------------------------------- vraies descentes : virages, bosses, départ à l'arrêt ; les bâtons vus du sol
func _reel() -> void:
	for e in [["départ poussé", "Cachette", 0.3, 0.0, 6.0], ["slalom", "Cachette", 0.3, 12.0, 12.0], ["bosses", "", 0.0, 8.0, 9.0]]:
		if filtre != "" and not String(e[0]).contains(filtre): continue
		nom = e[0]; tt = 0.0; avant = {}; var o := ici; var an := cap
		if e[0] == "bosses":
			for c in m.chrono.lines:
				for i in range(0, c.p.size() - 12, 3): if o == ici and hf.bumpy(c.p[i].x, c.p[i].y) > 0.6 and hf.bumpy(c.p[i + 10].x, c.p[i + 10].y) > 0.6: o = c.p[i]; var dd: Vector2 = c.p[i + 6] - c.p[i]; an = atan2(dd.x, dd.y)
		s.place(o.x, o.y, an); s.vel = Vector3(sin(an), 0, cos(an)) * float(e[3]); m._snap_view(); var lent := 0.0; var pose_ := [Vector3.INF, Vector3.INF]; var gl := 0.0; var gn := 0
		while tt < e[4]:
			tt += DT; var i := Z.duplicate(); i.push = 1.0 if e[0] == "départ poussé" else 0.0
			var per := 1.5 if e[0] == "bosses" else 2.4
			if e[0] != "départ poussé": i.steer = (0.75 if fmod(tt, per) < per * 0.5 else -0.75) - clampf(wrapf(s.yaw - an, -PI, PI) * -0.6, -0.6, 0.6)
			for q in 2: s.step(DT / 2.0, i)
			if s.crash_t > 0.0: break
			m._sync_view(1.0); m._update_body(DT); _mesure()
			for q in 2:                                  # pointe plantée : elle ne doit pas glisser sur la neige
				var tip: Vector3 = b.global_transform * b.poles[q].transform * Vector3(0, -PL, 0); var h := tip.y - hf.height(tip.x, tip.z)
				if h < 0.04 and s.grounded: if pose_[q] != Vector3.INF: gl += Vector2(tip.x - pose_[q].x, tip.z - pose_[q].z).length(); gn += 1
				pose_[q] = tip if h < 0.04 else Vector3.INF
			if int(tt * 60.0) % 10 == 0 and tt < 3.4: _cliché()
		print("CORPS %s : pointes au sol %d images, elles y glissent de %.1f cm par image ; vitesse finale %.0f km/h" % [nom, gn, 100.0 * gl / maxi(1, gn), s.speed() * 3.6])

# ---------------------------------------------------------------- mesures (repère du skieur)
const PL := 1.2                      # longueur du bâton sous la main
var n := 0
func _j(q: String) -> Vector3: return b.m2s.affine_inverse() * b._gpose(q).origin
func _note(q: String, v: float, lim: float) -> void:
	if v <= lim: return
	if not pires.has(q): pires[q] = [0, 0.0, "", {}]
	var e: Array = pires[q]; e[0] += 1
	if v > e[1]: e[1] = v; e[2] = "%s à %.2f s" % [nom, tt]
	if not e[3].has(nom) and e[3].size() < 40: e[3][nom] = true; print("CORPS %-34s %-40s à %.2f s : %.2f (limite %.2f)" % [q, nom, tt, v, lim])
static func _seg(a: Vector3, c: Vector3, d: Vector3, e: Vector3) -> float: var q := Geometry3D.get_closest_points_between_segments(a, c, d, e); return q[0].distance_to(q[1])
static func _ang(a: Vector3, c: Vector3) -> float: return rad_to_deg(a.angle_to(c))

func _mesure() -> void:
	n += 1
	var P := _j("pelvis"); var N := _j("neck_01"); var H := _j("head") + (_j("head") - N).normalized() * 0.09; var C := P.lerp(N, 0.72); var up := (N - P).normalized(); var left := (_j("upperarm_l") - _j("upperarm_r")).normalized()
	var hl := (_j("thigh_l") - _j("thigh_r")).normalized(); var front := left.cross(up).normalized(); var bas := P.lerp(N, 0.18)
	_note("tête trop tournée (°)", _ang((b.m2s.basis.inverse() * b._gpose("head").basis * (b.rest["head"] as Transform3D).basis.inverse() * b.m2s.basis).y, up), 75.0)
	var seg := {}; for i in 2: var e := "_r" if i == 0 else "_l"; seg["cuisse" + e] = [_j("thigh" + e), _j("calf" + e), 0.075]; seg["tibia" + e] = [_j("calf" + e), _j("foot" + e), 0.055]
	var genou := _seg(seg.cuisse_r[1], seg.cuisse_r[1], seg.cuisse_l[1], seg.cuisse_l[1]); _note("genoux confondus (m manquants)", 0.12 - genou, 0.0)
	var sk0: Transform3D = b.skis[0].transform; var sk1: Transform3D = b.skis[1].transform
	for i in 2:
		var e := "_r" if i == 0 else "_l"; var sg := -1.0 if i == 0 else 1.0; var S := _j("upperarm" + e); var E := _j("lowerarm" + e); var W := _j("hand" + e); var K: Vector3 = seg["cuisse" + e][1]; var A: Vector3 = seg["tibia" + e][1]; var T: Vector3 = seg["cuisse" + e][0]
		var st: Transform3D = b.skis[i].transform; var po: Transform3D = b.poles[i].transform; var tip := po * Vector3(0, -PL, 0); var top := po * Vector3(0, 0.12, 0)
		_note("pied hors de la chaussure (m)", A.distance_to(st * Vector3(0, b.dims.ankle + 0.075, -0.045)), 0.02)
		_note("coude replié (°)", _ang(E - S, W - E), 146.0); _note("genou replié (°)", _ang(K - T, A - K), 148.0)
		_note("hanche repliée (°)", _ang(T - K, up) * 0.0 + 180.0 - _ang(K - T, up), 0.0 if false else 152.0 + 1e9 * float(_ang(K - T, up) > 180.0))
		_note("genou à l'envers", -(K - (T + A) * 0.5).normalized().dot(st.basis.z) if (K - (T + A) * 0.5).length() > 0.02 else 0.0, 0.15)
		_note("cheville tordue (°)", _ang(K - A, st.basis.y), 62.0)
		var hd: Basis = b.m2s.basis.inverse() * b._gpose("hand" + e).basis * (b.rest["hand" + e] as Transform3D).basis.inverse() * b.m2s.basis; var fd: Basis = b.m2s.basis.inverse() * b._gpose("lowerarm" + e).basis * (b.rest["lowerarm" + e] as Transform3D).basis.inverse() * b.m2s.basis
		_note("poignet cassé (°)", rad_to_deg((fd.inverse() * hd).get_rotation_quaternion().get_angle()), 72.0)
		var dedans := func(a: Vector3, c: Vector3, r: float) -> float: return 0.13 + r - _seg(a, c, bas, C)
		_note("avant-bras dans le buste (m)", dedans.call(E.lerp(W, 0.35), W, 0.035), 0.02); _note("coude dans le buste (m)", 0.10 - _seg(E, E, bas, C), 0.0)
		_note("main dans la tête (m)", 0.15 - _seg(E.lerp(W, 0.4), W, H, H), 0.0)
		for q in seg: _note("main dans la jambe (m)", seg[q][2] + 0.045 - _seg(W, W, seg[q][0], seg[q][1]), 0.02 if b.tr_grab < 0.5 else 0.05)
		if b.poles[i].visible:
			_note("bâton dans le buste (m)", 0.125 - _seg(top, tip, bas, C), 0.0); _note("bâton dans la tête (m)", 0.12 - _seg(top, tip, H, H), 0.0)
			for q in seg: _note("bâton dans la jambe (m)", float(seg[q][2]) - 0.01 - _seg(po * Vector3(0, -0.12, 0), tip, seg[q][0], seg[q][1]), 0.0)
			for o: Transform3D in [sk0, sk1]:              # bâton qui traverse un ski : il passe de dessus à dessous dans sa largeur (sauf tout près de la main qui tient ce ski)
				var a := o.affine_inverse() * top; var c := o.affine_inverse() * tip
				if a.y * c.y < 0.0: var x := a.lerp(c, a.y / (a.y - c.y)); _note("bâton à travers un ski", float(absf(x.x) < 0.045 and x.z > -0.72 and x.z < 0.85 and (b.tr_grab < 0.3 or a.lerp(c, 0.25).distance_to(x) > 0.36)), 0.5)
			var tw := b.global_transform * tip
			if s.grounded: _note("pointe sous la neige (m)", hf.height(tw.x, tw.z) - tw.y - s.sink, 0.06)
			_note("deux bâtons l'un dans l'autre", 0.012 - _seg(top, tip, b.poles[1].transform * Vector3(0, 0.1, 0), b.poles[1].transform * Vector3(0, -PL, 0)) if i == 0 else 0.0, 0.0)
		var gk: Dictionary = SkierBody.GRAB[b.tr_kind]
		if b.tr_grab > 0.97:
			for h in gk.hand: if h[0] == i: _note("main loin du ski tenu (m)", (b.m2s.affine_inverse() * (b._gpose("hand" + e) * (b._fist[i][0] as Vector3))).distance_to((b.skis[h[1]].transform as Transform3D) * (h[2] as Vector3)), 0.09)
		# à-coups d'une image à l'autre (60 images par seconde)
		var now := {"main" + e: [W, 0.10], "coude" + e: [E, 0.09], "genou" + e: [K, 0.08]}
		for q in now: if avant.has(q): _note("à-coup %s (m)" % q.get_slice("_", 0), (now[q][0] as Vector3).distance_to(avant[q]), now[q][1])
		for q in now: avant[q] = now[q][0]
		if avant.has("bâton" + e): _note("à-coup bâton (°)", _ang(po.basis.y, avant["bâton" + e]), 24.0)
		avant["bâton" + e] = po.basis.y
	_note("tête dans les genoux (m)", 0.19 - minf(_seg(H, H, seg.cuisse_l[0], seg.cuisse_l[1]), _seg(H, H, seg.cuisse_r[0], seg.cuisse_r[1])), 0.0)
	_note("buste dans les cuisses (m)", 0.17 - minf(C.distance_to(seg.cuisse_l[1]), C.distance_to(seg.cuisse_r[1])), 0.0)
	_note("buste vrillé (°)", _ang(left - up * left.dot(up), hl - up * hl.dot(up)), 62.0)
	_note("buste plié (°)", _ang(up, b.m2s.basis.inverse() * b._gpose("pelvis").basis * (b.rest["pelvis"] as Transform3D).basis.inverse() * b.m2s.basis.y), 75.0)
	var f0 := sk0 * Vector3(0, 0, 0.8); var b0 := sk0 * Vector3(0, 0, -0.7); var f1 := sk1 * Vector3(0, 0, 0.8); var b1 := sk1 * Vector3(0, 0, -0.7)
	_note("skis l'un dans l'autre (m manquants)", 0.055 - _seg(f0, b0, f1, b1), 0.0)

func _cliché() -> void:
	if not m.args.has("planche"): return
	var os := []; for i in b.sk.get_bone_count(): os.append([b.sk.get_bone_pose_position(i), b.sk.get_bone_pose_rotation(i)])
	var P: Vector3 = b.global_position; clichés.append({"nom": "%s %.1f" % [nom, tt], "t": b.global_transform, "os": os, "skis": b.skis.map(func(q): return q.transform), "tiges": b.cuffs.map(func(q): return q.transform), "batons": b.poles.map(func(q): return q.transform), "sol": s.grounded, "n": hf.normal(P.x, P.z), "h": hf.height(P.x, P.z)})
