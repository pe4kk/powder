extends SceneTree
# cout_roches.gd --qualite=n : temps d'une image devant rochers et parois (caméra posée, la plus rapide de plusieurs). À lancer en alternance dans deux copies du jeu.
const VUES := [[3918, 3968, 3936, 3965, "pitons"], [-198, 5257, -168, 5256, "paroi 30 m"], [4336, 3930, 4248, 3864, "paroi 110 m"], [784, 2658, 790, 2656, "blocs, piste"], [4620, 3689, 4584, 3672, "mur"], [1990, 1830, 2100, 1900, "loin des rochers"]]
func _initialize() -> void:
	var m = load("res://main.tscn").instantiate(); root.add_child(m); await process_frame; m.menu.opts.quality = int(m.args.get("qualite", "3")) - 1; m._apply_options(); m.menu.close(); m._first_run = false; m.rocks.finish(); m.solids.finish(); m.aisance.coupe(false); if "--nu" in OS.get_cmdline_user_args() and m.rocks.get("parois") != null: m.rocks.parois.regle(0.0); m.rocks.mats[8].set_shader_parameter("nu", 0.0)      # sans les mailles fines
	var s := "COUT"
	for v in VUES:
		var e := Vector3(v[0], 0, v[1]); var t := Vector3(v[2], 0, v[3]); e.y = m.core.height(e.x, e.z) + 3.0; t.y = m.core.height(t.x, t.z) + 2.0; m._depart(e, atan2(t.x - e.x, t.z - e.z)); m._snap_view(); for i in 3: await process_frame
		m.set_process(false); m.set_physics_process(false); m.camera.look_at_from_position(e, t); m.terrain.update(e); m.rocks.suit(e); RenderingServer.global_shader_parameter_set("g_eye", e); var b := INF
		for i in 3: await process_frame
		for i in 9: var t0 := Time.get_ticks_usec(); await process_frame; await RenderingServer.frame_post_draw; b = minf(b, (Time.get_ticks_usec() - t0) / 1000.0)
		s += " | %s %.1f" % [v[4], b]; m.set_process(true); m.set_physics_process(true)
	print(s); quit()
