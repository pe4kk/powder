extends SceneTree
# bâtons après une chute : vitesse de la pointe par rapport au corps, angle par image, pendant qu'il se relève et repart
func _initialize() -> void:
	Relais.coupe = true; seed(5); var m = load("res://main.tscn").instantiate(); root.add_child(m); await process_frame; m.set_process(false); m.set_physics_process(false); m.menu.close(); m._first_run = false; var s: Skier = m.skier; var pires := []; var l := []
	for k in 24:
		var x := -1120.0 + (k % 6) * 6.0; var cap := -1.86 + randf_range(-0.5, 0.5); s.place(x, 4608.0 + (k / 6) * 5.0, cap); s.vel = Vector3(sin(cap), 0, cos(cap)) * randf_range(7, 18); m._sync_view(1.0); m._update_body(1.0)
		for i in 40: _pas(m, s, 0.0)
		s._crash("essai", s.vel); var av := [null, null]; var pire := 0.0; var quand := ""
		for i in 420:
			_pas(m, s, 0.0 if i < 300 else sin(i * 0.1))
			for q in 2:
				var P: Node3D = m.body.poles[q]; var d := -P.global_basis.y.normalized()
				if av[q] != null: var g := rad_to_deg((av[q] as Vector3).angle_to(d)); if (s.rising or s.crash_t <= 0.0) and g > pire: pire = g; quand = "image %d relève %s chute %.2f" % [i, s.rising, s.crash_t]
				av[q] = d
		l.append(pire); if pire > 14.0: pires.append([k, snappedf(pire, 0.1), quand])
	l.sort(); print("FOUET angle par image (60/s), après la chute : médiane %.1f°, pire %.1f° ; plus de 14° : %d sur %d %s" % [l[l.size() / 2], l[-1], pires.size(), l.size(), pires.slice(0, 4)]); quit()
func _pas(m, s: Skier, st: float) -> void:
	for j in 2: s.step(1.0 / 120.0, {"steer": st, "tuck": 0.0, "brake": 0.0, "push": 0.0, "jump": false, "flip": 0.0})
	m._sync_view(1.0); m._update_body(1.0 / 60.0); s.events.clear()
