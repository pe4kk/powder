extends SceneTree
# vedette.gd (trois secondes tolérées : le temps de quitter la première des deux) : pendant chaque course d'exemple, c'est bien elle que le panneau affiche, même en croisant le départ d'une autre piste ; et un vieux record pris lancé reçoit la correction du départ, une seule fois
func _initialize() -> void:
	Relais.coupe = true; var m = load("res://main.tscn").instantiate(); root.add_child(m); await process_frame
	m.set_process(false); m.menu.close(); var c: Chrono = m.chrono; var s: Skier = m.skier; c.save = false; c.best = {}
	var vol := 0; var n := 0; var t_vol := 0.0
	for l in c.lines:
		var g: Array = c.guide.get(l.name, {}).get("ghost", []); if g.is_empty(): continue
		c.reset(); n += 1; var autres := {}; var vu := false; var tv := 0.0; var fin := ""; var pts := [Vector2(l.a[0] - l.a[1] * 10.0)]; for e in g: pts.append(Vector2(e[0], e[2]))
		pts.append(l.b[0] + l.b[1] * 15.0); var pris := 0.0
		for i in pts.size() - 1:
			for j in 15:
				var q: Vector2 = pts[i].lerp(pts[i + 1], (j + 1.0) / 15.0); s.pos = Vector3(q.x, m.core.height(q.x, q.y), q.y); s.vel = Vector3(1, 0, 1); c.step(1.0 / 60.0, s, m.run)
				var la := c.live.any(func(r): return r.line == l); vu = vu or la
				if la and c.shown.get("title", "") != l.name: pris += 1.0 / 60.0; autres[c.shown.get("title", "")] = true
			if str(c.shown.get("title", "")) == l.name + "  ·  arrivée": fin = "ok"; break
		if pris > 3.0: vol += 1; print("   cachée : %-28s %5.1f s sur %5.1f par %s" % [l.name, pris, g.size() * 0.25, autres.keys()])
		if fin == "": print("PASFINI ", l.name)
	print("VEDETTE %s  %d courses sur %d cachées par une autre" % ["ok    " if vol == 0 else "DÉFAUT", vol, n])
	var nm := "Golf"; var l: Dictionary = c.lines.filter(func(x): return x.name == nm)[0]; var g := []
	for i in 200: var q: Vector2 = l.a[0] + l.a[1] * i * 6.25; g.append([q.x, 0.0, q.y, 0.0, 0.0])      # 90 km/h
	c.best = {nm: {"time": 50.0, "splits": [10.0, 20.0, 30.0], "ghost": g}}; c._ancien(nm); var a: float = c.best[nm].time - 50.0; c._ancien(nm)
	var bon: bool = a > 2.0 and is_equal_approx(c.best[nm].time, 50.0 + a) and is_equal_approx(c.best[nm].splits[0], 10.0 + a) and c.best[nm].brut == 50.0 and Chrono.bon(c.best[nm])
	print("VEDETTE %s  vieux record lancé à 90 km/h : 50,0 s deviennent %.1f" % ["ok    " if bon else "DÉFAUT", c.best[nm].time]); quit()
