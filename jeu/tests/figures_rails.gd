extends "res://tests/figures_dures.gd"
# 450 out et salto out, sur chaque rail et box
func _sort(r: Dictionary, kmh: float, back: float, quart: float, salto: float) -> Array:
	var q: Vector2 = r.o - r.f * 14.0; s.place(q.x, q.y, r.yaw); s.switch = false; s.vel = Vector3(r.f.x, 0, r.f.y) * kmh / 3.6; s.events.clear(); s.safe = 0.0; var on := false; var jete := false
	for i in 900:
		var u: float = (Vector2(s.pos.x, s.pos.z) - r.o).dot(r.f); var o := {}
		if s.riding: on = true; o.steer = 1.0 if quart > 0.0 and u > r.len * 0.5 else 0.0; o.jump = u > r.len * 0.55
		elif not on: o.jump = s.grounded and u > -back - 6.0 and u < -back
		elif not s.grounded:
			jete = true; o.steer = 1.0 if quart > 0.0 and absf(s.spin) + absf(s.spin_v) * 0.10 < quart * PI / 2.0 - 0.3 else 0.0
			if salto != 0.0 and s.air_time > 0.04 and absf(s._flips) + absf(s.flip) < TAU - 0.9: o.flip = salto
		s.step(DT, _inp(o))
		if s.events.has("crash"): return ["chute " + s.crash_msg]
		if s.events.has("jumped") and jete: f.done.clear(); f.jump(s.jump_info, 300, false, 0); return f.done.keys()
		s.events.clear()
	return ["rien" if on else "pas monté"]
func _initialize() -> void:
	m = load("res://main.tscn").instantiate(); root.add_child(m); await process_frame; m.set_process(false); m.menu.close(); s = m.skier; f = m.figures; f.save = false; m.monde.save = false
	for c in [["out450", 5.0, 0.0], ["saltout", 0.0, -1.0], ["saltout", 0.0, 1.0]]:
		var ok := 0; var n := 0; var why := {}
		for rr in m.parc.rails:
			for v in [40.0, 50.0, 60.0]:
				for b in [0.0, 2.5]:
					var k := _sort(rr, v, b, c[1], c[2]); n += 1
					if c[0] in k: ok += 1
					else: why[str(k)] = why.get(str(k), 0) + 1
		print("RAILS| %s %s : %d sur %d | %s" % [c[0], c[2], ok, n, why])
	quit()
