extends SceneTree
# amis_etats.gd : regarder un ami (F ou le menu), le retrouver ou quitter la partie au mauvais moment : accueil, slalom, chute, salto, siège, câble, fondu de la touche E, course, plan.
# Après, on doit retrouver son skieur là où il était, la descente suivie (chrono, étoiles, remontées), sans saut de position ni commande morte.
var m; var s: Skier; var b: Reseau; var c: SkierBody; var amie: Skier; var mal := 0; var k := 0
func ok(v: bool, t: String) -> void: print("AMIS ÉTATS %s  %s" % ["ok    " if v else "DÉFAUT", t]); mal += int(not v)
func _initialize() -> void:
	Relais.coupe = true; m = load("res://main.tscn").instantiate(); root.add_child(m); await process_frame; await process_frame; s = m.skier; m.slalom.save = false; m.chrono.save = false; m.monde.save = false; m.figures.save = false
	b = Reseau.new(); b.nom = "Léa"; root.add_child(b); c = SkierBody.new(); root.add_child(c); c.visible = false; amie = Skier.new(m.core, m.mask, m.forest); amie.place(377, 807, -1.75)
	m._se_presenter(); m.reseau.inviter(true); b.rejoindre_adresse("127.0.0.1", m.reseau._port); await pas(200); ok(m.reseau.amis.size() == 1 and not m.reseau.amis.values()[0].poses.is_empty(), "réunis")
	# depuis l'accueil, sans avoir encore skié
	m._menu("home"); await pas(5); m._menu("amis"); m._menu("regarder"); await pas(30); ok(m.spect.on(), "accueil : spectateur"); await touche("quit"); await pas(5); suivi("accueil, regarder, Échap")
	ok(absf(angle_difference(s.yaw, m.spawn_yaw)) < 1.0, "accueil, regarder, Échap : face à la pente (écart %d°)" % rad_to_deg(absf(angle_difference(s.yaw, m.spawn_yaw))))
	# slalom en cours
	m._menu("slalom"); await pas(230); ok(m.slalom.state == "run", "slalom lancé"); await touche("quit"); m._menu("amis"); m._menu("regarder"); await pas(20); await touche("quit"); await pas(5); suivi("slalom, regarder, Échap")
	# slalom fini, résultat encore affiché
	m._start_slalom(); m.slalom.state = "done"; m._slalom_end = {"title": "", "time": 1.0, "info": "", "k": 1.0, "diff": "novice", "hot": 0}; m._slalom_t = 14.0; await touche("quit"); m._menu("amis"); m._menu("regarder"); await pas(20); await touche("quit"); await pas(5); suivi("slalom fini, regarder, Échap")
	# retrouver l'amie depuis un slalom, une chute, un siège
	m._start_slalom(); await pas(5); m._retrouver(m.reseau.amis.keys()[0]); await pas(10); suivi("slalom, retrouver"); ok(s.pos.distance_to(amie.pos) < 45.0, "slalom, retrouver : à %.0f m" % s.pos.distance_to(amie.pos))
	# chute, salto, siège, câble : 8 s à regarder, puis retour
	for cas in ["chute", "salto", "siège", "câble", "élan"]:
		m._restart(true); await pas(5); s.elans.clear()
		match cas:
			"chute": s.vel *= 3.0; s._crash("Chute"); await pas(20)
			"salto": s._take_off(); s.pos.y += 12.0; s.vel = Vector3(sin(s.yaw) * 12.0, 4.0, cos(s.yaw) * 12.0); Input.action_press("brake"); await pas(30); Input.action_release("brake")
			"siège": ok(siege(), "assis")
			"câble": ok(cable(), "sur un câble")
			"élan": s.elans = [[0.1, 20.0]]
		await pas(3); var p := s.pos; var e: float = s.elan_total(); var n := {"a": not s.assis.is_empty()}; await touche("spectateur"); ok(m.spect.on(), cas + " : spectateur"); p = s.pos; await pas(480); ok(s.pos.distance_to(p) < 0.5 or n.a, "%s : le skieur attend (%.1f m)" % [cas, s.pos.distance_to(p)])
		p = s.pos; await touche("spectateur"); var saut := 0.0
		for i in 60: p = s.pos; await pas(1); saut = maxf(saut, s.pos.distance_to(p) - s.speed() / 60.0)
		ok(saut < 0.4, "%s : au retour, saut de position de %.1f m en une image" % [cas, saut]); ok(not m.spect.on() and m.camera.position.distance_to(s.pos) < 25.0, "%s : caméra revenue à %.0f m" % [cas, m.camera.position.distance_to(s.pos)])
		if n.a:
			ok(not s.assis.is_empty() and absf(m.station.abscisse(s.assis.l, s.assis.i, s.assis.s) - s.assis.s) < 0.3, "siège : toujours assis, au bon endroit")
			if not s.assis.is_empty(): Input.action_press("jump"); await pas(8); Input.action_release("jump"); await pas(5); ok(s.assis.is_empty(), "siège : Espace fait descendre")
		if cas == "élan": ok(e - s.elan_total() < 0.01, "élan gardé")
	# E puis F pendant le fondu : on ne part pas en voyage en regardant quelqu'un d'autre
	m._restart(true); var q: Vector2 = m.lifts[0].bottom; s.place(q.x, q.y, 0.0); await pas(10); ok(m._at_lift >= 0, "au pied d'une remontée"); var p0 := s.pos; await touche("lift"); await touche("spectateur"); await pas(90); ok(m._fade.color.a < 0.01, "E puis F : écran clair"); var parti := s.pos.distance_to(p0) > 100.0; await touche("quit"); await pas(5); ok(not m.spect.on(), "E puis F : retour (%s)" % ["voyage fait" if parti else "resté en bas"]); suivi("E puis F")
	if parti: ok(m.camera.position.distance_to(s.pos) < 25.0, "E puis F : caméra avec le skieur")
	# course en cours : le chrono attend
	m._start_race(m.chrono.lines[0]); await pas(200); var tc: float = m.run.time; await touche("spectateur"); await pas(200); ok(m.run.time - tc < 0.2, "course : le chrono attend pendant qu'on regarde"); await touche("quit"); await pas(5); suivi("course")
	# elle s'en va pendant le plan, le menu
	m._toggle_map(true); await pas(3); b.quitter(); await pas(60); ok(m.map_view.visible and m.map_view.amis.is_empty(), "partie pendant le plan"); m._toggle_map(false); await pas(5); suivi("partie pendant le plan")
	print("AMIS ÉTATS bilan : %d défauts" % mal); quit()
func suivi(t: String) -> void:
	ok(m.slalom.state == "off" and not m.slalom.visible and m.chrono.visible and not m.crowd.quiet and not m.run.is_empty() and m.run.has("time"), "%s : descente suivie (slalom %s, chrono visible %s, skieurs calmes %s, suivi %s)" % [t, m.slalom.state, m.chrono.visible, m.crowd.quiet, m.run.has("time")])
func pas(n: int) -> void:
	for i in n:
		k += 1; amie.step(1.0 / 60.0, {"steer": sin(k * 0.05) * 0.3, "tuck": 0.0, "brake": 0.5, "push": 0.0, "jump": false}); if amie.speed() < 0.5 or amie.pos.distance_to(Vector3(377, amie.pos.y, 807)) > 400.0: amie.place(377, 807, -1.75); amie.vel = Vector3(-6, 0, 0)
		c.global_transform = Transform3D(Basis(Vector3.UP, amie.heading()), amie.pos); b.envoyer(1.0 / 60.0, c, amie.vel); b.update(1.0 / 60.0); await process_frame
		if i % 4 == 0: OS.delay_msec(1)
func touche(a: String) -> void: Input.action_press(a); await pas(1); Input.action_release(a); await pas(1)
func siege() -> bool:
	var st: Station = m.station; var l: Dictionary = st.lines.filter(func(e): return e.has("places") and e.mms.size() == 5 and not e.tram and e.half > 900.0)[0]; var x := 200.0
	st._t = (x - 4 * l.len / l.n) / l.speed + l.len / l.speed; st.avance = 0.0; st.nacelle = {}; var T := st.suspendu(l, x, (l.turn[st._sur(l, x)] as Basis).get_euler().y, 0.0); var q := T * (Station.PIEDS + Vector3(st.place_x(l, 0), 0.1, 0))
	s.place(q.x, q.z, T.basis.get_euler().y); s._take_off(); s.pos = q; s.vel = (st.cable(l, x + 0.5) - st.cable(l, x)).normalized() * l.speed; s._rail_no = 0.0
	s.step(1.0 / 120.0, {"steer": 0.0, "tuck": 0.0, "brake": 0.0, "push": 0.0, "jump": false, "flip": 0.0}); m._snap_view(); return not s.assis.is_empty()
func cable() -> bool:
	for r in m.station.cables.values().reduce(func(o, x): return o + x, []):
		if not r.has("arc") and r.b - r.a > 45.0 and r.line.places > 1: var q := Parc.rail_at(r, r.a + 4.0); s.place(q.x, q.z, r.yaw); s._take_off(); s.pos = q; s._grimpe(r, r.a + 4.0, 0.0, 0.0, 9.0); m._snap_view(); return true
	return false
