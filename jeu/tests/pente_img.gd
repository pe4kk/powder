extends SceneTree
# pente_img.gd sortie "nom:x,z[,secondes[,vitesse[,virages]]];…" "vide,raide;…" : le même instant d'une pente raide, avec chaque réglage de caméra (vide) et de neige (raide). Par tests/vues.sh avec SCRIPT=pente_img. --q3 : Ultra. --film : un seul réglage, toutes les images du parcours (une sur deux à 30 par seconde avec --deux)
func _initialize() -> void:
	var a := OS.get_cmdline_user_args(); var m = load("res://main.tscn").instantiate(); root.add_child(m); await process_frame
	m.menu.opts.quality = 3 if "--q3" in a else 2; m._apply_options(); m.menu.close(); m._first_run = false; m.rocks.finish(); var s: Skier = m.skier; var c = m.core
	for l in m.get_children(): if l is CanvasLayer and l != m.aisance.get("_toile"): l.visible = false
	m.menu.opts.mood = 0; m._apply_options()
	for i in 30: await process_frame
	var mats: Array = [m.terrain.material, m.terrain.vive] + m.terrain.mats
	print("AB matières ", mats.size())
	for v in a[1].split(";", false):
		var nom := v.get_slice(":", 0); var o := v.get_slice(":", 1).split(","); var x := float(o[0]); var z := float(o[1]); var tt := float(o[2]) if o.size() > 2 else 2.0; var vit := float(o[3]) if o.size() > 3 else 12.0
		var vp: Viewport = m.aisance.vue(); var e0 := vp.scaling_3d_scale; var n0: Vector3 = c.normal(x, z, 10.0); var cap := atan2(n0.x, n0.z)
		m._depart(Vector3(x, 0, z), cap); s.vel = Vector3(sin(cap), 0, cos(cap)) * vit; m._snap_view(); vp.scaling_3d_scale = 0.15
		var film := "--film" in a
		if film: m.args["vide"] = int(a[2].get_slice(",", 0)); for q in mats: q.set_shader_parameter("raide", float(a[2].get_slice(",", 1)))
		if film: m._snap_view(); vp.scaling_3d_scale = e0
		for i in int(tt * 30.0):
			var q: Vector3 = c.normal(s.pos.x, s.pos.z, 10.0); var but := atan2(q.x, q.z) + (float(o[4]) if o.size() > 4 else 0.6) * sin(i / 30.0 * TAU / 2.8); var st := clampf(wrapf(s.yaw - but, -PI, PI) * 1.8, -0.9, 0.9)
			for t in [["right", st], ["left", -st]]:
				if t[1] > 0.02: Input.action_press(t[0], t[1])
				else: Input.action_release(t[0])
			await process_frame
			if film and (i % 2 == 0 or not "--deux" in a) and not "--sec" in a: await RenderingServer.frame_post_draw; root.get_texture().get_image().save_jpg("%s_%s_%04d.jpg" % [a[0], nom, i], 0.93)
			if film and i % 30 == 0: print("AB ", nom, " ", i, " ", s.pos.round(), " v ", int(s.speed() * 3.6), " chute ", s.crash_t > 0.0, " sol ", s.grounded, " temps ", Time.get_ticks_msec() / 1000)
		if film: continue
		Input.action_release("left"); Input.action_release("right"); vp.scaling_3d_scale = e0; m.process_mode = Node.PROCESS_MODE_DISABLED
		print("AB ", nom, " ", s.pos.round(), " v ", int(s.speed() * 3.6), " chute ", s.crash_t > 0.0, " sol ", s.grounded, " pente ", int(rad_to_deg(acos(c.normal(s.pos.x, s.pos.z, 8.0).y))))
		for r in a[2].split(";", false):
			m.args["vide"] = int(r.get_slice(",", 0)); m._update_camera(0.0, true); for q in mats: q.set_shader_parameter("raide", float(r.get_slice(",", 1)))
			m.terrain.update(m.camera.position); m.rocks.suit(m.camera.position); RenderingServer.global_shader_parameter_set("g_eye", m.camera.position)
			await process_frame; await process_frame; await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_jpg("%s_%s_%s.jpg" % [a[0], nom, r.replace(",", "")], 0.93); print("AB image ", nom, " ", r, " plonge ", snappedf(rad_to_deg(-asin(m.camera.global_basis.z.y)), 0.1), " champ ", int(m.camera.fov))
		m.process_mode = Node.PROCESS_MODE_INHERIT
	quit()
