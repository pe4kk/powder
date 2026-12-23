extends SceneTree
# planche.gd -- clichés sortie.png [premier] [nombre], ou « nom 1.2|autre nom 0.5 » à la place de premier : les poses enregistrées par corps.gd --planche, une ligne par pose : trois quarts avant, profil, dos
func _initialize() -> void:
	await process_frame; await process_frame
	var a := OS.get_cmdline_user_args(); var l: Array = FileAccess.open(a[0], FileAccess.READ).get_var(); var i0 := int(a[2]) if a.size() > 2 else 0; if a.size() > 2 and a[2].contains("."): var q := a[2].split("|"); i0 = 0; l = l.filter(func(e): return q.has(e.nom)); l.sort_custom(func(x, y): return q.find(x.nom) < q.find(y.nom))
	l = l.slice(i0, i0 + (int(a[3]) if a.size() > 3 else 8))
	var W := 1.75; var H := 2.45; var cols := 2; var w := Vector2(root.get_visible_rect().size); var root3 := Node3D.new(); root.add_child(root3)
	var env := Environment.new(); env.background_mode = Environment.BG_COLOR; env.background_color = Color(0.62, 0.70, 0.80); env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; env.ambient_light_color = Color(0.8, 0.88, 1.0); env.ambient_light_energy = 1.1; env.tonemap_mode = Environment.TONE_MAPPER_FILMIC; env.tonemap_exposure = 0.8
	var we := WorldEnvironment.new(); we.environment = env; root3.add_child(we); var sun := DirectionalLight3D.new(); sun.light_energy = 2.6; sun.shadow_enabled = true; root3.add_child(sun); sun.look_at_from_position(Vector3(-3, 5, 6), Vector3.ZERO)
	var rows := ceili(l.size() / float(cols)); var layer := CanvasLayer.new(); root.add_child(layer); var cam := Camera3D.new(); cam.projection = Camera3D.PROJECTION_ORTHOGONAL; cam.size = rows * H; cam.keep_aspect = Camera3D.KEEP_HEIGHT; root3.add_child(cam); cam.position = Vector3(0, 0, 40); cam.far = 100.0; cam.current = true
	for i in l.size():
		var c: Dictionary = l[i]; var col := i % cols; var row := i / cols
		for v in 3:
			var o := Vector3((col * 3 + v - (cols * 3 - 1) * 0.5) * W, ((rows - 1) * 0.5 - row) * H - 0.95, 0); var tour := Node3D.new(); root3.add_child(tour); tour.position = o
			var t: Transform3D = c.t; var cap := atan2(t.basis.z.x, t.basis.z.z); tour.basis = Basis(Vector3.RIGHT, 0.12) * Basis(Vector3.UP, [-0.6, -PI / 2.0, PI][v]) * Basis(Vector3.UP, -cap if absf(t.basis.z.y) < 0.9 else 0.0)
			var b := SkierBody.new(); tour.add_child(b); b.wear(1); b.transform = Transform3D(t.basis, Vector3.ZERO) if c.sol else Transform3D(t.basis, Vector3(0, 0.25 - t.basis.y.y * 0.0, 0)); var haut: float = (t.basis * Vector3(0, 0.9, 0)).y; if not c.sol: b.position = Vector3(0, 0.95, 0) - t.basis * Vector3(0, 0.95, 0)
			for k in c.os.size(): b.sk.set_bone_pose_position(k, c.os[k][0]); b.sk.set_bone_pose_rotation(k, c.os[k][1])
			for k in 2: b.skis[k].transform = c.skis[k]; b.cuffs[k].transform = c.tiges[k]; b.poles[k].transform = c.batons[k]
			if c.sol:
				var q := MeshInstance3D.new(); var pm := PlaneMesh.new(); pm.size = Vector2(1.1, 2.0); q.mesh = pm; var mt := StandardMaterial3D.new(); mt.albedo_color = Color(0.72, 0.78, 0.86); q.material_override = mt; tour.add_child(q); var u: Vector3 = c.n; var z := (t.basis.z - u * t.basis.z.dot(u)).normalized(); q.transform = Transform3D(Basis(u.cross(z), u, z), Vector3(0, c.h - t.origin.y, 0))
		var lab := Label.new(); lab.text = c.nom; lab.add_theme_font_size_override("font_size", 15); lab.add_theme_color_override("font_color", Color.BLACK); layer.add_child(lab); lab.position = Vector2(float(w.x) / cols * col + 6, float(w.y) / rows * row + 3)
	for i in 6: await process_frame
	await RenderingServer.frame_post_draw; root.get_texture().get_image().save_png(a[1]); print("PLANCHE ok ", l.size()); quit()
