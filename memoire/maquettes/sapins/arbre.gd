extends SceneTree
const B := "/tmp/claude-0/s/465823952906/scratchpad/beau/"
func tex(p: String) -> ImageTexture: var i := Image.load_from_file(B + p); i.generate_mipmaps(); return ImageTexture.create_from_image(i)
func modeles(sc) -> Array:
	var fa := FileAccess.open(B + "arbres.bin", FileAccess.READ); var nb := fa.get_32(); var mats := []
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

func _initialize() -> void:
	var a := OS.get_cmdline_user_args(); var env := Environment.new(); var sky := ShaderMaterial.new(); sky.shader = load("res://shaders/sky.gdshader"); env.background_mode = Environment.BG_COLOR; env.background_color = Color(0.42, 0.56, 0.75); env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; env.tonemap_mode = Environment.TONE_MAPPER_FILMIC; env.tonemap_white = 7.0; env.adjustment_enabled = true; env.fog_enabled = false
	var we := WorldEnvironment.new(); we.environment = env; root.add_child(we); var sun := DirectionalLight3D.new(); root.add_child(sun); sun.shadow_enabled = true; sun.directional_shadow_max_distance = 80.0; sun.shadow_blur = 0.9
	var dum := ShaderMaterial.new(); dum.shader = load("res://shaders/objet.gdshader"); Mood.apply(int(a[1]), env, sky, sun, [], dum); env.tonemap_exposure *= 0.83; RenderingServer.global_shader_parameter_set("g_mood", Vector3(1, 0, 0)); env.fog_density = 0.0
	var w := Image.create(4, 4, false, Image.FORMAT_RGB8); w.fill(Color.WHITE); var ms := modeles(ImageTexture.create_from_image(w)); var x := -9.0
	for i in ms.size():
		var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_custom_data = true; mm.mesh = ms[i]; mm.instance_count = 1; var h := 13.0; mm.set_instance_transform(0, Transform3D(Basis(Vector3.UP, i * 1.7).scaled(Vector3(h * 0.56, h, h * 0.56)), Vector3(x, -0.4, 0))); mm.set_instance_custom_data(0, Color(1, 0, 0, 1)); var mi := MultiMeshInstance3D.new(); mi.multimesh = mm; root.add_child(mi); x += 6.0
	var sol := MeshInstance3D.new(); var pm := PlaneMesh.new(); pm.size = Vector2(300, 300); sol.mesh = pm; var sm := StandardMaterial3D.new(); sm.albedo_color = Color(0.86, 0.88, 0.92); sol.material_override = sm; root.add_child(sol)
	var c := Camera3D.new(); root.add_child(c); c.fov = 38.0; var sd := Mood.sun_dir(int(a[1])); var dirs := Vector3(sd.x, 0, sd.z).normalized().rotated(Vector3.UP, deg_to_rad(float(a[2]))); c.look_at_from_position(dirs * 27.0 + Vector3(0, 3.2, 0), Vector3(0, 5.6, 0)); for m in root.get_children(): if m is MultiMeshInstance3D: var t: Transform3D = m.multimesh.get_instance_transform(0); var p := c.global_basis.x * t.origin.x; t.origin = Vector3(p.x, -0.4, p.z); m.multimesh.set_instance_transform(0, t)
	root.msaa_3d = Viewport.MSAA_4X; for i in 3: await process_frame
	await RenderingServer.frame_post_draw; root.get_texture().get_image().save_png(a[0] + ".png")
	if a.size() > 3: c.look_at_from_position(dirs * 9.0 + c.global_basis.x * -3.0 + Vector3(0, 1.8, 0), c.global_basis.x * -3.0 + Vector3(0, 3.2, 0)); await process_frame; await process_frame; await RenderingServer.frame_post_draw; root.get_texture().get_image().save_png(a[0] + "_pres.png")
	quit()
