extends SceneTree
# envol.gd [i/n] [--pres=x,z,rayon] [--graine=1] : skieurs lancés contre et dans les bâtiments et les gares, touches au hasard ; vitesses et hauteurs impossibles, positions folles, coincés
var m; var s: Skier
func _initialize() -> void:
	m = load("res://main.tscn").instantiate(); root.add_child(m); await process_frame; m.set_process(false); m.menu.close(); s = m.skier; var hf: HeightField = m.core; m.monde.save = false
	var a := OS.get_cmdline_user_args(); var part := [0, 1]
	for x in a: if x.contains("/") and not x.begins_with("--"): part = [int(x.split("/")[0]), int(x.split("/")[1])]
	var pts := []
	for b in m.features.buildings: var c := Vector2.ZERO; var p: Array = b.get("pts", b.get("p", [])); for q in p: c += Vector2(q[0], q[1]) / p.size(); pts.append([c, "bâtiment"])
	for l in m.features.lifts: for q in [l.pts[0], l.pts[-1]]: pts.append([Vector2(q[0], q[1]), "gare " + str(l.name)])
	pts = pts.filter(func(e): return hf.inside(e[0].x, e[0].y, 60.0))
	if m.args.has("pres"): var o := String(m.args.pres).split(","); pts = pts.filter(func(e): return e[0].distance_to(Vector2(float(o[0]), float(o[1]))) < float(o[2]))
	pts = range(pts.size()).filter(func(i): return i % part[1] == part[0]).map(func(i): return pts[i])
	var rng := RandomNumberGenerator.new(); rng.seed = int(m.args.get("graine", 1)); var bad := {}; var n := 0; var t0 := Time.get_ticks_msec(); var done := 0
	for e in pts:
		if Time.get_ticks_msec() - t0 > int(m.args.get("duree", 60)) * 1000: break
		done += 1
		for k in 8:
			var an := TAU * k / 8.0 + rng.randf() * 0.5; var d := Vector2(sin(an), cos(an)); var r := rng.randf_range(12.0, 30.0) if k % 4 > 0 else rng.randf_range(0.0, 5.0); var p: Vector2 = e[0] - d * r; var v := rng.randf_range(3.0, 24.0)
			s.place(p.x, p.y, an); s.vel = Vector3(d.x, 0, d.y) * v; s.events.clear(); n += 1; var inp := {"steer": 0.0, "tuck": 0.0, "brake": 0.0, "push": 1.0, "jump": false, "flip": 0.0}; var why := ""; var trace := []
			for i in 1200:
				if i % 40 == 0: inp.steer = [0.0, 0.0, rng.randf_range(-1, 1)][rng.randi() % 3]; inp.jump = rng.randf() < 0.3; inp.tuck = float(rng.randf() < 0.4); inp.push = float(rng.randf() < 0.7)
				var b0 := s.vel; var p0 := s.pos; s.step(1.0 / 120.0, inp); var dv := (s.vel - b0).length(); var h := s.pos.y - hf.height(s.pos.x, s.pos.z)
				trace.append("%.2f s  %.0f km/h  haut %.1f  vy %.1f  sol %s chute %.1f rail %s  %s" % [i / 120.0, s.vel.length() * 3.6, h, s.vel.y, s.grounded, s.crash_t, s.riding, s.events]); s.events.clear(); if trace.size() > 14: trace.pop_front()
				if not s.pos.is_finite() or not s.vel.is_finite(): why = "position folle"
				elif s.vel.length() > 45.0: why = "vitesse"
				elif s.vel.y > 14.0: why = "montée"
				elif h > 70.0 and not s.riding: why = "hauteur"
				elif h < -1.5 and s.crash_t <= 0.0: why = "sous le sol"
				elif p0.distance_to(s.pos) > 1.6 and s.crash_t <= 0.0: why = "saut de position"
				if why != "": break
			if why != "":
				var key: String = why; bad[key] = bad.get(key, 0) + 1
				if bad[key] <= 3: print("ENVOL %s : %s vers (%.0f, %.0f), départ (%.1f, %.1f) cap %.2f à %.0f km/h, fin %s\n   %s" % [why, e[1], e[0].x, e[0].y, p.x, p.y, an, v * 3.6, s.pos.round(), "\n   ".join(trace.slice(-9))])
	print("ENVOL bilan : %d essais autour de %d / %d endroits, anomalies %s" % [n, done, pts.size(), bad]); quit()
