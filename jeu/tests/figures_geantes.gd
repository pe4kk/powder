extends "res://tests/figures_dures.gd"
# figures_geantes.gd [i/n] [--de=5] [--jusqua=8] [--elans=0,50,75,100] [--vite : un seul tour de vrille] : corks (et saltos arrière, avec --droit) de cinq saltos et plus. Avec combien d'élan, et sur quelle falaise, un robot peut-il les poser ?
# Pour chacun, l'élan le plus petit qui suffit, puis vingt essais maladroits (± 0,08 s) au même endroit.
func _geant(q: Array, elan: float, rot: int, fl: int, err := 0.0) -> Dictionary:
	var d := Vector2(sin(q[1]), cos(q[1])); var back: float = q[4] if q.size() > 4 else 14.0; var falaise := q.size() > 4; s.place(q[0].x - d.x * back, q[0].y - d.y * back, q[1]); s.air_time = 0.0; s.vel = Vector3(d.x, 0, d.y) * q[2] * (1.0 + elan) / 3.6; s.events.clear(); s.safe = 0.0
	s.elans = [[elan, 60.0]] if elan > 0.0 else []; s.elan_k = 1.0 + elan; s.grabs = {}
	var e1 := rng.randf_range(-err, err); var e2 := rng.randf_range(-err, err); var e3 := rng.randf_range(-err, err); var flew := false
	for i in 2400:
		var u: float = (Vector2(s.pos.x, s.pos.z) - q[0]).dot(d); var o := {}
		if s.grounded: o.jump = u > -8.0 and u < -0.3 and not flew; o.tuck = 1.0 if falaise else 0.0; flew = flew and not falaise
		else:
			flew = true; var t := s.air_time
			if t > 0.06 + maxf(0.0, e1):
				if absf(s._flips) + absf(s.flip) < TAU * fl - 0.9 + e3 * 5.0: o.flip = -1.0
				if absf(s.spin) + absf(s.spin_v) * (0.10 + e2) < rot * PI - 0.35: o.steer = 1.0
			o.jump = t > 0.22 and s.eta > 0.32
		s.step(DT, _inp(o))
		if s.events.has("crash"): return {"ok": false, "why": s.crash_msg}
		if s.events.has("jumped") and flew and (not falaise or s.jump_info.t > 1.5): f.done.clear(); f.jump(s.jump_info, 900, false, 0); return {"ok": f.done.has("x%d%s" % [fl, "cork" if rot > 1 else "back"] if fl > 5 or rot > 1 else "cinqback") and s.jump_info.trick.flips == fl and s.jump_info.trick.deg == rot * 180, "why": s.jump_info.trick.name, "j": s.jump_info, "t": s.jump_info.t}
		s.events.clear()
		if u > 700.0: break
	return {"ok": false, "why": "rien"}

func _initialize() -> void:
	m = load("res://main.tscn").instantiate(); root.add_child(m); await process_frame; m.set_process(false); m.menu.close(); s = m.skier; f = m.figures; f.save = false; m.monde.save = false; rng.seed = 7
	var part := [0, 1]; for x in OS.get_cmdline_user_args(): if x.contains("/") and not x.begins_with("--"): part = [int(x.split("/")[0]), int(x.split("/")[1])]
	var haut := int(m.args.get("jusqua", 8)); var elans: Array = Array(str(m.args.get("elans", "0,25,50,75,100,150,200")).split(",")).map(func(x): return float(x) / 100.0); var droit: bool = m.args.has("droit")
	var spots := []; for e in m.parc.mods: if e.kind == "table": spots.append([e.o, e.yaw, 76.0, "table " + e.ligne])
	for q in GRANDS: spots += _elans(q).slice(0, 3)
	var i := -1
	for fl in range(int(m.args.get("de", 5)), haut + 1):
		for rot in ([0] if droit else [2, 2 * fl] if not m.args.has("vite") else [2]):
			i += 1
			if i % part[1] != part[0]: continue
			var dit := false; var why := {}
			for el in elans:
				var ok := []
				for q in spots:
					var r := _geant(q, el, rot, fl)
					if r.ok: ok.append([r.t, q, r.j.trick])
					else: why[r.why] = why.get(r.why, 0) + 1
				if ok.is_empty(): continue
				var best := [-1, []]
				for b in ok:
					var mal := 0; for z in 20: mal += int(_geant(b[1], el, rot, fl, 0.08).ok)
					if mal > best[0]: best = [mal, b]
				var b: Array = best[1]; dit = true
				print("GEANTES| %d saltos, %d | élan %d %% | %d endroits sur %d | le plus sûr : %.2f s, %s, maladroit %d / 20 | %s, %d points" % [fl, rot * 180, el * 100, ok.size(), spots.size(), b[0], b[1][3], best[0], b[2].name, b[2].pts])
			if not dit: print("GEANTES| %d saltos, %d | JAMAIS | %s" % [fl, rot * 180, why])
	print("GEANTES fini"); quit()
