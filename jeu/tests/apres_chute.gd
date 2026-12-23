extends SceneTree
# apres_chute.gd : une chute en plein saut, ou un retour sur la piste (T) en l'air, ne laisse pas le saut « préparé » : sinon la bosse suivante, prise flèche tenue, faisait un demi-tour tout seul
func _initialize() -> void:
	var m = load("res://main.tscn").instantiate(); root.add_child(m); await process_frame; m.set_process(false); var s: Skier = m.skier; var bad := 0
	s.hf = load(get_script().resource_path.get_base_dir() + "/pente.gd").new(); s.forest.xs.fill(1e6); s.rocks = null; s.solids = null; s.station = null; s.parc = null; s.hf.tilt = 12.0
	var Z := {"steer": 0.0, "tuck": 0.0, "brake": 0.0, "push": 0.0, "jump": false, "flip": 0.0}
	for cas in ["rien", "chute en l'air", "retour en l'air"]:
		for sens in [-1.0, 1.0]:
			s.hf.amp = 0.0; s.place(0.0, 0.0, 0.0); s.vel = Vector3(0, 0, 14)
			if cas != "rien":
				for i in 20: s.step(1.0 / 120.0, Z.merged({"jump": true}, true))
				for i in 20: s.step(1.0 / 120.0, Z)
				if cas == "chute en l'air":
					s._crash("essai")
					for i in 1200: s.step(1.0 / 120.0, Z.merged({"push": 1.0 if i % 60 < 30 else 0.0}, true)); if s.crash_t <= 0.0: break
			var g := s._popped; s.place(0.0, 0.0, 0.0) if cas == "retour en l'air" else null; g = s._popped; s.events.clear()
			if g: bad += 1
			print("APRES %s %s : saut préparé encore noté %s" % ["NON" if g else "ok ", cas, g])
	print("APRES bilan : %d défauts" % bad); quit()
