extends SceneTree
# siege_etats.gd [etats|camera] [i/n] : dans la vraie boucle du jeu, tout ce qu'on peut faire assis sur un siège ou debout sur un câble (menu, plan, R, T, E, C, course, slalom, qualité, pause longue, chute…) ;
# puis la caméra du siège sur toute la longueur de chaque ligne : jamais dans une gare, un pylône, un mur ou la neige.
var m; var s: Skier; var st: Station; var L := []; var bad := 0
func _initialize() -> void:
	m = load("res://main.tscn").instantiate(); root.add_child(m); await process_frame; await process_frame
	s = m.skier; st = m.station; for l in st.lines: if l.has("places") and l.mms.size() == 5 and not l.tram: L.append(l)
	var a := OS.get_cmdline_user_args()
	if not a.has("camera"): await _etats()
	if not a.has("etats"): _camera(a)
	print("SIÈGE ÉTATS : %d défauts" % bad); quit()

func _defaut(t: String) -> void: bad += 1; print("  DÉFAUT ", t)
func _att(sec: float) -> void:
	var t := 0.0
	while t < sec: await process_frame; t += minf(0.1, root.get_process_delta_time())
func _tape(a: String) -> void: Input.action_press(a); await process_frame; await process_frame; Input.action_release(a); await process_frame
func _pose(x: float, l: Dictionary = L[3]) -> bool:
	var i := 4; st._t = (x - i * l.len / l.n) / l.speed + l.len / l.speed; st.avance = 0.0; st.nacelle = {}; var T := st.suspendu(l, x, (l.turn[st._sur(l, x)] as Basis).get_euler().y, 0.0); var q := T * (Station.PIEDS + Vector3(st.place_x(l, 0), 0.1, 0))
	s.place(q.x, q.z, T.basis.get_euler().y); s._take_off(); s.pos = q; s.vel = (st.cable(l, x + 0.5) - st.cable(l, x)).normalized() * l.speed; s._rail_no = 0.0
	s.step(1.0 / 120.0, {"steer": 0.0, "tuck": 0.0, "brake": 0.0, "push": 0.0, "jump": false, "flip": 0.0}); m._snap_view(); return not s.assis.is_empty()
func _cable() -> bool:
	for r in st.cables.values().reduce(func(o, x): return o + x, []):
		if not r.has("arc") and r.b - r.a > 45.0 and r.line.places > 1: var q := Parc.rail_at(r, r.a + 4.0); s.place(q.x, q.z, r.yaw); s._take_off(); s.pos = q; s._grimpe(r, r.a + 4.0, 0.0, 0.0, 9.0); m._snap_view(); return true
	return false
## l'état a-t-il un sens ?
func _sain(nom: String) -> void:
	if not s.pos.is_finite(): _defaut(nom + " : position folle"); return
	if not s.assis.is_empty():
		var T := st.suspendu(s.assis.l, s.assis.s, s.assis.yaw, s.assis.a); var d: float = s.pos.distance_to(T * (Station.PIEDS + Vector3(s.assis.x, 0, 0)))
		if d > 0.6: _defaut("%s : à %.1f m de son siège" % [nom, d])
		if s.riding or s.grounded: _defaut(nom + " : assis et autre chose à la fois")
		if absf(st.abscisse(s.assis.l, s.assis.i, s.assis.s) - s.assis.s) > 0.3: _defaut("%s : siège décalé de %.1f m" % [nom, st.abscisse(s.assis.l, s.assis.i, s.assis.s) - s.assis.s])
	if m.menu.visible or m.map_view.visible: _defaut(nom + " : menu ou plan resté ouvert")
	if root.disable_3d: _defaut(nom + " : image restée coupée")
	if s.pos.y < m.core.height(s.pos.x, s.pos.z) - 0.5 and s.crash_t <= 0.0: _defaut(nom + " : sous la neige")
	if m.camera.position.distance_to(s.pos) > 40.0: _defaut("%s : caméra à %.0f m" % [nom, m.camera.position.distance_to(s.pos)])
func _etats() -> void:
	m._menu("free"); await _att(0.3); var ch: Dictionary = m.chrono.lines[0]
	var acts := {
		"pause puis reprise": func(): await _tape("quit"); await _att(0.4); m._menu("resume"),
		"pause longue": func(): await _tape("quit"); await _att(6.0); m._menu("resume"),
		"réglages puis reprise": func(): await _tape("quit"); m._menu("options"); await _att(0.3); m._menu("back"); m._menu("resume"),
		"plan fermé": func(): await _tape("map"); await _att(0.4); await _tape("map"),
		"plan, téléportation": func(): await _tape("map"); await _att(0.2); m._spawn_at_lift(2),
		"R recommencer": func(): await _tape("reset"),
		"T replacer": func(): await _tape("replace"),
		"E remontée": func(): await _tape("lift"); await _att(1.4),
		"E puis pause": func(): await _tape("lift"); await _tape("quit"); await _att(1.2); m._menu("resume"),
		"course lancée": func(): m._start_race(ch),
		"slalom lancé": func(): m._start_slalom(); await _att(0.5); await _tape("lift"); await _att(1.2); m.slalom.stop(); m._restart(true),
		"caméras": func(): await _cams(),
		"qualité changée": func(): await _qualite(m.menu.opts.duplicate()),
		"chute": func(): s._crash("essai"); await _att(1.0),
		"Espace tenu, menu, lâché": func(): await _menu_saut("quit"),
		"Espace tenu, plan, lâché": func(): await _menu_saut("map"),
		"accueil puis jeu": func(): m._menu("home"); await _att(0.5); m._menu("free"),
	}
	for dessus in ["siège", "câble", "départ du siège", "haut du siège"]:
		for n in acts:
			m.slalom.stop(); m.menu.close(); m.map_view.visible = false; root.disable_3d = false
			if dessus == "câble": _cable()
			elif not _pose({"siège": 200.0, "départ du siège": 6.0, "haut du siège": L[3].half - 16.0}[dessus]): _defaut("pas assis"); continue
			await _att(0.25); var av := not s.assis.is_empty(); await (acts[n] as Callable).call(); await _att(0.3); _sain(dessus + ", " + n)
			var p := s.pos; Input.action_press("jump"); await _att(0.3); Input.action_release("jump"); await _att(0.2)
			if not s.assis.is_empty(): _defaut("%s, %s : Espace ne fait plus descendre" % [dessus, n])
			await _att(2.5); _sain("%s, %s, puis saut" % [dessus, n]); Input.action_press("tuck"); await _att(1.5); Input.action_release("tuck")
			if s.pos.distance_to(p) < 0.5 and s.crash_t <= 0.0: _defaut("%s, %s : coincé" % [dessus, n])
			if m._fade.color.a > 0.01: _defaut("%s, %s : écran resté noir" % [dessus, n])
		print("ÉTATS %s : %d enchaînements" % [dessus, acts.size()])
func _qualite(o0: Dictionary) -> void:
	for k in 4: m.menu.opts["quality"] = k; m._apply_options(); await _att(0.2)
	m.menu.opts.merge(o0, true); m._apply_options()
func _cams() -> void: for q in 3: await _tape("camera"); await _att(0.3)
func _menu_saut(par: String) -> void:
	var y := s.assis.is_empty(); Input.action_press("jump"); await _att(0.15); await _tape(par); await _att(0.2); Input.action_release("jump"); await _att(0.2)
	if par == "quit": m._menu("resume")
	else: await _tape("map")
	await _att(0.2)
	if not y and s.assis.is_empty() and s.air_time < 0.6: _defaut(par + " : saut involontaire au retour")

func _camera(a: PackedStringArray) -> void:
	m.set_process(false); m.menu.close(); m.map_view.visible = false; var part := [0, 1]; for x in a: if x.contains("/"): part = [int(x.get_slice("/", 0)), int(x.get_slice("/", 1))]
	for mode in 2:
		m.cam_mode = mode
		for j in range(part[0], L.size(), part[1]):
			var l: Dictionary = L[j]; if not _pose(0.6, l): _defaut("ligne %d : pas assis" % j); continue
			var n := {}; var vu := 0
			for k in 30 * 900:
				if s.assis.is_empty(): break
				var x: float = s.assis.s; var pas := 4 if x < 60.0 or x > l.half - 60.0 else 6
				for q in pas: st._t += 1.0 / 120.0; s.step(1.0 / 120.0, {"steer": 0.0, "tuck": 0.0, "brake": 0.0, "push": 0.0, "jump": false, "flip": 0.0})
				m._sync_view(1.0); m._update_camera(pas / 120.0, false); var c: Vector3 = m.camera.position; vu += 1; var w := ""
				var h: Array = m.solids.wall(Vector2(c.x, c.z), 0.2, c.y - 0.15, c.y + 0.15); if h.size() > 0: w = str(h[2])
				if c.y < m.core.height(c.x, c.z) + 0.3: w = "neige"
				if m.forest.nearest(c.x, c.z, 3.0).d < 0.6: w = "sapin"
				if w != "": n[w] = n.get(w, []); n[w].append(snappedf(x, 0.1))
			for w in n: if w != "sapin" or n[w].size() > 30: _defaut("caméra %d, ligne %d (%.0f m) : %s pendant %d images sur %d, de %s à %s m" % [mode, j, l.half, w, n[w].size(), vu, n[w][0], n[w][-1]])
	print("CAMÉRA : %d lignes, 2 caméras" % ceili((L.size() - part[0]) / float(part[1])))
