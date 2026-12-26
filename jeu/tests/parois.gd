extends SceneTree
# parois.gd : la roche dessinée de près (triangle poussé le long de la pente, paroi.gdshaderinc) et celle des skis (Parois.relief) : même hauteur ? Et la neige ressort-elle devant un mur ?
func _initialize() -> void:
	var m = load("res://main.tscn").instantiate(); root.add_child(m); await process_frame; m.set_process(false); m.rocks.finish(); m.solids.finish()
	var so = m.solids; var c = m.core; var P = so.parois; var g := RandomNumberGenerator.new(); g.seed = 3; var l := []; var mur := [0, 0]; var t0 := 0; var nb := 0
	while l.size() < 6000:
		var t: int = g.randi() % (so._tri.size() / 3) * 3; var u := g.randf(); var v := g.randf(); if u + v > 1.0: u = 1.0 - u; v = 1.0 - v
		var q: Vector3 = so._tri[t] * u + so._tri[t + 1] * v + so._tri[t + 2] * (1.0 - u - v); if not c.inside(q.x, q.z, 20.0): continue
		var h: float = c.height(q.x, q.z); var n := Vector3(h - c.height(q.x + 6.0, q.z), 6.0, h - c.height(q.x, q.z + 6.0)).normalized(); var e: float = P.avance(q.x, q.y, q.z, n, h); var d := q + n * e
		if n.y < 0.45: mur[0] += 1; mur[1] += int(d.y < c.height(d.x, d.z))
		var a := Time.get_ticks_usec(); var s: float = maxf(so.paroi(d.x, d.z), c.height(d.x, d.z)); t0 += Time.get_ticks_usec() - a; nb += 1
		if d.y > c.height(d.x, d.z) and n.y > 0.35: l.append(absf(s - d.y) * n.y)
	l.sort(); print("PAROIS écart skis / dessin, perpendiculaire à la roche : médian %.2f m, 90 %% %.2f, 98 %% %.2f ; murs où la neige ressort devant la roche : %.1f %% ; %.0f µs par lecture" % [l[l.size() / 2], l[l.size() * 9 / 10], l[l.size() * 98 / 100], 100.0 * mur[1] / mur[0], float(t0) / nb]); quit()
