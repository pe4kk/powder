extends SceneTree
# menu.gd [préfixe] : vraies touches et vraie souris dans les menus : chaque ligne atteinte, une seule choisie à la fois, ← et → changent la valeur dans les deux sens, clic sur la flèche gauche ; avec un préfixe, images
var m; var bad := 0
func ok(b: bool, t: String) -> void: bad += int(not b); print("MENU ", "ok      " if b else "DÉFAUT  ", t)
func key(k: int) -> void:
	for on in [true, false]:
		var e := InputEventKey.new(); e.keycode = k; e.physical_keycode = k; e.pressed = on; Input.parse_input_event(e); await process_frame
	await process_frame
func souris(p: Vector2, clic := false) -> void:
	var e := InputEventMouseMotion.new(); e.position = p; e.global_position = p; root.push_input(e, true); await process_frame
	if clic: for on in [true, false]: var c := InputEventMouseButton.new(); c.button_index = MOUSE_BUTTON_LEFT; c.position = p; c.global_position = p; c.pressed = on; root.push_input(c, true); await process_frame
	await process_frame
func ici() -> Control: return root.gui_get_focus_owner()
func img(n: String) -> void:
	var a := OS.get_cmdline_user_args(); if a.is_empty() or a[0].begins_with("-"): return
	root.disable_3d = false; for i in 3: await process_frame
	await RenderingServer.frame_post_draw; root.get_texture().get_image().save_png("%s_%s.png" % [a[0], n]); root.disable_3d = true
func _initialize() -> void:
	m = load("res://main.tscn").instantiate(); root.add_child(m); await process_frame; root.disable_3d = true
	for i in 5: await process_frame
	for p in ["home", "pause", "options", "carnet", "figures", "amis"]:
		m._menu("home"); await process_frame
		if p == "pause": m._menu("resume"); await process_frame; await key(KEY_ESCAPE)
		elif p != "home": m._menu(p)
		for i in 3: await process_frame
		var l: Array = m.menu.boutons(); var vus := {}
		for i in l.size() + 4: if ici() != null: vus[ici()] = true; await key(KEY_DOWN)
		ok(l.all(func(b): return vus.has(b)), "%s : %d lignes sur %d atteintes avec ↓" % [p, l.filter(func(b): return vus.has(b)).size(), l.size()])
		var ec: Rect2 = root.get_visible_rect(); ok(l.all(func(b): return ec.encloses(b.get_global_rect())), p + " : tout tient dans l'écran")
	m._menu("home"); m._menu("options"); for i in 3: await process_frame
	ok(ici().text.begins_with("Qualité"), "réglages : on commence sur « %s »" % ici().text)
	var q: int = m.menu.opts.quality; await key(KEY_LEFT); var q1: int = m.menu.opts.quality; await key(KEY_RIGHT); ok(q1 != q and m.menu.opts.quality == q, "← puis → : %d, %d, %d" % [q, q1, m.menu.opts.quality])
	var vol: Button = m.menu.boutons().filter(func(b): return b.text == "Volume")[0]; await souris(vol.get_global_rect().get_center()); ok(ici() == vol, "la souris choisit la ligne")
	var v0: float = m.menu.opts.volume; var r := vol.get_global_rect(); var large: float = m.menu.bold.get_string_size("%d %%" % roundi(v0 * 100.0), HORIZONTAL_ALIGNMENT_LEFT, -1, 38).x
	await souris(Vector2(r.end.x - 44.0 - large - 26.0, r.get_center().y), true); var v1: float = m.menu.opts.volume; await souris(Vector2(r.end.x - 18.0, r.get_center().y), true); ok(v1 < v0 and is_equal_approx(m.menu.opts.volume, v0), "clic sur les flèches : %.1f, %.1f, %.1f" % [v0, v1, m.menu.opts.volume])
	await img("volume"); m._menu("home"); m._menu("resume"); m._restart(true); m._hint_t = 0.0; m._first_run = false
	for i in 50: await process_frame
	m._figure("Cork 720 Mute"); for i in 6: await process_frame
	ok(m.hud_fig.visible and m.hud_piste.visible and m.hud_piste.text != "", "figure affichée, piste annoncée : « %s »" % m.hud_piste.text); await img("jeu")
	for i in 400: await process_frame
	ok(not m.hud_fig.visible and m.hud_speed.visible, "la figure s'efface, la vitesse reste")
	print("MENU bilan : %d défauts" % bad); quit()
