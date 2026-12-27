extends SceneTree
# facons.gd : Très légère, les trois façons de peindre la montagne (aisance.gd) sur une vraie image : l'essai derrière le menu, puis chaque façon en jeu, plan, pause, fenêtre changée, qualité changée.
# À lancer avec un écran, rendu simplifié, petite fenêtre : xvfb-run -a godot --path . --rendering-method mobile --windowed --resolution 384x216 --fixed-fps 60 -s tests/facons.gd -- --qualite=0
var m; var a: Aisance; var mal := 0
func dit(ok: bool, t: String) -> void: print("FACON %s  %s" % ["ok   " if ok else "DÉF  ", t]); if not ok: mal += 1
func im(n := 3) -> Image:
	for i in n: await process_frame
	await RenderingServer.frame_post_draw; return root.get_texture().get_image()
## écart moyen de couleur entre deux images, sur une grille
func ecart(x: Image, y: Image) -> float:
	if x.get_size() != y.get_size(): return 1.0
	var s := 0.0; var n := 0
	for i in range(2, x.get_width(), 5): for j in range(2, x.get_height(), 5): var p := x.get_pixel(i, j); var q := y.get_pixel(i, j); s += absf(p.r - q.r) + absf(p.g - q.g) + absf(p.b - q.b); n += 3
	return s / n
func _initialize() -> void:
	Relais.coupe = true; if FileAccess.file_exists(Aisance.TIENS): DirAccess.remove_absolute(Aisance.TIENS)
	m = load("res://main.tscn").instantiate(); root.add_child(m); root.size = Vector2i(384, 216); for i in 5: await process_frame
	a = m.aisance; dit(a.petite != null and a._libre, "Très légère : petite vue, choix automatique"); var n := 0; var vues := {}
	while not a._vue and n < 260: await process_frame; n += 1; vues[a.facon] = true
	dit(a.couts.size() == 3 and vues.size() == 3, "essai derrière le menu : %d images, %s ms, façon %s" % [n, a.couts.map(func(v): return snappedf(v, 0.1)), Aisance.FACONS[a.facon]]); dit(FileAccess.file_exists(Aisance.TIENS), "essai gardé pour la prochaine fois")
	print("FACON        ", a.label())
	# même endroit, montagne arrêtée : les trois façons doivent donner la même image, à la netteté près
	m.menu.visible = false; for i in 20: await process_frame
	a.set_process(false); paused = true; m.process_mode = Node.PROCESS_MODE_DISABLED; var vu := []
	for f in 3:
		a._peins(f); await im(4)
		if a.contours != null: a._rect.texture = a.contours.image
		vu.append(await im(3))
	dit(a.contours == null, "contours rendus à la fin")
	dit(ecart(vu[0], vu[2]) < 0.03 and ecart(vu[0], vu[1]) < 0.03, "mêmes couleurs : écart au natif %.4f (contours), %.4f (agrandie)" % [ecart(vu[0], vu[1]), ecart(vu[0], vu[2])])
	if vu[0] != null: for f in 3: vu[f].save_png("user://facon_%d.png" % f)
	m.process_mode = Node.PROCESS_MODE_INHERIT; paused = false; a.set_process(true)
	# en contours natifs : l'image doit suivre le jeu, le plan, la fenêtre et la qualité
	a._libre = false; a._peins(1); var x := await im(5); m.skier.vel = Vector3(6, 0, 6); var y := await im(12); dit(a.contours.prete and a._rect.texture == a.contours.image and ecart(x, y) > 0.002, "l'image suit le jeu : %.4f" % ecart(x, y))
	m._toggle_map(true); await im(3); m._toggle_map(false); x = await im(4); m.skier.vel = Vector3(6, 0, 6); y = await im(12); dit(ecart(x, y) > 0.002, "après le plan : %.4f" % ecart(x, y))
	root.size = Vector2i(320, 200); await im(5); dit(a.contours.image.get_size() == Vector2(root.size), "fenêtre changée : contours en %s" % a.contours.image.get_size())
	for q in [1, 3, 0]: m._quality(Aisance.details(q, {})); await im(4); dit((a.petite != null) == (q < 2) and (a.contours == null or q == 0), "qualité %s : façon %s" % [Aisance.NAMES[q], Aisance.FACONS[a.facon]])
	print("FACON bilan : %d défauts" % mal); quit()
