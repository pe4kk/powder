extends SceneTree
# batons.gd : mains et bâtons ne sautent jamais. On joue plusieurs façons de skier et on mesure, d'une image à l'autre (60 par seconde), le déplacement des mains
# et des pointes par rapport au corps. Un geste vif fait 5 m/s pour la main ; au-delà de 12, elle se téléporte.
var m; var s: Skier
func _initialize() -> void:
	m = load("res://main.tscn").instantiate(); root.add_child(m); await process_frame; m.set_process(false); m.set_physics_process(false); m.menu.close(); s = m.skier
	var d := Vector2(-1, 0); var o := Vector2(136.0, 1105.0); var bad := 0
	for l in m.features.pistes: if l.name == "Belvédère" and l.pts.size() > 3: o = Vector2(l.pts[1][0], l.pts[1][1]); d = (Vector2(l.pts[2][0], l.pts[2][1]) - o).normalized(); break
	for c in ["tout droit", "pousse, gauche-droite rapide", "gauche-droite rapide", "gauche-droite lent", "schuss, gauche-droite", "frein, gauche-droite", "sauts"]:
		for v0 in [3.0, 8.0, 16.0]:
			s.place(o.x, o.y, atan2(d.x, d.y)); s.vel = Vector3(d.x, 0, d.y) * v0; m._sync_view(1.0); m._update_body(1.0); var der := {}; var pire := [0.0, 0.0]; var sauts := 0; var st := 0.0; var quand := [0.0, 0.0]
			for i in 60 * 9:
				var t := i / 60.0; var g := 0.0; var inp := {"steer": 0.0, "tuck": 0.0, "brake": 0.0, "push": 0.0, "jump": false, "flip": 0.0}
				if c.contains("rapide") or c.begins_with("schuss") or c.begins_with("frein"): g = 1.0 if fmod(t, 0.5) < 0.25 else -1.0
				if c.contains("lent"): g = 1.0 if fmod(t, 2.0) < 1.0 else -1.0
				if c.begins_with("pousse"): inp.push = 1.0
				if c.begins_with("schuss"): inp.push = 1.0; inp.tuck = 1.0
				if c.begins_with("frein"): inp.brake = 1.0
				if c == "sauts": inp.jump = fmod(t, 1.5) < 0.5
				st = move_toward(st, g, 7.0 / 60.0); inp.steer = st
				for h in 2: s.step(1.0 / 120.0, inp)
				s.events.clear(); m._sync_view(1.0); m._update_body(1.0 / 60.0)
				if s.crash_t > 0.0: break
				for k in 2:
					var e := "hand_l" if k == 1 else "hand_r"; var w: Vector3 = m.body.m2s.affine_inverse() * m.body._gpose(e).origin; var q: Vector3 = m.body.poles[k].transform * Vector3(0, -1.2, 0)
					if der.has(k) and i > 5:
						var a: float = w.distance_to(der[k][0]) * 60.0; var b: float = q.distance_to(der[k][1]) * 60.0
						if a > pire[0]: pire[0] = a; quand[0] = t
						if b > pire[1]: pire[1] = b; quand[1] = t
						if a > 12.0 or b > 24.0: sauts += 1; if m.args.has("trace"): print("  %s v0=%d t=%.2f main %.1f pointe %.1f fixe %s vite %.1f" % [c, v0, t, a, b, m.body._fixe[k] != null, s.speed()])
					der[k] = [w, q]
			bad += sauts; print("BATONS %s %-30s départ %2.0f m/s : main %5.1f m/s (à %.1f s), pointe %5.1f m/s (à %.1f s), téléportations %d" % ["ok     " if sauts == 0 else "DÉFAUT ", c, v0, pire[0], quand[0], pire[1], quand[1], sauts])
	print("BATONS bilan : %d téléportations" % bad); quit()
