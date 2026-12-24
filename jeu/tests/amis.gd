extends SceneTree
# le jeu entier avec un ami joué par un robot, relié par de vrais paquets : menus, code, retrouvailles, figures, cartes, séparation. Avec un écran et --image=chemin : prend trois images.
var mal := 0
func ok(c: bool, t: String) -> void: print("AMIS %s  %s" % ["ok    " if c else "DÉFAUT", t]); mal += int(not c)
func _initialize() -> void:
	Relais.coupe = true
	var img := ""; for a in OS.get_cmdline_user_args(): if a.begins_with("--image="): img = a.substr(8)
	var m = load("res://main.tscn").instantiate(); root.add_child(m); await process_frame; await process_frame
	var b := Reseau.new(); b.fiche = [3, 2, 1, 1, 5]; b.nom = "Léa"; root.add_child(b)
	m.menu.opts.nom = "Zoé"; m._menu("amis"); ok(m.menu.page == "amis" and m.menu._box.get_child_count() > 5, "page ouverte")
	if img != "": await photo(img + "_seul.png")
	m._se_presenter()
	if Relais.adresse() != "":
		m._menu("inviter"); for i in 400: m._ensemble(0.004); OS.delay_msec(4)
		ok(m.reseau.etat == "invite" and m.reseau.relaye(), "salle ouverte : " + m.reseau.code); m.menu.open("amis"); b.rejoindre(m.reseau.code)
	else: m.reseau.inviter(true); m.reseau.code = "S222-62JE"; await process_frame; m.menu.open("amis"); b.rejoindre_adresse("127.0.0.1", m.reseau._port)
	for i in 200: b.update(0.016); m._ensemble(0.016); OS.delay_msec(12 if Relais.adresse().begins_with("wss") else 1)
	ok(m.reseau.amis.size() == 1 and b.amis.has(1) and b.amis[1].nom == "Zoé", "réunis, noms échangés")
	var u: Array = m.menu._box.get_children().filter(func(c): return c is Button and c.text.begins_with("Retrouver")); ok(u.size() == 1, "bouton « Retrouver Léa »")
	if img != "": await photo(img + "_invite.png")
	# Léa descend plus bas, on la retrouve
	var s: Skier = Skier.new(m.core, m.mask, m.forest); s.station = m.station; s.solids = m.solids; s.parc = m.parc; var c := SkierBody.new(); root.add_child(c); c.visible = false
	s.place(377, 807, -1.75); s.vel = Vector3(sin(-1.75), 0, cos(-1.75)) * 9.0
	var pas := func(n: int, avec: bool):
		for i in n:
			for j in 2: s.step(1.0 / 120.0, {"steer": sin(i * 0.05) * 0.3, "tuck": 0.0, "brake": 0.5, "push": 0.0, "jump": false})
			c.global_transform = Transform3D(Basis(Vector3.UP, s.heading()), s.pos); m.body.global_transform = m.body.global_transform
			b.envoyer(1.0 / 60.0, c, s.vel); b.update(1.0 / 60.0)
			if avec: await process_frame
			else: m._ensemble(1.0 / 60.0)
			OS.delay_msec(1 if Relais.adresse() == "" else 16)
	await pas.call(60, false); if u.size() == 1: u[0].pressed.emit()
	ok(not m.menu.visible and m.skier.pos.distance_to(s.pos) < 45.0, "retrouvée : à %.0f m" % m.skier.pos.distance_to(s.pos))
	await pas.call(50, true); ok(m.reseau.amis.values()[0].pos.distance_to(s.pos) < 8.0 and m.reseau.amis.values()[0].corps.visible, "elle se voit descendre")
	ok(m.mini_map.amis.size() == 1, "sur la petite carte"); m._toggle_map(true); await process_frame; ok(m.map_view.amis.size() == 1, "sur le grand plan"); m._toggle_map(false)
	var recu := []; b.annonce.connect(func(t): recu.append(t)); m.reseau.nouvelle("Backflip"); b.nouvelle("Cork 720"); m._find_t = 0.0; await pas.call(12 if Relais.adresse() == "" else 30, false)
	ok(recu == ["Zoé : Backflip"] and (m.hud_found.text == "Léa : Cork 720" or "Léa : Cork 720" in m._dits), "figures annoncées des deux côtés : %s" % [recu])
	if img != "":
		m.skier.place(s.pos.x - sin(s.yaw) * 2.0 + cos(s.yaw) * 2.6, s.pos.z - cos(s.yaw) * 2.0 - sin(s.yaw) * 2.6, s.yaw); m._snap_view(); m._update_camera(1.0, true); await pas.call(2, true); await photo(img + "_jeu.png")
	m._menu("separer"); for i in 30: b.update(0.016); OS.delay_msec(1 if Relais.adresse() == "" else 20)
	ok(b.etat == "seul" and m.reseau.amis.is_empty(), "partie quittée"); await process_frame; ok(m.map_view.amis.is_empty(), "cartes nettoyées")
	print("AMIS bilan : %d défauts" % mal); quit()
func photo(p: String) -> void:
	for i in 3: await process_frame
	await RenderingServer.frame_post_draw; root.get_texture().get_image().save_png(p)
