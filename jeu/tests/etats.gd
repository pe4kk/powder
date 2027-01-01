extends SceneTree
# etats.gd : passages d'un écran ou d'un état à l'autre qui ont déjà posé problème (vraies touches, vraie souris)
var m; var s: Skier; var mal := 0
func key(k: int, n := 2) -> void:
	for d in [true, false]:
		var e := InputEventKey.new(); e.keycode = k; e.physical_keycode = k; e.pressed = d; Input.parse_input_event(e)
		for i in n: await process_frame
func mouse(p: Vector2, b := 0, down := false, drag := false) -> void:
	var e: InputEventMouse
	if b == 0: e = InputEventMouseMotion.new(); e.button_mask = 1 if drag else 0
	else: e = InputEventMouseButton.new(); e.button_index = b; e.pressed = down
	e.position = p; e.global_position = p; root.push_input(e, true); await process_frame
func wait(sec: float) -> void: for i in int(sec * 60.0): await process_frame
func dit(ok: bool, t: String) -> void:
	if not ok: mal += 1
	print("ETAT %s  %s" % ["ok    " if ok else "DÉFAUT", t])
func bouton(t: String) -> void:
	for b in m.menu.boutons(): if b is Button and b.text.begins_with(t): b.pressed.emit(); await process_frame; return
	dit(false, "bouton absent : " + t)
func finir_slalom() -> void:
	m.slalom.next = m.slalom.gates.size() - 1; var f: Dictionary = m.slalom.gates[-1]; var q: Vector2 = f.c - f.d * 8.0; s.place(q.x, q.y, atan2(f.d.x, f.d.y)); s.vel = Vector3(f.d.x, 0, f.d.y) * 15.0; m.slalom._prev = q; await wait(1.5)
func _initialize() -> void:
	Relais.coupe = true
	m = load("res://main.tscn").instantiate(); root.add_child(m); await process_frame; s = m.skier; m.slalom.save = false; m.chrono.save = false; m.chrono.best = {}
	# slalom lancé tout de suite depuis l'accueil, avec une chute : ensuite, chrono, étoiles et remontées doivent marcher
	await bouton("Slalom"); await wait(3.2); s._crash("Chute"); await wait(3.0); await finir_slalom(); dit(m.slalom.state == "done", "slalom fini")
	m._slalom_t = 0.05; await wait(0.3); dit(m.slalom.state == "off" and not m.slalom.visible and not m.crowd.quiet and m.chrono.visible, "slalom rangé après l'arrivée")
	var t0: float = m.run.get("time", 0.0); await wait(0.5); dit(m.run.get("time", 0.0) > t0 and m.run.has("last"), "descente suivie après un premier slalom : %s" % str(m.run.keys()))
	# chrono d'une piste : bruit du départ joué, puis arrivée
	var l: Dictionary = m.chrono.lines.filter(func(e): return e.name == "Cachette")[0]; m._start_race(l); m.audio._when.erase("go"); await wait(6.0)
	dit(m.chrono.live.size() == 1 and m.chrono.sounds.is_empty() and m.audio._when.has("go"), "bruit du départ chronométré : %d chrono, bruits en attente %s" % [m.chrono.live.size(), m.chrono.sounds])
	# slalom lancé en pleine course, puis « Descente libre » : ni ancienne course, ni ancien chrono
	await key(KEY_ESCAPE); await bouton("Slalom"); await wait(1.0); await key(KEY_ESCAPE); await bouton("Descente libre"); await wait(0.1); dit(m.slalom.state == "off" and not m.hud_msg.text.contains("Or "), "descente libre après slalom : « %s »" % m.hud_msg.text.replace("\n", " "))
	# à l'arrêt hors d'une course : le rappel de la touche T
	for neuf in [true, false]:      # aux premières parties et à côté de la piste seulement (2027-01-01)
		m.home_spot = m._first_spot(); m.chrono.reset(); m._restart(true); var q := Vector2(s.pos.x, s.pos.z); var r := 0.0
		while m.mask.piste(q.x, q.y) > 0.05 or not m._is_free(q, 2.6): r += 1.0; q = Vector2(s.pos.x, s.pos.z) + Vector2.from_angle(r * 2.4) * r * 0.5
		s.place(q.x, q.y, 0.0); s.vel = Vector3.ZERO; m._slow_t = 0.0; m._neuf = neuf; var tip := false
		for i in 60 * 8: await process_frame; s.vel = Vector3.ZERO; tip = tip or m.hud_msg.text.begins_with("T :")
		dit(tip == neuf, "arrêté 8 s hors piste, %s : rappel de la touche T %s" % ["première partie" if neuf else "joueur habitué", "vu" if tip else "absent"])
	# pause longue après l'arrivée du slalom
	await key(KEY_ESCAPE); await bouton("Slalom"); await wait(3.2); await finir_slalom(); await key(KEY_ESCAPE); await wait(15.0); await bouton("Refaire"); dit(m.slalom.state == "count", "« Refaire le slalom » après 15 s de pause : " + m.slalom.state)
	# E pendant un slalom, après s'être arrêté au pied d'une remontée
	m.slalom.stop(); m._restart(true); var b: Vector2 = m.lifts[0].bottom; s.place(b.x, b.y, 0.0); await wait(0.2); dit(m._at_lift == 0, "au pied d'une remontée"); await key(KEY_ESCAPE); await bouton("Slalom"); await wait(3.5); await key(KEY_E); await wait(0.8); dit(m.slalom.state == "run", "E pendant le slalom : " + m.slalom.state)
	# E puis Échap aussitôt : on reste où l'on est, la pause reste ouverte
	m.slalom.stop(); m._restart(true); s.place(b.x, b.y, 0.0); await wait(0.2); await key(KEY_E, 1); await key(KEY_ESCAPE, 1); await wait(1.5); dit(m.menu.visible and Vector2(s.pos.x, s.pos.z).distance_to(b) < 30.0 and m._fade.color.a < 0.01, "E puis Échap : pas de voyage derrière le menu"); await bouton("Reprendre")
	# pause au bord du domaine
	s.place(m.core.cx + m.core.half - Skier.EDGE - 2.0, 1000.0, PI / 2.0); await wait(0.1); await key(KEY_ESCAPE); var p0 := s.pos; await wait(4.0); dit(s.pos == p0, "pause au bord du domaine : déplacé de %.0f m" % s.pos.distance_to(p0)); await bouton("Reprendre")
	# accueil, plan, Échap : on repart du départ, face à la pente
	m.home_spot = m._first_spot(); await key(KEY_ESCAPE); await bouton("Accueil"); await wait(0.3); await bouton("Choisir"); await wait(0.1); dit(m.map_view.visible and m.aisance._coupe, "plan ouvert depuis l'accueil"); await key(KEY_ESCAPE, 1); dit(absf(angle_difference(s.yaw, m.spawn_yaw)) < 0.2 and not m.aisance._coupe and not m.menu.visible, "accueil, plan, Échap : cap à %d° du départ" % rad_to_deg(absf(angle_difference(s.yaw, m.spawn_yaw))))
	# plan : R, C et T ne font rien derrière lui
	await wait(2.0); await key(KEY_M); p0 = s.pos; var cam: int = m.cam_mode; await key(KEY_R); await key(KEY_C); await key(KEY_T); dit(m.map_view.visible and s.pos == p0 and m.cam_mode == cam, "R, C, T plan ouvert : déplacé de %.0f m, caméra %d -> %d" % [s.pos.distance_to(p0), cam, m.cam_mode])
	# plan : zoom pendant qu'on fait glisser ; le point tenu reste sous la souris
	var v: MapView = m.map_view; v.center = v.mid; v.mpp = 3.0; v.refresh(); await process_frame; var c := v.size * Vector2(0.3, 0.4); await mouse(c, 1, true); await mouse(c + Vector2(40, 30), 0, false, true); var w := v.screen_to_world(c + Vector2(40, 30))
	for i in 4: await mouse(c + Vector2(40, 30), 4, true); await mouse(c + Vector2(40, 30), 4, false)
	await mouse(c + Vector2(41, 30), 0, false, true); dit(v.screen_to_world(c + Vector2(41, 30)).distance_to(w) < 3.0, "zoom pendant le glisser : saut de %.0f m" % v.screen_to_world(c + Vector2(41, 30)).distance_to(w))
	# plan fermé au clavier pendant le glisser, puis rouvert : la carte ne colle plus à la souris
	await key(KEY_M); await mouse(c, 1, false); await key(KEY_M); var ce := v.center; await mouse(c + Vector2(90, 60)); dit(v.visible and v.center.is_equal_approx(ce), "plan rouvert après un glisser interrompu : bouge tout seul de %.0f m" % v.center.distance_to(ce))
	# plan fermé bouton de souris enfoncé, sans avoir bougé : ce n'est pas un choix de départ
	p0 = s.pos; await mouse(c); await mouse(c, 1, true); await key(KEY_ESCAPE, 1); await mouse(c, 1, false); dit(not v.visible and s.pos.distance_to(p0) < 3.0, "plan fermé bouton enfoncé : déplacé de %.0f m" % s.pos.distance_to(p0)); await key(KEY_M)
	# clic sur le bandeau du haut : il ne cache pas de départ
	v._drag = false; v._moved = false; v.mpp = 1.0; v.center = m.lifts[1].top + Vector2(0, v.size.y / 2.0 - 40.0); v._frame(); p0 = s.pos; var d := v.world_to_screen(m.lifts[1].top); await mouse(d); await mouse(d, 1, true); await mouse(d, 1, false); dit(d.y < MapView.BAR and v.visible and s.pos == p0, "clic sur le bandeau, au-dessus d'un sommet caché (y = %d)" % d.y)
	if v.visible: await key(KEY_M)
	# petite carte découpée au bon endroit après un changement de forme de la fenêtre, sans bouger
	m._restart(true); for i in 20: s.vel = Vector3.ZERO; await process_frame
	root.size = Vector2i(1000, 1000); for i in 5: s.vel = Vector3.ZERO; await process_frame
	var mm: MapView = m.mini_map; dit(((mm.material as ShaderMaterial).get_shader_parameter("centre") as Vector2).distance_to(mm.size / 2.0) < 2.0 and mm._four.size.x >= int(mm.size.x * mm.get_viewport().get_screen_transform().get_scale().x), "petite carte après redimensionnement")
	dit(m.menu.figures != null and not m.aisance._coupe, "montagne affichée"); print("ETAT bilan : %d défauts" % mal); quit()
