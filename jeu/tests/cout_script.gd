extends SceneTree
# cout_script.gd : ce que coûte le programme seul (sans le dessin), en Très légère, morceau par morceau : médiane, un centième le plus lent, pire. Sans écran.
#   DUREE=100 tests/banc.sh cout_script --lieu=0 [--n=300]     (lieux de cout_leger.gd)
var m: Node; var dt := 1.0 / 60.0
func _initialize() -> void:
	Relais.coupe = true; m = load("res://main.tscn").instantiate(); root.add_child(m); await process_frame
	m.args["qualite"] = m.args.get("qualite", "0"); m.args["perf"] = "1"; m._apply_options(); m.menu.close(); m._first_run = false; m.rocks.finish(); m.set_process(false); seed(7)
	var p: Array = load("res://tests/cout_leger.gd").LIEUX[int(m.args.get("lieu", "0"))]; var s: Skier = m.skier; var cap: float = p[3]; var n := int(m.args.get("n", "300"))
	m._depart(Vector3(p[1], 0, p[2]), cap); s.vel = Vector3(sin(cap), 0, cos(cap)) * 13.0; m._snap_view(); s.pos.y += 0.0
	var fn := {"skieurs": func(): m.crowd.update(dt, s.pos), "traces foule": func(): m._traces_foule(), "corps": func(): m._update_body(dt), "caméra": func(): m._update_camera(dt, false), "masquage": func(): m.masquage.suit(dt, s.vel),
		"sapins": func(): m.forest.see_through(m.camera.position, m.v_pos), "neige": func(): m._update_snow_fx(), "interface": func(): m._update_hud(dt), "station": func(): m.station.update(dt, m.camera.position), "ombre": func(): m._shade(dt),
		"terrain": func(): m.terrain.update(m.camera.position), "rochers": func(): m.rocks.suit(m.camera.position), "objets": func(): m._objects(dt), "voie": func(): m.voie.update(dt, s.pos), "rejeu": func(): m.rejeu.note(dt), "ensemble": func(): m._ensemble(dt), "slalom": func(): m.slalom.frame(dt),
		"temps": func(): m._track_run(dt), "bord": func(): m._edge(dt), "vue": func(): m._sync_view(0.5), "physique (2 pas)": func(): var a := [s.pos, s.vel, s.yaw]; for k in 2: s.step(1.0 / 120.0, {"steer": 0.0, "tuck": 1.0, "brake": 0.0, "push": 0.0, "jump": false, "flip": 0.0}); s.pos = a[0]; s.vel = a[1]; s.yaw = a[2], "son": func(): m.audio.update(dt, s, false, m.station.lift_near, m.crowd.who, m.camera.position)}
	var te := {"tout": []}; for k in fn: te[k] = []
	for i in n + 60:
		var err := wrapf(s.yaw - cap, -PI, PI); var st := clampf(-(err - (0.6 * sin(i / 60.0 * TAU / 2.8) if p[4] == "virages" else 0.0)) * 1.8, -0.9, 0.9)
		for q in [["left", st], ["right", -st], ["tuck", 1.0 if p[4] == "schuss" else 0.0]]:
			if q[1] > 0.02: Input.action_press(q[0], q[1])
			else: Input.action_release(q[0])
		var a := Time.get_ticks_usec(); m._process(dt); var d := Time.get_ticks_usec() - a
		if i >= 60: te.tout.append(d)
		if i >= 60:
			for k in fn: a = Time.get_ticks_usec(); fn[k].call(); te[k].append(Time.get_ticks_usec() - a)
		await process_frame
	print("SCRIPT %s, pos %s, v %.0f" % [p[0], s.pos.round(), s.speed() * 3.6])
	var li := te.keys(); for k in li: te[k].sort()
	li.sort_custom(func(x, y): return te[x][n / 2] > te[y][n / 2])
	for k in li: print("SCRIPT  %-18s milieu %5.2f ms   1 %% lents %5.2f   pire %5.2f" % [k, te[k][n / 2] / 1000.0, te[k][n * 99 / 100] / 1000.0, te[k][-1] / 1000.0])
	quit()
