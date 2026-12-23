extends SceneTree
# batiments_depart.gd [i/n] : clic sur le plan au centre de chaque bâtiment et de chaque gare, puis « T » depuis ce même point. Jamais dans un mur, et on en repart en poussant (demi-tour compris).
func _initialize() -> void:
	var m = load("res://main.tscn").instantiate(); root.add_child(m); await process_frame; m.set_process(false); m.set_physics_process(false); m.menu.close(); m.monde.save = false; var s: Skier = m.skier; var part := [0, 1]
	for x in OS.get_cmdline_user_args(): if x.contains("/") and not x.begins_with("--"): part = [int(x.get_slice("/", 0)), int(x.get_slice("/", 1))]
	var pts := []; var vu := {}; var bad := {}; var n := 0
	for k in m.station._polys: for h in m.station._polys[k]: if not vu.has(h.c) and m.core.inside(h.c.x, h.c.y, 62.0): vu[h.c] = true; pts.append(h.c)
	for g in m.station.gares: pts.append(g)
	for i in pts.size():
		if i % part[1] != part[0]: continue
		for mode in ["clic", "T"]:
			if mode == "clic": m._spawn_at(pts[i])
			else: s.place(pts[i].x, pts[i].y, 0.0); m._replace_here()
			var p := s.pos; n += 1; var why := ""; var h: Array = m.solids.wall(Vector2(p.x, p.z), 0.35, p.y + 0.3, p.y + 1.7)
			if not h.is_empty(): why = "dans un mur (%s)" % h[2]
			else:
				s.events.clear(); var far := 0.0; var cog := ""
				for k in 720:
					s.step(1.0 / 120.0, {"steer": 0.0, "tuck": 0.0, "brake": 0.0, "push": 1.0, "jump": false, "flip": 0.0}); far = maxf(far, s.pos.distance_to(p))
					if s.events.has("crash") and k < 240 and cog == "": cog = s.crash_msg
					s.events.clear(); if far > 12.0: break
				if far < 4.0: why = "coincé à %.1f m" % far
				elif cog in ["Bâtiment !", "Gare !", "Cabane !", "Quai !"]: why = "chute " + cog
			if why != "": var key: String = mode + " " + why.get_slice(" à ", 0); bad[key] = bad.get(key, 0) + 1; print("DEPART %s sur %s -> %s : %s" % [mode, pts[i].round(), p, why])
	print("DEPART bilan : %d essais autour de %d bâtiments et gares, %s" % [n, pts.size(), bad]); quit()
