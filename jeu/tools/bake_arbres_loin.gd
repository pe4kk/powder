extends SceneTree
# bake_arbres_loin.gd dossier : quatre essences vues de quatre côtés (couleur, relief, neige et creux), pour les arbres lointains. À lancer avec image ; puis make_arbres.py SRC loin.
func _initialize() -> void:
	var out: String = OS.get_cmdline_user_args()[0]; DirAccess.make_dir_recursive_absolute(out); var ms := Arbres.modeles(); var s := Shader.new(); s.code = FileAccess.get_file_as_string("res://shaders/arbre.gdshader").replace("//DEFINIR", "#define CUISSON\n#define PRES").replace("cull_disabled", "cull_disabled, unshaded")
	var m := ShaderMaterial.new(); m.shader = s; Arbres.matiere(m); var w := Image.create(4, 4, false, Image.FORMAT_RGB8); w.fill(Color.WHITE); m.set_shader_parameter("sun_core", ImageTexture.create_from_image(w))
	var vp := SubViewport.new(); vp.size = Vector2i(832, 1408); vp.transparent_bg = true; vp.own_world_3d = true; vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS; root.add_child(vp); var c := Camera3D.new(); vp.add_child(c); c.projection = Camera3D.PROJECTION_ORTHOGONAL; c.size = 1.10; c.position = Vector3(0, 0.52, 3.0); c.far = 6.0
	RenderingServer.global_shader_parameter_set("g_eye", Vector3(0, 0, 9)); var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_custom_data = true; var mi := MultiMeshInstance3D.new(); mi.multimesh = mm; mi.material_override = m; vp.add_child(mi)
	for sp in 4:
		mm.instance_count = 0; mm.mesh = ms[12 + sp]; mm.instance_count = 1; mm.set_instance_custom_data(0, Color(-1 if sp % 2 else 1, 0, 0, -1 if sp > 1 else 1))
		for v in 4:
			mm.set_instance_transform(0, Transform3D(Basis(Vector3.UP, v * 1.65).scaled(Vector3(0.58, 1, 0.58)), Vector3.ZERO))
			for k in 3: m.set_shader_parameter("cuit", k); await process_frame; await process_frame; await RenderingServer.frame_post_draw; vp.get_texture().get_image().save_png("%s/%d%d_%d.png" % [out, sp, v, k])
	print("BAKE fini"); quit()
