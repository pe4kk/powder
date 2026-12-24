extends SceneTree
# bords.gd : se poser pile sur un bord de piste, dans quatre sens, de trois hauteurs
func _initialize() -> void:
	var m = load("res://main.tscn").instantiate(); root.add_child(m); await process_frame; m.set_process(false); m.set_physics_process(false); m.menu.close(); var s: Skier = m.skier; seed(7)
	var B := []; var pi: Array = m.features.pistes.filter(func(p): return not p.area and p.pts.size() > 2)
	while B.size() < 200:
		var p: Dictionary = pi[randi() % pi.size()]; var i: int = randi() % (p.pts.size() - 1); var a := Vector2(p.pts[i][0], p.pts[i][1]); var b := Vector2(p.pts[i + 1][0], p.pts[i + 1][1]); var o: Vector2 = a.lerp(b, randf()); var t := (b - a).normalized(); if m.core.height(a.x, a.y) < m.core.height(b.x, b.y): t = -t
		var w := Vector2(-t.y, t.x) * (1.0 if randf() < 0.5 else -1.0)
		for r in range(3, 24):
			var q := o + w * r
			if m.mask.piste(q.x, q.y) < 0.46:
				if m.forest.nearest(q.x, q.y, 8.0).d > 6.0 and m.core.normal(q.x, q.y).y > 0.85: B.append([q, w, t])
				break
	for H in [8.0, 16.0, 30.0]:
		for v in [6.0, 16.0]:
			var ch := {}; var n := 0
			for e in B:
				for k in 4:
					var d: Vector2 = [e[2], e[1], -e[1], (e[2] + e[1]).normalized()][k]; s.place(e[0].x, e[0].y, atan2(d.x, d.y)); s._take_off(); s.pos = Vector3(e[0].x, m.core.height(e[0].x, e[0].y) + 0.05, e[0].y); s.vel = Vector3(d.x * v, -sqrt(2.0 * 9.81 * H), d.y * v); s.air_time = 2.0; s.big = true; s.meant = true; s.safe = 0.0; s.crash_msg = ""; n += 1
					for i in 60:
						s.step(1.0 / 120.0, {"steer": 0.0, "tuck": 0.0, "brake": 0.0, "push": 0.0, "jump": false, "flip": 0.0})
						if s.crash_t > 0.0: ch[s.crash_msg] = ch.get(s.crash_msg, 0) + 1; break
			print("BORDS %2.0f m, %2.0f km/h : %d essais, chutes %s" % [H, v * 3.6, n, ch])
	quit()
