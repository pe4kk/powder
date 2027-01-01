extends SceneTree
# chutes.gd [i/n] [--sorte=sapins,rochers,parois,murs,gares,pylones,filets,rails,cables,toits,raides,creux] [--graine=1] [--duree=60] [--pres=x,z,rayon] [--vmax=33] [--detail=3]
# --espace : Espace martelé et schuss tenu pendant et après la chute (un ami s'envolait ainsi, de rocher en rocher ; sorte « blocs »)
# Un corps lancé contre chaque sorte d'obstacle. Pendant la chute : élan créé, traversée, corps étiré, tremblement, saut de position, chute sans fin.
# Après : relevé dans un objet, dans le vide, chute en chaîne, skieur qui n'arrive plus à repartir.
var m; var s: Skier; var hf: HeightField; var so: Solids; var rng := RandomNumberGenerator.new(); var bad := {}; var shown := {}; var n := 0; var where := ""
const DT := 1.0 / 120.0
const Z := {"steer": 0.0, "tuck": 0.0, "brake": 0.0, "push": 0.0, "jump": false, "flip": 0.0}

func _spots(k: String) -> Array:
	var o := []
	match k:
		"sapins": for i in range(0, m.forest.xs.size(), 97): o.append([Vector2(m.forest.xs[i], m.forest.zs[i]), 0.0])
		"rochers": for i in m.rocks.xs.size(): if m.rocks._raw[i * 6 + 2] > 0.7: o.append([Vector2(m.rocks.xs[i], m.rocks.zs[i]), 0.0])
		"blocs":
			var cells := {}
			for i in m.rocks.xs.size(): if m.rocks._raw[i * 6 + 2] > 0.9: var c := Vector2i(floori(m.rocks.xs[i] / 8.0), floori(m.rocks.zs[i] / 8.0)); cells[c] = cells.get(c, 0) + 1
			for c in cells: if cells[c] >= 4: o.append([Vector2(c.x * 8.0 + 4.0, c.y * 8.0 + 4.0), 0.0])
		"parois": for i in range(0, so._tri.size() / 3, 37): var q: Vector3 = (so._tri[i * 3] + so._tri[i * 3 + 1] + so._tri[i * 3 + 2]) / 3.0; o.append([Vector2(q.x, q.z), 0.0])
		"murs":
			var seen := {}
			for c in m.station._polys: for h in m.station._polys[c]: if not seen.has(h.c): seen[h.c] = true; for i in h.poly.size(): o.append([(h.poly[i] + h.poly[(i + 1) % h.poly.size()]) * 0.5, 0.0])
		"gares":
			var seen := {}
			for c in so.boxes: for b in so.boxes[c]: if b.prof.is_empty() and not seen.has([b.c, b.y0]): seen[[b.c, b.y0]] = true; o.append([b.c, 0.0])
		"pylones": for c in m.station.pylons: for q in m.station.pylons[c]: o.append([q, 0.0])
		"filets": for e in m.station.props.of("Filet"): o.append([Vector2(e.o.x, e.o.z), 0.0])
		"rails":
			var seen := {}
			for c in m.parc._cells if "_cells" in m.parc else []: pass
			for x in range(int(hf.parc_box.position.x), int(hf.parc_box.end.x), 4): for z in range(int(hf.parc_box.position.y), int(hf.parc_box.end.y), 4):
				for r in m.parc.rails_at(x, z): if not seen.has(r.o): seen[r.o] = true; for u in [0.1, 0.5, 0.9]: o.append([r.o + r.f * lerpf(r.a, r.b, u), Parc.rail_y(r, lerpf(r.a, r.b, u))])
		"cables":
			var seen := {}
			for c in m.station.cables: for r in m.station.cables[c]: if not r.has("arc") and not seen.has(r.o): seen[r.o] = true; for u in [0.1, 0.5, 0.95]: o.append([r.o + r.f * lerpf(r.a, r.b, u), Parc.rail_y(r, lerpf(r.a, r.b, u))])
		"toits":
			var seen := {}
			for c in m.station._polys: for h in m.station._polys[c]:
				if seen.has(h.c): continue
				seen[h.c] = true
				for i in h.poly.size(): var q: Vector2 = h.poly[i].lerp(h.c, 0.15); var y: float = m.station.roof(q, 1e6); if y > -1e5: o.append([q, y])
		"raides", "creux":
			var r2 := RandomNumberGenerator.new(); r2.seed = 7; var tries := 0
			while o.size() < 1500 and tries < 150000:
				tries += 1; var q := Vector2(r2.randf_range(hf.cx - hf.half + 90.0, hf.cx + hf.half - 90.0), r2.randf_range(hf.cz - hf.half + 90.0, hf.cz + hf.half - 90.0))
				if k == "raides":
					var ny := hf.normal(q.x, q.y).y
					if ny < 0.72: o.append([q, 0.0])
				else:
					for i in 30: var g := hf.normal(q.x, q.y, 3.0); q += Vector2(g.x, g.z) * 6.0
					if hf.normal(q.x, q.y, 3.0).y > 0.985 and hf.inside(q.x, q.y, 90.0): o.append([q, 0.0])
	return o.filter(func(e): return hf.inside(e[0].x, e[0].y, 90.0))

## un point est-il enfermé dans quelque chose de dur ? renvoie son nom
func _dedans(p: Vector3, r := 0.0) -> String:
	if m.rocks.probe(p, 0.02 + r).length() > 0.12: return "rocher"
	var t: Dictionary = m.forest.nearest(p.x, p.z, 4.0)
	if t.i >= 0 and t.d < m.forest.touche(t.i, p).x * 0.8: return "tronc"
	var w := so.wall(Vector2(p.x, p.z), 0.001 + r, p.y - 0.02, p.y + 0.02)
	if w.size() > 0 and (w[0] as Vector2).distance_to(Vector2(p.x, p.z)) > 0.15: return "mur"
	return ""

func _note(why: String, txt: String) -> void:
	bad[why] = bad.get(why, 0) + 1
	if bad[why] <= int(m.args.get("detail", 3)): print("CHUTES %s : %s\n     %s" % [why, where, txt])

func _initialize() -> void:
	m = load("res://main.tscn").instantiate(); root.add_child(m); await process_frame; await process_frame; m.set_process(false); m.menu.close(); s = m.skier; hf = m.core; so = m.solids; m.monde.save = false
	var a := OS.get_cmdline_user_args(); var part := [0, 1]
	if "--scans" in a: m.rocks.finish(); m.rocks._habille(true)      # rochers d'Ultra
	for x in a: if x.contains("/") and not x.begins_with("--"): part = [int(x.split("/")[0]), int(x.split("/")[1])]
	rng.seed = int(m.args.get("graine", 1)) * 1000 + part[0]; var ks := String(m.args.get("sorte", "sapins,rochers,parois,murs,gares,pylones,filets,rails,cables,toits,raides,creux")).split(","); var each := float(m.args.get("duree", 60)) * 1000.0 / ks.size()
	for k in ks:
		var pts := _spots(k); var tot := pts.size(); bad = {}; n = 0; var done := 0
		if m.args.has("pres"): var o := String(m.args.pres).split(","); pts = pts.filter(func(e): return e[0].distance_to(Vector2(float(o[0]), float(o[1]))) < float(o[2]))
		var r3 := RandomNumberGenerator.new(); r3.seed = 11
		for i in range(pts.size() - 1, 0, -1): var j := r3.randi_range(0, i); var c = pts[i]; pts[i] = pts[j]; pts[j] = c
		var t0 := Time.get_ticks_msec()
		for i in pts.size():
			if i % part[1] != part[0]: continue
			if Time.get_ticks_msec() - t0 > each: break
			done += 1
			for q in (1 if k in ["sapins", "rochers", "raides"] else 2): _un(k, pts[i])
		print("CHUTES bilan %s : %d chutes à %d / %d endroits, %s" % [k, n, done, tot, bad])
	quit()

func _un(k: String, e: Array) -> void:
	var an := rng.randf() * TAU; var d := Vector2(sin(an), cos(an)); var c: Vector2 = e[0]; var v := rng.randf_range(4.0, float(m.args.get("vmax", 33.0))); var up := rng.randf_range(-3.0, 3.0); var r := rng.randf_range(1.5, 6.0); var haut := 0.0
	if k in ["raides", "creux"]: r = 0.0
	if k in ["cables", "toits"]: r = 0.0; v = rng.randf_range(2.0, 16.0)
	var p := c - d * r; n += 1
	s.place(p.x, p.y, an + rng.randf_range(-0.6, 0.6)); s.events.clear(); s.normal = hf.normal(p.x, p.y)
	s.vel = Vector3(d.x, 0, d.y) * v; s.vel -= s.normal * s.vel.dot(s.normal); s.vel = s.vel.normalized() * v
	if rng.randf() < 0.4: s.pos.y += rng.randf_range(0.0, 3.0); s.vel.y += up; s.grounded = false; s.flip = rng.randf_range(-3.0, 3.0) if rng.randf() < 0.4 else 0.0
	if e[1] != 0.0: s.pos.y = e[1] + 0.1
	if _dedans(s.pos + Vector3(0, 0.9, 0), 0.35) != "" or so.ground(p.x, p.y, s.pos.y + 3.0)[0] > s.pos.y + 0.3: n -= 1; return
	where = "%s (%.1f, %.1f), départ (%.2f, %.2f) haut %.1f cap %.2f à %.0f km/h, essai %d" % [k, c.x, c.y, p.x, p.y, s.pos.y - hf.height(p.x, p.y), an, v * 3.6, n]
	var yaw0 := s.yaw; s._crash("essai"); var doll := s.doll
	_suivre(doll)

func _suivre(doll: Ragdoll) -> void:
	var top := 0.5 * doll.vel.length_squared() + 9.81 * doll.com.y; var seen := {}; var under := 0; var inside := 0; var shake := 0; var str_ := 0; var hang := 0.0; var path := 0.0
	var i := 0; var inp := Z.duplicate(); var tm := 0.0; var pj := 0.0
	var spam: bool = m.args.has("espace"); var per := rng.randi_range(6, 24)
	while not s.rising and i < 2000:
		if spam: inp.push = 1.0; inp.tuck = 1.0; inp.jump = (i / per) % 2 == 0
		var c0 := doll.com; var v0 := doll.vel.length(); s.step(DT, inp); i += 1; tm = i * DT; var c1 := doll.com
		if not c1.is_finite() or not doll.vel.is_finite(): _note("position folle", ""); s.place(c0.x, c0.z, 0.0); return
		var en := 0.5 * doll.vel.length_squared() + 9.81 * c1.y
		if en > top + 25.0 and not seen.has("e"): seen.e = 1; _note("élan créé", "à %.2f s : %.0f km/h, com %.1f m au-dessus de la neige, énergie +%.0f" % [tm, doll.vel.length() * 3.6, c1.y - hf.height(c1.x, c1.z), en - top])
		top = minf(top, en + 6.0)
		if c0.distance_to(c1) > maxf(v0, doll.vel.length()) * DT + 0.12 and i > 2 and not seen.has("s"): seen.s = 1; _note("saut de position", "à %.2f s : %.2f m d'un coup, %.0f km/h" % [tm, c0.distance_to(c1), doll.vel.length() * 3.6])
		var low := 0.0; var ins := ""; var far := 0.0; var mv := 0.0
		for j in Ragdoll.TIP:
			low = maxf(low, hf.height(doll.p[j].x, doll.p[j].z) - doll.p[j].y)
			mv += (doll.p[j] - doll.prev[j] - (c1 - c0)).length() / Ragdoll.TIP
			if ins == "" and i % 4 == 0: ins = _dedans(doll.p[j])
		for l in doll._links:
			if l[1] < Ragdoll.TIP: var dd: float = doll.p[l[0]].distance_to(doll.p[l[1]]); far = maxf(far, maxf(dd / l[3], l[2] / maxf(dd, 0.01)))
		under = under + 1 if low > 0.25 else 0; str_ = str_ + 1 if far > 1.35 else 0
		if i % 4 == 0: inside = inside + 4 if ins != "" else 0
		shake = shake + 1 if mv / DT > 1.6 and doll.vel.length() < 1.5 and tm > 2.0 else maxi(0, shake - 2)
		if under > 12 and not seen.has("u"): seen.u = 1; _note("sous la neige", "à %.2f s : %.2f m" % [tm, low])
		if inside > 36 and not seen.has("i"): seen.i = 1; _note("dans : " + ins, "à %.2f s, %.0f km/h, com %s" % [tm, doll.vel.length() * 3.6, c1])
		if str_ > 20 and not seen.has("x"): seen.x = 1; _note("étiré", "à %.2f s : x%.2f" % [tm, far])
		if shake > 90 and not seen.has("t"): seen.t = 1; _note("tremble", "à %.2f s, points à %.1f m/s, com %s" % [tm, mv / DT, c1])
	if tm > 9.0: _note("9 s de chute", "fin à %.0f km/h, com %.1f m au-dessus du sol, en %s" % [doll.vel.length() * 3.6, doll.com.y - doll._floor(doll.com), doll.com.round()])
	# --- relevé
	var f: Vector3 = s._debout if s._debout != Vector3.INF else s.pos; var h := doll.com.y - f.y      # là où il finit debout : il y glisse pendant qu'il se relève
	if h > 1.6 or h < -0.4: _note("relevé loin du corps", "corps à %.1f m des pieds (toit ou rocher : %d), en %s" % [h, so.ground(f.x, f.z, f.y + 0.35)[1], f])
	var why := ""
	for y in [0.7, 1.25, 1.6]: if why == "": why = _dedans(f + Vector3(0, y, 0))
	if so.plafond(f.x, f.z, f.y + 0.8) < f.y + 1.75: why = "plafond"
	if so.ground(f.x, f.z, f.y + 1.75)[0] > f.y + 0.4: why = "roche au-dessus"
	if why != "": _note("relevé dans : " + why, "en %s" % f)
	var g0 := 0
	while s.crash_t > 0.0 and g0 < 400:
		if spam: inp.jump = (g0 / per) % 2 == 0
		s.step(DT, inp); g0 += 1
	if s.crash_t > 0.0: _note("jamais relevé", ""); return
	# --- il repart : pousse ; s'il ne bouge pas, tourne, saute
	s.events.clear(); var again := false; var q0 := s.pos; var best := 0.0; var ii := Z.duplicate(); ii.push = 1.0; var msg := ""; var t := 0.0
	while t < 14.0 and best < 7.0:
		t += DT; ii.steer = 0.0 if t < 5.0 else [1.0, -1.0, 0.0][int(t / 1.2) % 3]; ii.jump = t > 5.0 and fmod(t, 0.8) < 0.3
		if spam: ii.jump = int(t / DT / per) % 2 == 0; ii.tuck = 1.0
		var v0 := s.vel; s.step(DT, ii); var dv := s.vel - v0
		if (s.vel.length() - v0.length() > 7.0 or s.vel.y > 9.0 or s.vel.length() > 30.0 or s.pos.y - s._h(s.pos.x, s.pos.z) > 9.0) and not seen.has("v"): seen.v = 1; _note("envol après", "%.1f s après : %.0f km/h, vy %.1f, à %.1f m du sol, %s" % [t, s.vel.length() * 3.6, s.vel.y, s.pos.y - s._h(s.pos.x, s.pos.z), s.pos])
		best = maxf(best, Vector2(s.pos.x - q0.x, s.pos.z - q0.z).length())
		if s.crash_t > 0.0: again = true; msg = s.crash_msg; break
		if not s.pos.is_finite(): _note("position folle", "après"); return
	if again: _note("chute en chaîne", "%s, %.1f s après, à %.1f m, relevé en %s" % [msg, t, best, f])
	elif best < 4.0: _note("coincé", "%.1f m en 14 s, relevé en %s, pente %.2f" % [best, f, hf.normal(f.x, f.z).y])
	elif t > 5.5: _note("lent à repartir", "%.1f s, relevé en %s" % [t, f])
