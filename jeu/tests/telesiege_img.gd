extends SceneTree
# telesiege_img.gd -- sortie ligne [vues] : images d'une montée en télésiège (à lancer avec un écran). Vues : jeu, large, yeux, face, trois (de trois quarts devant), profil, haut (arrivée), sortie, quai (attente), quai_loin
const DT := 1.0 / 120.0
func _initialize() -> void:
	var a := OS.get_cmdline_user_args(); var only := a[2].split(",") if a.size() > 2 else PackedStringArray()
	var m = load("res://main.tscn").instantiate(); root.add_child(m); await process_frame
	m.set_process(false); m.menu.close(); var s: Skier = m.skier; var st: Station = m.station; var L := []
	for l in st.lines: if l.has("places") and l.mms.size() == 5 and not l.tram: L.append(l)
	var l: Dictionary = L[int(a[1])]; var hide := func(on: bool) -> void: for c in m.get_children(): if c is CanvasLayer: c.visible = on
	var c := Vector2(l.path[0].x, l.path[0].z); var d: Vector3 = st.cable(l, 1.0) - st.cable(l, 0.1); var f := Vector2(d.x, d.z).normalized(); var h: float = l.path[0].y - 5.0 + 1.70
	for v in ["quai", "quai_loin", "assoit", "jeu", "large", "yeux", "face", "trois", "profil", "haut", "sortie"]:
		if not only.is_empty() and not only.has(v): continue
		var p := c + f * (-1.0 if v.begins_with("quai") else 1.0); s.place(p.x, p.y, atan2(f.x, f.y)); s.pos.y = h; m.cam_mode = {"yeux": 2, "large": 1}.get(v, 0); m._snap_view(); hide.call(v in ["jeu", "yeux", "haut", "sortie", "quai"])
		var t := 0.0; var up := 0.0; var end := {"quai": 1.0, "quai_loin": 1.0, "assoit": 0.22, "haut": -1.2, "sortie": 1.1}.get(v, 9.0) as float; var out := 0.0; var i := 0
		if v in ["haut", "sortie"]:                                   # on saute la montée : le siège est déjà près du sommet
			for k in 2400: st._t += DT; s.step(DT, {"steer": 0.0, "tuck": 0.0, "brake": 0.0, "push": 0.0, "jump": false, "flip": 0.0}); if not s.assis.is_empty(): break
			var hop: float = l.half - 40.0 - s.assis.s; s.assis.s += hop; s.assis.de += hop; st._t += hop / l.speed; st._t -= 0.0
		while i < 3000:
			i += 1
			for q in 2: st._t += DT; s.step(DT, {"steer": 0.0, "tuck": 0.0, "brake": 0.0, "push": 0.0, "jump": false, "flip": 0.0}); s.events.clear()
			m._sync_view(1.0); m._update_body(1.0 / 60.0); m._update_camera(1.0 / 60.0, false); m._update_snow_fx(); t += 1.0 / 60.0
			if not s.assis.is_empty(): up += 1.0 / 60.0
			elif up > 0.0: out += 1.0 / 60.0
			if v.begins_with("quai") and t > end or v == "haut" and up > 0.0 and s.assis.s > l.half - 6.0 or v == "sortie" and out > end or not v in ["haut", "sortie"] and not v.begins_with("quai") and up > end: break
		if v in ["face", "trois", "profil", "assoit"]:
			var y := s.yaw; var fw := Vector3(sin(y), 0, cos(y)); var rt := Vector3(-fw.z, 0, fw.x); var o: Vector3 = {"face": Vector3(4.2, 0.3, 1.0), "trois": Vector3(3.0, 2.6, 1.2), "profil": Vector3(0.4, 4.0, 0.7), "assoit": Vector3(2.4, 3.4, 1.0)}[v]
			m.camera.fov = 42.0; m.camera.position = m.v_pos + fw * o.x + rt * o.y + Vector3(0, o.z, 0); m.camera.look_at(m.v_pos + Vector3(0, 0.75, 0) - fw * 0.3)
		if v == "quai_loin": m.camera.fov = 55.0; m.camera.position = Vector3(c.x, h, c.y) + Vector3(-f.y, 0, f.x) * 12.0 + Vector3(f.x, 0, f.y) * 9.0 + Vector3(0, 3.0, 0); m.camera.look_at(Vector3(c.x, h, c.y))
		for k in 12: st.update(0.0, m.camera.position); m.terrain.update(m.camera.position); m._update_hud(0.016); await process_frame
		await RenderingServer.frame_post_draw; await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("%s_%s.png" % [a[0], v]); print("IMAGE %s, assis %s, siège %s, place %s, haut. %.1f" % [v, not s.assis.is_empty(), s.assis.get("i", -1), s.assis.get("x", 0.0), s.pos.y - m.core.height(s.pos.x, s.pos.z)])
	quit()
