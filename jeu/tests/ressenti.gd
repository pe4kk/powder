extends SceneTree
# ressenti.gd [pur|poudre|figures|descente] : ce que le joueur sent, en chiffres. « pur » : élan, temps de réponse des virages, godille, arrêt, sauts, rotations et arrêt des rotations, touche donnée trop tôt
# (pente parfaite). « figures [--essais=40] [--ou=table] [--fig=720,2 cork 720] » : trois joueurs (débutant, moyen, bon : retard, erreurs d'angle et de temps, touche gardée trop longtemps) demandent une figure sur les tables du snowpark, les tremplins et de
# simples sauts (« --prevu » : la figure est décidée d'avance, la touche part avec le saut) : posée comme demandé, posée autrement, tombée et pourquoi. « descente [--pistes=a,b] » : les mêmes descendent de vraies pistes en sautant ; temps entre deux moments forts, chutes.
class Damee extends Mask:
	func piste(_x: float, _z: float) -> float: return 1.0
class Poudre extends Mask:
	func piste(_x: float, _z: float) -> float: return 0.0
const DT := 1.0 / 120.0
# (la dernière valeur : chance de redresser, par la touche inverse, un double salto qui continue de basculer)
# retard (s), erreur d'angle (rad), erreur de temps (s), chances de garder la touche jusqu'au sol, élan perdu
const NIVEAUX := {"débutant": [0.30, 0.75, 0.16, 0.30, 0.85, 0.0], "moyen": [0.22, 0.42, 0.09, 0.10, 1.0, 0.4], "bon": [0.15, 0.20, 0.045, 0.02, 1.08, 1.0]}
var m; var s: Skier; var hf; var rng := RandomNumberGenerator.new(); var st := 0.0
func _inp(o := {}) -> Dictionary: return {"steer": 0.0, "tuck": 0.0, "brake": 0.0, "push": 0.0, "jump": false, "flip": 0.0}.merged(o, true)
## la flèche du clavier, adoucie comme dans main.gd (_steer_axis)
func _axe(key: float, dn := false) -> float:
	var want := key * (lerpf(1.0, 0.7, smoothstep(11.5, 19.0, s.speed()) * (0.0 if dn else 1.0)) if s.grounded else 1.0)
	st = move_toward(st, want, (7.0 if want == 0.0 else (9.0 if st * want < 0.0 else 4.0)) * DT); return st
func _pose(kmh: float, a: float) -> void: hf.tilt = a; s.place(0.0, 0.0, 0.0); s.vel = Vector3(0, -sin(deg_to_rad(a)), cos(deg_to_rad(a))) * kmh / 3.6; s.events.clear(); s.safe = 0.0; st = 0.0; s.normal = Vector3(0, cos(deg_to_rad(a)), sin(deg_to_rad(a)))
func _cap() -> float: return atan2(s.vel.x, s.vel.z)

func _pur() -> void:
	hf = load(get_script().resource_path.get_base_dir() + "/pente.gd").new(); s.hf = hf; s.mask = Damee.new("res://data/core_mask_low.png", hf); s.forest.xs.fill(1e6); s.rocks = null; s.solids = null; s.station = null; s.parc = null; m.core = hf
	for a in [8.0, 14.0, 20.0, 28.0]:
		for tk in [0.0, 1.0]:
			_pose(5.0, a); var q := [30.0, 50.0, 70.0, 90.0, 110.0]; var o := []; var t := 0.0
			while t < 45.0: s.step(DT, _inp({"tuck": tk, "push": tk})); t += DT; if q.size() > 0 and s.speed() * 3.6 > q[0]: o.append("%d à %.1f s" % [q.pop_front(), t])
			print("ÉLAN %2d° %s : %s ; au bout de 45 s %d km/h" % [a, "schuss" if tk > 0.0 else "debout", ", ".join(PackedStringArray(o)), s.speed() * 3.6])
	for v in [25.0, 40.0, 55.0, 70.0, 90.0, 110.0]:
		var o := []
		for dn in [false, true]:
			_pose(v, 14.0); var t := 0.0; var t5 := 0.0; var t15 := 0.0; var t45 := 0.0; var y0 := 0.0; var tl := 0.0
			while t < 3.0 and t45 == 0.0:
				s.step(DT, _inp({"steer": _axe(1.0, dn), "brake": 1.0 if dn else 0.0})); t += DT; var c := absf(_cap())
				if t5 == 0.0 and c > deg_to_rad(5.0): t5 = t
				if t15 == 0.0 and c > deg_to_rad(15.0): t15 = t; y0 = s.pos.x
				if t45 == 0.0 and c > deg_to_rad(45.0): t45 = t
				if tl == 0.0 and absf(s.lean) > 0.3: tl = t
			o.append("%s : 5° en %.2f s, 15° en %.2f, 45° en %.2f (reste %d km/h), penché à %.2f s" % ["flèche + frein" if dn else "flèche", t5, t15, t45, s.speed() * 3.6, tl])
		print("VIRAGE %3d km/h  %s" % [v, "  |  ".join(PackedStringArray(o))])
	for v in [35.0, 50.0, 70.0, 90.0]:
		var o := []
		for dn in [false, true]:
			_pose(v, 14.0); var t := 0.0
			while t < 5.0 and s.pos.z < v * 0.40 and s.speed() > 0.4: s.step(DT, _inp({"steer": _axe(1.0, dn), "brake": 1.0 if dn else 0.0})); t += DT
			o.append("%s : à %.1f m de côté, %d km/h%s" % ["flèche + frein" if dn else "flèche", absf(s.pos.x), s.speed() * 3.6, "" if s.pos.z >= v * 0.40 else " (arrêté avant, à %.0f m)" % s.pos.z])
		print("ESQUIVE obstacle vu %.0f m devant à %d km/h  %s" % [v * 0.40, v, "  |  ".join(PackedStringArray(o))])
	for a in [14.0, 24.0]: for v in [30.0, 50.0, 80.0, 110.0]:
		_pose(v, a); var t := 0.0; var t2 := 0.0
		while t < 15.0 and s.speed() > 0.3: s.step(DT, _inp({"brake": 1.0})); t += DT
		print("ARRÊT %d° depuis %d km/h : %.1f s, %d m" % [a, v, t, Vector2(s.pos.x, s.pos.z).length()])
	for p in [0.6, 0.8, 1.0, 1.4, 2.0]:
		var o := []
		for v in [40.0, 60.0, 80.0]:
			_pose(v, 16.0); var t := 0.0; var am := 0.0; var sk := 0.0; var n := 0; var x0 := 0.0; var x1 := 0.0
			while t < 8.0: s.step(DT, _inp({"steer": _axe(1.0 if fmod(t, p) < p * 0.5 else -1.0)})); t += DT; am = maxf(am, absf(_cap())) if t > 2.0 else 0.0; sk += s.skid; n += 1; x0 = minf(x0, s.pos.x); x1 = maxf(x1, s.pos.x)
			o.append("%d km/h : ±%d°, dérape %d %%, finit à %d" % [v, rad_to_deg(am), 100.0 * sk / n, s.speed() * 3.6])
		print("GODILLE un aller-retour en %.1f s  %s" % [p, "  |  ".join(PackedStringArray(o))])
	for a in [0.0, 14.0, 24.0]: for h in [0.05, 0.15, 0.35, 0.7]:
		_pose(50.0, a); var t := 0.0
		while t < h: s.step(DT, _inp({"jump": true})); t += DT
		var top := 0.0; s.step(DT, _inp())
		for i in 600: s.step(DT, _inp()); top = maxf(top, s.pos.y - hf.height(s.pos.x, s.pos.z)); if s.grounded: break
		print("SAUT %d° Espace %.2f s : %.2f m de haut, %.2f s en l'air" % [a, h, top, s.air_time])
	# rotations : lâché en plein vol, puis en contrant ; angle parcouru en plus et temps jusqu'à l'arrêt
	for but: float in [PI, TAU, 3 * PI, 4 * PI]:
		var o := []
		for c: String in ["lâché", "contré", "lâché 90° trop tôt", "lâché 60° trop tard"]:
			_pose(60.0, 14.0); s._popped = true; s._take_off(); s.pos.y += 45.0; s.vel.y = 6.0; s._measure(); s.big = true; var t := 0.0; var lim: float = but - 0.35 + (-PI / 2 if c.contains("tôt") else PI / 3 if c.contains("tard") else 0.0)
			while absf(s.spin) < lim and t < 6.0: s.step(DT, _inp({"steer": _axe(1.0 if t > 0.05 else 0.0)})); t += DT
			var t0 := t; var a0 := absf(s.spin); var calme := 0.0
			while calme < 0.1 and t < 8.0: s.step(DT, _inp({"steer": _axe(-1.0 if c == "contré" and s.spin_v < -0.5 else 0.0)})); t += DT; calme = calme + DT if absf(s.spin_v) < 0.3 else 0.0
			o.append("%s : %.2f s pour tourner, s'arrête en %.2f s à %d°" % [c, t0, t - t0 - 0.1, rad_to_deg(absf(s.spin))])
		print("VRILLE %d°  %s" % [rad_to_deg(but), "  |  ".join(PackedStringArray(o))])
	for c: String in ["tape 0,1 s", "tape 0,2 s", "tape 0,4 s", "tenu 1 tour", "tenu 1,5 tour puis lâché", "contré à 180°"]:
		_pose(60.0, 14.0); s._popped = true; s._take_off(); s.pos.y += 45.0; s.vel.y = 6.0; s._measure(); s.big = true; var t := 0.0; var fin := 0.0; var fait := 0.0
		while t < 6.0 and s.crash_t <= 0.0 and not s.grounded:
			var tot := absf(s._flips) + absf(s.flip); var f := 0.0
			match c:
				"tape 0,1 s": f = float(t > 0.02 and t < 0.12)
				"tape 0,2 s": f = float(t > 0.02 and t < 0.22)
				"tape 0,4 s": f = float(t > 0.02 and t < 0.42)
				"tenu 1 tour": f = float(t > 0.02 and tot < TAU - 0.6)
				"tenu 1,5 tour puis lâché": f = float(t > 0.02 and tot < TAU * 1.5)
				"contré à 180°": f = 0.0 if t < 0.02 else 1.0 if tot < PI and fait == 0.0 else -1.0; fait = 1.0 if tot >= PI or fait > 0.0 else 0.0
			s.step(DT, _inp({"flip": f})); t += DT
			if s.flip_way != 0: fin = t
		print("SALTO %s : fini à %.2f s, total %d°, %s" % [c, fin, rad_to_deg(absf(s._flips) + absf(s.flip)), s.crash_msg if s.crash_t > 0.0 else "posé"])
	for a in [8.0, 16.0, 26.0]:
		var o := []
		for v in [30.0, 55.0, 90.0]:
			for tenu in [false, true]:
				var l := []; var gl := 0.0
				for i in 6:
					_pose(v + i, a); s._crash("essai", s.vel, Vector3(0.3 * i, 0.5, 0.0)); var t := 0.0
					while t < 20.0 and s.crash_t > 0.0: s.step(DT, _inp({"push": 1.0 if tenu and t > 0.8 else 0.0})); t += DT
					l.append(t); gl += Vector2(s.pos.x, s.pos.z).length() / 6.0
				l.sort(); o.append("%d km/h%s : %.1f s, glisse %d m" % [v, " + ↑" if tenu else "", l[3], gl])
		print("CHUTE %d° jusqu'à pouvoir rejouer  %s" % [a, "  |  ".join(PackedStringArray(o))])
	# Espace redonné un peu avant de se poser, tenu 0,3 s après, puis lâché : le saut part-il ?
	for av in [0.30, 0.20, 0.15, 0.10, 0.05, 0.0, -0.05]:
		var o := []
		for ap in [0.06, 0.15, 0.30]:
			_pose(50.0, 14.0); for i in 60: s.step(DT, _inp({"jump": true}))
			s.step(DT, _inp()); s.events.clear(); var pose := -1.0; var saute := false; var t := 0.0; var press := -1.0
			while t < 3.0:
				if press < 0.0 and (s.eta <= av or s.grounded and t - pose >= -av and pose >= 0.0): press = t
				var tenu: bool = press >= 0.0 and (pose < 0.0 or t < pose + ap + maxf(0.0, -av))
				var air := not s.grounded; s.step(DT, _inp({"jump": tenu})); t += DT
				if air and s.grounded and pose < 0.0: pose = t; s.events.clear()
				if pose >= 0.0 and s.events.has("jump"): saute = true; break
				s.events.clear()
			o.append("tenu %.2f s : %s" % [ap, "saute" if saute else "RIEN"])
		print("TOUCHE Espace %.2f s avant le sol  %s" % [av, "  |  ".join(PackedStringArray(o))])

## poudreuse contre piste sur la même pente : départ arrêté, tout droit, puis virages en cadence (aller-retour en p secondes) : vitesse gardée, élan rendu, largeur, enfoncement ; et la sortie d'un arrêt
func _poudre() -> void:
	hf = load(get_script().resource_path.get_base_dir() + "/pente.gd").new(); s.hf = hf; s.forest.xs.fill(1e6); s.rocks = null; s.solids = null; s.station = null; s.parc = null; m.core = hf
	for a in [12.0, 18.0, 25.0, 33.0]:
		for neige: String in ["poudre", "piste"]:
			s.mask = (Poudre if neige == "poudre" else Damee).new("res://data/core_mask_low.png", hf); var o := []
			_pose(0.0, a); var t := 0.0; while t < 30.0 and s.speed() * 3.6 < 30.0: s.step(DT, _inp()); t += DT
			o.append("30 km/h en %.1f s" % t)
			for p in [0.0, 1.2, 1.8, 2.6, 3.6]:
				_pose(40.0, a); t = 0.0; var v := 0.0; var n := 0; var x0 := 1e9; var x1 := -1e9; var bo := 0; var k0 := 9.0; var k1 := 0.0; var am := 0.0
				while t < 14.0:
					s.step(DT, _inp({"steer": _axe(0.0 if p == 0.0 else 1.0 if fmod(t, p) < p * 0.5 else -1.0)})); t += DT; bo += s.events.count("bounce"); s.events.clear()
					if t > 6.0: v += s.speed() * 3.6; n += 1; x0 = minf(x0, s.pos.x); x1 = maxf(x1, s.pos.x); k0 = minf(k0, s.sink); k1 = maxf(k1, s.sink); am = maxf(am, absf(_cap()))
				o.append("%s : %d km/h%s" % ["droit" if p == 0.0 else "%.1f s" % p, v / n, "" if p == 0.0 else " ±%d°, %d rebonds, skis de %d à %d cm" % [rad_to_deg(am), bo, k0 * 100, k1 * 100]])
			print("POUDRE %d° %s  %s" % [a, neige, "  |  ".join(PackedStringArray(o))])

## une figure demandée par un joueur : demi : demi-tours ; fl : saltos ; grab ; rend {r: comme demandé, autre, chute, rien}
func _joue(niv: Array, demi: int, fl: int, grab: bool, saute: Callable, max_t := 9.0) -> Dictionary:
	var rt: float = maxf(0.08, niv[0] + rng.randfn(0.0, niv[2] * 0.6)) if not m.args.has("prevu") else maxf(0.02, 0.05 + rng.randfn(0.0, niv[2])); var ea := rng.randfn(0.0, niv[1]); var ef := rng.randfn(0.0, niv[1]); var garde: bool = rng.randf() < niv[3]; var fly := false; var t := 0.0; var o := {}; var lib := 9.0; var sg := 1.0 if rng.randf() < 0.5 else -1.0; var sf := -1.0 if rng.randf() < 0.6 else 1.0; var tot := 0.0; var vz := []
	var fin_s := false; var fin_f := false; var bascule := 0.0; var contre: bool = rng.randf() < niv[5]
	while t < max_t:
		var air := not s.grounded and s.crash_t <= 0.0; o = {}
		if air and (s.air_time > 0.35 or s._popped): fly = true
		vz.append([absf(s.spin), absf(s._flips) + absf(s.flip)]); var vu: Array = vz[maxi(0, vz.size() - 1 - int(niv[0] * 0.5 / DT))]      # ce qu'il voit, avec un peu de retard ; il anticipe à moitié
		var key := 0.0
		if not fly: o.jump = saute.call()
		elif air:
			tot = maxf(tot, s.air_time + s.eta)
			if s.air_time > rt:
				if demi > 0:
					if vu[0] + absf(s.spin_v) * niv[0] * 0.5 > demi * PI - 0.45 + ea and not garde: fin_s = true
					key = sg if not fin_s else 0.0
				if fl > 0:
					if vu[1] + s.flip_v * niv[0] * 0.5 > TAU * fl - 0.7 + ef and not garde: fin_f = true
					o.flip = sf if not fin_f else 0.0
					bascule = bascule + DT if s.reste and absf(s.flip) > 0.3 else maxf(0.0, bascule - DT)      # il se voit partir trop loin
					if contre and fin_f and bascule > niv[0]: o.flip = -sf if absf(s.flip) > 0.1 else 0.0
				if grab: o.jump = s.eta > 0.35 + ea * 0.2
			if absf(key) < 0.5 and absf(o.get("flip", 0.0)) < 0.5: lib = minf(lib, s.eta)
			else: lib = 9.0
		o.steer = _axe(key); s.step(DT, _inp(o)); t += DT
		if s.events.has("crash"): return {"r": "chute", "why": s.crash_msg, "t": s.air_time, "lib": lib, "tot": tot}
		if fly and s.grounded:
			var tr := s.trick(); var ok: bool = tr.deg == demi * 180 and tr.flips == fl and (not grab or tr.grabs.size() > 0)
			var dur := s.events.has("stagger"); s.events.clear()
			for i in 60: s.step(DT, _inp())
			if s.crash_t > 0.0: return {"r": "chute", "why": s.crash_msg + " (après)", "t": s.air_time, "lib": lib, "tot": tot}
			return {"r": "ok" if ok else "autre", "why": tr.name if tr.name != "" else "rien", "dur": dur, "t": tot, "lib": lib, "tot": tot}
		s.events.clear()
	return {"r": "rien", "why": "pas de saut", "t": 0.0, "lib": 9.0, "tot": tot}

func _figures() -> void:
	var n := int(m.args.get("essais", 40)); rng.seed = 7; var tb: Array = m.parc.mods.filter(func(e): return e.kind == "table"); var kicks: Array = m._kicks; var sauts: Array = JSON.parse_string(FileAccess.get_file_as_string("res://data/sauts.json")).filter(func(k): return k.lieu != "vagues")
	var dem := {"180": [1, 0, false], "360": [2, 0, false], "540": [3, 0, false], "720": [4, 0, false], "900": [5, 0, false], "1080": [6, 0, false], "grab": [0, 0, true], "360 grab": [2, 0, true], "salto": [0, 1, false], "salto grab": [0, 1, true], "cork 360": [2, 1, false], "cork 720": [4, 1, false], "double salto": [0, 2, false], "2 cork 720": [4, 2, false]}
	var only := str(m.args.get("ou", "")); var injuste := {}
	for ou: String in ["petit saut sur la piste", "tremplin de piste", "saut naturel", "table bleue", "table rouge", "table noire"]:
		if only != "" and not ou.contains(only): continue
		for nv in NIVEAUX:
			var L: Array = NIVEAUX[nv]; var row := []
			for d in dem:
				if m.args.has("fig") and not str(d) in str(m.args.fig).split(","): continue
				var D: Array = dem[d]; if ou.begins_with("petit") and (D[0] > 3 or D[1] > 1 or D[0] > 1 and D[1] > 0): continue
				if ou.begins_with("tremplin") and (D[0] > 4 or D[1] > 1 or D[0] > 2 and D[1] > 0): continue
				var c := {"ok": 0, "autre": 0, "chute": 0, "rien": 0}; var why := {}; var ts := 0.0; var durs := 0
				for i in n:
					st = 0.0; var v: float = L[4] * rng.randf_range(0.92, 1.08); var avance := rng.randfn(0.0, L[2])
					var o: Vector2; var y: float; var back := 14.0; var ligne := ""
					if ou.begins_with("table"):
						ligne = ou.split(" ")[1]; var ch := tb.filter(func(e): return e.ligne == ligne); var e = ch[i % ch.size()]; o = e.o; y = e.yaw; v *= {"bleue": 60.0, "rouge": 66.0, "noire": 73.0}[ligne]
					elif ou.begins_with("tremplin"): var k: Dictionary = kicks[(i * 37) % kicks.size()]; o = Vector2(k.x, k.z); y = k.yaw; v *= 60.0; back = 18.0
					elif ou.begins_with("saut"): var k: Dictionary = sauts[(i * 53) % sauts.size()]; o = Vector2(k.x, k.z); y = k.yaw; v *= 60.0; back = 18.0
					else: var k: Dictionary = kicks[(i * 37) % kicks.size()]; y = k.yaw; o = Vector2(k.x, k.z) + Vector2(sin(y), cos(y)) * 45.0; v *= 50.0
					var f := Vector2(sin(y), cos(y)); s.place(o.x - f.x * back, o.y - f.y * back, y); s.vel = Vector3(f.x, 0, f.y) * v / 3.6; s.events.clear(); s.safe = 0.0
					var petit := ou.begins_with("petit"); var lache := {"t": 0.0}
					var saute := func() -> bool:
						lache.t += DT; if petit: return lache.t < 0.45
						var u: float = (Vector2(s.pos.x, s.pos.z) - o).dot(f); return u > -9.0 and u < maxf(1.0, s.speed()) * (-0.04 + avance)
					var r := _joue(L, D[0], D[1], D[2], saute, 6.0); c[r.r] += 1; ts += r.tot; durs += int(r.get("dur", false))
					if r.r != "ok": why[r.why] = why.get(r.why, 0) + 1
					if r.r == "chute" and r.lib < 8.0 and r.lib > 0.45: var kk := "%s, %s, %s : %s" % [nv, ou, d, r.why]; injuste[kk] = injuste.get(kk, 0) + 1
				var w := why.keys(); w.sort_custom(func(a, b): return why[a] > why[b])
				row.append("   %-12s posée %3d %%  autre %3d %%  chute %3d %%  (%.1f s)  %s%s" % [d, 100.0 * c.ok / n, 100.0 * c.autre / n, 100.0 * c.chute / n, ts / n, ", ".join(PackedStringArray(w.slice(0, 3).map(func(a): return "%s ×%d" % [a, why[a]]))), "  vacille ×%d" % durs if durs > 0 else ""])
			print("FIGURES %s · %s\n%s" % [ou, nv, "\n".join(PackedStringArray(row))])
	print("CHUTES INJUSTES (touches lâchées plus de 0,45 s avant le sol) : %s" % injuste)

func _descente() -> void:
	var noms := str(m.args.get("pistes", "Cachette,Grands Mélèzes,Belvédère,Aiguille Rouge,Arpette,Mont-Blanc,Lanchettes,Malgovert")).split(","); var c: Chrono = m.chrono; c.save = false; rng.seed = 5
	for l in c.lines:
		if not Array(noms).any(func(q): return l.name == q or l.name.begins_with(q + " ")): continue
		for nv in NIVEAUX: _piste(l, nv, NIVEAUX[nv])
func _piste(l: Dictionary, nv: String, L: Array) -> void:
	var path: PackedVector2Array = l.p.slice(maxi(0, l.s0 - 4)); var d0 := path[1] - path[0]; m._depart(Vector3(path[0].x, 0, path[0].y), atan2(d0.x, d0.y)); s.events.clear(); st = 0.0
	var k := 0; var t := 0.0; var key := 0; var up := false; var dn := false; var q := []; var noise := 0.0; var forts := [0.0]; var falls := {}; var ntr := {}; var vs := 0.0; var n := 0; var vx := 0.0; var saut := 0.0; var prochain := rng.randf_range(5.0, 11.0); var voulu := [0, 0]; var air := 0.0; var rt := 0.2; var fs := false; var ff := false; var sg := 1.0; var lent := 0.0; var bloc := 0.0; var lieux := {}
	while t < 260.0 and k < path.size() - 2:
		var at := Vector2(s.pos.x, s.pos.z); var sp := s.speed(); for j in range(k, mini(k + 14, path.size())): if path[j].distance_squared_to(at) < path[k].distance_squared_to(at): k = j
		if n % 12 == 0:
			noise = noise * 0.8 + randfn(0.0, 0.02 + L[2] * 0.2); var to := path[mini(k + maxi(2, int((6.0 + sp * 1.1) / 6.0)), path.size() - 1)] - at; var e := wrapf((_cap() if sp > 3.0 else s.heading()) - atan2(to.x, to.y), -PI, PI) + noise; var kmh := sp * 3.6
			var nk := int(signf(e)) if absf(e) > 0.10 else (0 if absf(e) < 0.05 or signf(e) != float(key) else key)
			q.append([nk, kmh < (45.0 if nv == "débutant" else 70.0) or nv == "bon" and absf(e) < 0.3, kmh > (55.0 if nv == "débutant" else 85.0 if nv == "moyen" else 120.0) or absf(e) > 0.6 and kmh > 35.0])
			if q.size() > int(L[0] / 0.1): var dd: Array = q.pop_front(); key = dd[0]; up = dd[1]; dn = dd[2]
		var o := {}; var ky := float(key)
		if s.grounded: prochain -= DT
		if s.grounded and saut <= 0.0 and prochain <= 0.0 and sp > 8.0 and s.crash_t <= 0.0: saut = 0.4; prochain = rng.randf_range(5.0, 11.0)
		if s.grounded and saut > 0.0: saut -= DT; o.jump = true; ky = 0.0
		if not s.grounded:
			saut = 0.0
			if s.air_time < 0.02: voulu = [[0, 0], [1, 0], [2, 0], [2, 0], [0, 1]][rng.randi() % 5] if s.eta > 0.75 else [0, 0]; if s.eta > 1.5: voulu = [[4, 0], [0, 1], [2, 1], [3, 0]][rng.randi() % 4]
			if s.air_time < 0.02: rt = L[0]; fs = false; ff = false; sg = 1.0 if rng.randf() < 0.5 else -1.0
			ky = 0.0; if s.air_time > rt: fs = fs or absf(s.spin) + absf(s.spin_v) * 0.05 > voulu[0] * PI - 0.45 + rng.randfn(0.0, L[1] * 0.3); ff = ff or absf(s._flips) + absf(s.flip) > TAU * voulu[1] - 0.7; ky = 0.0 if fs or voulu[0] == 0 else sg; o.flip = 0.0 if ff or voulu[1] == 0 else -1.0
			air += DT
		else: o.tuck = float(up and absf(ky) < 0.5 or sp < 4.0); o.push = o.tuck; o.brake = float(dn)
		o.steer = _axe(ky, dn); s.step(DT, _inp(o)); t += DT; n += 1; vs += sp * 3.6; vx = maxf(vx, sp * 3.6)
		if sp < 2.0 and s.crash_t <= 0.0:
			lent += DT; bloc += DT
			lieux[Vector2i(roundi(s.pos.x / 8.0) * 8, roundi(s.pos.z / 8.0) * 8)] = lieux.get(Vector2i(roundi(s.pos.x / 8.0) * 8, roundi(s.pos.z / 8.0) * 8), 0.0) + DT
			if bloc > 6.0: print("   À L'ARRÊT 6 s : %s %s en (%.0f, %.0f), arrière %s, touche %d ↑ %s ↓ %s, cap %.0f° au but %.0f°, pente %.0f°, bosses %.1f, libre %.1f, sol %d, sapin %.1f" % [l.name, nv, s.pos.x, s.pos.z, s.switch, key, up, dn, rad_to_deg(s.heading()), rad_to_deg(atan2(path[mini(k + 2, path.size() - 1)].x - at.x, path[mini(k + 2, path.size() - 1)].y - at.y)), rad_to_deg(acos(s.normal.y)), s.mogul, s._free, s.on_rock, s.forest.nearest(s.pos.x, s.pos.z, 4.0).d]); bloc = -1e9
		elif bloc >= 0.0 or sp > 6.0: bloc = 0.0
		for ev in s.events:
			if ev == "crash": falls[s.crash_msg] = falls.get(s.crash_msg, 0) + 1
			if ev == "jumped" and s.jump_info.trick.pts > 0: ntr[s.jump_info.trick.name] = ntr.get(s.jump_info.trick.name, 0) + 1
			if ev in ["jumped", "near", "railed", "moguls"]: forts.append(t)
		s.events.clear()
	forts.append(t); var ec := []; for i in range(1, forts.size()): ec.append(forts[i] - forts[i - 1]); 
	ec.sort(); print("DESCENTE %-22s %-9s %3.0f s, moyenne %d km/h, pointe %d, en l'air %d %%, moments forts %d (écart médian %.0f s, le plus long %.0f s), à l'arrêt %.0f s, chutes %s, figures %s%s" % [l.name, nv, t, vs / n, vx, 100.0 * air / t, forts.size() - 2, ec[ec.size() / 2], ec[-1], lent, falls, ntr, "" if lent < 5.0 else " ; arrêté vers %s" % str(lieux)])

func _initialize() -> void:
	m = load("res://main.tscn").instantiate(); root.add_child(m); await process_frame; m.set_process(false); m.set_physics_process(false); m.menu.close(); s = m.skier; seed(4)
	var a := OS.get_cmdline_user_args()
	if a.has("pur"): _pur()
	elif a.has("figures"): _figures()
	elif a.has("poudre"): _poudre()
	elif a.has("descente"): _descente()
	quit()
