extends SceneTree
# deborde.gd : un robot descend en débordant de la piste (de 1,3 à 2 fois sa demi-largeur, en virages ou d'un seul côté). Sur une piste sans bosses, le chrono doit tenir ; dans les bosses, longer par le bord l'arrête.
func _initialize() -> void:
	Relais.coupe = true
	var m = load("res://main.tscn").instantiate(); root.add_child(m); await process_frame
	m.set_process(false); m.menu.close(); var s: Skier = m.skier; var c: Chrono = m.chrono; c.save = false
	for l in c.lines:
		if not l.name in ["Aiguille Rouge", "Tuffes", "Lanches"]: continue
		print("PISTE ", l.name, " ", l.p.size(), " s0 ", l.s0, " s1 ", l.s1)
		for amp in [1.3, 1.6, 2.0]: for mode in ["virages", "gauche", "droite"]:
			var p: PackedVector2Array = l.p; var k: int = maxi(0, l.s0 - 3); var d := p[k + 1] - p[k]; m._depart(Vector3(p[k].x, 0, p[k].y), atan2(d.x, d.y)); s.events.clear(); c.reset(); var res := "fini"; var vu := false; var t := 0.0; var mx := 0.0; var last := {}
			for i in 60 * 400:
				var q := Vector2(s.pos.x, s.pos.z)
				while k < p.size() - 6 and q.distance_to(p[k]) < maxf(14.0, s.speed() * 1.2) or k < p.size() - 6 and (q - p[k]).dot(p[k + 1] - p[k]) > 0.0: k += 1
				var g: Array = c._gate(p, k); var n := Vector2(-g[1].y, g[1].x); var w: float = {"virages": sin(t * 1.1), "gauche": -1.0, "droite": 1.0}[mode]
				var but: Vector2 = g[0] + n * g[2] * amp * w; var a := but - q; var e := wrapf(s.yaw - atan2(a.x, a.y), -PI, PI)
				for j in 2: s.step(1.0 / 120.0, {"steer": clampf(e * 2.4, -1, 1), "tuck": 0.0, "push": 1.0 if s.speed() < 5.0 else 0.0, "brake": clampf((s.speed() * 3.6 - 60.0) / 20.0, 0, 1), "jump": false, "flip": 0.0})
				s.events.clear(); m._track_run(1.0 / 60.0); t += 1.0 / 60.0
				if not c.live.is_empty(): vu = true; last = c.live[0]; mx = maxf(mx, last.hors)
				elif vu: res = "fin %s t=%.0f k=%d hors=%.1f away=%.1f" % ["ok" if c.shown.get("title", "").contains("arriv") else "ARRÊT", last.time, last.k, last.hors, last.away]; break
			print("  amp %.1f %s : %s (hors max %.1f)" % [amp, mode, res, mx])
	m.queue_free(); quit()
