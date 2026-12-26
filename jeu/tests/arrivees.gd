extends SceneTree
# arrivees.gd : touche E, remontée par remontée : distance entre le sommet et l'endroit où l'on arrive, puis 5 s de glisse tout droit (chute, arrêt, sortie d'un mur)
func _initialize() -> void:
	var m = load("res://main.tscn").instantiate(); root.add_child(m); await process_frame; m.menu.close(); m.set_process(false); var bad := 0
	for i in m.lifts.size():
		var l: Dictionary = m.lifts[i]; if l.has("line"): continue
		var v: Array = m._start_near(l.top, str(l.name)); var t0 := Time.get_ticks_usec(); m._spawn_at_lift(i); var ms := (Time.get_ticks_usec() - t0) / 1000.0
		var p: Vector3 = m.skier.pos; var d := Vector2(p.x, p.z).distance_to(l.top); var chute := ""
		for k in 600:
			m.skier.step(1.0 / 120.0, {"steer": 0.0, "tuck": 0.0, "brake": 0.0, "push": 1.0 if m.skier.speed() < 4.0 else 0.0, "jump": false, "flip": 0.0})
			if m.skier.crash_t > 0.0: chute = "chute " + str(m.skier.crash_why) if "crash_why" in m.skier else "chute"; break
		var loin: float = m.skier.pos.distance_to(p); var faux: bool = (d > 62.0 and l.name != "Snow Park") or chute != "" or loin < 8.0; bad += int(faux)
		print("ARRIVÉE %-26s à %3.0f m (avant %3.0f m), %.0f ms, %3.0f m en 5 s, piste %.1f %s%s" % [l.name, d, Vector2(v[0].x, v[0].z).distance_to(l.top), ms, loin, m.mask.piste(p.x, p.z), chute, "   DÉFAUT" if faux else ""])
	print("ARRIVÉES bilan : %d défauts" % bad); quit()
