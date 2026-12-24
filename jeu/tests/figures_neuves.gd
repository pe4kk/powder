extends "res://tests/figures_dures.gd"
# figures_neuves.gd [i/n] [--clefs=misty540,…] : comme figures_dures, pour Misty, Rodeo, Rewind, Late, grabs de V et très grandes rotations. Chaque figure est cherchée sur les tables du snowpark et les grandes falaises, sans élan puis avec + 30 % ;
# dès qu'elle passe, vingt essais maladroits (± 0,08 s) au même endroit. Une figure jamais posée ici n'a rien à faire dans la collection.
func _geste(q: Array, kmh: float, c: Dictionary, elan: float, err := 0.0) -> Dictionary:
	var d := Vector2(sin(q[1]), cos(q[1])); var back: float = q[4] if q.size() > 4 else 14.0; var falaise := q.size() > 4; s.place(q[0].x - d.x * back, q[0].y - d.y * back, q[1]); s.air_time = 0.0; s.vel = Vector3(d.x, 0, d.y) * kmh * (1.0 + elan) / 3.6; s.events.clear(); s.safe = 0.0
	if elan > 0.0: s.elans = [[elan, 60.0]]; s.elan_k = 1.0 + elan
	var e1 := rng.randf_range(-err, err); var e2 := rng.randf_range(-err, err); var flew := false; var tot := 0.0; var tourne := false; var rot: int = c.get("rot", 0); var fl: int = c.get("fl", 0); var g: Array = c.get("g", [])
	for i in 1500:
		var u: float = (Vector2(s.pos.x, s.pos.z) - q[0]).dot(d); var o := {}
		if s.grounded: o.jump = u > -8.0 and u < -0.3 and not flew; o.tuck = 1.0 if falaise else 0.0; flew = flew and not falaise
		else:
			flew = true; var t := s.air_time; if t < 0.02: tot = s.eta
			var t0: float = maxf(0.84, tot * 0.47 + 0.02) if c.get("late", false) else 0.06; t0 += maxf(0.0, e1); var tete := absf(s._flips) + absf(s.flip); var fin := absf(s.spin_v) * (0.10 + e2)
			if t > t0 and fl > 0 and tete < TAU * fl - 0.9: o.flip = c.sens
			if c.has("puis"):
				if not tourne: tourne = absf(s.spin) + fin > rot * PI - 0.15
				if t > t0: o.steer = 1.0 if not tourne else -1.0 if absf(s.spin - s._sp_min) + fin < c.puis * PI - 0.35 else 0.0
			elif t > t0 and (not c.get("apres", false) or tete > 2.9) and absf(s.spin) + fin < rot * PI - 0.35: o.steer = 1.0
			if g.size() > 0 and t > 0.22 and s.eta > 0.32: var pas := maxf(0.34, (tot - 0.75) / g.size()); var k := int((t - 0.22) / pas); if k < g.size() and (t - 0.22) - k * pas > 0.07 or k == 0: o["grab2" if g[mini(k, g.size() - 1)] == 1 else "jump"] = true
		s.step(DT, _inp(o))
		if s.events.has("crash"): return {"ok": false, "why": s.crash_msg}
		if s.events.has("jumped") and flew and (not falaise or s.jump_info.t > 1.5): var r := {"ok": true, "j": s.jump_info, "t": s.jump_info.t}; f.done.clear(); f.jump(s.jump_info, 900, false, 0); r.keys = f.done.keys(); return r
		s.events.clear()
		if u > 260.0: break
	return {"ok": false, "why": "rien"}

func _initialize() -> void:
	m = load("res://main.tscn").instantiate(); root.add_child(m); await process_frame; m.set_process(false); m.menu.close(); s = m.skier; f = m.figures; f.save = false; m.monde.save = false; rng.seed = 5
	var part := [0, 1]; for x in OS.get_cmdline_user_args(): if x.contains("/") and not x.begins_with("--"): part = [int(x.split("/")[0]), int(x.split("/")[1])]
	var P := {}
	for r in [2, 3, 4, 5, 6]: P["misty%d" % (r * 180)] = {"rot": r, "fl": 1, "sens": 1.0}
	for e in [["dmisty720", 4, 2], ["dmisty1080", 6, 2], ["tmisty1080", 6, 3], ["tmisty1440", 8, 3]]: P[e[0]] = {"rot": e[1], "fl": e[2], "sens": 1.0, "g": [0] if e[2] == 3 else []}
	for e in [["rodeo360", 2, 1], ["rodeo540", 3, 1], ["rodeo720", 4, 1], ["drodeo720", 4, 2], ["drodeo1080", 6, 2]]: P[e[0]] = {"rot": e[1], "fl": e[2], "sens": -1.0, "apres": true}
	for e in [[1, 1], [1, 2], [2, 2], [3, 3], [4, 4]]: P["rewind%d" % ((e[0] + e[1]) * 180)] = {"rot": e[0], "puis": e[1]}
	P.rewindsalto = {"rot": 1, "puis": 1, "fl": 1, "sens": -1.0}
	for r in [2, 4]: P["late%d" % (r * 180)] = {"rot": r, "late": true}
	P.lateback = {"fl": 1, "sens": -1.0, "late": true}; P.latefront = {"fl": 1, "sens": 1.0, "late": true}; P.latecork = {"fl": 1, "rot": 2, "sens": -1.0, "late": true}; P.latedouble = {"fl": 2, "sens": -1.0, "late": true}
	P.japan = {"g": [1]}; P.nose = {"g": [1, 1]}; P.blunt = {"g": [1, 1, 1]}; P.octo = {"g": [1, 1, 1, 1]}; P.cinqgrabs = {"g": [0, 1, 0, 1, 0, 1]}; P.truck = {"g": [0, 0, 0, 0]}; P.troisgrabs = {"g": [0, 0, 0]}
	for r in [13, 14, 15, 16, 18]: P["%d" % (r * 180)] = {"rot": r, "g": [0]}
	for e in [["cinqback", 0, 5], ["dcorkdeux", 4, 2]]: P[e[0]] = {"rot": e[1], "fl": e[2], "sens": -1.0, "g": [0, 0] if e[0] == "dcorkdeux" else [0]}
	P["1440deux"] = {"rot": 8, "g": [0, 0]}; P["1080deux"] = {"rot": 6, "g": [0, 0]}
	var spots := []; for e in m.parc.mods: if e.kind == "table": spots.append([e.o, e.yaw, 76.0, "table " + e.ligne])
	for q in GRANDS: spots += _elans(q).slice(0, 1)
	var want := str(m.args.get("clefs", "")).split(",", false); var i := -1; var jamais := []
	for k in P:
		i += 1
		if i % part[1] != part[0] or want.size() > 0 and not k in want: continue
		var n := 0; var ok := 0; var best := {}; var why := {}; var parc := 0
		for elan in [0.0, 0.3]:
			for q in spots:
				var r := _geste(q, q[2], P[k], elan); n += 1
				if r.ok and k in r.keys:
					ok += 1; parc += int(str(q[3]).begins_with("table"))
					if best.is_empty() or r.t < best.t: best = {"t": r.t, "q": q, "e": elan, "nom": r.j.trick.name, "pts": r.j.trick.pts}
				else: var w: String = r.why if not r.ok else r.j.trick.name; why[w] = why.get(w, 0) + 1
		if best.is_empty(): jamais.append(k); print("NEUVES| %s | JAMAIS sur %d | %s" % [k, n, why]); continue
		var mal := 0; for z in 20: var r := _geste(best.q, best.q[2], P[k], best.e, 0.08); mal += int(r.ok and k in r.keys)
		print("NEUVES| %s | %d sur %d (snowpark %d) | au plus court %.2f s, élan %d %%, %s | maladroit %d / 20 | %s, %d points" % [k, ok, n, parc, best.t, best.e * 100, best.q[3], mal, best.nom, best.pts])
	print("NEUVES bilan : jamais posées %s" % [jamais]); quit()
