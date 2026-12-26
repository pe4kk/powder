extends SceneTree
# camera_foret.gd [--part=i/n] : un robot descend en forêt, à trois allures ; la caméra bondit-elle quand un arbre passe entre elle et lui ?
# Bond : elle se rapproche ou s'éloigne du skieur de plus de 0,9 m en un quart de seconde. Compte aussi les images où l'œil est dans un tronc, et celles où il est dans un rocher.
const DT := 1.0 / 60.0
func _initialize() -> void:
	var m = load("res://main.tscn").instantiate(); root.add_child(m); await process_frame; m.menu.close(); m.set_process(false); seed(5)
	var pt := String(m.args.get("part", "0/1")).split("/"); var fin := Time.get_ticks_msec() + 60000; var tot := {}
	for vmax: float in [5.0, 11.0, 19.0]:
		var n := 0; var bonds := 0; var tronc := 0; var roc := 0; var pire := 0.0; var secousse := 0.0; var essais := 0
		var rng := RandomNumberGenerator.new(); rng.seed = 77 + int(pt[0]); var stop := Time.get_ticks_msec() + 14000
		while Time.get_ticks_msec() < stop and essais < 400:
			var i := rng.randi_range(0, m.forest.count - 1); var c := Vector2(m.forest.xs[i], m.forest.zs[i])
			c += Vector2.from_angle(rng.randf() * TAU) * 6.0
			if m.mask.forest(c.x, c.y) < 0.5 or not m.core.inside(c.x, c.y, 150.0) or m.forest.nearest(c.x, c.y, 2.5).i >= 0: continue
			var g: Vector3 = m.core.base_normal(c.x, c.y); if Vector2(g.x, g.z).length() < 0.15: continue
			essais += 1; m.skier.place(c.x, c.y, atan2(g.x, g.z)); m.skier.vel = Vector3(g.x, 0, g.z).normalized() * vmax * 0.7; m.v_pos = m.skier.pos; m._update_camera(DT, true)
			var hist := []; var v0 := 0.0
			for k in 60 * 9:
				var s: Skier = m.skier; var h := Vector2(s.pos.x, s.pos.z); var best := 0.0; var bs := 1e9     # il choisit la voie la plus libre
				for a: float in [-0.7, -0.45, -0.2, 0.0, 0.2, 0.45, 0.7]:
					var d := Vector2(sin(s.yaw + a), cos(s.yaw + a)); var co: float = absf(a) * 1.2 + (m.core.height(h.x + d.x * 10.0, h.y + d.y * 10.0) - s.pos.y) * 0.25
					for u: float in [3.0, 6.0, 10.0, 14.0]: var t: Dictionary = m.forest.nearest(h.x + d.x * u, h.y + d.y * u, 2.4); co += (2.4 - t.d) * 3.0 / (u * 0.2 + 1.0) if t.i >= 0 else 0.0
					if co < bs: bs = co; best = a
				for z in 2: s.step(DT * 0.5, {"steer": clampf(-best * 2.0, -1, 1), "tuck": 0.0, "brake": 1.0 if s.speed() > vmax else 0.0, "push": 1.0 if s.speed() < vmax * 0.5 else 0.0, "jump": false, "flip": 0.0})
				if s.crash_t > 0.0: break
				m.v_pos = s.pos; m._update_camera(DT, false); n += 1; var e: Vector3 = m.cam_pos; var dist := e.distance_to(m.v_pos); hist.append(dist)
				if hist.size() > 15:
					var sa: float = absf(dist - hist[-16]); pire = maxf(pire, sa); if sa > 0.9: bonds += 1
					var v: float = (dist - hist[-2]) / DT; secousse += absf(v - v0); v0 = v
				var t2: Dictionary = m.forest.nearest(e.x, e.z, 1.0)
				if t2.i >= 0 and t2.d < 0.35: tronc += 1
				if m.rocks.probe(e, 0.1) != Vector3.ZERO: roc += 1
		print("CAMFORET %2.0f m/s : %d essais, %d images ; bonds %.2f %%, pire %.2f m, à-coups %.3f m/s par image ; dans un tronc %.2f %%, dans un rocher %.2f %%" % [vmax, essais, n, 100.0 * bonds / n, pire, secousse / n, 100.0 * tronc / n, 100.0 * roc / n])
	quit()
