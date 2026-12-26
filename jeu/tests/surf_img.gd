extends SceneTree
# surf_img.gd -- sortie.png [--planche=glisse|gens|dechausse|loin] : planche de poses des snowboardeurs sur un sol blanc, vus de derrière, de face et de côté
#   xvfb-run … godot --path . --rendering-driver vulkan --resolution 1600x900 -s tests/surf_img.gd -- /tmp/x.png --planche=gens
func _initialize() -> void:
	var a := OS.get_cmdline_user_args(); var quoi := "glisse"; for e in a: if e.begins_with("--planche="): quoi = e.get_slice("=", 1)
	var v := Node3D.new(); root.add_child(v); var w := WorldEnvironment.new(); var env := Environment.new(); env.background_mode = Environment.BG_COLOR; env.background_color = Color(0.55, 0.68, 0.85); env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; env.ambient_light_color = Color(0.7, 0.8, 1.0); env.ambient_light_energy = 0.7; env.tonemap_mode = Environment.TONE_MAPPER_ACES; w.environment = env; v.add_child(w)
	var s := DirectionalLight3D.new(); s.rotation_degrees = Vector3(-42, 35, 0); s.shadow_enabled = true; s.light_energy = 1.3; v.add_child(s)
	var sol := MeshInstance3D.new(); var pl := PlaneMesh.new(); pl.size = Vector2(200, 200); sol.mesh = pl; var m := StandardMaterial3D.new(); m.albedo_color = Color(0.86, 0.89, 0.93); sol.material_override = m; v.add_child(sol)
	var cam := Camera3D.new(); cam.projection = Camera3D.PROJECTION_ORTHOGONAL; cam.size = 5.6; v.add_child(cam); cam.look_at_from_position(Vector3(0, 9.0, 20), Vector3(0, 0.0, 0)); Passants.charge()
	var l := []      # [sorte, penché ou mouvement, instant]
	if quoi == "glisse": l = [[1, 0.0], [1, 1.0], [1, -1.0], [1, 0.5], [1, -0.5], [2, 1.0], [2, -1.0]]
	elif quoi == "gens": l = [[1, "assis_neige", 0.0], [2, "assis_neige", 0.3], [1, "debout_skis", 0.1], [1, "patine", 0.2], [1, "patine", 0.45], [1, "siege", 0.0], [1, "marche_porte", 0.2], [2, "debout_porte", 0.2]]
	else: for k in 9: l.append([1, "dechausse", k / 8.001])
	for r in 3: for i in l.size():
		var e: Array = l[i]; var n: MeshInstance3D
		if e[1] is String:
			n = Crowd.figure(3 + i + (i * 3 if quoi == "gens" else 0), 60.0, 90.0, 900.0, Passants._mod[e[0]], e[0]); var c: Array = Passants.clips_surf[e[1]]
			for q in [n] + n.get_children(): q.set_instance_shader_parameter("clip_a", Vector4(c[0], c[1], 0.0, e[2]))
		else: n = Crowd.figure(4 + i, 60.0 if quoi != "loin" else 1.0, 90.0, 900.0, [], e[0]); Crowd.bend(n, e[1])
		v.add_child(n); n.position = Vector3((i - (l.size() - 1) * 0.5) * (9.6 / l.size()), 0.02 + (0.5 if e[1] is String and e[1] == "siege" else 0.0), (r - 1) * 4.2 + 0.6); n.rotation.y = [PI, 0.35, -PI / 2.0 + 0.3][r]
	for i in 12: await process_frame
	await RenderingServer.frame_post_draw; root.get_texture().get_image().save_png(a[0]); quit()
