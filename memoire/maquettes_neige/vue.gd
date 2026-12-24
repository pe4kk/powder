extends SceneTree
# vue.gd : -- préfixe scènes(fichier) styles taille ; scène : nom x z cap mood secondes vitesse virage(0/1) [cam]
func _initialize() -> void:
	var a := OS.get_cmdline_user_args(); Relais.coupe = true
	var m = load("res://main.tscn").instantiate(); m.args = {} if not "args" in m else m.args; root.add_child(m); await process_frame
	m.menu.close(); m._first_run = false; m._hint_t = 0.0; m._quality(Aisance.details(3, {})); m.crowd.set_process(false)
	var st: Array = a[2].split(","); var only: String = a[3] if a.size() > 3 else ""
	for l in FileAccess.get_file_as_string(a[1]).strip_edges().split("\n"):
		var e := l.split(" ", false); if only != "" and not (e[0] in only.split(",")): continue
		m.args["mood"] = e[4]; m._quality(m._q); var y := float(e[3]); m._depart(Vector3(float(e[1]), 0, float(e[2])), y); m.skier.vel = Vector3(sin(y), 0, cos(y)) * float(e[6]) / 3.6
		root.disable_3d = true; root.scaling_3d_scale = 0.25; m.sun.shadow_enabled = false; var P := [m.plume, m.cloud, m.spray, m.flakes, m.burst]; var cache := []
		var n := int(float(e[5]) * 60.0); var t0 := Time.get_ticks_msec(); var film: bool = OS.get_environment("FILM") != ""; var fi := 0
		if film: load("res://neige_env.gd").mets(m, int(st[0])); RenderingServer.global_shader_parameter_set("g_neige", float(st[0])); m.sun.shadow_enabled = true; root.scaling_3d_scale = 1.0; n = int(n * 0.5)
		for i in n:
			var s := sin(i / (30.0 if film else 60.0) * 2.6) * float(e[7]); Input.action_release("left"); Input.action_release("right")
			if absf(s) > 0.25: Input.action_press("left" if s < 0.0 else "right")
			if film:
				root.disable_3d = i < 24; await process_frame
				if i >= 30: await RenderingServer.frame_post_draw; root.get_texture().get_image().save_jpg("%s_%04d.jpg" % [a[0], fi], 0.94); fi += 1
			elif n - i < 95:
				if cache.is_empty():
					for c in m.get_children(): if c is Node3D and not c is Camera3D and not c is Light3D: if not c in P and c.visible: cache.append(c)
				for c in cache: c.visible = false
				root.disable_3d = false; await process_frame
			else: await process_frame
		Input.action_release("left"); Input.action_release("right")
		if film: break
		for c in cache: c.visible = true
		m.set_process(false); m.set_physics_process(false); m.terrain.update(m.camera.position); m.sun.shadow_enabled = true; root.scaling_3d_scale = 1.0; root.disable_3d = true
		for g in P: g.speed_scale = 0.0
		if e.size() > 8:      # caméra posée : décalage dans le repère du skieur, puis point visé
			var o := e[8].split(","); var f := Vector3(sin(y), 0, cos(y)); var r := Vector3(-f.z, 0, f.x); var p: Vector3 = m.skier.pos
			var c := p + f * float(o[0]) + r * float(o[1]); c.y = m.core.height(c.x, c.z) + float(o[2]); var v := p + f * float(o[3]) + r * float(o[4]); v.y = m.core.height(v.x, v.z) + float(o[5]); m.camera.position = c; m.camera.look_at(v)
		m.terrain.update(m.camera.position)
		print("GERBE ", m.plume.emitting, " ", m.plume.amount_ratio, " ", m.plume.global_position, " deep ", m.skier.deep)
		print("VUE ", e[0], " ", m.skier.pos, " kmh ", roundi(m.skier.speed() * 3.6), " piste ", snappedf(m.skier.on_piste, 0.1), " ms ", Time.get_ticks_msec() - t0)
		for k in st:
			RenderingServer.global_shader_parameter_set("g_neige", float(k)); if FileAccess.file_exists("res://neige_env.gd"): load("res://neige_env.gd").mets(m, int(k))
			root.disable_3d = false; for i in 2: await process_frame
			await RenderingServer.frame_post_draw; root.get_texture().get_image().save_png("%s_%s_%s.png" % [a[0], e[0], k]); root.disable_3d = true
		for g in P: g.speed_scale = 1.0
		m.set_process(true); m.set_physics_process(true)
	quit()
