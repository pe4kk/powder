extends SceneTree
# batiments.gd [i/n] [--duree=60] [--pres=x,z,rayon] [--mode=pied|vite|arriere|air|chute] : chaque façade de chaque bâtiment jouable, plus gares et cabanes.
# On cherche : entré dans les murs (plus de 0,6 m, plus d'un quart de seconde), relevé dedans, vitesse ou montée impossible, saut de position, resté coincé.
var m; var s: Skier; var st: Station; const DT := 1.0 / 120.0
func _dedans(p: Vector2, y: float) -> Array:      # [profondeur, centre] du bâtiment où se trouve le point, ou []
	for h in st._polys.get(Vector2i(floori(p.x / 24.0), floori(p.y / 24.0)), []):
		if not Geometry2D.is_point_in_polygon(p, h.poly) or y > st._roof(h, p) - 0.6: continue
		var d := INF
		for i in h.poly.size(): d = minf(d, Geometry2D.get_closest_point_to_segment(p, h.poly[i], h.poly[(i + 1) % h.poly.size()]).distance_to(p))
		return [d, h.c]
	for b in m.solids.boxes.get(Solids._k(p.x, p.y), []):
		if not b.prof.is_empty() or b.node != null or y + 0.35 > b.y1 or y + 1.6 < b.y0: continue
		var o: Vector2 = p - b.c; var d: float = minf(b.h.x - absf(o.dot(b.ax)), b.h.y - absf(o.cross(b.ax)))
		if d > 0.0: return [d, b.c]
	return []
func _initialize() -> void:
	m = load("res://main.tscn").instantiate(); root.add_child(m); await process_frame; m.set_process(false); m.set_physics_process(false); m.menu.close(); s = m.skier; st = m.station; m.monde.save = false
	var hf: HeightField = m.core; var part := [0, 1]
	for x in OS.get_cmdline_user_args(): if x.contains("/") and not x.begins_with("--"): part = [int(x.get_slice("/", 0)), int(x.get_slice("/", 1))]
	var lieux := []; var vu := {}
	for k in st._polys: for h in st._polys[k]: if not vu.has(h.c) and hf.inside(h.c.x, h.c.y, 62.0): vu[h.c] = true; lieux.append([h.c, h.poly, "bâtiment"])
	vu = {}
	for k in m.solids.boxes:
		for b in m.solids.boxes[k]:
			if vu.has(b.c) or b.node != null or not b.prof.is_empty() or b.h.length() < 1.2 or not hf.inside(b.c.x, b.c.y, 62.0): continue
			vu[b.c] = true; var az := Vector2(-b.ax.y, b.ax.x); lieux.append([b.c, PackedVector2Array([b.c - b.ax * b.h.x - az * b.h.y, b.c + b.ax * b.h.x - az * b.h.y, b.c + b.ax * b.h.x + az * b.h.y, b.c - b.ax * b.h.x + az * b.h.y]), b.msg])
	lieux.sort_custom(func(a, b): return a[0].x < b[0].x); var tous := lieux.size()
	if m.args.has("pres"): var o := String(m.args.pres).split(","); lieux = lieux.filter(func(e): return e[0].distance_to(Vector2(float(o[0]), float(o[1]))) < float(o[2]))
	lieux = range(lieux.size()).filter(func(i): return i % part[1] == part[0]).map(func(i): return lieux[i])
	var rng := RandomNumberGenerator.new(); rng.seed = int(m.args.get("graine", 1)); var bad := {}; var n := 0; var fait := 0; var loin := 0.0; var t0 := Time.get_ticks_msec(); var steps := 0; var pire := {}
	var modes: Array = String(m.args.get("mode", "pied,vite,arriere,air,chute")).split(",")
	for e in lieux:
		if Time.get_ticks_msec() - t0 > int(m.args.get("duree", 60)) * 1000: break
		fait += 1; var poly: PackedVector2Array = e[1]; var murs := []; loin = 14.0
		for q in poly: loin = maxf(loin, q.distance_to(e[0]) + 12.0)
		for i in poly.size(): if poly[i].distance_to(poly[(i + 1) % poly.size()]) > 1.0: murs.append(i)
		for mode in modes:
			for i in murs:
				if murs.size() > 2 and rng.randf() > (3.0 if m.args.has("fort") else 2.0) / murs.size(): continue
				var a := poly[i]; var b := poly[(i + 1) % poly.size()]; var nn := Vector2((b - a).y, -(b - a).x).normalized(); var q := a.lerp(b, rng.randf_range(0.03, 0.97)); var d := (-nn).rotated(rng.randf_range(-1.1, 1.1)); var v: float = {"pied": 2.0, "chute": rng.randf_range(5.0, 25.0), "arriere": rng.randf_range(4.0, 20.0)}.get(mode, rng.randf_range(12.0, 40.0)); var p := q - d * (2.0 if mode == "pied" else rng.randf_range(2.0, 10.0))
				if not _dedans(p, hf.height(p.x, p.y)).is_empty() or not hf.inside(p.x, p.y, 61.0): continue
				if hf.height(p.x + d.x * 8.0, p.y + d.y * 8.0) > hf.height(p.x, p.y) + 0.8: v = minf(v, 11.0)      # en montant, personne n'arrive à plus de 40 km/h
				var yaw := atan2(d.x, d.y); s.place(p.x, p.y, yaw); s.vel = Vector3(d.x, 0, d.y) * v; s.events.clear(); n += 1; var why := ""; var trace := []; var debut := []; var long := 0.0; var y0 := hf.height(p.x, p.y); var inp := {"steer": 0.0, "tuck": 0.0, "brake": 0.0, "push": 1.0, "jump": false, "flip": 0.0}
				if mode == "arriere": s.switch = true; s.yaw = yaw + PI
				if mode == "air": s._take_off(); s.pos.y = maxf(hf.height(p.x, p.y), m.solids.ground(p.x, p.y, 9999.0)[0]) + rng.randf_range(0.5, 7.0); s.vel.y = rng.randf_range(-6.0, 5.0)
				y0 = maxf(y0, s.pos.y)
				if mode == "chute": s._crash("essai")
				for k in (600 if mode == "pied" else 480):
					if k % 30 == 0 and s.crash_t <= 0.0 and s.grounded and Vector2(s.pos.x, s.pos.z).distance_to(e[0]) > loin: break      # reparti
					if k % 40 == 0 and mode != "pied": inp.steer = [0.0, 0.0, rng.randf_range(-1, 1)][rng.randi() % 3]; inp.jump = rng.randf() < 0.3; inp.push = float(rng.randf() < 0.8)
					var p0 := s.pos; var c0 := s.crash_t > 0.0; s.step(DT, inp); steps += 1
					trace.append([k * DT, s.vel.length() * 3.6, s.pos, s.vel.y, s.grounded, s.crash_t, s._free, s.events.duplicate()]); if trace.size() > 40: trace.pop_front()
					if s.events.has("crash"): debut = [trace[-1]]
					if s.events.has("crash"): why = ""
					var bord := s.events.has("edge"); s.events.clear(); var x := _dedans(Vector2(s.pos.x, s.pos.z), s.pos.y)
					if not x.is_empty() and x[0] > 0.6 and (not c0 or s.rising): long += DT; pire[mode] = maxf(pire.get(mode, 0.0), x[0]); 
					else: long = maxf(0.0, long - DT)
					if long > 0.25: why = "dedans" if not s.rising else "relevé dedans"
					elif not s.pos.is_finite() or Vector2(s.vel.x, s.vel.z).length() > 45.0: why = "vitesse"
					elif s.pos.y > y0 + 9.0 and s.pos.y > hf.height(s.pos.x, s.pos.z) + 9.0 and not s.riding: why = "envol"
					elif s.pos.y < hf.height(s.pos.x, s.pos.z) - 1.0 and not c0: why = "sous le sol"
					elif not bord and p0.distance_to(s.pos) > 0.65 + s.vel.length() * DT and not c0 and s.crash_t <= 0.0: why = "saut de %.1f m" % p0.distance_to(s.pos)
					if why != "": break
				if why != "":
					var key: String = mode + " " + (why if not why.begins_with("saut") else "saut"); bad[key] = bad.get(key, 0) + 1
					if bad[key] <= int(m.args.get("max", 3)): print("BATIMENT %s : %s %s (%.0f, %.0f), départ (%.2f, %.2f) cap %.2f à %.0f km/h\n   %s" % [key, why, e[2], e[0].x, e[0].y, p.x, p.y, yaw, v * 3.6, "\n   ".join((debut + trace.slice(0, 40, 8) + trace.slice(-3)).map(func(o): return "%.2f s %.0f km/h pos %s vy %.1f sol %s chute %.1f libre %.1f %s" % o))])
	print("BATIMENT bilan : %d essais sur %d lieux (part de %d, %d en tout), %d pas en %d s, profondeur max %s, anomalies %s" % [n, fait, lieux.size(), tous, steps, (Time.get_ticks_msec() - t0) / 1000, pire, bad]); quit()
