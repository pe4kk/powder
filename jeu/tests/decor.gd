extends SceneTree
# decor.gd : la vie des villages (scripts/decor.gd). Rien ne flotte ni ne s'enterre, rien sur les pistes ni sur les chemins des gens, rien en Très légère, et le poids par lieu.
func _initialize() -> void:
	var m = load("res://main.tscn").instantiate(); root.add_child(m); await process_frame; m.set_process(false); m.menu.close(); var st: Station = m.station; var d: Decor = st.decor; var hf: HeightField = m.core; var bad := 0; var pire := 0.0; var n := {}
	var axes := []
	for p in m.features["pistes"]: if not p.get("area", false): for i in p["pts"].size() - 1: axes.append([Vector2(p["pts"][i][0], p["pts"][i][1]), Vector2(p["pts"][i + 1][0], p["pts"][i + 1][1])])
	var tout := []; for q in 2: for k in d._cases[q]: tout.append_array(d._cases[q][k])
	for e: Array in tout:
		var nm: String = Decor.NOMS[e[0]]; var t: Transform3D = e[1]; n[nm] = n.get(nm, 0) + 1; var p := Vector2(t.origin.x, t.origin.z)
		if nm in ["Souche", "Events", "Caisson", "Antenne"]: if st.roof(p, t.origin.y + 1.0) == -INF: bad += 1; print("DEFAUT sans toit : ", nm, " ", t.origin); continue
		if nm in ["Souche", "Events", "Caisson", "Antenne", "SkisBalcon", "Linge", "TableBalcon", "SapinPot", "Parabole"]: continue
		var g := hf.height(p.x + t.basis.z.x * 0.4, p.y + t.basis.z.z * 0.4) - t.origin.y; pire = maxf(pire, absf(g)); if g < -0.12 or g > 0.7: bad += 1; print("DEFAUT hauteur : ", nm, " ", t.origin, " écart ", snappedf(g, 0.01))
		for a: Array in axes: if absf(a[0].x - p.x) < 300.0 and absf(a[0].y - p.y) < 300.0 and Geometry2D.get_closest_point_to_segment(p, a[0], a[1]).distance_to(p) < 5.0: bad += 1; print("DEFAUT sur une piste : ", nm, " ", t.origin); break
	d.regle(3); var ge: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/gens.json")); var gene := 0
	var libre := func(x: float, z: float) -> void:
		var y := hf.height(x, z); var w := (m.solids as Solids).wall(Vector2(x, z), 0.25, y + 0.3, y + 1.6)
		if not w.is_empty() and w[2] in Decor.DUR.values().map(func(v): return v[6]) and w[2] != "Bâtiment !": gene += 1; print("DEFAUT sur le passage des gens : ", w[2], " ", Vector2(x, z).round())
	for b in ge.boucles: for i in range(0, b.pts.size(), 2): libre.call(b.pts[i], b.pts[i + 1])
	for b in ge.groupes: for q in b: libre.call(q[0], q[1])
	for k in ["assis", "fixations", "attente"]: for q in ge[k]: libre.call(q[0], q[1])
	for b in ge.files: for q in b.place: libre.call(q[0], q[1])
	for q in [3, 2, 1, 0]:
		d.regle(q); var s := "qualité %d :" % q
		for e in [["1950", 2096, 1905], ["2000", 2430, 1960], ["1800", -1690, 2085], ["1600", -625, -635]]: d.vide(); var t0 := Time.get_ticks_msec(); var t := d.maintenant(Vector3(e[1], hf.height(e[1], e[2]) + 2.0, e[2])); s += "  Arc %s %d triangles, %d cases, %d ms" % [e[0], t, d._la[0].size() + d._la[1].size() + d._la[2].size(), Time.get_ticks_msec() - t0]
		print(s, "  visible ", d.visible)
	var y0 := (m.solids as Solids); d.regle(0); var libre0 := true
	for k in y0.boxes: for b in y0.boxes[k]: if b.node == d and b.node.is_visible_in_tree(): libre0 = false
	print("DECOR ", n, "\n%s : %d défauts, %d sur le passage des gens, écart au sol le plus grand %.2f m ; Très légère sans volume dur : %s" % ["OK" if bad + gene == 0 and libre0 else "ÉCHEC", bad, gene, pire, libre0]); quit()
