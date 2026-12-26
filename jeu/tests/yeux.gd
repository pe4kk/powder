extends SceneTree
# yeux.gd : première personne pendant les chutes, 80 fois, sur piste, en poudreuse et en l'air : l'œil ne passe jamais sous la neige (on voyait la montagne par en dessous).
func _initialize() -> void:
	Relais.coupe = true; var m = load("res://main.tscn").instantiate(); root.add_child(m); await process_frame; var s: Skier = m.skier; m.monde.save = false; m.figures.save = false; m.chrono.save = false; m._menu("free"); m.cam_mode = 2; seed(5); var sous := 0; var images := 0; var pire := 9.0; var chutes := 0
	for n in 80:
		var i: int = randi() % m.forest.xs.size(); var p := Vector2(m.forest.xs[i], m.forest.zs[i]) + Vector2.from_angle(randf() * TAU) * 12.0
		if n % 2 == 0: var q: Array = m.features.pistes.pick_random().pts.pick_random(); p = Vector2(q[0], q[1])
		if not m.core.inside(p.x, p.y, 80.0) or not m._is_free(p, 1.0): continue
		var cap := randf() * TAU; s.place(p.x, p.y, cap); s.vel = Vector3(sin(cap), 0, cos(cap)) * randf_range(3.0, 28.0)
		if n % 3 == 0: s._take_off(); s.pos.y += randf_range(1.0, 6.0)
		m._snap_view(); s._crash("Chute"); chutes += 1
		for k in 420:
			await process_frame; var c: Vector3 = m.camera.global_position; var d: float = c.y - m.core.height(c.x, c.z); images += 1; pire = minf(pire, d); sous += int(d < 0.05)
			if s.crash_t <= 0.0 and k > 60: break
	print("YEUX : %d chutes, %d images, œil sous la neige %d fois (au plus bas %+.2f m) : %s" % [chutes, images, sous, pire, "ok" if sous == 0 else "DÉFAUT"]); quit()
