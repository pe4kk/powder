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
	# mode spectateur : la caméra la suit, notre skieur attend et retrouve son élan
	m.skier.vel = Vector3(3, 0, 4); var ici: Vector3 = m.skier.pos; m.menu.open("amis"); var rg: Array = m.menu.boutons().filter(func(q): return q.text.begins_with("Regarder")); ok(rg.size() == 1, "bouton « Regarder tes amis skier »"); if rg.size() == 1: rg[0].pressed.emit()
	ok(m.spect.on() and not m.menu.visible, "spectateur ouvert"); var loin := 0.0; var pres := 99.0; var hors := 0; var vite := 0.0; var cav := Vector3.INF; var secousse := 0.0
	for k in 60:
		await pas.call(1, true); var a: Reseau.Ami = m.reseau.amis.values()[0]; var d: float = m.camera.position.distance_to(a.pos); loin = maxf(loin, d); pres = minf(pres, d); var q: Vector3 = m.camera.global_transform.affine_inverse() * (a.pos + Vector3(0, 0.9, 0)); hors += int(q.z > -0.5 or absf(q.y / q.z) > 0.55 or absf(q.x / q.z) > 0.9); vite = maxf(vite, float(m.hud_speed.text))
		var rel: Vector3 = m.camera.position - a.pos; if cav != Vector3.INF and k > 5: secousse = maxf(secousse, rel.distance_to(cav)); cav = rel
	ok(loin < 9.0 and pres > 1.5 and hors == 0, "elle reste à l'écran, à %.1f - %.1f m ; saccade au plus %.2f m par image" % [pres, loin, secousse]); ok(vite > 5.0 and m.spect.nom.visible and m.spect.nom.text == "Léa", "son nom et sa vitesse affichés (%d km/h)" % vite)
	ok(m.skier.pos == ici and m.skier.speed() == 0.0, "notre skieur attend sans bouger"); ok(m.mini_map.center.distance_to(Vector2(m.reseau.amis.values()[0].pos.x, m.reseau.amis.values()[0].pos.z)) < 6.0, "la petite carte la suit")
	if img != "": await photo(img + "_regard.png")
	b.nouvelle("Triple Cork 1440"); await pas.call(20, true); ok(m.hud_fig.text == "Triple Cork 1440" and m._fig_n == 4, "sa figure s'affiche comme la nôtre")
	m.cam_mode = 2; await pas.call(10, true); ok(m.reseau.amis.values()[0].corps._fp and m.camera.position.distance_to(m.reseau.amis.values()[0].pos) < 2.2, "vue par ses yeux")
	if img != "": await photo(img + "_yeux.png")
	m.cam_mode = 0; m.spect.sort(); ok(not m.spect.on() and m.skier.vel == Vector3(3, 0, 4) and not m.reseau.amis.values()[0].corps._fp and not m.spect.nom.visible and m.camera.position.distance_to(m.skier.pos) < 9.0, "retour à notre skieur, élan rendu")
	m.menu.opts.nom = "Zoé 2"; m._apply_options(); await pas.call(8, true); ok(b.amis[1].nom == "Zoé 2", "pseudo changé en route, vu chez l'autre : " + b.amis[1].nom); m.menu.opts.nom = "Zoé"; m._apply_options(); await pas.call(8, true)
	ok(m.mini_map.amis.size() == 1, "sur la petite carte"); m._toggle_map(true); await process_frame; ok(m.map_view.amis.size() == 1, "sur le grand plan"); m._toggle_map(false)
	var recu := []; b.annonce.connect(func(t): recu.append(t)); m.reseau.nouvelle("Backflip"); b.nouvelle("Cork 720"); m._find_t = 0.0; await pas.call(12 if Relais.adresse() == "" else 30, false)
	ok(recu == ["Zoé : Backflip"] and (m.hud_found.text == "Léa : Cork 720" or "Léa : Cork 720" in m._dits), "figures annoncées des deux côtés : %s" % [recu])
	if img != "":
		m.skier.place(s.pos.x - sin(s.yaw) * 2.0 + cos(s.yaw) * 2.6, s.pos.z - cos(s.yaw) * 2.0 - sin(s.yaw) * 2.6, s.yaw); m._snap_view(); m._update_camera(1.0, true); await pas.call(2, true); await photo(img + "_jeu.png")
	m.skier.vel = Vector3(3, 0, 4); m._regarder(); ok(m.spect.on(), "de nouveau spectateur"); m._menu("separer"); await process_frame; ok(not m.spect.on() and m.skier.speed() > 0.0, "elle part pendant qu'on la regarde : retour à notre skieur"); for i in 30: b.update(0.016); OS.delay_msec(1 if Relais.adresse() == "" else 20)
	ok(b.etat == "seul" and m.reseau.amis.is_empty(), "partie quittée"); await process_frame; ok(m.map_view.amis.is_empty(), "cartes nettoyées")
	print("AMIS bilan : %d défauts" % mal); quit()
func photo(p: String) -> void:
	for i in 3: await process_frame
	await RenderingServer.frame_post_draw; root.get_texture().get_image().save_png(p)
