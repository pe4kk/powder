extends SceneTree
# enregistre le vrai son du jeu, une situation par fichier, en temps réel et sans image : son.gd -- dossier situation…
var m; var s: Skier
func _initialize() -> void:
	var a := OS.get_cmdline_user_args(); var out := a[0]
	m = load("res://main.tscn").instantiate(); root.add_child(m); await process_frame; await process_frame
	m.set_process(false); s = m.skier; m.menu.close(); m.menu.page = ""; m.map_view.hide(); m.args["shot"] = "x"; m.frames = 1000
	if OS.has_environment("LIEUX"):      # rien que les sons de lieux, pour les comparer à la glisse
		for b in ["Glisse", "Chocs"]: AudioServer.set_bus_mute(AudioServer.get_bus_index(b), true)
		for q in m.audio.loops.values() + [m.audio._other]: q.bus = "Glisse"
	var rec := AudioEffectRecord.new(); AudioServer.add_bus_effect(0, rec)
	for n in a.slice(1):
		var c := {"vmax": 65, "sec": 9.0, "in": {}, "pilot": false}; _start(n, c); m._sync_view(1.0); m._update_camera(1.0, true)
		await create_timer(0.3).timeout
		rec.set_recording_active(true)
		var suivi := FileAccess.open("%s/%s.csv" % [out, n], FileAccess.WRITE); suivi.store_line("t;kmh;sol;piste;carve;derape;presse;lean")      # pour comparer le volume à la vitesse (tools/ecoute.py)
		var t := 0.0; var last := Time.get_ticks_usec(); var acc := 0.0; var log := ""; var fr := 0; var cost := 0
		while t < c.sec:
			await process_frame
			var now := Time.get_ticks_usec(); var dt := minf((now - last) / 1e6, 0.1); last = now; t += dt; acc += dt; fr += 1
			if OS.has_environment("KMH") and int(t) != int(t - dt): print("KMH %s %d" % [n, s.speed() * 3.6])
			if c.has("part") and t >= c.part and not c.has("parti"): c.parti = true; s.vel = Vector3(sin(s.yaw), 0, cos(s.yaw)) * 4.0; c.pilot = true
			if c.has("evts") and not c.evts.is_empty() and t >= c.evts[0][0]: m.audio.lieux._dans[c.evts[0][1]] = 0.0; c.evts.pop_front()
			while acc > 1.0 / 120.0 and c.has("part") and not c.has("parti"): acc -= 1.0 / 120.0      # à l'arrêt avant de partir
			while acc > 1.0 / 120.0:
				acc -= 1.0 / 120.0
				var i: Dictionary = m._pilot() if c.pilot else {"steer": 0.0, "tuck": 0.0, "brake": 0.0, "push": 0.0, "jump": false}
				i.merge(c.in, true)
				if n == "virages": i.steer = sin(t * 1.9) * 0.75
				if n == "chute" and t > 1.5 and not c.has("tombe"): c.tombe = true; s._crash("Chute", s.vel, s.vel * 0.1)
				if n == "rail": i.jump = not s.riding and s.grounded and _vers_rail > 0.5 and _bout(c.rail)
				s.step(1.0 / 120.0, i)
				for e in s.events:
					if e in ["crash", "tree", "bump", "branch", "land", "jump", "thud", "railon", "assis", "metal", "stagger"]: log += " %.1f:%s" % [t, s.crash_msg if e == "crash" else e]
			m.crowd.update(dt, s.pos); m._process(dt)
			suivi.store_line("%.3f;%.1f;%d;%.2f;%.2f;%.2f;%.2f;%.2f" % [t, s.speed() * 3.6, int(s.grounded and s.crash_t <= 0.0), s.on_piste, s.carve, maxf(s.skid, s.brake), m.audio._presse, s.lean])
			if OS.has_environment("SUIVI") and int(t) != int(t - dt): print("SON   %d s %d km/h étape %d %s" % [int(t), s.speed() * 3.6, m._route_i, s.pos])
			if c.has("part") and int(t) != int(t - dt): var li = m.audio.lieux; print("LIEU %s %d s, %d km/h : %s %.2f, monde %.2f, pylône %.0f m%s" % [n, int(t), s.speed() * 3.6, li.ici, li.part, li._foule, m.station.lift_near, "" if not li._evt.playing else ", bruit rare %.0f dB" % li._evt.volume_db])
			var q := Time.get_ticks_usec(); m.audio.update(0.0, s, false, m.station.lift_near, m.crowd.who, m.camera.position); cost += Time.get_ticks_usec() - q
		rec.set_recording_active(false); rec.get_recording().save_to_wav("%s/%s.wav" % [out, n])
		print("SON %-10s fin %d km/h, piste %.1f, %d i/s, calcul du son %.3f ms/image, %s" % [n, s.speed() * 3.6, s.on_piste, fr / t, cost / 1000.0 / fr, log.left(160)])
	quit()

var _vers_rail := 0.0
func _bout(r: Dictionary) -> bool: var u: float = (Vector2(s.pos.x, s.pos.z) - r.o).dot(r.f); return u > -8.5 and u < -2.5

## Belvédère puis Cachette, prise en route après `skip` secondes
func _run(c: Dictionary, skip: float) -> void:
	m._route.clear(); m._route_i = 0; s.place(m.spawn.x, m.spawn.z, 0.0); m._build_route(["Belvédère", "Cachette"]); m.args["vmax"] = str(c.vmax); c.pilot = true
	var b: Vector2 = m._route[1]; s.place(m.spawn.x, m.spawn.z, atan2(b.x - m.spawn.x, b.y - m.spawn.z))
	for i in int(skip * 120.0): s.step(1.0 / 120.0, m._pilot())
	s.events.clear()

func _route(id: String, c: Dictionary) -> void:
	for p in m.features.pistes:
		if p.id == id or String(p.name) == id:
			var l: Array = p.pts.duplicate()
			if m.core.height(l[0][0], l[0][1]) < m.core.height(l[-1][0], l[-1][1]): l.reverse()
			m._route.clear(); m._route_i = 0
			for q in l: if m.core.inside(q[0], q[1], 75.0): m._route.append(Vector2(q[0], q[1]))
			var a: Vector2 = m._route[0]; var b: Vector2 = m._route[1]; s.place(a.x, a.y, atan2(b.x - a.x, b.y - a.y)); break
	s.vel = Vector3(sin(s.yaw), 0, cos(s.yaw)) * float(c.vmax) / 3.6; m.args["vmax"] = str(c.vmax); c.pilot = true

## vers un objet, dans le sens de la pente
func _toward(p: Vector2, kmh: float) -> void:
	var g: Vector3 = m.core.normal(p.x, p.y, 6.0); var d := Vector2(g.x, g.z).normalized(); var f := p - d * 14.0
	s.place(f.x, f.y, atan2(d.x, d.y)); s.vel = Vector3(d.x, 0, d.y) * kmh / 3.6

## cherche un objet qu'on heurte vraiment, sans enregistrer, puis se remet devant
func _find(what: String, xs, zs, k0: int) -> void:
	for k in range(k0, k0 + 400):
		var p := Vector2(xs[k], zs[k]); _toward(p, 50.0)
		for i in 200:
			s.step(1.0 / 120.0, {"steer": 0.0, "tuck": 0.0, "brake": 0.0, "push": 0.0, "jump": false})
			if s.events.has("crash"): break
		var ok: bool = s.events.has("crash") and s.crash_msg.begins_with(what); s.events.clear(); _toward(p, 50.0)
		if ok: return
	print("SON aucun ", what)

## au bord d'une piste, là où le lieu s'entend le mieux : arrêté, puis on part ; `evts` : bruits rares avancés, sinon il faudrait attendre des minutes
func _lieu(n: String, c: Dictionary) -> void:
	var best := -1.0; var li = m.audio.lieux; var ou := []
	for p in m.features.pistes:
		var l: Array = p.pts.duplicate()
		if l.size() < 8: continue
		if m.core.height(l[0][0], l[0][1]) < m.core.height(l[-1][0], l[-1][1]): l.reverse()
		for i in range(0, l.size() - 5):
			var x: float = l[i][0]; var z: float = l[i][1]; var v := 0.0; if not m.core.inside(x, z, 75.0): continue
			match n:
				"terrasse": for q in li._gens: v += q.z * (1.0 - smoothstep(12.0, 60.0, Vector2(q.x - x, q.y - z).length()))
				"foret": v = minf(s.forest.around(Vector2(x, z), 14.0).size(), 22.0) * float(s.forest.around(Vector2(l[i + 4][0], l[i + 4][1]), 14.0).size() > 9) - (9.0 if _pyl(Vector2(x, z)) < 140.0 else 0.0)
				"remontee": v = (60.0 - absf(_pyl(Vector2(x, z)) - 11.0) * 3.0) * float(s.forest.around(Vector2(x, z), 20.0).size() < 4 and m.core.height(x, z) < 2250.0); for q in li._gens: v -= 5.0 * float(Vector2(q.x - x, q.y - z).length() < 90.0)
				"sommet": v = (m.core.height(x, z) - 2000.0) * float(_pyl(Vector2(x, z)) > 110.0)
			var pente: float = m.core.height(x, z) - m.core.height(l[i + 4][0], l[i + 4][1])
			if v > best and pente > 4.0: best = v; ou = [l, i, p.name]
	print("LIEU %s : %s, note %.1f, %s" % [n, ou[2], best, ou[0][ou[1]]])
	m._route.clear(); m._route_i = 0
	for q in ou[0].slice(ou[1]): if m.core.inside(q[0], q[1], 75.0): m._route.append(Vector2(q[0], q[1]))
	var a: Vector2 = m._route[0]; var b: Vector2 = m._route[1]; s.place(a.x, a.y, atan2(b.x - a.x, b.y - a.y)); c.vmax = 45; m.args["vmax"] = "45"; c.pilot = false; c.part = 11.0; c.sec = 19.0
	for k in li._dans: li._dans[k] = 1e9
	if AudioServer.get_bus_index("Muet") < 0: AudioServer.add_bus(); AudioServer.set_bus_name(AudioServer.bus_count - 1, "Muet"); AudioServer.set_bus_mute(AudioServer.bus_count - 1, true)
	m.audio._other.bus = "Muet"      # un skieur qui passe tout près couvrirait le lieu
func _pyl(p: Vector2) -> float: return m.station.lines.reduce(func(d, l): return l.knots.slice(1, -1).reduce(func(e, k): return minf(e, Vector2(k.x, k.z).distance_to(p)), d), INF)

func _start(n: String, c: Dictionary) -> void:
	match n:
		"terrasse": _lieu(n, c)
		"foret": _lieu(n, c); c.evts = [[4.0, "paquet"], [9.0, "mesange"], [14.5, "paquet"]]
		"remontee": _lieu(n, c)
		"sommet": _lieu(n, c); c.evts = [[2.5, "tir"], [12.5, "loin"]]
		"lent": c.vmax = 25; _run(c, 100.0)
		"crescendo": c.vmax = 110; m._route.clear(); m._route_i = 0; m._build_route(["Belvédère", "Cachette"]); _run(c, 68.0); s.vel = s.vel.normalized() * 6.0; c.sec = 16.0
		"piste": c.vmax = 60; _run(c, 78.0)
		"vite": c.vmax = 105; _run(c, 60.0)
		"virages": c.vmax = 60; _run(c, 78.0); c.pilot = false
		"freine": c.vmax = 80; _run(c, 78.0); c.in = {"brake": 1.0, "tuck": 0.0, "push": 0.0}; c.sec = 8.0
		"bosses": c.vmax = 40; _route("225831772", c)
		"poudreuse": s.place(560, 1330, 0); var g: Vector3 = m.core.normal(560, 1330, 6.0); s.place(560, 1330, atan2(g.x, g.z)); s.vel = Vector3(g.x, 0, g.z).normalized() * 12.0
		"sapin": _find("Sapin", m.forest.xs, m.forest.zs, 20000); c.sec = 4.0
		"rocher": _find("Rocher", m.rocks.xs, m.rocks.zs, 9000); c.sec = 4.0
		"piquet": var e: Array = m.station.props.of("JalonG").filter(func(q): return m.core.normal(q.o.x, q.o.z, 6.0).y < 0.997); _toward(Vector2(e[0].o.x, e[0].o.z), 40.0); c.sec = 4.0
		"chute": c.vmax = 60; _run(c, 78.0); c.sec = 7.0
		"rail": var r: Dictionary = m.parc.rails[1]; var q: Vector2 = r.o - r.f * 20.0; s.place(q.x, q.y, r.yaw); s.vel = Vector3(r.f.x, 0, r.f.y) * 50.0 / 3.6; c.rail = r; _vers_rail = 1.0; c.sec = 5.0
		"siege":      # assis sur un siège qui monte, déposé juste sur une place libre
			var st: Station = m.station
			for l in st.lines:
				if not (l.has("places") and l.mms.size() == 5 and not l.tram) or l.half < 500.0: continue
				var pas: float = l.len / l.n; var i := posmod(roundi((0.3 * l.half - st._t * l.speed) / pas), l.n); var x := fposmod(st.abscisse(l, i, 0.0), l.len); var d: Vector3 = (st.cable(l, x + 0.5) - st.cable(l, x - 0.5)).normalized(); var f := Vector3(d.x, 0, d.z).normalized(); var w := Vector3(f.z, 0, -f.x)
				var q := st.cable(l, x) + w * st.place_x(l, Station.LIBRES[l.places][st.occupe(i)][0]) + f * Station.PIEDS.z + Vector3(0, Station.PIEDS.y + 0.05, 0); s.place(q.x, q.z, atan2(f.x, f.z)); s._take_off(); s.pos = q; s.vel = f * l.speed + Vector3(0, -0.8, 0); s._rail_no = 0.0
				for k in 60: st._t += 1.0 / 120.0; s.step(1.0 / 120.0, {"steer": 0.0, "tuck": 0.0, "brake": 0.0, "push": 0.0, "jump": false, "flip": 0.0}); if not s.assis.is_empty(): break
				if not s.assis.is_empty(): break
			print("SON siège : assis ", not s.assis.is_empty()); s.events.clear(); c.sec = 12.0
		"descente": c.vmax = 95; _run(c, 20.0); c.sec = 75.0
		"saut": var k: Dictionary = m._kicks[0]; s.place(k.x - sin(k.yaw) * 22.0, k.z - cos(k.yaw) * 22.0, k.yaw); s.vel = Vector3(sin(k.yaw), 0, cos(k.yaw)) * 16.0; c.sec = 5.0
