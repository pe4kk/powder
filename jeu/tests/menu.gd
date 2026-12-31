extends SceneTree
# menu.gd [préfixe] : vraies touches et vraie souris dans les menus : chaque ligne atteinte, une seule choisie à la fois, ← et → changent la valeur dans les deux sens, clic sur la flèche gauche ; avec un préfixe, images ; --anglais : en anglais
var m; var bad := 0
func ok(b: bool, t: String) -> void: bad += int(not b); print("MENU ", "ok      " if b else "DÉFAUT  ", t)
func key(k: int) -> void:
	for on in [true, false]:
		var e := InputEventKey.new(); e.keycode = k; e.physical_keycode = k; e.pressed = on; Input.parse_input_event(e); await process_frame
	await process_frame
func souris(p: Vector2, clic := false) -> void:
	if DisplayServer.get_name() != "headless":      # vrai écran : le vrai pointeur, seul à dire ce qui est survolé
		Input.warp_mouse(root.get_final_transform() * p); for i in 5: await process_frame
		if clic: for on in [true, false]: var c := InputEventMouseButton.new(); c.button_index = MOUSE_BUTTON_LEFT; c.position = p; c.global_position = p; c.pressed = on; Input.parse_input_event(c); await process_frame; await process_frame
		return
	var e := InputEventMouseMotion.new(); e.position = p; e.global_position = p; root.push_input(e, true); await process_frame
	if clic: for on in [true, false]: var c := InputEventMouseButton.new(); c.button_index = MOUSE_BUTTON_LEFT; c.position = p; c.global_position = p; c.pressed = on; root.push_input(c, true); await process_frame
	await process_frame
func ici() -> Control: return root.gui_get_focus_owner()
func img(n: String) -> void:
	var a := OS.get_cmdline_user_args(); if a.is_empty() or a[0].begins_with("-"): return
	root.disable_3d = false; for i in 3: await process_frame
	await RenderingServer.frame_post_draw; root.get_texture().get_image().save_png("%s_%s.png" % [a[0], n]); root.disable_3d = true
## Tab, Maj+Tab, boutons du haut de la manette, ← → sur l'onglet, clic ; puis la liste des figures
func onglets() -> void:
	m._menu("home"); await process_frame; m._menu("options"); for i in 3: await process_frame
	var vu := []; for i in 5: vu.append(m.menu.page); await key(KEY_TAB); await process_frame
	ok(vu == ["options", "montagne", "skieur", "conduite", "touches"] and m.menu.page == "options", "Tab parcourt les cinq onglets : %s" % [vu])
	for on in [true, false]: var e := InputEventKey.new(); e.keycode = KEY_TAB; e.shift_pressed = true; e.pressed = on; Input.parse_input_event(e); await process_frame
	await process_frame; ok(m.menu.page == "touches", "Maj+Tab : onglet précédent"); await process_frame; ok(ici() == m.menu._tab, "onglet sans ligne : l'onglet est choisi")
	for on in [true, false]: var e := InputEventJoypadButton.new(); e.button_index = JOY_BUTTON_RIGHT_SHOULDER; e.pressed = on; Input.parse_input_event(e); await process_frame
	await process_frame; await process_frame; ok(m.menu.page == "options" and ici() == m.menu.boutons()[0], "manette, RB : onglet suivant, sur sa première ligne")
	await key(KEY_UP); ok(ici() == m.menu._tab, "↑ depuis la première ligne : l'onglet"); await key(KEY_RIGHT); await process_frame; ok(m.menu.page == "montagne" and ici() == m.menu._tab, "→ sur l'onglet : le suivant, sans quitter les onglets")
	await key(KEY_DOWN); ok(ici() == m.menu.boutons()[0] and m.menu._note.text != "", "↓ : première ligne, expliquée en bas")
	await souris(m.menu._tete.get_child(3).get_global_rect().get_center(), true); await process_frame; ok(m.menu.page == "conduite", "clic sur un onglet : " + m.menu.page)
	for p in ["options", "montagne", "skieur", "conduite"]: m._menu(p); await process_frame; ok(m.menu.boutons().all(func(b): return b.get_meta("note", "") != "" or p == "skieur"), p + " : chaque réglage est expliqué")
	await key(KEY_ESCAPE); await process_frame; ok(m.menu.page == "home" and ici().text == "Réglages", "Échap : retour à l'accueil, sur « Réglages »")
	m._menu("options"); await process_frame; m._menu("image"); await process_frame; await key(KEY_ESCAPE); await process_frame; ok(m.menu.page == "options" and ici().text == "Choix détaillés", "Échap dans les choix détaillés : retour sur leur ligne")
	for p in ["figures", "exploits"]:
		m._menu(p); for i in 3: await process_frame
		var f: Array = Figures.EXPLOIT_FAMILIES if p == "exploits" else Figures.FAMILIES
		for i in f.size():
			m.menu.boutons()[i].grab_focus(); await process_frame; await key(KEY_RIGHT); var sh: Control = m.menu._sheet; var n: int = m.menu._liste().filter(func(e): return e[1] == i).size(); var bon: bool = ici() == sh and m.menu._fam == i
			for k in n + 2: await key(KEY_DOWN); bon = bon and m.menu._hauts(m.menu._fsel) >= m.menu._defile - 1.0 and m.menu._hauts(m.menu._fsel + 1) - m.menu._defile <= sh.size.y + 1.0
			bon = bon and m.menu._fsel == n - 1; await key(KEY_LEFT); ok(bon and ici() == m.menu.boutons()[i], "%s, « %s » : %d lignes parcourues, toujours visibles, puis retour à la famille" % [p, f[i], n])
	m._menu("home"); await process_frame
func _initialize() -> void:
	Relais.coupe = true
	m = load("res://main.tscn").instantiate(); root.add_child(m); await process_frame; root.disable_3d = true
	if DisplayServer.get_name() == "headless": root.size = Vector2i(1920, 1080)      # le plus bas des écrans courants : sans cela la page a toute la place qu'elle veut (« Limite d'élan » était coupée, 0.2.6)
	for i in 5: await process_frame
	var vite: bool = Array(OS.get_cmdline_user_args()).any(func(x): return not x.begins_with("--"))      # avec images : seulement la souris et les vues, les listes sont vérifiées sans écran
	for p in [] if vite else ["home", "pause", "options", "image", "montagne", "skieur", "conduite", "touches", "carnet", "figures", "exploits", "amis"]:
		m._menu("home"); await process_frame
		if p == "pause": m._menu("resume"); await process_frame; await key(KEY_ESCAPE)
		elif p != "home": m._menu(p)
		for i in 3: await process_frame
		var l: Array = m.menu.boutons(); var vus := {}
		for i in l.size() + 4: if ici() != null: vus[ici()] = true; await key(KEY_DOWN)
		ok(l.all(func(b): return vus.has(b)), "%s : %d lignes sur %d atteintes avec ↓" % [p, l.filter(func(b): return vus.has(b)).size(), l.size()])
		var ec: Rect2 = root.get_visible_rect(); ok(l.all(func(b): return ec.encloses(b.get_global_rect())), p + " : tout tient dans l'écran")
		if is_instance_valid(m.menu._pied) and not GameMenu.onglets(p).is_empty():
			var bas: float = 0.0; for c in m.menu._box.get_children(): bas = maxf(bas, c.get_global_rect().end.y)
			ok(bas <= m.menu._pied.get_global_rect().position.y + 1.0 and ec.encloses(m.menu._pied.get_global_rect()), "%s : rien ne se recouvre en bas (%d, %d)" % [p, bas, m.menu._pied.get_global_rect().position.y])
			ok(m.menu._tete.get_global_rect().end.y < 200.0 and m.menu._tab != null, p + " : onglets en place")
	if not vite: await onglets()
	m._menu("home"); m._menu("options"); for i in 3: await process_frame
	ok(ici().text.begins_with("Qualité"), "réglages : on commence sur « %s »" % ici().text)
	var q: int = m.menu.opts.quality; await key(KEY_LEFT); var q1: int = m.menu.opts.quality; await key(KEY_RIGHT); ok(q1 != q and m.menu.opts.quality == q, "← puis → : %d, %d, %d" % [q, q1, m.menu.opts.quality])
	m._menu("conduite"); for i in 3: await process_frame
	var vol: Button = m.menu.boutons().filter(func(b): return b.text == "Volume")[0]; await souris(vol.get_global_rect().get_center()); ok(ici() == vol, "la souris choisit la ligne")
	var v0: float = m.menu.opts.volume; var r := vol.get_global_rect()
	await souris(Vector2(r.end.x - m.menu._large - 80.0, r.get_center().y), true); var v1: float = m.menu.opts.volume; await souris(Vector2(r.end.x - 18.0, r.get_center().y), true); ok(v1 < v0 and is_equal_approx(m.menu.opts.volume, v0), "clic sur les flèches : %.1f, %.1f, %.1f" % [v0, v1, m.menu.opts.volume])
	await img("volume"); m._menu("image"); for i in 3: await process_frame
	var g: int = clampi(int(m.menu.opts.quality) + 1, 0, 3); var suit := func() -> bool: return m._q.values().all(func(v): return v == g)
	ok(suit.call() and not m.menu.modifiee(), "image : tout suit la qualité générale (%d)" % g)
	for d in [] if vite else Aisance.DETAILS:
		var b: Button = m.menu.boutons().filter(func(x): return x.text == d[1])[0]; b.grab_focus(); var vu := {}; var note: bool = m.menu._note.text == d[4]
		for i in d[2].size(): await key(KEY_RIGHT); m.menu.applique(); vu[m._q[d[0]]] = true
		ok(vu.size() == d[2].size() and suit.call() and note, "« %s » : niveaux %s, puis de nouveau la qualité générale" % [d[1], vu.keys()])
	var omb: Button = m.menu.boutons().filter(func(x): return x.text == "Ombres")[0]; omb.grab_focus(); await key(KEY_LEFT); var qa: Dictionary = m._q.duplicate(); await key(KEY_LEFT); ok(m._q == qa and m.menu._att > 0.0, "réglage lourd : rien ne se charge pendant qu'on choisit"); m.menu.applique()
	var lu := Aisance.details(g, GameMenu.lire(GameMenu.OPTS)); ok(m._q.ombres == posmod(g - 2, 4) and m._q.sapins == g and lu == m._q and m.menu.modifiee(), "ombres seules changées, et enregistrées : %s" % [m._q]); await img("image")
	m.menu.boutons()[0].grab_focus(); await key(KEY_RIGHT); await key(KEY_LEFT); m.menu.applique(); ok(suit.call() and not m.menu.modifiee(), "changer la qualité générale remet tout d'accord")
	m._menu("home"); m._menu("resume"); m._restart(true); m._hint_t = 0.0; m._first_run = false
	for i in 50: await process_frame
	m._figure("Cork 720 Mute"); for i in 6: await process_frame
	ok(m.hud_fig.visible and m.hud_piste.visible and m.hud_piste.text != "", "figure affichée, piste annoncée : « %s »" % m.hud_piste.text); await img("jeu")
	for i in 20 if vite else 400: await process_frame
	if vite: m.hud_fig.visible = false
	ok(not m.hud_fig.visible and m.hud_speed.visible, "la figure s'efface, la vitesse reste")
	print("MENU bilan : %d défauts" % bad); quit()
