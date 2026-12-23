extends SceneTree
# tout_droit.gd : skieur lâché sans toucher à la direction, en schuss et debout, sur les pistes droites ; dérive du cap (skis) et de la trajectoire
func _initialize() -> void:
	var m = load("res://main.tscn").instantiate(); root.add_child(m); await process_frame
	m.set_process(false); m.menu.close(); var s: Skier = m.skier; var hf: HeightField = m.core
	var want := OS.get_cmdline_user_args()      # noms de pistes, sinon toutes
	for nm in ["Kilomètre Lancé", "Mont-Blanc", "Belvédère", "Arpette", "Cachette", "Aiguille Rouge", "Lanches"]:
		if not want.is_empty() and not want.has(nm.replace(" ", "_")): continue
		for tk in [1.0, 0.0]:
			for v0 in [30.0, 105.0]:
				var n := 0; var worst := 0.0; var sum := 0.0; var trk := 0.0; var mean := 0.0; var steps := 0; var vx := 0.0; var air := 0; var at := Vector2.ZERO
				for q in m.features.pistes:
					if q.name != nm or q.get("area", false): continue
					for i in range(0, q.pts.size() - 1):
						var a := Vector2(q.pts[i][0], q.pts[i][1]); if not hf.inside(a.x, a.y, 200.0) or hf.parc_box.has_point(a): continue
						var d := (Vector2(q.pts[i + 1][0], q.pts[i + 1][1]) - a).normalized(); if hf.height(a.x + d.x * 10.0, a.y + d.y * 10.0) > hf.height(a.x, a.y): d = -d
						var yaw := atan2(d.x, d.y); s.place(a.x, a.y, yaw); s.vel = Vector3(d.x, 0, d.y) * v0 / 3.6; s.events.clear(); n += 1; var dm := 0.0; var tm := 0.0
						for k in 120 * 12:
							s.step(1.0 / 120.0, {"steer": 0.0, "tuck": tk, "brake": 0.0, "push": tk, "jump": false, "flip": 0.0})
							if s.crash_t > 0.0 or s.wobble > 0.3 or s._branch > 0.0 or m.mask.piste(s.pos.x, s.pos.z) < 0.5 or s.speed() < 2.0: break      # sorti de la piste ou touché quelque chose
							s.events.clear(); steps += 1; vx = maxf(vx, s.speed() * 3.6); if not s.grounded: air += 1
							dm = maxf(dm, absf(wrapf(s.yaw - yaw, -PI, PI))); if s.speed() > 5.0: var sd := absf(wrapf(atan2(s.vel.x, s.vel.z) - s.yaw, -PI, PI)); tm = maxf(tm, sd); mean += rad_to_deg(sd)
						sum += rad_to_deg(dm); trk = maxf(trk, rad_to_deg(tm)); if rad_to_deg(dm) > worst: worst = rad_to_deg(dm); at = a
				print("DROIT %-16s %s lancé à %3.0f : %3d essais, %5.1f s chacun, max %3.0f km/h, en l'air %4.1f s ; dérive du cap moyenne %5.2f°, pire %5.2f° ; trajectoire en travers des skis : moyenne %.2f°, au pire %4.1f°" % [nm, "schuss" if tk > 0.5 else "debout", v0, n, steps / 120.0 / maxi(1, n), vx, air / 120.0, sum / maxi(1, n), worst, mean / maxi(1, steps), trk])
	quit()
