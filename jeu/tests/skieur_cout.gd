extends SceneTree
# Lancer : . tests/env.sh; DISPLAY par xvfb-run -a -s "-screen 0 1280x720x24" godot --path . --rendering-driver vulkan --windowed --resolution 1280x720 --fixed-fps 30 -s tests/skieur_cout.gd -- arguments
# skieur_cout.gd : temps d'une image (ms, minimum et médiane), skieur en virage, vue du jeu et de près, Haute puis Moyenne puis Très légère
func _initialize() -> void:
	var m = load("res://main.tscn").instantiate(); root.add_child(m); await process_frame
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED); Engine.max_fps = 0
	m.menu.close(); m._first_run = false; m.rocks.finish()
	for q in [2, 1, -1]:
		m.menu.opts.quality = q; m._apply_options()
		for l in m.get_children(): if l is CanvasLayer and l != m.aisance.get("_toile"): l.visible = false
		m._depart(Vector3(377, 0, 807), -1.75); m.skier.vel = Vector3(sin(-1.75), 0, cos(-1.75)) * 12.0; m._snap_view()
		for i in 40: await process_frame
		var p: Vector3 = m.v_pos; var v: Vector3 = m.skier.vel.normalized(); m.set_process(false); m.set_physics_process(false); m.aisance.set_process(false)
		for cam in ["jeu", "pres", "sans"]:
			if cam == "pres": (m.camera as Camera3D).look_at_from_position(p - v * 1.7 + Vector3(0, 1.7, 0), p + Vector3(0, 0.8, 0))
			m.body.visible = cam != "sans"
			for i in 4: await process_frame
			var t := []
			for i in 22: var a := Time.get_ticks_usec(); await process_frame; t.append((Time.get_ticks_usec() - a) / 1000.0)
			t.sort(); print("AB perf q ", q, " ", cam, " min ", snappedf(t[0], 0.1), " med ", snappedf(t[11], 0.1), " tri ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME))
		m.set_process(true); m.set_physics_process(true); m.aisance.set_process(true); m.body.visible = true
	quit()
