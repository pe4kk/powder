extends SceneTree
# essayage.gd [préfixe] : page « Tenue et matériel » ouverte de partout (accueil, sur la neige, en l'air, par terre, en forêt, sur un télésiège, la nuit) : le skieur montré est debout, dégagé, habillé comme choisi ; le nôtre n'a pas bougé. Avec un préfixe et un écran : images
var m; var bad := 0; var pre := ""
func ok(b: bool, t: String) -> void: bad += int(not b); print("ESSAI ", "ok      " if b else "DÉFAUT  ", t)
func att(n: int) -> void: for i in n: await process_frame
func img(n: String) -> void:
	if pre == "": return
	root.disable_3d = false; await att(3); await RenderingServer.frame_post_draw; root.get_texture().get_image().save_jpg("%s_%s.jpg" % [pre, n], 0.93); root.disable_3d = true
func ligne(t: String) -> void: m.menu.boutons().filter(func(b): return b.text == t)[0].grab_focus(); await att(70)
func page(n: String, depuis: String, vues := ["Tenue"]) -> void:
	var s: Skier = m.skier; var c: Transform3D = m.camera.transform; var vu: bool = m.body.visible
	if depuis == "pause": m._open_pause()
	else: m._menu("home")
	await att(3); if depuis == "home": c = m.camera.transform
	var p := s.pos; var v := s.vel; m._menu("options"); await att(2); m._menu("skieur"); await att(4); var e: Essayage = m.essai; var a := e.acteur
	ok(e.on() and a.visible and not m.body.visible, n + " : le skieur est montré, le nôtre caché")
	var q := e.pied(); ok(e._libre(Vector2(q.x, q.z), q.y, 1.0) and absf(q.y - m.core.height(q.x, q.z)) < 0.1 and a.global_basis.y.y > 0.8, "%s : debout sur la neige, dégagé, à %.0f m (pente %.0f°)" % [n, Vector2(q.x - p.x, q.z - p.z).length(), rad_to_deg(acos(e._n.y))])
	var ec: Vector2 = m.camera.unproject_position(q + Vector3(0, 1.0, 0)) / m.camera.get_viewport().get_visible_rect().size; ok(ec.x > 0.6 and ec.x < 0.82 and ec.y > 0.2 and ec.y < 0.8, "%s : à droite de la liste (%.2f, %.2f)" % [n, ec.x, ec.y])
	for i in vues.size(): await ligne(vues[i]); await img("%s_%d" % [n, i])
	var w: int = m.menu.opts.get("wear", 0); m.menu.boutons()[0].grab_focus(); await att(1)
	for on in [true, false]: var k := InputEventKey.new(); k.keycode = KEY_RIGHT; k.physical_keycode = KEY_RIGHT; k.pressed = on; Input.parse_input_event(k); await process_frame
	await att(2); ok(int(m.menu.opts.wear) != w and a.worn == int(m.menu.opts.wear) and m.body.worn == a.worn, "%s : → change la tenue des deux (%d puis %d)" % [n, w, a.worn])
	m._menu("back"); await att(2); ok(m.menu.page == "options" and not e.on() and m.body.visible == vu and not a.visible, n + " : retour aux réglages, le nôtre revient")
	ok(s.pos.is_equal_approx(p) and s.vel.is_equal_approx(v), n + " : notre skieur n'a pas bougé"); ok(depuis == "home" or m.camera.position.distance_to(c.origin) < 1.5, "%s : la caméra est revenue (%.2f m)" % [n, m.camera.position.distance_to(c.origin)])
	m._menu("back"); await att(1); m._menu("resume"); await att(2)
func _initialize() -> void:
	Relais.coupe = true; var u := OS.get_cmdline_user_args(); if not u.is_empty() and not u[0].begins_with("-"): pre = u[0]
	m = load("res://main.tscn").instantiate(); root.add_child(m); await process_frame; root.disable_3d = pre != "" or DisplayServer.get_name() == "headless"; await att(5); var s: Skier = m.skier
	var seul: String = m.args.get("seul", ""); var fait := func(n: String) -> bool: return seul == "" or n in seul.split(",")
	if fait.call("accueil"): await page("accueil", "home", ["Tenue", "Casque", "Masque", "Skis", "Sac à dos"])
	m.menu.close(); m._restart(true); await att(60)
	if fait.call("piste"): await page("piste", "pause")
	if fait.call("saut"): m._restart(true); await att(10); s.pos.y += 9.0; s.grounded = false; s.vel = Vector3(6, 2, 6); await att(3); await page("saut", "pause")
	if fait.call("chute"): m._restart(true); await att(40); s._crash("essai", Vector3(5, 0, 5)); await att(12); await page("chute", "pause")
	if fait.call("foret"): m._depart(Vector3(-397, 0, 440), 3.14); await att(20); await page("foret", "pause")
	if fait.call("raide"): m._depart(Vector3(2640, 0, 3330), 3.6); await att(20); await page("raide", "pause")
	if fait.call("siege"): m._restart(true); await att(5); var h: float = m.core.height(s.pos.x, s.pos.z) + 40.0; s.pos.y = h; s.grounded = false; s.vel = Vector3.ZERO; await att(1); await page("siege", "pause")
	if fait.call("nuit"): m.menu.opts.mood = 6; m._apply_options(); m._restart(true); await att(20); await page("nuit", "pause", ["Tenue", "Casque"])
	print("ESSAI bilan : %d défauts" % bad); quit()
