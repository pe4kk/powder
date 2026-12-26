extends SceneTree
# Lancer : . tests/env.sh; DISPLAY par xvfb-run -a -s "-screen 0 1280x720x24" godot --path . --rendering-driver vulkan --windowed --resolution 1280x720 --fixed-fps 30 -s tests/skieur_atelier.gd -- arguments
# skieur_atelier.gd sortie "nom:pose:cam[:tenue[:neige[:casque[:leger[:sac]]]]];…" [ambiance] : skieur seul, lumière du jeu (Haute), sol blanc
const POSES := {"droit": [0.35, 0.0, 0.0], "virage": [0.55, 0.42, 0.0], "virageg": [0.55, -0.42, 0.0], "schuss": [0.6, 0.0, 1.0], "debout": [0.05, 0.0, 0.0], "bas": [1.0, 0.0, 0.0], "assis": [0.3, 0.0, 0.0], "saut": [0.3, 0.0, 0.0], "grab": [0.4, 0.0, 0.0], "pas": [0.35, 0.0, 0.0]}
func _initialize() -> void:
	var a := OS.get_cmdline_user_args(); var mood := int(a[2]) if a.size() > 2 else 0; await process_frame
	var sky_mat := ShaderMaterial.new(); sky_mat.shader = load("res://shaders/sky.gdshader"); var sky := Sky.new(); sky.sky_material = sky_mat; sky_mat.set_shader_parameter("high", true); var env := Environment.new(); env.background_mode = Environment.BG_SKY; env.sky = sky; env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY; env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY; env.tonemap_mode = Environment.TONE_MAPPER_FILMIC; env.adjustment_enabled = true; env.glow_enabled = true
	var sun := DirectionalLight3D.new(); sun.shadow_enabled = true; sun.directional_shadow_max_distance = 30.0; sun.shadow_normal_bias = 1.0; sun.shadow_bias = 0.03; root.add_child(sun); var we := WorldEnvironment.new(); we.environment = env; root.add_child(we)
	Mood.apply(mood, env, sky_mat, sun, [], sky_mat); var o: Dictionary = Mood.M[mood]; env.tonemap_exposure = o.expo * 0.83; env.adjustment_contrast = 1.12; env.adjustment_saturation = o.sat * 0.99; env.tonemap_white = 7.0; env.glow_intensity = 0.38; env.glow_hdr_threshold = 1.25; Mood.vraie(mood, env, sky_mat, sun); RenderingServer.global_shader_parameter_set("g_beau", 1.0)
	var az := float(a[3]) if a.size() > 3 else 215.0      # d'où vient le soleil par rapport au skieur (degrés, 0 devant)
	var el := asin(sun.global_basis.z.y); var dir := Vector3(sin(deg_to_rad(az)) * cos(el), sin(el), cos(deg_to_rad(az)) * cos(el)); sun.look_at_from_position(Vector3.ZERO, -dir); RenderingServer.global_shader_parameter_set("g_sun", dir)
	var g := MeshInstance3D.new(); var pm := PlaneMesh.new(); pm.size = Vector2(80, 80); g.mesh = pm; var gm := StandardMaterial3D.new(); gm.albedo_color = Color(0.93, 0.95, 0.98); gm.roughness = 0.9; g.material_override = gm; root.add_child(g)
	var cam := Camera3D.new(); root.add_child(cam); cam.current = true; cam.far = 300; cam.near = 0.05; root.msaa_3d = Viewport.MSAA_4X
	for v in a[1].split(";", false):
		var q: PackedStringArray = v.split(":"); var p: Array = POSES[q[1]]; var b := SkierBody.new(); root.add_child(b); b.wear(int(q[3]) if q.size() > 3 and q[3] != "" else 0); b.weather(float(q[4]) if q.size() > 4 and q[4] != "" else 0.0, 0.6); if q.size() > 5 and q[5] != "": b.casque(int(q[5]))
		if q.size() > 6 and q[6] == "1": b.tissu(false); RenderingServer.global_shader_parameter_set("g_beau", 0.0)
		if q.size() > 7: b.set_bag(q[7] == "1")
		b.lueur(Mood._v3(sun.light_color) * sun.light_energy); b.vite = 12.0; b.viv.k = 1.0; b.air = Vector3(0, 0, -1); if q[1] == "assis": b.tr_sit = 1.0
		if q[1] == "grab": b.tr_grab = 1.0
		b.pose(p[0], p[1], p[2], 0.0, 0.0, 0.0, 0.0, 1, 0.0, 1.0 if q[1] in ["saut", "grab"] else 0.0); b.global_position = Vector3(0, 0.6 if q[1] in ["saut", "grab"] else -0.02 , 0)
		var C: Dictionary = {"jeu": [Vector3(0, 2.7, -5.2), Vector3(0, 0.9, 1.0), 62.0], "dos": [Vector3(0.5, 1.9, -3.4), Vector3(0, 0.72, 0), 40.0], "dosp": [Vector3(0.35, 1.9, -1.9), Vector3(0, 1.1, 0), 40.0], "cote": [Vector3(3.2, 0.95, 0.0), Vector3(0, 0.72, 0), 38.0], "face": [Vector3(-1.2, 1.2, 3.0), Vector3(0, 0.75, 0), 38.0], "tete": [Vector3(-0.6, 1.55, 1.5), Vector3(0, 1.32, 0.15), 32.0], "nuque": [Vector3(0.5, 1.95, -1.25), Vector3(0, 1.40, 0.1), 32.0], "nuqued": [Vector3(-1.2, 1.7, -0.5), Vector3(0, 1.40, 0.1), 32.0], "pieds": [Vector3(0.9, 0.75, -1.5), Vector3(0, 0.18, 0.0), 40.0], "piedsf": [Vector3(1.2, 0.6, 1.0), Vector3(0.1, 0.16, 0.1), 36.0], "mains": [Vector3(0.95, 1.35, 1.0), Vector3(0.30, 1.0, 0.45), 26.0], "sang": [Vector3(0.9, 1.2, 1.3), Vector3(0.05, 1.05, 0.1), 32.0], "ski": [Vector3(0.6, 0.8, -1.9), Vector3(0.1, 0.05, -0.4), 34.0]}
		var k: Array = C[q[2]]; cam.fov = k[2]; cam.look_at_from_position(k[0], k[1]); RenderingServer.global_shader_parameter_set("g_eye", cam.position)
		for i in 4: await process_frame
		await RenderingServer.frame_post_draw; root.get_texture().get_image().save_png("%s_%s.png" % [a[0], q[0]]); b.queue_free(); RenderingServer.global_shader_parameter_set("g_beau", 1.0); if q.size() > 6 and q[6] == "1": b.tissu(true)
		await process_frame
	quit()
