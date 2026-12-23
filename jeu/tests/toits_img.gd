extends SceneTree
# images d'un skieur sur un toit, un câble ou un siège : SP = fichier « toit|fil|siege x z cap vitesse(m/s) retard(s) » par ligne ; OUTF_n.png
func _initialize() -> void:
	var m = load("res://main.tscn").instantiate(); root.add_child(m); await process_frame
	m.menu.close(); m._first_run = false; m._hint_t = 0.0; var k := 0; var s: Skier = m.skier; const DT := 1.0 / 120.0
	for l in FileAccess.get_file_as_string(OS.get_environment("SP")).strip_edges().split("\n"):
		var a := l.split(" "); var y := float(a[3]); var d := Vector2(sin(y), cos(y)); var p := Vector2(float(a[1]), float(a[2])); var b := p - d * 12.0; var ok := false; var tries := 0
		while not ok and tries < 24:                          # le siège n'est pas toujours là : on essaie toutes les 0,2 s
			tries += 1; m._depart(Vector3(b.x, 0, b.y), y); s.vel = Vector3(d.x, 0, d.y) * float(a[4]); s.safe = 0.0; s.events.clear(); m.station._t += 0.2
			for i in 1200:
				var u := (Vector2(s.pos.x, s.pos.z) - p).dot(d); m.station._t += DT; s.step(DT, {"steer": 0.0, "tuck": 0.0, "brake": 0.0, "push": 0.0, "jump": u < -0.2 and u > -8.0 and not ok, "flip": 0.0})
				if s.crash_t > 0.0 or (u > 60.0 and not ok): break
				if not ok and (s.riding and (a[0] != "siege" or s.rail.has("arc")) if a[0] != "toit" else s.grounded and s.on_rock == 2): ok = true; tries = i
				if ok and i > tries + float(a[5]) * 120.0: break
			if ok: break
		m.cam_pos = Vector3.ZERO; print("%s : %s, en %s, vitesse %.1f" % [l, ok, s.pos, s.speed()])
		for i in int(OS.get_environment("IMG") if OS.has_environment("IMG") else "14"): await process_frame
		print("   image : au sol %s, matière %d, rail %s" % [s.grounded, s.on_rock, s.rail.get("nom", "")])
		root.get_texture().get_image().save_png("%s_%d.png" % [OS.get_environment("OUTF"), k]); k += 1
	quit()
