extends SceneTree
# arriere_img.gd -- sortie [vues] : skieur en arrière, images de la caméra de jeu, de côté, de face et aux yeux du skieur (à lancer avec un écran)
const DT := 1.0 / 120.0
func _initialize() -> void:
	var a := OS.get_cmdline_user_args(); var only := a[1].split(",") if a.size() > 1 else PackedStringArray()
	var m = load("res://main.tscn").instantiate(); root.add_child(m); await process_frame
	m.set_process(false); m.menu.close(); var s: Skier = m.skier
	var l: Dictionary = m.chrono.lines.filter(func(q): return q.name == "Cachette")[0]; var p: PackedVector2Array = l.p; var k: int = l.s0 + 14; var d := (p[k + 1] - p[k]).normalized()
	for c in m.get_children(): if c is CanvasLayer: c.visible = false
	# nom, direction, frein, caméra (jeu, première personne, ou écart au skieur : devant, à gauche, haut), en arrière
	for v in [["jeu", 0.0, 0.0, "jeu", true], ["jeu_virage", 0.7, 0.0, "jeu", true], ["cote", 0.0, 0.0, Vector3(0.3, 3.6, 1.2), true], ["cote_virage", -0.7, 0.0, Vector3(0.3, 3.6, 1.2), true], ["aval", 0.0, 0.0, Vector3(4.0, 1.0, 1.3), true], ["aval_virage", 0.7, 0.0, Vector3(4.0, 1.0, 1.3), true], ["frein", 0.0, 1.0, Vector3(3.6, 1.8, 1.5), true], ["yeux", 0.0, 0.0, "yeux", true], ["yeux_virage", 0.7, 0.0, "yeux", true], ["face_avant", 0.7, 0.0, Vector3(4.0, 1.0, 1.3), false]]:
		if not only.is_empty() and not only.has(v[0]): continue
		s.place(p[k].x, p[k].y, atan2(d.x, d.y) + (PI if v[4] else 0.0)); s.vel = Vector3(d.x, 0, d.y) * 12.0; s.switch = v[4]; m.cam_mode = 2 if v[3] is String and v[3] == "yeux" else 0; m._snap_view()
		for i in 78:
			for q in 2: s.step(DT, {"steer": v[1] * smoothstep(12.0, 40.0, float(i)), "tuck": 0.0, "brake": v[2], "push": 0.0, "jump": false, "flip": 0.0}); s.events.clear()
			m._sync_view(1.0); m._update_body(1.0 / 60.0); m._update_camera(1.0 / 60.0, false); m._update_snow_fx(); m.terrain.update(m.camera.position)
			if i % 6 == 0 or i > 72: await process_frame
		if v[3] is Vector3:
			var h := Vector3(s.vel.x, 0, s.vel.z).normalized(); var lf := Vector3(h.z, 0, -h.x); var o: Vector3 = v[3]; m.camera.fov = 42.0; m.camera.position = m.v_pos + h * o.x + lf * o.y + Vector3(0, o.z, 0); m.camera.position.y = maxf(m.camera.position.y, m.core.height(m.camera.position.x, m.camera.position.z) + 0.5); m.camera.look_at(m.v_pos + Vector3(0, 0.8, 0))
		await RenderingServer.frame_post_draw; await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("%s_%s.png" % [a[0], v[0]]); print("IMAGE %s en arrière %s, %d km/h, inclinaison %.2f" % [v[0], s.switch, s.speed() * 3.6, s.lean])
	quit()
