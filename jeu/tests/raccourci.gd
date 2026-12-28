extends SceneTree
# raccourci.gd : longer une piste dans la poudreuse arrête le chrono ; un écart bref (saut du bord, virage large) ne l'arrête pas.
var mal := 0
func ok(v: bool, t: String) -> void: print("RACCOURCI %s  %s" % ["ok    " if v else "DÉFAUT", t]); mal += int(not v)
func _initialize() -> void:
	Relais.coupe = true; var m = load("res://main.tscn").instantiate(); root.add_child(m); await process_frame; m.set_process(false); m.menu.close(); var c: Chrono = m.chrono; var s: Skier = m.skier; c.save = false; c.best = {}
	for l in c.lines:
		if l.has("glade") or l.has("free"): continue
		var r := {}
		for cas in ["axe", "bord", "long"]:
			c.reset(); c.live.clear(); c._prev = Vector2.INF; var arret := -1.0; var t := 0.0; var fini := false; var dehors := 0.0
			for k in range(l.s0 - 2, l.s1 + 2):
				for j in 24:      # 6 m en 0,4 s : 54 km/h
					var q: Vector2 = l.p[k].lerp(l.p[k + 1], j / 24.0); var d: Vector2 = (l.p[k + 1] - l.p[k]).normalized(); var w := Vector2(-d.y, d.x); var ph := fmod(t, 25.0)
					if k > l.s0 + 3 and k < l.s1 - 3 and (cas == "long" or cas == "bord" and ph > 23.0):
						for e in range(2, 30, 2):
							if m.mask.piste(q.x + w.x * e, q.y + w.y * e) < 0.2: q += w * (e + 1.0); dehors += 1.0 / 60.0; break
					s.pos = Vector3(q.x, m.core.height(q.x, q.y), q.y); s.vel = Vector3(d.x, 0, d.y) * 15.0; c.step(1.0 / 60.0, s, m.run); t += 1.0 / 60.0
					if not c.live.any(func(e): return e.line == l) and k > l.s0 + 3 and k < l.s1 - 3 and arret < 0.0: arret = t
			r[cas] = [arret, dehors]
		if r.axe[0] >= 0.0: ok(false, "%s : arrêté dans l'axe après %.0f s" % [l.name, r.axe[0]])
		if r.bord[0] >= 0.0: ok(false, "%s : arrêté pour des écarts de 2 s, après %.0f s" % [l.name, r.bord[0]])
		if r.long[0] < 0.0 and r.long[1] > 8.0: ok(false, "%s : longée %.0f s dans la poudreuse, chrono toujours en route" % [l.name, r.long[1]])
		if l.name == "Rouelles": ok(r.long[0] >= 0.0, "Rouelles longée : arrêté après %.1f s" % r.long[0])
	print("RACCOURCI bilan : %d défauts" % mal); quit()
