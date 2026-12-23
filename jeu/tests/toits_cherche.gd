extends SceneTree
# quels toits, gares, câbles et sièges peut-on vraiment atteindre ? Tir balistique depuis la neige alentour (16 directions, 30 à 80 km/h, saut préparé),
# puis les meilleurs candidats sont rejoués avec la vraie physique (12 m d'élan, Espace lâché à l'appel). Écrit la liste dans OUTF si donné.
var m; var s: Skier; var hf: HeightField
const DT := 1.0 / 120.0
const V := [8.4, 12.5, 16.7, 22.2]
func _initialize() -> void:
	m = load("res://main.tscn").instantiate(); root.add_child(m); await process_frame; m.set_process(false); m.set_physics_process(false); s = m.skier; hf = m.core
	var log := []; var houses := []; var seen := {}
	for k in m.station._polys: for h in m.station._polys[k]: if not seen.has(h.c): seen[h.c] = true; houses.append([h.c, h.rp])
	var part := OS.get_cmdline_user_args(); if part.size() > 0: var a := part[0].split("/"); houses = range(int(a[0]), houses.size(), int(a[1])).map(func(i): return houses[i])
	_fils(log); _lot("TOITS", houses, log)
	var g := []
	for i in m.station.gares.size(): var q: Vector2 = m.station.gares[i]; g.append([q, PackedVector2Array([q + Vector2(-7, -7), q + Vector2(7, -7), q + Vector2(7, 7), q + Vector2(-7, 7)])])
	_lot("GARES", g, log)
	if OS.has_environment("OUTF"): FileAccess.open(OS.get_environment("OUTF"), FileAccess.WRITE).store_string(JSON.stringify(log))
	quit()

func _roof(p: Vector2) -> float: return m.solids.ground(p.x, p.y, 9999.0)[0]
func _bad(p: Vector2) -> bool:
	return not hf.inside(p.x, p.y, 80.0) or m.mask.building(p.x, p.y) > 0.3 or m.forest.nearest(p.x, p.y, 2.0).d < 1.6 or (m.solids.near(p.x, p.y) and not m.station.hit(p, 0.6, hf.height(p.x, p.y) + 0.5).is_empty())

func _lot(nm: String, list: Array, log: Array) -> void:
	var geo := 0; var ok := 0; var piste := 0; var falls := {}; var t0 := Time.get_ticks_msec()
	for e in list:
		var c: Vector2 = e[0]; var rp: PackedVector2Array = e[1]; var cand := []; var r := 0.0
		if not hf.inside(c.x, c.y, 100.0): continue
		for q in rp: r = maxf(r, q.distance_to(c))
		for k in 16:
			var d := Vector2.from_angle(k * TAU / 16.0); var w := Vector2(-d.y, d.x)
			for off in [-0.35, 0.0, 0.35]:
				var u := -r - 1.0; var o: Vector2 = c + w * off * r
				while u < r and _roof(o + d * u) < hf.height((o + d * u).x, (o + d * u).y) + 1.0: u += 0.5
				if u >= r: continue
				var edge := o + d * (u + 0.4); var top := _roof(edge)
				for i in range(1, 15):
					var p := edge - d * i * 2.0; var h := hf.height(p.x, p.y)
					if h + 3.2 < top or _bad(p): continue
					var b := p - d * 1.5; var sl := (h - hf.height(b.x, b.y)) / 1.5; var cs := 1.0 / sqrt(1.0 + sl * sl)
					for v in V:
						var vx: float = v * cs - 6.2 * sl * cs; var vy: float = v * sl * cs + 6.2 * cs; var t := 0.05; var hit := 0
						if vx < 3.0: continue
						t = maxf(0.05, (i * 2.0 - 1.0) / vx - 0.05); if h + vy * t - 4.905 * t * t < top - 1.0: continue
						t = 0.05
						while t < 2.6:
							var q := p + d * vx * t; var y: float = h + vy * t - 4.905 * t * t; var rf := _roof(q)
							if rf > y + 0.9: break
							if rf > y: hit = 1; break
							if t > 0.15 and y < hf.height(q.x, q.y): break
							t += 0.05
						if hit == 1: cand.append([absf(sl) + i * 0.02 + absf(v - 14.0) * 0.03, p, d, v])
		if cand.is_empty(): continue
		geo += 1; cand.sort_custom(func(a, b): return a[0] < b[0]); var best := {}
		for i in mini(12, cand.size()):
			var a: Array = cand[i * cand.size() / mini(12, cand.size())]; var o := _joue(a[1], a[2], a[3], func(): return s.grounded and s.on_rock == 2)
			if o.ok: best = o; break
			if o.why != "": falls[o.why] = falls.get(o.why, 0) + 1
		if best.is_empty(): continue
		ok += 1; var near := false
		for k in 16: for rr in [0.0, 15.0, 30.0]: var q: Vector2 = best.p + Vector2.from_angle(k * TAU / 16.0) * rr; if m.mask.piste(q.x, q.y) > 0.5: near = true
		if near: piste += 1
		log.append({"quoi": nm, "x": c.x, "z": c.y, "px": best.p.x, "pz": best.p.y, "yaw": atan2(best.d.x, best.d.y), "v": best.v, "piste": near, "glisse": best.glide})
	print("%s : %d examinés, %d possibles sur le papier, %d atteints pour de vrai (dont %d à moins de 30 m d'une piste) ; échecs rencontrés %s (%.0f s)" % [nm, list.size(), geo, ok, piste, falls, (Time.get_ticks_msec() - t0) / 1000.0])

## élan de 12 m, saut, et ce qui suit jusqu'au retour sur la neige
func _joue(p: Vector2, d: Vector2, v: float, got: Callable, back := 12.0) -> Dictionary:
	var a := p - d * back; var o := {"ok": false, "why": "", "p": p, "d": d, "v": v, "glide": 0.0}
	if _bad(a) or not m.solids.wall(a, 0.4, hf.height(a.x, a.y) + 0.3, hf.height(a.x, a.y) + 1.7).is_empty(): return o
	s.place(a.x, a.y, atan2(d.x, d.y)); s.vel = Vector3(d.x, 0, d.y) * v; s.events.clear(); s.safe = 0.0; var on := false
	for i in 120 * 9:
		var u := (Vector2(s.pos.x, s.pos.z) - p).dot(d); m.station._t += DT
		s.step(DT, {"steer": 0.0, "tuck": 0.0, "brake": 0.0, "push": 1.0 if on and s.speed() < 4.0 else 0.0, "jump": u < -0.2 and u > -8.0 and not on, "flip": 0.0})
		if s.events.has("crash"): o.why = s.crash_msg + (" après" if on else ""); o.ok = false; return o
		s.events.clear()
		if got.call(): on = true; o.glide += s.speed() * DT
		if on and s.grounded and s.on_rock == 0 and not s.riding: o.ok = o.glide > 1.5; return o
		if not on and u > 60.0: return o
	o.ok = on; return o

func _fils(log: Array) -> void:
	for quoi in ["Câble", "Siège", "Cabine"]:
		var seen := []; var geo := 0; var ok := 0; var lines := {}; var hs := []; var spots := []
		for k in m.station.cables: for r in m.station.cables[k]: if r.nom == quoi and not seen.has(r): seen.append(r)
		for r in seen:
			var u: float = r.a + 1.0; var cand := []; var d: Vector2 = r.f
			while u < r.b - 1.0:
				var q3 := Parc.rail_at(r, u); var q := Vector2(q3.x, q3.z); hs.append(q3.y - hf.height(q.x, q.y))
				for an in [-0.4, -0.2, 0.0, 0.2, 0.4]:
					var dd := d.rotated(an)
					for i in range(2, 15):
						var p := q - dd * i * 2.0; var h := hf.height(p.x, p.y)
						if h + 3.0 < q3.y or _bad(p): continue
						var b := p - dd * 1.5; var sl := (h - hf.height(b.x, b.y)) / 1.5; var cs := 1.0 / sqrt(1.0 + sl * sl)
						for v in V:
							var vx: float = v * cs - 6.2 * sl * cs; var t: float = i * 2.0 / vx; var y: float = h + (v * sl * cs + 6.2 * cs) * t - 4.905 * t * t
							if vx > 3.0 and absf(y - q3.y) < 0.35 and v * sl * cs + 6.2 * cs - 9.81 * t < 0.0: cand.append([absf(an), p, dd, v, u])
				u += 4.0
			if cand.is_empty(): continue
			geo += 1; cand.sort_custom(func(a, b): return a[0] < b[0]); var n := 0
			for i in mini(8, cand.size()):
				var a: Array = cand[i * cand.size() / mini(8, cand.size())]
				if r.has("arc"): var t: float = a[4] / 12.0; m.station._t += (m.station.ecart(r, a[4]) - 0.0) / r.line.speed - (12.0 / a[3] + (a[1].distance_to(r.o + r.f * a[4])) / a[3])      # le siège arrive au bon moment
				var o := _joue(a[1], a[2], a[3], func(): return s.riding)
				if o.ok: n += 1; lines[m.station.lines.find(r.line)] = true; if n == 1: log.append({"quoi": quoi, "x": r.o.x + r.f.x * a[4], "z": r.o.y + r.f.y * a[4], "px": a[1].x, "pz": a[1].y, "yaw": atan2(a[2].x, a[2].y), "v": a[3], "len": s.rail_info.get("len", 0.0)})
			if n > 0: ok += 1
		hs.sort(); var N := hs.size(); if N == 0: continue
		print("%s : %d brins, hauteur au-dessus de la neige min %.1f, 10 %% sous %.1f, médiane %.1f m ; %d brins possibles sur le papier, %d atteints pour de vrai, sur %d remontées" % [quoi, seen.size(), hs[0], hs[N / 10], hs[N / 2], geo, ok, lines.size()])
