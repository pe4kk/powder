extends SceneTree
# camera.gd [--part=i/n] : le skieur longe façades, gares et parois, dans tous les sens : la caméra entre-t-elle dans un mur, est-elle coupée de lui ?
func _initialize() -> void:
	var m = load("res://main.tscn").instantiate(); root.add_child(m); await process_frame; m.menu.close(); m.set_process(false); seed(3)
	var dans := 0; var cache := 0; var n := 0; var lieux := []; var paroi := 0; var pire := {}
	for k in m.station._polys: for h in m.station._polys[k]: if not lieux.any(func(q): return q.distance_to(h.c) < 1.0): lieux.append(h.c)
	seed(int(m.args.get("graine", "3"))); lieux.shuffle(); var fin := Time.get_ticks_msec() + 45000
	for c: Vector2 in lieux:
		if Time.get_ticks_msec() > fin: break
		var a := randf() * TAU; var at := c + Vector2.from_angle(a) * (9.0 + randf() * 14.0)
		if not m._is_free(at, 1.0): continue
		m.skier.place(at.x, at.y, randf() * TAU); m.skier.vel = Vector3(sin(m.skier.yaw), 0, cos(m.skier.yaw)) * randf_range(2.0, 14.0); m._snap_view(); m._update_camera(1.0, true)
		for i in 90:
			for j in 2: m.skier.step(1.0 / 120.0, {"steer": 0.3, "tuck": 0.0, "brake": 0.0, "push": 0.0, "jump": false})
			m._sync_view(1.0); m._update_camera(1.0 / 60.0, false); var q: Vector3 = m.camera.position; n += 1
			if not m.solids.wall(Vector2(q.x, q.z), 0.25, q.y - 0.2, q.y + 0.2).is_empty(): dans += 1; pire[str(c.round())] = pire.get(str(c.round()), 0) + 1
			if m.solids.cliff(q.x, q.z) > q.y and m.solids.cliff(q.x, q.z) < q.y + 6.0: paroi += 1
			for u in [0.3, 0.6, 0.85]:
				var w: Vector3 = (m.skier.pos + Vector3(0, 1.2, 0)).lerp(q, u)
				if not m.solids.wall(Vector2(w.x, w.z), 0.05, w.y - 0.05, w.y + 0.05).is_empty(): cache += 1; break
	var l := pire.keys(); l.sort_custom(func(x, y): return pire[x] > pire[y])
	print("CAMERA %d images près de bâtiments : dans un mur %d, skieur caché par un mur %d, dans une paroi %d   %s" % [n, dans, cache, paroi, l.slice(0, 4).map(func(x): return [x, pire[x]])]); quit()
