extends RefCounted
static func mets(m, k: int) -> void:
	m._beau(true); var e: Environment = m.env; RenderingServer.global_shader_parameter_set("g_haut", 720.0 / m.get_viewport().get_visible_rect().size.y)
	var mood: int = int(m.args.mood); poussiere(m, k)
	if not m.has_meta("lueur"): m.set_meta("lueur", range(7).map(func(i): return e.get_glow_level(i)))
	for i in 7: e.set_glow_level(i, m.get_meta("lueur")[i])
	e.glow_hdr_threshold = 1.4
	if k == 0: return
	e.set_glow_level(0, 0.8); e.set_glow_level(1, 1.0); e.set_glow_level(2, 0.7); e.glow_hdr_threshold = 1.25; e.glow_intensity = [0.0, 0.38, 0.45, 0.45][k]; e.glow_bloom = [0.0, 0.0, 0.05, 0.02][k]
	e.adjustment_contrast = [0.0, 1.12, 1.12, 1.14][k]
	if k == 1 and mood == 0: e.ambient_light_color = Color(0.66, 0.79, 1.0)
	if k == 2: e.ambient_light_color = Color(0.66, 0.77, 1.0) if mood == 0 else Color(0.66, 0.68, 1.0); m.sun.light_color = (m.sun.light_color as Color).lerp(Color(1.0, 0.87, 0.66), 0.28)
	if k == 3: e.ambient_light_color = Color(0.60, 0.75, 1.0) if mood == 0 else Color(0.62, 0.70, 1.0)

## poussière de diamant : de fins cristaux flottent dans l'air froid et s'allument du côté du soleil
static func poussiere(m, k: int) -> void:
	var n: MultiMeshInstance3D = m.get_node_or_null("poussiere")
	if n == null:
		n = MultiMeshInstance3D.new(); n.name = "poussiere"; var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.mesh = QuadMesh.new(); mm.instance_count = 3000
		var r := RandomNumberGenerator.new(); r.seed = 3
		for i in 3000: mm.set_instance_transform(i, Transform3D(Basis(), Vector3(r.randf(), r.randf(), r.randf())))
		n.multimesh = mm; var sm := ShaderMaterial.new(); sm.shader = load("res://shaders/poussiere.gdshader"); n.material_override = sm; n.custom_aabb = AABB(Vector3.ONE * -1e5, Vector3.ONE * 2e5); n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; m.add_child(n)
	n.visible = k > 0; n.multimesh.visible_instance_count = [0, 300, 500, 1200][k]
