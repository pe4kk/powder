extends SceneTree
# vues_roches.gd sortie "nom:R,numéro,angle au soleil°,recul,hauteur,ambiance;nom:P,x,z,recul,hauteur,ambiance[,côté];nom:C,x,z,hauteur,vers x,vers z,vers hauteur,ambiance" [--qualite=n] : rochers et parois, caméra posée
# R : rocher (angle 0 : face au soleil, 180 : à l'ombre ; recul en rayons) ; P : paroi vue de face, recul en mètres ; C : caméra libre, hauteurs au-dessus de ce qu'on voit. À lancer par vues.sh : SCRIPT=vues_roches tests/vues.sh …
func _initialize() -> void:
	var a := OS.get_cmdline_user_args(); var m = load("res://main.tscn").instantiate(); root.add_child(m); await process_frame
	m.menu.opts.quality = int(m.args.get("qualite", "3")) - 1; m._apply_options(); m.menu.close(); m._first_run = false; m.rocks.finish(); m.solids.finish()
	for l in m.get_children(): if l is CanvasLayer and l != m.aisance.get("_toile"): l.visible = false
	for i in 10: await process_frame
	var vp: Viewport = m.aisance.vue(); var R: Rocks = m.rocks; var cam: Camera3D = m.camera
	for v in a[1].split(";", false):
		var nom := v.get_slice(":", 0); var o := v.get_slice(":", 1).split(","); var e: Vector3; var t: Vector3; var am := 0
		if o[0] == "R":
			var i := int(o[1]); var r: float = R._raw[i * 6 + 2]; am = int(o[5]); _ambiance(m, am); var d := Vector2(m.sun.global_basis.z.x, m.sun.global_basis.z.z).normalized().rotated(deg_to_rad(float(o[2]))) * r * float(o[3])
			var y: float = m.core.height(R.xs[i], R.zs[i]); t = Vector3(R.xs[i], y + r * 0.55, R.zs[i]); e = Vector3(t.x + d.x, 0, t.z + d.y); e.y = maxf(_sol(m, e.x, e.z) + float(o[4]), t.y - r * 0.2); print("AB rayon ", r)
		elif o[0] == "P":
			am = int(o[5]); _ambiance(m, am); var x := float(o[1]); var z := float(o[2]); var n: Vector3 = m.core.normal(x, z, 14.0); var d := Vector2(n.x, n.z).normalized().rotated(deg_to_rad(float(o[6]) if o.size() > 6 else 0.0)) * float(o[3])
			t = Vector3(x, _sol(m, x, z), z); e = Vector3(x + d.x, 0, z + d.y); e.y = maxf(_sol(m, e.x, e.z) + 1.7, t.y + float(o[4]))
		else:
			am = int(o[7]); _ambiance(m, am); e = Vector3(float(o[1]), 0, float(o[2])); e.y = _sol(m, e.x, e.z) + float(o[3]); t = Vector3(float(o[4]), 0, float(o[5])); t.y = _sol(m, t.x, t.z) + float(o[6])
		m._depart(Vector3(e.x, 0, e.z), atan2(t.x - e.x, t.z - e.z)); m._snap_view(); m.aisance.coupe(true)
		for i in 4: await process_frame
		m.set_process(false); m.set_physics_process(false); m.body.visible = false; cam.fov = 58.0; cam.look_at_from_position(e, t); m.aisance.coupe(false)
		var e0 := vp.scaling_3d_scale; vp.scaling_3d_scale = 0.25
		for i in 14: m.terrain.update(e); R.suit(e); RenderingServer.global_shader_parameter_set("g_eye", e); m.forest.set("_ou", Vector2(1e9, 0)); await process_frame
		vp.scaling_3d_scale = e0; for i in 3: await process_frame
		await RenderingServer.frame_post_draw; root.get_texture().get_image().save_jpg("%s_%s.jpg" % [a[0], nom], 0.94); print("AB ", nom, " œil ", e.round(), " vers ", t.round()); m.set_process(true); m.set_physics_process(true)
	quit()
func _ambiance(m, i: int) -> void: m.menu.opts.mood = i; m._apply_options()
func _sol(m, x: float, z: float) -> float: return maxf(m.core.height(x, z), m.solids.cliff(x, z))
