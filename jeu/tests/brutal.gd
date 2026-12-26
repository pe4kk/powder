extends SceneTree
# brutal.gd graine [images] [--ou=gares,village,parc,bosses,bord,cables,sieges,rochers,foret] [--libre] : la vraie boucle du jeu, touches tenues longtemps et n'importe comment, et des interruptions au pire moment
# (menu, plan, T, R, E, téléportation, qualité changée en pleine figure, chute, course, slalom, caméra). hasard.gd regarde les écrans ; ici, on regarde le skieur et la caméra à chaque image :
# sous la neige, dans un mur, position ou vitesse qui saute sans raison, coincé, chute sans fin, caméra perdue, message qui ne part plus. --libre : élan sans limite, et beaucoup d'élan.
class Guet extends Logger:
	var l := {}
	func _log_error(f: String, file: String, line: int, code: String, why: String, _e: bool, type: int, bt: Array[ScriptBacktrace]) -> void:
		if code.contains("leaked") or type == Logger.ERROR_TYPE_WARNING: return
		var k := "%s:%d %s %s %s" % [file.get_file(), line, f, code, why]; if not l.has(k): l[k] = bt[0].format() if bt.size() > 0 else ""
var m; var s: Skier; var st: Station; var guet := Guet.new(); var bad := {}; var hist := []; var tenu := {}; var par := {}
var p0 := Vector3.INF; var v0 := Vector3.ZERO; var neuf := 0; var mur := 0; var fige := 0.0; var chute := 0.0; var cam := 0; var ancre := Vector3.INF; var pousse := 0.0; var msg := 0.0; var vmax := 0.0; var bas := 0
const T := ["left", "right", "tuck", "brake", "jump", "grab2"]
func faute(k: String, t: String) -> void:
	bad[k] = bad.get(k, 0) + 1
	if bad[k] <= int(par.get("max", 5)): print("BRUTAL %s : %s  (%.1f, %.1f) alt %.1f, sol %.1f, %d km/h, %s\n      %s" % [k, t, s.pos.x, s.pos.z, s.pos.y, m.core.height(s.pos.x, s.pos.z), s.speed() * 3.6, etat(), " > ".join(hist.slice(-8))])
func etat() -> String: return "chute %s" % s.crash_msg if s.crash_t > 0.0 else "siège" if not s.assis.is_empty() else "rail" if s.riding else "sol" if s.grounded else "air"
func tape(a: String) -> void: neuf = 5; Input.action_press(a); await process_frame; voir(); Input.action_release(a); await process_frame; neuf = 3; voir()
func ou(genre: String) -> void:
	var p := Vector2.ZERO; var cap := randf() * TAU; var v := randf_range(0.0, 24.0); var haut := 0.0
	match genre:
		"gares": var l: Dictionary = m.features.lifts.pick_random(); var q: Array = [l.pts[0], l.pts[-1]].pick_random(); var a := randf() * TAU; var r := randf_range(5.0, 30.0); p = Vector2(q[0], q[1]) + Vector2.from_angle(a) * r; cap = atan2(q[0] - p.x, q[1] - p.y) + randf_range(-0.4, 0.4); haut = [0.0, 0.0, 3.0, 9.0].pick_random()
		"village": var k: Array = st._polys.values().pick_random(); var h: Dictionary = k.pick_random(); var r: float = randf_range(8.0, 28.0); p = h.c + Vector2.from_angle(randf() * TAU) * r; cap = atan2(h.c.x - p.x, h.c.y - p.y) + randf_range(-0.5, 0.5); haut = [0.0, 0.0, 6.0, 16.0].pick_random()
		"parc": var e: Dictionary = m.parc.mods.pick_random(); var o: Vector2 = e.o; p = o + Vector2.from_angle(randf() * TAU) * randf_range(2.0, 20.0); cap = m.parc.yaw_at(100.0) + randf_range(-0.7, 0.7)
		"bosses": var q: Dictionary = m.features.pistes.filter(func(e): return str(e.name) in ["Tuffes", "Clair Blanc", "Bois de l'Ours", "Crêtes"] and not e.get("area", false)).pick_random(); var i: int = randi() % (q.pts.size() - 1); var a := Vector2(q.pts[i][0], q.pts[i][1]); var b := Vector2(q.pts[i + 1][0], q.pts[i + 1][1]); p = a.lerp(b, randf()); cap = atan2(b.x - a.x, b.y - a.y) + randf_range(-0.6, 0.6)
		"bord": var d: float = m.core.half - Skier.EDGE - randf_range(1.0, 25.0); var u := randf_range(-d, d); p = Vector2(m.core.cx, m.core.cz) + [Vector2(d, u), Vector2(-d, u), Vector2(u, d), Vector2(u, -d)].pick_random(); cap = atan2(p.x - m.core.cx, p.y - m.core.cz) + randf_range(-0.9, 0.9); haut = [0.0, 0.0, 5.0].pick_random()
		"rochers": var i: int = randi() % m.rocks.xs.size(); p = Vector2(m.rocks.xs[i], m.rocks.zs[i]) + Vector2.from_angle(randf() * TAU) * randf_range(4.0, 14.0); cap = atan2(m.rocks.xs[i] - p.x, m.rocks.zs[i] - p.y)
		"foret": var i: int = randi() % m.forest.xs.size(); p = Vector2(m.forest.xs[i], m.forest.zs[i]) + Vector2.from_angle(randf() * TAU) * randf_range(4.0, 14.0); cap = atan2(m.forest.xs[i] - p.x, m.forest.zs[i] - p.y)
		"cables":
			var r: Dictionary = (st.cables.values().pick_random() as Array).pick_random(); if r.has("arc"): return
			var q := Parc.rail_at(r, lerpf(r.a, r.b, randf())); s.place(q.x, q.z, r.yaw); s._take_off(); s.pos = q + Vector3.UP * randf_range(0.2, 1.5); s.vel = Vector3(r.f.x, 0, r.f.y) * randf_range(2.0, 18.0); m._snap_view(); return
		"sieges":
			var L: Array = st.lines.filter(func(e): return e.has("places") and e.mms.size() == 5 and not e.tram); var l: Dictionary = L.pick_random(); var i := randi() % int(l.n); var x := fposmod(st.abscisse(l, i, 0.0), l.len)
			if x < 2.0 or x > l.half - 16.0: return
			var tr := st.suspendu(l, x, (l.turn[st._sur(l, x)] as Basis).get_euler().y, 0.0); var fr: Array = Station.LIBRES[l.places][st.occupe(i)]; var q := tr * (Station.PIEDS + Vector3(st.place_x(l, fr[0]), 0.1, 0)); s.place(q.x, q.z, tr.basis.get_euler().y); s._take_off(); s.pos = q; s.vel = (st.cable(l, x + 0.5) - st.cable(l, x)).normalized() * l.speed; m._snap_view(); return
	if not m.core.inside(p.x, p.y, 61.0) or not m._is_free(p, 1.0) and haut == 0.0: return
	s.place(p.x, p.y, cap); s.vel = Vector3(sin(cap), 0, cos(cap)) * v
	if haut > 0.0: s._take_off(); s.pos.y += haut
	m._snap_view()
func voir() -> void:
	if not s.pos.is_finite() or not s.vel.is_finite() or not m.camera.global_transform.is_finite(): faute("position folle", ""); m._restart(true); neuf = 3; return
	var dt := 1.0 / 60.0; var pause: bool = m.menu.visible or m.map_view.visible or m.slalom.state == "count"; var g: float = m.core.height(s.pos.x, s.pos.z)
	if neuf > 0 or p0 == Vector3.INF: neuf -= 1
	else:
		var d := s.pos.distance_to(p0); var prevu := maxf(v0.length(), s.speed()) * dt
		if d > prevu + 0.55 and s.crash_t <= 0.0: faute("saut de position", "%.1f m au lieu de %.1f" % [d, prevu])
		if pause and d > 0.02: faute("bouge en pause", "%.2f m" % d)
		var gain := s.speed() - v0.length()
		if gain > 7.5 and s.crash_t <= 0.0 and s.assis.is_empty(): faute("vitesse sortie de nulle part", "+%.0f km/h" % (gain * 3.6))
	p0 = s.pos; v0 = s.vel; vmax = maxf(vmax, s.speed()); var haut: float = s.pos.y
	if s.speed() > (75.0 if not par.has("libre") else 250.0): faute("vitesse impossible", "")
	bas = bas + 1 if haut < g - 0.35 and s.crash_t <= 0.0 else 0
	if bas == 20: faute("sous la neige", "%.1f m" % (g - haut))
	if haut > g + 150.0: faute("beaucoup trop haut", "%.0f m" % (haut - g))
	var h: Array = m.solids.wall(Vector2(s.pos.x, s.pos.z), 0.05, haut + 0.5, haut + 1.2) if s.crash_t <= 0.0 and s.assis.is_empty() and not s.riding else []
	mur = mur + 1 if h.size() > 0 and str(h[2]) != "Pylône !" else 0
	if mur == 40: faute("dans un mur", str(h[2]) + " à %.1f m du bord" % Vector2(s.pos.x, s.pos.z).distance_to(h[0]))
	if pause: return
	chute = chute + dt if s.crash_t > 0.0 else 0.0
	if chute > 17.0: faute("chute sans fin", ""); chute = -60.0
	if s.crash_t <= 0.0 and s.assis.is_empty() and tenu.has("tuck") and not tenu.has("brake") and s.pos.distance_to(ancre) < 2.0: pousse += dt
	else: pousse = 0.0; ancre = s.pos
	if pousse > 11.0: faute("coincé", "11 s à pousser sans bouger"); pousse = -30.0
	var c: Vector3 = m.camera.global_position; var perdu := ""
	if c.distance_to(s.pos) > 45.0 * maxf(1.0, m.cam_zoom): perdu = "à %.0f m du skieur" % c.distance_to(s.pos)
	elif c.y < m.core.height(c.x, c.z) + 0.05: perdu = "sous la neige"
	elif m.cam_mode != 2 and m.solids.wall(Vector2(c.x, c.z), 0.05, c.y - 0.05, c.y + 0.05).size() > 0: perdu = "dans " + str(m.solids.wall(Vector2(c.x, c.z), 0.05, c.y - 0.05, c.y + 0.05)[2])
	cam = cam + 1 if perdu != "" else 0
	if cam == 25: faute("caméra " + perdu.get_slice(" à ", 0).left(24), perdu)
	if m._fade.visible and m._fade.color.a > 0.99: msg += dt
	else: msg = 0.0
	if msg > 2.0: faute("écran blanc", ""); msg = -60.0
func _initialize() -> void:
	Relais.coupe = true; OS.add_logger(guet); var a := OS.get_cmdline_user_args(); var g := int(a[0]) if a.size() > 0 else 1; var total := int(a[1]) if a.size() > 1 and a[1].is_valid_int() else 6000
	for x in a: if x.begins_with("--"): var kv := x.trim_prefix("--").split("=", true, 1); par[kv[0]] = kv[1] if kv.size() > 1 else "1"
	m = load("res://main.tscn").instantiate(); root.add_child(m); await process_frame; s = m.skier; st = m.station; m.monde.save = false; m.figures.save = false; m.chrono.save = false; m.slalom.save = false; seed(g); m._menu("free"); await process_frame
	var lieux: Array = par.get("ou", "gares,village,parc,bosses,bord,cables,sieges,rochers,foret").split(","); var i := 0; var suite := 0; var t0 := Time.get_ticks_msec(); var o0 := 0
	if par.has("libre"): m.menu.opts.elan_libre = 1; m._apply_options()
	while i < total:
		if suite <= 0: suite = randi_range(2, 6); var l: String = lieux.pick_random(); ou(l); neuf = 3; ancre = s.pos; pousse = 0.0; chute = 0.0; hist = ["lieu %s %.1f,%.1f cap %.2f %d km/h" % [l, s.pos.x, s.pos.z, s.yaw, s.speed() * 3.6]]
		if par.has("libre"): s.elans = [[randf_range(0.5, 2.5), 20.0]]
		suite -= 1
		for q in randi_range(1, 3):
			var k: String = T.pick_random()
			if tenu.has(k): Input.action_release(k); tenu.erase(k)
			else: Input.action_press(k); tenu[k] = true
		if not tenu.has("tuck") and randf() < 0.4: Input.action_press("tuck"); tenu.tuck = true
		hist.append("+".join(PackedStringArray(tenu.keys())))
		if randf() < 0.22:
			var x := randi() % 12; hist.append(["pause", "plan", "T", "R", "E", "caméra", "qualité", "chute", "course", "slalom", "sommet", "clic sur le plan"][x] + " [" + etat() + "]")
			match x:
				0: await tape("quit"); for q in randi_range(1, 40): await process_frame; voir()
				1: await tape("map"); for q in randi_range(1, 40): await process_frame; voir()
				2: await tape("replace")
				3: await tape("reset")
				4: await tape("lift")
				5: await tape("camera")
				6: m.menu.opts.quality = randi_range(-1, 2); m._apply_options()
				7: s._crash("Chute")
				8: m._start_race(m.chrono.lines.pick_random())
				9: m._start_slalom()
				10: m._spawn_at_lift(randi() % m.lifts.size())
				11: m._spawn_at(Vector2(randf_range(-2000, 6100), randf_range(-2000, 6100)))
			neuf = 4
			if m.menu.visible: m._menu("resume")
			if m.map_view.visible: await tape("map")
			ancre = s.pos; pousse = 0.0
		for q in [3, 8, 20, 60, 150, 400].pick_random():
			var pt: float = m._edge_t; await process_frame; i += 1
			if m._edge_t == 0.0 and pt > 1.7: neuf = 3; ancre = s.pos; hist.append("ramené du bord")
			if m._fade.visible: neuf = maxi(neuf, 2)
			if m.slalom.state != "off" and m._slalom_t < 0.1: neuf = 2
			voir()
		if o0 == 0 and i > total / 3: o0 = int(Performance.get_monitor(Performance.OBJECT_COUNT))
	print("BRUTAL graine %d : %d images en %d s, %d sortes de fautes %s ; au plus %d km/h ; objets %+d" % [g, i, (Time.get_ticks_msec() - t0) / 1000, bad.size(), bad, vmax * 3.6, int(Performance.get_monitor(Performance.OBJECT_COUNT)) - o0])
	for e in guet.l: print("  ERREUR %s\n%s" % [e, guet.l[e]])
	quit()
