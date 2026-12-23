extends SceneTree
# figures_dures.gd [i/n] [--extremes] [--clefs=2160,qcork1800] : un robot cherche où et comment chaque figure en l'air est possible (tables du snowpark, puis les plus grands sauts naturels), et combien de fois elle passe
# quand il se trompe un peu (±0,08 s sur chaque geste). Sans « i/n », tout. Une figure jamais posée ici n'a rien à faire dans la collection.
const DT := 1.0 / 120.0
var m; var s: Skier; var f: Figures; var rng := RandomNumberGenerator.new()
func _inp(o := {}) -> Dictionary: return {"steer": 0.0, "tuck": 0.0, "brake": 0.0, "push": 0.0, "jump": false, "flip": 0.0}.merged(o, true)

## un saut ; c = {rot : demi-tours visés, flips, sens, grabs : nombre, tenu : grab tenu sans lâcher, sw} ; err = maladresse (s). Rend les clefs cochées
func _saut(q: Array, kmh: float, c: Dictionary, err := 0.0) -> Dictionary:
	var d := Vector2(sin(q[1]), cos(q[1])); var back: float = q[4] if q.size() > 4 else 14.0; s.place(q[0].x - d.x * back, q[0].y - d.y * back, q[1] + (PI if c.sw else 0.0)); s.switch = c.sw; s.air_time = 0.0; s.vel = Vector3(d.x, 0, d.y) * kmh / 3.6; s.events.clear(); s.safe = 0.0
	var e1 := rng.randf_range(-err, err); var e2 := rng.randf_range(-err, err); var e3 := rng.randf_range(-err, err); var flew := false; var vl := 0.0; var tot := 0.0
	for i in 1200:
		var u: float = (Vector2(s.pos.x, s.pos.z) - q[0]).dot(d); var air := not s.grounded; var o := {}
		if not air: o.jump = u > -8.0 and u < -0.3 and not flew; o.tuck = 1.0 if back != 14.0 or q.size() > 4 else 0.0; flew = flew and q.size() <= 4      # hors-piste : tout schuss, et un petit rebond avant le bord n'est pas le saut
		else:
			flew = true; var t := s.air_time; if t < 0.02: vl = s.speed() * 3.6; tot = s.eta
			if t > 0.05 + maxf(0.0, e1) and absf(s.spin) + absf(s.spin_v) * (0.10 + e2) < c.rot * PI - 0.35: o.steer = 1.0
			if t > 0.07 + maxf(0.0, e1) and (absf(s._flips) + absf(s.flip)) < TAU * c.flips - (0.9 if c.flips > 0 else 0.0): o.flip = c.sens
			if c.grabs > 0 and s.eta > 0.30 + e3 and t > 0.20: var k := int((t - 0.20) / maxf(0.3, (tot - 0.7) / c.grabs)); var w := (t - 0.20) - k * maxf(0.3, (tot - 0.7) / c.grabs); o.jump = w > 0.07 or k == 0 or k >= c.grabs
		s.step(DT, _inp(o))
		if s.events.has("crash"): return {"ok": false, "why": s.crash_msg, "v": vl, "t": s.air_time}
		if s.events.has("jumped") and flew and (q.size() <= 4 or s.jump_info.t > 1.5): var g := {"ok": true, "j": s.jump_info, "v": vl, "t": s.jump_info.t}; f.done.clear(); f.jump(s.jump_info, 900, false, 0); g.keys = f.done.keys(); return g
		s.events.clear()
		if u > 220.0: break
	return {"ok": false, "why": "rien", "v": vl, "t": 0.0}

## le meilleur élan de chaque falaise : reculs et vitesses essayés tout schuss sans figure ; ne garde que les vols posés, les trois plus longs
func _elans(q: Array) -> Array:
	var out := []
	for back in [0.5, 3.0, 8.0, 14.0, 22.0, 30.0]:
		for k in [0.86, 0.93, 1.0, 1.07]:
			var e := [Vector2(q[0], q[1]), q[2], q[3] * k, "hors-piste (%d, %d)" % [q[0], q[1]], back]; var g := _saut(e, e[2], {"rot": 0, "flips": 0, "grabs": 0, "sw": false, "sens": 1.0})
			if g.ok and g.t > 1.5: e.append(g.t); e.append(g.v); out.append(e)
	out.sort_custom(func(a, b): return a[5] > b[5]); return out.slice(0, 3)

## un rail : monté après « entre » quarts de tour, quitté au milieu skis en travers avec « sort » quarts de tour ; clefs cochées
func _rail(r: Dictionary, kmh: float, back: float, entre: float, sort: float, swaps: int, sw: bool) -> Array:
	var q: Vector2 = r.o - r.f * 14.0; s.place(q.x, q.y, r.yaw + (PI if sw else 0.0)); s.switch = sw; s.vel = Vector3(r.f.x, 0, r.f.y) * kmh / 3.6; s.events.clear(); s.safe = 0.0; var on := false; var got := []; var jete := false
	for i in 700:
		var u: float = (Vector2(s.pos.x, s.pos.z) - r.o).dot(r.f); var o := {}
		if s.riding: on = true; o.steer = 1.0 if int(u / r.len * (swaps + 1)) % 2 == 0 else -1.0; o.jump = sort > 0.0 and u > r.len * 0.35 and u < r.len * 0.75
		elif not on: o.jump = s.grounded and u > -back - 6.0 and u < -back; o.steer = 1.0 if not s.grounded and entre > 0.0 and absf(s.spin) + absf(s.spin_v) * 0.08 < entre * PI / 2.0 else 0.0
		elif not s.grounded: jete = true; o.steer = 1.0 if sort > 0.0 and absf(s.spin) + absf(s.spin_v) * 0.10 < sort * PI / 2.0 - 0.3 else 0.0
		s.step(DT, _inp(o))
		if s.events.has("crash"): break
		f.done.clear()
		if s.events.has("railed"): f.rail(s.rail_info, 300); got += f.done.keys()
		if s.events.has("jumped") and jete: f.jump(s.jump_info, 300, false, 0); got += f.done.keys().filter(func(k): return k.begins_with("out"))
		s.events.clear()
		if jete and s.grounded: break
	return got

func _rails() -> void:
	var res := {}; var n := 0
	for r in m.parc.rails: for kmh in [40.0, 50.0, 60.0]: for c in [[0.3, 0.0, 0.0, 0], [0.3, 0.0, 0.0, 1], [0.3, 0.0, 0.0, 2], [0.3, 0.0, 0.0, 3], [0.3, 0.0, 3.0, 0], [0.3, 0.0, 5.0, 0]] + [0.3, 3.0, 6.0].map(func(b): return [b, 2.0, 0.0, 0]) + [0.3, 3.0, 6.0].map(func(b): return [b, 3.0, 0.0, 0]) + [0.3, 3.0, 6.0].map(func(b): return [b, 5.0, 0.0, 0]) + [0.3, 3.0, 6.0].map(func(b): return [b, 7.0, 0.0, 0]): for sw in [false, true]:
		n += 1
		for k in _rail(r, kmh, c[0], c[1], c[2], c[3], sw):
			if not res.has(k): res[k] = [0, "%s %s s=%d à %d km/h, %s" % ["box" if r.box else "rail", r.ligne, roundi(m.parc.where(r.o).x), kmh, c]]
			res[k][0] += 1
	print("DURES %d passages de rail" % n)
	for k in res: print("DURES| %s | %s | %d fois | %s" % [k, Figures.nom(k), res[k][0], res[k][1]])

func _initialize() -> void:
	m = load("res://main.tscn").instantiate(); root.add_child(m); await process_frame; m.set_process(false); m.menu.close(); s = m.skier; f = m.figures; f.save = false; m.monde.save = false; rng.seed = 3
	var part := [0, 1]; var trace: bool = m.args.has("trace")
	for x in OS.get_cmdline_user_args(): if x.contains("/") and not x.begins_with("--"): part = [int(x.split("/")[0]), int(x.split("/")[1])]
	if part[0] == 0: _rails()
	# endroits : les tables aux vitesses qu'on y atteint (63 à 75 km/h à la lèvre), puis des falaises
	var spots := []
	for e in m.parc.mods: if e.kind == "table": for v in [72.0, 79.0, 86.0]: spots.append([e.o, e.yaw, v, "table " + e.ligne])
	for q in GRANDS:
		var el := _elans(q); spots += el
		if part[0] == 0: print("DURES élan (%d, %d) : " % [q[0], q[1]], ", ".join(el.map(func(e): return "%.2f s à %d km/h" % [e[5], e[6]])))
	var plans := []
	for sw in [false, true]:
		for rot in range(0, 13): plans.append([rot, 0, 0, sw]); if rot > 0: plans.append([rot, 0, 1, sw]); plans.append([rot, 0, 2, sw]); plans.append([rot, 0, 3, sw])
		for fl in range(1, 5): for rot in range(0, 13): if rot <= fl * 3 + 3: for g in [0, 1, 2]: plans.append([rot, fl, g, sw])
	if m.args.has("extremes"): plans = plans.filter(func(p): return p[0] >= 11 or p[1] == 4 or (p[1] == 1 and p[0] == 6))      # seulement les plus dures
	var want := str(m.args.get("clefs", "")).split(",", false); var res := {}; var n := 0
	for i in plans.size():
		if i % part[1] != part[0]: continue
		var p: Array = plans[i]
		for q in spots:
			for sens in ([-1.0, 1.0] if p[1] > 0 and p[0] < 2 else [-1.0]):
				var c := {"rot": p[0], "flips": p[1], "grabs": p[2], "sw": p[3], "sens": sens}; var r := _saut(q, q[2], c); n += 1
				if not r.ok: continue
				for k in r.keys:
					if not res.has(k): res[k] = {"n": 0, "tmin": 99.0}
					var e: Dictionary = res[k]; e.n += 1; if str(q[3]).begins_with("table"): e.parc = e.get("parc", 0) + 1
					if r.t < e.tmin: e.tmin = r.t; e.q = q; e.c = c; e.v = r.v; e.nom = r.j.trick.name; e.pts = r.j.trick.pts
	print("DURES %d sauts essayés, %d plans, %d endroits" % [n, plans.size() / part[1], spots.size()])
	
	for k in res:
		if want.size() > 0 and not k in want: continue
		var e: Dictionary = res[k]; var ok := 0; for i in 20: var r := _saut(e.q, e.q[2], e.c, 0.08); ok += int(r.ok and k in r.keys)
		print("DURES| %s | %s | posée %d fois (snowpark %d) | au plus court %.2f s à %d km/h, %s | maladroit %d / 20 | %d points | %s" % [k, Figures.nom(k), e.n, e.get("parc", 0), e.tmin, e.v, e.q[3], ok, e.pts, e.nom])
	quit()
# falaises et ruptures de pente où un robot tout schuss est vraiment arrivé à cette vitesse : x, z, cap, km/h, temps en l'air (s)
const GRANDS := [[4597.1, 1675.4, 1.809, 89.0, 5.89], [5965.8, 3282.8, -2.842, 97.0, 5.8], [2029.2, 5577.8, -2.547, 62.0, 4.62], [4861.1, 1911.5, 2.505, 60.0, 4.32], [2898.9, 1464.7, -1.765, 94.0, 4.26], [5252.5, 5859.6, 2.950, 60.0, 4.24], [1588.7, 75.7, 1.023, 88.0, 4.14], [4060.0, 6002.8, 0.104, 48.0, 4.05], [1740.4, 873.5, 2.681, 51.0, 3.97], [4530.0, 1741.0, 2.401, 87.0, 3.87], [4979.0, 3466.3, 2.082, 51.0, 3.87], [5658.3, 2598.9, 0.800, 78.0, 3.66], [-619.1, 5456.6, -1.840, 49.0, 3.58], [1840.4, 1133.0, 1.375, 61.0, 3.53], [2815.0, 3152.8, -3.014, 79.0, 3.45], [4300.9, 1007.3, 1.576, 98.0, 3.43]]
