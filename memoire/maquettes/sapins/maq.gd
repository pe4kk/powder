extends SceneTree

const B := "/tmp/claude-0/s/465823952906/scratchpad/beau/"
func tex(p: String) -> ImageTexture: var i := Image.load_from_file(B + p); i.generate_mipmaps(); return ImageTexture.create_from_image(i)
func modeles(sc, fic := "arbres.bin") -> Array:
	var fa := FileAccess.open(B + fic, FileAccess.READ); var nb := fa.get_32(); var mats := []
	for k in 2:
		var mt := ShaderMaterial.new(); mt.shader = Shader.new(); mt.shader.code = FileAccess.get_file_as_string(B + "sapin_vrai.gdshader"); mt.set_shader_parameter("sun_core", sc); mt.set_shader_parameter("tronc", k == 1)
		if k == 0: mt.set_shader_parameter("t_col", tex("branche_col.png")); mt.set_shader_parameter("t_nor", tex("branche_nor.png"))
		else: mt.set_shader_parameter("t_eco", tex("src/fir/fir_tree_01_bark_diff_2k.png"))
		mats.append(mt)
	var meshes := []
	for i in nb:
		var me := ArrayMesh.new()
		for k in 2:
			var n := fa.get_32(); var a := []; a.resize(Mesh.ARRAY_MAX); a[Mesh.ARRAY_VERTEX] = fa.get_buffer(n * 12).to_vector3_array(); a[Mesh.ARRAY_NORMAL] = fa.get_buffer(n * 12).to_vector3_array(); a[Mesh.ARRAY_TEX_UV] = fa.get_buffer(n * 8).to_vector2_array(); var c := fa.get_buffer(n * 12).to_vector3_array(); var cc := PackedColorArray(); for q in c: cc.append(Color(q.x, q.y, q.z)); a[Mesh.ARRAY_COLOR] = cc
			me.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a); me.surface_set_material(k, mats[k])
		meshes.append(me)
	return meshes
func arbres(m, rayon: float) -> void:
	var f: Forest = m.forest; var t0 := Time.get_ticks_msec(); var meshes := modeles(f._mat.get_shader_parameter("sun_core")); var nb := meshes.size()
	var e: Vector3 = m.camera.global_position; var lots := []; var mel := PackedFloat32Array(); for i in nb * 2: lots.append(PackedFloat32Array())
	var eco := "--eco" in OS.get_cmdline_user_args(); meshes.append_array(modeles(f._mat.get_shader_parameter("sun_core"), "arbres_moyens.bin") if eco else meshes)
	for t in f._tiles.values():
		var bx: AABB = t.mi.global_transform * t.mi.get_aabb(); if bx.get_center().distance_to(e) > t.mi.visibility_range_begin: continue
		for r in range(t.a, t.b):
			var o: int = r * 16; var q := f._buf.slice(o, o + 16); var loin := 0
			if eco:
				var rel := Vector3(q[3], q[7] + q[5] * 0.5, q[11]) - e; var av := rel.dot(-m.camera.global_basis.z); if av < -6.0 or absf(rel.dot(m.camera.global_basis.x)) > maxf(av, 0.0) * 1.15 + 9.0: continue
				loin = nb if rel.length() > 38.0 else 0
			if q[12] < 0.0 and q[15] < 0.0: mel.append_array(q)
			else: lots[(r * 7919) % nb + loin].append_array(q)
	for t in f._open.values(): for g in t.groups: g.mi.visible = eco; g.mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY if g.mi.cast_shadow else 0; if eco and not g.mi.cast_shadow: g.mi.visible = false
	for k in f._near_mi.size(): f._near_mi[k].visible = eco and k % 5 in [1, 2, 3]
	var tot := 0
	for i in nb * 2 + 1:
		var l: PackedFloat32Array = mel if i == nb * 2 else lots[i]; if l.is_empty(): continue
		var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_custom_data = true; mm.mesh = f._meshes[Forest.SP * 3 + 3] if i == nb * 2 else meshes[i]; mm.instance_count = l.size() / 16; mm.buffer = l; tot += mm.instance_count
		var mi := MultiMeshInstance3D.new(); mi.multimesh = mm; m.add_child(mi); if eco: mi.cast_shadow = 0
		if i == nb * 2: mi.material_override = f._plain
	print("FILM arbres neufs ", tot, " en ", Time.get_ticks_msec() - t0, " ms")
func lumiere(m) -> void:
	var rs := RenderingServer; var env: Environment = m.env; var sky: ShaderMaterial = m.sky_mat; var sun: DirectionalLight3D = m.sun
	var sc := Color(1.0, 0.915, 0.79); sun.light_color = sc; sun.light_energy = 3.35; sun.shadow_blur = 1.5
	var s := Mood._v3(sc); rs.global_shader_parameter_set("g_soleil", Vector3.ONE.lerp(Vector3(0.99, 1.0, 1.03) * s.dot(Vector3(0.30, 0.55, 0.15)) / s, 0.55))
	env.ambient_light_color = Color(0.72, 0.80, 0.93); env.ambient_light_energy = 0.92
	rs.global_shader_parameter_set("g_haze", Mood._v(Color(0.56, 0.66, 0.80), 0.000095)); rs.global_shader_parameter_set("g_far", Mood._v(Color(0.86, 0.89, 0.94), 0.42)); rs.global_shader_parameter_set("g_glow", Mood._v3(Color(1.0, 0.94, 0.86)))
	sky.set_shader_parameter("zenith", Mood._v3(Color(0.20, 0.38, 0.62))); sky.set_shader_parameter("middle", Mood._v3(Color(0.52, 0.66, 0.82))); sky.set_shader_parameter("streak", Mood._v3(Color(1.0, 0.96, 0.92)))
	env.adjustment_saturation = 0.98; env.adjustment_contrast = 1.10
func cam(m, k: String) -> void:
	var bz: Vector3 = m.body.global_basis.z; bz = Vector3(m.skier.vel.x, 0, m.skier.vel.z).normalized(); var bx := bz.cross(Vector3.UP).normalized(); var c: Camera3D = m.camera; var p: Vector3 = m.v_pos
	if k == "jeu": return
	c.fov = 45.0; var o := {"dos": -bz * 3.6 + bx * 0.5 + Vector3(0, 1.9, 0), "cote": bx * 3.0 - bz * 0.3 + Vector3(0, 0.9, 0), "face": bz * 3.4 + bx * 1.6 + Vector3(0, 1.0, 0), "haut": -bz * 5.5 + Vector3(0, 4.6, 0)}
	c.look_at_from_position(p + o[k], p + (Vector3(0, 0.45, 0) if k != "haut" else -bz * 1.5))
func _initialize() -> void:
	var a := OS.get_cmdline_user_args(); var m = load("res://main.tscn").instantiate(); root.add_child(m); await process_frame
	m.menu.opts.quality = int(a[1]) - 1; m._apply_options(); m.menu.close(); m.set_process(false); m.set_physics_process(false); m._first_run = false; var s: Skier = m.skier; var c = m.core; m.rocks.finish()
	var o := PackedStringArray(["330", "760"]); var film := PackedStringArray(); for q in a: if q.contains(",") and not q.begins_with("--"): o = q.split(",")
	for q in a: if q.begins_with("--film="): film = q.trim_prefix("--film=").split(",")
	var x := float(o[0]); var z := float(o[1]); var n: Vector3 = c.normal(x, z); m._depart(Vector3(x, 0, z), atan2(n.x, n.z)); s.vel = Vector3(n.x, 0, n.z).normalized() * 13.0; m._snap_view()
	for l in m.get_children(): if l is CanvasLayer: l.visible = false
	var ts: Array = Array(a[2].split("/")).map(func(v): return float(v)); var fi := 0; var fps := 30; root.scaling_3d_scale = 0.25; var mode: String = a[3]
	var gar := [m.body, m.camera, m.wake, m.tracks, m.sun, m.plume, m.cloud, m.spray, m.burst, m.get("jet")]; if m.get("vive"): gar.append(m.vive)
	var cache: Array = m.get_children().filter(func(k): return k is Node3D and k.visible and not k in gar)
	for k in cache: k.visible = false
	for i in 900:
		var t := i / float(fps); var saut := false
		for q in 120 / fps:
			n = c.normal(s.pos.x, s.pos.z); var err := wrapf(s.yaw - atan2(n.x, n.z), -PI, PI); var want := 0.0 if mode == "droit" or mode == "saut" else 0.75 * signf(sin((t + q / 120.0) * TAU / 2.6)); saut = mode == "saut" and t > 1.0 and t < 1.35
			s.step(1.0 / 120.0, {"steer": clampf((err - want) * 1.6, -0.8, 0.8), "tuck": 0.0, "push": 0.0, "brake": 1.0 if mode == "frein" and t > 2.0 else 0.0, "jump": saut})
		if mode == "chute" and i == 45: s._crash("essai")
		for ev in s.events: if ev == "land" and m.get("vive"): m.vive.choc(clampf(-s.compress * 1.3, 0.2, 1.0))
		s.events.clear(); m._sync_view(1.0); m._update_body(1.0 / fps); m._update_camera(1.0 / fps, false); m._update_snow_fx(); m.terrain.update(m.camera.position); if m.has_method("_neige_vive"): m._neige_vive(1.0 / fps)
		if not film.is_empty() and t >= float(film[0]):
			if t > float(film[1]): break
			for k in cache: k.visible = true
			root.scaling_3d_scale = 1.0; cam(m, film[2]); await process_frame; await RenderingServer.frame_post_draw; root.get_texture().get_image().save_jpg("%s_%04d.jpg" % [a[0], fi], 0.93); fi += 1; continue
		if film.is_empty() and t >= ts[0]:
			for k in cache: k.visible = true
			for w in 60: m.forest.see_through(m.camera.position, m.v_pos + Vector3(0, 0.7, 0))
			await process_frame
			root.scaling_3d_scale = 1.0; paused = true
			for passe in 2:
				if passe == 0 and "--neuf" in a: continue
				if passe == 1: arbres(m, 420.0); lumiere(m)
				await process_frame
				await RenderingServer.frame_post_draw; root.get_texture().get_image().save_png("%s_%s.png" % [a[0], ["avant", "neuf"][passe]])
				if "--temps" in a:
					var l := []; for w in 9: var t1 := Time.get_ticks_usec(); await process_frame; await RenderingServer.frame_post_draw; l.append((Time.get_ticks_usec() - t1) / 1000.0)
					l.sort(); print("FILM temps ", ["avant", "neuf"][passe], " ", l[4], " ms, triangles ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME), ", appels ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))
			quit(); return
			ts.pop_front(); root.scaling_3d_scale = 1.0; var g: Transform3D = m.camera.global_transform; var f: float = m.camera.fov
			for k in (a[4].split("/") if a.size() > 4 and not "," in a[4] and not a[4].begins_with("--") else ["jeu", "dos", "cote", "face"]):
				cam(m, k); paused = true; await process_frame; await RenderingServer.frame_post_draw; root.get_texture().get_image().save_png("%s_%d_%s.png" % [a[0], fi, k]); paused = false; m.camera.global_transform = g; m.camera.fov = f
			fi += 1; root.scaling_3d_scale = 0.25; if ts.is_empty(): break
			for k in cache: k.visible = false
		await process_frame
	print("FILM vitesse %d km/h, %s, deep %.2f sink %.2f" % [s.speed() * 3.6, s.crash_msg, s.deep, s.sink]); quit()
