extends SceneTree
# ping.gd [préfixe] : le ping du plan (poser, enlever, déplacer, accrocher, voir en jouant, s'éteindre, revenir) et les points noirs des grands sauts. Avec un écran et un préfixe : images du plan et du jeu.
var m; var v: MapView; var r: Repere; var mal := 0
func ok(b: bool, t: String) -> void: print("PING %s  %s" % ["ok    " if b else "DÉFAUT", t]); mal += int(not b)
func clic(p: Vector2, b: int) -> void:
	for d in [true, false]: var e := InputEventMouseButton.new(); e.position = p; e.button_index = b; e.pressed = d; v._gui_input(e)
func souris(p: Vector2) -> void: var e := InputEventMouseMotion.new(); e.position = p; v._gui_input(e)
func image(n: String) -> void:
	if pre == "": return
	await process_frame; await RenderingServer.frame_post_draw; root.get_texture().get_image().save_jpg("%s_%s.jpg" % [pre, n], 0.92)
func vue(c: Vector2, z: float) -> void: v.center = c; v.mpp = z; v._hover = Vector2(-1, -1); v._frame(); v.refresh(); await process_frame
var pre := ""
func _initialize() -> void:
	var a := OS.get_cmdline_user_args(); if a.size() > 0 and not a[0].begins_with("--"): pre = a[0]
	Relais.coupe = true; m = load("res://main.tscn").instantiate(); root.add_child(m); for i in 3: await process_frame
	m.chrono.save = false; m.monde.save = false; m.figures.save = false; m.slalom.save = false; v = m.map_view; r = m.repere; m._menu("free"); m._first_run = false; for i in 3: await process_frame
	v.plan.wait(); ok(not r.visible and v.ping == Vector2.INF, "rien tant qu'on n'a rien posé")
	m._toggle_map(true); await vue(Vector2(1000, 2500), 3.2)
	var libre := Vector2.ZERO
	for i in 400: libre = Vector2(randf_range(300, v.size.x - 300), randf_range(200, v.size.y - 200)); if v._dot(libre) < 0 and v._race(libre).is_empty() and v._saut(libre).is_empty(): break
	clic(libre, MOUSE_BUTTON_RIGHT); var w := v.screen_to_world(libre)
	ok(v.visible and v.ping.distance_to(w) < 0.1 and m.mini_map.ping == v.ping and r.at == v.ping, "clic droit : ping posé, le plan reste ouvert"); ok(absf(r.haut - m.core.height(w.x, w.y)) < 0.1, "à la hauteur de la neige")
	clic(libre + Vector2(120, 40), MOUSE_BUTTON_RIGHT); ok(v.ping.distance_to(w) > 100.0, "ailleurs : il se déplace")
	clic(v.world_to_screen(v.ping) - Vector2(0, 25), MOUSE_BUTTON_RIGHT); ok(v.ping == Vector2.INF and not r.actif(), "clic droit dessus : enlevé")
	clic(Vector2(400, 30), MOUSE_BUTTON_RIGHT); ok(v.ping == Vector2.INF, "sous le bandeau : rien")
	var i0 := 0
	for i in m.lifts.size(): if Rect2(300, 200, v.size.x - 600, v.size.y - 400).has_point(v.world_to_screen(m.lifts[i].top)) and v._race(v.world_to_screen(m.lifts[i].top)).is_empty(): i0 = i
	v.sel = i0; v._hover = Vector2(-1, -1); v.pinguer_ici(); ok(v.ping == m.lifts[i0].top, "manette : sur le sommet choisi"); v.sel = -1
	# les points noirs
	for g in MapView.GRANDS:
		await vue(g.at, 2.0); var p := v.world_to_screen(g.at); souris(p); await process_frame
		ok(v._saut(p) == g, "%s : visé" % g.n); souris(v.world_to_screen(g.de[0])); ok(v._saut(v.world_to_screen(g.de[0])) == g, "%s : on garde son chemin jusqu'au départ" % g.n)
		souris(p + Vector2(0, 300)); await process_frame; ok(v._saut(p + Vector2(0, 300)).is_empty(), "%s : il s'efface ailleurs" % g.n)
		clic(p, MOUSE_BUTTON_LEFT); await process_frame
		var d := Vector2(m.skier.pos.x, m.skier.pos.z).distance_to(g.de[0]); ok(not v.visible and d < 45.0 and v.ping == g.at, "%s : clic, départ à %d m du départ conseillé (%s), ping sur le saut" % [g.n, d, m.home_spot[2]])
		ok(m.skier.pos.y > r.haut + 50.0, "%s : le saut est %d m plus bas" % [g.n, m.skier.pos.y - r.haut])
		for i in 90: await process_frame
		ok(r.visible and r._a > 0.9, "%s : ping visible en jouant, à %s, bord %d" % [g.n, Repere.distance(r._dist), r.cote]); await image("jeu_" + g.n.left(3))
		m._toggle_map(true)
	# de tous les côtés
	m._toggle_map(false); for i in 5: await process_frame
	var f: Vector3 = m._foyer(); var c: Camera3D = m.camera; var av := -c.global_basis.z; var dt := c.global_basis.x; av.y = 0.0; av = av.normalized(); dt.y = 0.0; dt = dt.normalized()
	for e in [["devant", av, 0], ["à droite", dt, 1], ["à gauche", -dt, -1], ["derrière à droite", -av + dt * 0.5, 1], ["derrière à gauche", -av - dt * 0.5, -1]]:
		var q: Vector3 = f + (e[1] as Vector3) * 400.0; r.pose(Vector2(q.x, q.z), m._ground(q.x, q.z)); r.suivre(c, f, true, 0.1)
		ok(r.cote == e[2] and Rect2(Vector2(90, 140), r.size - Vector2(180, 280)).has_point(r.ecran), "%s : bord %d, %s" % [e[0], r.cote, r.ecran.round()])
		if e[2] == 0: var vrai := c.unproject_position(Vector3(q.x, r.haut, q.z)) * (r.size.y / c.get_viewport().get_visible_rect().size.y); ok(absf(vrai.x - r.ecran.x) < 2.0, "à la même place que la caméra (%.1f, %.1f)" % [vrai.x, r.ecran.x])
	# arrivé, puis reparti d'en haut
	var s := Vector2(f.x, f.z) + Vector2(av.x, av.z) * 200.0; r.pose(s, f.y - 60.0); for i in 10: r.suivre(c, f, true, 0.1)
	ok(r.visible, "loin : visible"); var pas := f
	for i in 20: pas = pas.lerp(Vector3(s.x, r.haut, s.y), 0.2); r.suivre(c, pas, true, 0.1)
	ok(r.atteint and not r.visible, "arrivé dessus : éteint")
	for i in 12: pas += Vector3(av.x * 20.0, -6.0, av.z * 20.0); r.suivre(c, pas, true, 0.1)
	ok(not r.visible, "plus bas : toujours éteint"); for i in 10: r.suivre(c, f, true, 0.1)
	ok(r.visible, "reparti d'en haut (R) : revenu"); m.menu.open("pause"); await process_frame; await process_frame; ok(not r.visible, "menu ouvert : caché"); m.menu.close()
	if pre != "":
		m._toggle_map(true)
		await vue(Vector2(3600, 3000), 6.0); await image("plan_large"); await vue(Vector2(3560, 3800), 1.6); v.pinguer(v.world_to_screen(Vector2(3250, 3900))); await image("plan_repos"); souris(v.world_to_screen(MapView.GRANDS[1].at)); await image("plan_saut")
		await vue(Vector2(4850, 5750), 1.6); souris(v.world_to_screen(MapView.GRANDS[0].at)); await image("plan_gurraz"); await vue(Vector2(5050, 350), 2.0); souris(v.world_to_screen(MapView.GRANDS[2].at)); await image("plan_planay")
		m._toggle_map(false); m.menu.open("touches"); for i in 3: await process_frame
		await image("touches")
	print("PING fini, %d défaut(s)" % mal); quit()
