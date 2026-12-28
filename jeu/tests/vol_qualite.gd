extends SceneTree
# vol_qualite.gd : après un changement de qualité en pleine descente, le sol affiché est-il encore celui sur lequel on glisse ? Une sonde regarde le sol d'en haut et mesure sa hauteur sous les skis.
#   . tests/env.sh; ecran [--rendering-method mobile] --resolution 480x270 --fixed-fps 30 -s tests/vol_qualite.gd -- [--suite=2,1,0,-1,3,2] [--x= --z= --cap=] [--image=/tmp/x]
var m; var a := {}
func _initialize() -> void:
	for t in OS.get_cmdline_user_args(): var kv := t.trim_prefix("--").split("=", true, 1); a[kv[0]] = kv[1] if kv.size() > 1 else "1"
	Relais.coupe = true; m = load("res://main.tscn").instantiate(); root.add_child(m); await process_frame; m.menu.opts.jour = 0; m.menu.opts.mood = int(a.get("mood", 0)); m.menu.hide()
	var s: Skier = m.skier; var mal := 0; var i := 0
	for q in str(a.get("suite", "2,1,0,-1,3,2")).split(","):
		if i == 0: m.menu.opts.quality = int(q); m._apply_options(); s.place(float(a.get("x", 690)), float(a.get("z", 390)), float(a.get("cap", -1.0))); s.vel = s.forward() * 9.0 if s.has_method("forward") else Vector3(sin(float(a.get("cap", -1.0))), 0, cos(float(a.get("cap", -1.0)))) * 9.0
		else: m.menu.opts.quality = int(q); m._apply_options()
		for k in 30: await process_frame
		var tr: Vector4 = m.terrain.trou; var v = m.vive; var p := s.pos; var mi: MeshInstance3D = v._mi; var pir: Vector4 = m.terrain.rings[0][5][0].get_instance_shader_parameter("inner_info")
		var ecart: float = p.y - m.core.height(p.x, p.z)
		print("VOL q=%s actif=%s carré visible=%s calque=%d trou=%s bloc=%s milieu=%s matière=%s écart physique=%.2f profondeur=%.2f vitesse=%.0f" % [q, v.actif, mi.is_visible_in_tree(), mi.layers, tr, pir, m.terrain.vive.get_shader_parameter("milieu"), mi.material_override == m.terrain.vive, ecart, m._profond(), s.speed() * 3.6])
		for sol in [m.terrain.material, m.terrain.vive] + m.terrain.mats: if sol.shader.get_shader_uniform_list().is_empty(): mal += 1; print("VOL DÉFAUT q=%s : une matière du sol ne compile pas" % q)
		if v.actif != mi.is_visible_in_tree() or v.actif != (tr.z > 0.0) or tr != pir or absf(ecart) > 0.3 and s.grounded: mal += 1; print("VOL DÉFAUT q=%s : carré et sol pas d'accord" % q)
		if a.has("image"): await RenderingServer.frame_post_draw; root.get_texture().get_image().save_jpg("%s_%d_q%s.jpg" % [a.image, i, q], 0.9)
		i += 1
	print("VOL bilan : %d défauts" % mal); quit()
