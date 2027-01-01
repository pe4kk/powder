extends SceneTree
# cailloux.gd [--graine=1] [--duree=60] : Espace martelé, schuss tenu, au milieu des blocs, en skiant et en chutant.
# LÉVITE : il monte pendant un dixième de seconde plus vite que son élan (colonne invisible au-dessus d'un caillou). COLONNE : un bloc repousse encore 3 m au-dessus de lui.
func _initialize() -> void:
	var m = load("res://main.tscn").instantiate(); root.add_child(m); await process_frame; await process_frame; m.set_process(false); m.menu.close(); var s: Skier = m.skier; var hf: HeightField = m.core; m.monde.save = false; if "--scans" in OS.get_cmdline_user_args(): m.rocks.finish(); m.rocks._habille(true)      # rochers d'Ultra
	var cells := {}; var pts := []; var rng := RandomNumberGenerator.new(); rng.seed = int(m.args.get("graine", 1)); var R: Rocks = m.rocks; var col := 0; var vus := 0
	for i in R.xs.size():
		var r := R._raw[i * 6 + 2]; if not hf.inside(R.xs[i], R.zs[i], 90.0): continue
		if r > 0.3 and i % 7 == 0: vus += 1; if R.probe_one(i, Vector3(R.xs[i], hf.height(R.xs[i], R.zs[i]) + 3.0 + r * 2.0, R.zs[i]), 0.3) != Vector3.ZERO: col += 1
		if r > 0.5: var c := Vector2i(floori(R.xs[i] / 8.0), floori(R.zs[i] / 8.0)); cells[c] = cells.get(c, 0) + 1
	for c in cells: if cells[c] >= 2: pts.append(Vector2(c.x * 8.0 + 4.0, c.y * 8.0 + 4.0))
	print("CAILLOUX colonnes invisibles : %d / %d blocs" % [col, vus])
	var t0 := Time.get_ticks_msec(); var n := 0; var bad := 0; var crash := 0; var vmax := 0.0
	while Time.get_ticks_msec() - t0 < int(m.args.get("duree", 60)) * 1000:
		var c: Vector2 = pts[rng.randi() % pts.size()]; var an := rng.randf() * TAU; var d := Vector2(sin(an), cos(an)); var p := c - d * rng.randf_range(3.0, 9.0); var v := rng.randf_range(3.0, 20.0); n += 1
		s.place(p.x, p.y, an); s.vel = Vector3(d.x, 0, d.y) * v; var per := rng.randi_range(5, 30); var inp := {"steer": 0.0, "tuck": 1.0, "brake": 0.0, "push": 1.0, "jump": false, "flip": 0.0}; var lv := 0; var y0 := 0.0
		for i in 1800:
			inp.jump = (i / per) % 2 == 0
			if i % 90 == 0: inp.steer = rng.randf_range(-1, 1)
			var up := maxf(0.0, s.vel.y); var py := s.pos.y; s.step(1.0 / 120.0, inp); if s.events.has("crash"): crash += 1
			s.events.clear(); if lv == 0: y0 = py
			lv = lv + 1 if not s.grounded and s.crash_t <= 0.0 and s.pos.y - py > 0.03 + up / 120.0 else 0
			if s.crash_t <= 0.0: vmax = maxf(vmax, s.vel.y)
			if lv > 12: bad += 1; if bad < 4: print("CAILLOUX LÉVITE : départ (%.2f, %.2f) cap %.2f à %.0f km/h ; %.1f m gagnés en %.2f s en %s, vitesse de montée affichée %.1f m/s" % [p.x, p.y, an, v * 3.6, s.pos.y - y0, lv / 120.0, s.pos, s.vel.y])
			if lv > 12: break
	print("CAILLOUX bilan : %d essais, %d lévitations, %d chutes, montée max %.1f m/s" % [n, bad, crash, vmax]); quit()
