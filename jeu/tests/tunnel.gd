## Mini tunnel de Combettes : on le traverse dans les deux sens, en ligne droite, de travers et en sautant ; la piste du dessus porte toujours.  tests/banc.sh tunnel
extends SceneTree
func _initialize() -> void:
	var m = load("res://main.tscn").instantiate(); root.add_child(m); await process_frame; m.menu.close(); m.rocks.finish(); m.set_process(false); m.set_physics_process(false)
	var s: Skier = m.skier; var t: Tunnel = m.tunnel; var mal := 0
	for sens in 2:
		for e in 6:
			var d := t.t if sens == 0 else -t.t; var o: Vector2 = (t.a if sens == 0 else t.b) - d * 9.0 + t.n * [0.0, 1.5, -1.5, 0.0, 0.8, -0.8][e]
			s.place(o.x, o.y, atan2(d.x, d.y) + [0.0, 0.0, 0.0, 0.12, -0.15, 0.2][e]); s.vel = Vector3(d.x, 0, d.y) * [8.0, 14.0, 5.0, 11.0, 7.0, 10.0][e]; var loin := -99.0; var bas := 0.0; var saute := e in [1, 4]; var fini := false; var dy := 0.0; var py := s.pos.y; var vu := 0
			for i in 120 * 25:
				var u := (Vector2(s.pos.x, s.pos.z) - (t.a if sens == 0 else t.b)).dot(d); loin = maxf(loin, u)
				var v := absf((Vector2(s.pos.x, s.pos.z) - t.a).dot(t.n)); var k := u > 0.5 and u < t.long - 0.5
				if k: vu += 1; bas = maxf(bas, s.pos.y - t.sol(s.pos.x, s.pos.z)); if v > t.l or not m.core.sous: mal += 1; print("ERREUR sens %d essai %d : hors du tunnel, u %.1f v %.1f sous %s" % [sens, e, u, v, m.core.sous]); break
				if s.grounded: dy = maxf(dy, absf(s.pos.y - py))
				py = s.pos.y
				if u > t.long + 6.0: fini = true; break
				s.step(1.0 / 120.0, {"steer": clampf(wrapf(atan2(d.x, d.y) - s.yaw, -PI, PI) * -2.0, -1, 1), "tuck": 1.0, "brake": 0.0, "push": 1.0, "jump": saute and i % 90 < 45})
			print("sens %d essai %d : %s, %.0f m, %.1f m au-dessus du sol au plus, marche la plus haute %.2f m, chute %s" % [sens, e, "traversé" if fini else "PAS TRAVERSÉ", loin, bas, dy, s.crash_t > 0.0])
			if not fini or vu == 0 or dy > 0.6: mal += 1
	# par-dessus, en travers
	for e in 5:
		var c := t.a.lerp(t.b, 0.18 + 0.16 * e); var d := -t.n; var o := c - d * 14.0
		s.place(o.x, o.y, atan2(d.x, d.y)); s.vel = Vector3(d.x, 0, d.y) * 9.0; var pire := 9.0
		for i in 120 * 4:
			s.step(1.0 / 120.0, {"steer": 0.0, "tuck": 0.0, "brake": 0.0, "push": 0.0, "jump": false})
			if t.dedans(s.pos.x, s.pos.z): pire = minf(pire, s.pos.y - t.sol(s.pos.x, s.pos.z))
		print("dessus %d : au plus bas %.1f m au-dessus du sol du tunnel" % [e, pire])
		if pire < t.h: mal += 1
	print("tunnel : %d défaut(s)" % mal); quit()
