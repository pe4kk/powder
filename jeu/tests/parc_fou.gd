extends SceneTree
# parc_fou.gd [i/n] [--quoi=relief,hasard] [--graine=1] [--essais=40] : relief affiché contre relief touché, puis skieurs lancés au hasard sur chaque module, rail et box, de tous les côtés
# (de face, à contre-sens, en travers, à l'arrêt dessus, en arrière). Cherche : sauts de position, sous la neige, coincés, rails qui attrapent de loin, chutes sans hauteur, figures mal comptées.
var m; var s: Skier; var P: Parc; var hf: HeightField; var bad := {}; var part := [0, 1]
func _initialize() -> void:
	m = load("res://main.tscn").instantiate(); root.add_child(m); await process_frame; m.set_process(false); m.menu.close(); s = m.skier; P = m.parc; hf = m.core; m.monde.save = false; m.figures.save = false; m.figures.points = 0
	for x in OS.get_cmdline_user_args(): if x.contains("/") and not x.begins_with("--"): part = [int(x.split("/")[0]), int(x.split("/")[1])]
	var q := str(m.args.get("quoi", "relief,hasard")).split(",")
	if "relief" in q and part[0] == 0: _relief()
	if "hasard" in q: _hasard(int(m.args.get("essais", 40)))
	print("FOU bilan : anomalies %s" % bad); quit()

func _nom(e) -> String: return "%s %s %s s=%d" % [e.kind, e.nom, e.ligne, e.s]
func _mal(k: String, t: String) -> void:
	bad[k] = bad.get(k, 0) + 1
	if bad[k] <= int(m.args.get("max", 4)): print("FOU %s : %s" % [k, t])

func _relief() -> void:
	var n := 0; var trous := 0; var pire := 0.0; var ou := ""
	for e in P.mods:
		var r: float = maxf(e.wk, e.wl) + 12.0; var u: float = e.u0 + 0.05; var over := 0.0; var cote := 0.0
		while u < e.u1:
			var v := -r
			while v <= r:
				var q: Vector2 = e.o + e.f * u + e.w * v; var y := P._y(e, u) - Parc._chute(e, absf(v) - Parc._large(e, u), v > 0.0); var g := hf.base(q.x, q.y); n += 1
				if y > g + 0.02 and hf.height(q.x, q.y) < y - 0.02: trous += 1; if y - g > pire: pire = y - g; ou = "%s u %.1f v %.1f" % [_nom(e), u, v]
				if y > g: over = maxf(over, y - g); cote = maxf(cote, absf(v))
				v += 0.5
			u += 0.5
		# maillage : milieux et sommets des triangles contre la neige touchée
		var a: Array = P._forme(e).surface_get_arrays(0); var ve: PackedVector3Array = a[Mesh.ARRAY_VERTEX]; var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX]; var mx := 0.0; var at := Vector3.ZERO
		for i in range(0, ix.size(), 3):
			for w in [Vector3(1, 1, 1) / 3.0, Vector3(0.6, 0.2, 0.2), Vector3(0.2, 0.6, 0.2), Vector3(0.2, 0.2, 0.6)]:
				var c: Vector3 = ve[ix[i]] * w.x + ve[ix[i + 1]] * w.y + ve[ix[i + 2]] * w.z; var h := hf.height(c.x, c.z)
				if maxf(c.y, h) - hf.base(c.x, c.z) > 0.05 and absf(maxf(c.y, hf.base(c.x, c.z)) - h) > mx: mx = absf(maxf(c.y, hf.base(c.x, c.z)) - h); at = c
		var d := Vector2(at.x, at.z) - (e.o as Vector2)
		print("RELIEF %s : dépasse de %.1f m, demi-largeur %.1f m ; affiché / touché : %.2f m au pire (u %.1f v %.1f)" % [_nom(e), over, cote, mx, d.dot(e.f), d.dot(e.w)])
	print("RELIEF %d points, %d trous dans la neige touchée (le pire %.1f m, %s)" % [n, trous, pire, ou]); if trous > 0: bad["trou"] = trous
	for r in P.rails:
		var lo := 9.0; var hi := -9.0; var u: float = r.a
		while u <= r.b: var p := Parc.rail_at(r, u); var g := p.y - hf.height(p.x, p.z); lo = minf(lo, g); hi = maxf(hi, g); u += 0.25
		print("RELIEF rail %s %.0f m : de %.2f à %.2f m au-dessus de la neige, bout à %.2f m" % [r.ligne, r.len, lo, hi, Parc.rail_at(r, r.b).y - hf.height(Parc.rail_at(r, r.b).x, Parc.rail_at(r, r.b).z)])

func _hasard(k: int) -> void:
	var rng := RandomNumberGenerator.new(); rng.seed = int(m.args.get("graine", 1)) * 1000 + part[0]; var n := 0; var chutes := {}; var figs := {}; var raids := 0; var fl := {}
	for j in P.mods.size():
		if j % part[1] != part[0]: continue
		var e: Dictionary = P.mods[j]; var L: float = e.u1
		for r in P.rails: if r.o == e.o: L = r.b + 1.0
		for i in k:
			var mode := i % 5; var u := rng.randf_range(e.u0, L); var v := rng.randf_range(-1.0, 1.0) * (Parc._large(e, u) + 1.0); var c: Vector2 = e.o + e.f * u + e.w * v; var an := rng.randf() * TAU; var r := rng.randf_range(4.0, 22.0); var kmh := rng.randf_range(4.0, 90.0)
			if mode == 1: an = e.yaw + PI + rng.randf_range(-0.3, 0.3)                      # à contre-sens
			if mode == 2: an = e.yaw + (PI / 2.0 if i % 2 else -PI / 2.0) + rng.randf_range(-0.3, 0.3)      # en travers
			if mode == 3: r = 0.0; kmh = rng.randf_range(0.0, 10.0)                         # posé dessus
			if mode == 4: an = e.yaw + rng.randf_range(-0.15, 0.15); c = e.o + e.w * v; r = 14.0; kmh = rng.randf_range(20.0, 85.0)
			var d := Vector2(sin(an), cos(an)); var p := c - d * r; s.place(p.x, p.y, an); s.events.clear(); s.safe = 0.0
			if rng.randf() < 0.25: s.switch = true; s.yaw = an + PI
			s.vel = Vector3(d.x, 0, d.y) * kmh / 3.6; n += 1; var dep := "%s, façon %d, départ u %.1f v %.1f cap %+.2f, %.0f km/h%s" % [_nom(e), mode, (p - e.o).dot(e.f), (p - e.o).dot(e.w), wrapf(an - e.yaw, -PI, PI), kmh, " en arrière" if s.switch else ""]
			var inp := {"steer": 0.0, "tuck": 0.0, "brake": 0.0, "push": 0.0, "jump": false, "flip": 0.0}; var top := s.pos.y; var lent := 0.0; var trace := []; var why := ""; var biais := 0.0; var calme := mode == 4 and i % 10 < 5
			for q in 1100:
				if q % 30 == 0 and not calme: inp.steer = [0.0, 0.0, rng.randf_range(-1, 1), 1.0, -1.0][rng.randi() % 5]; inp.jump = rng.randf() < 0.35; inp.flip = [0.0, 0.0, 0.0, 1.0, -1.0][rng.randi() % 5]; inp.tuck = maxf(0.0, inp.flip); inp.push = 1.0 if rng.randf() < 0.6 else inp.tuck; inp.brake = maxf(0.0, -inp.flip) if q > 0 else 0.0
				if q > 700: inp.jump = false; inp.brake = 0.0; inp.push = 1.0
				var p0 := s.pos; var v0 := s.vel; var g0 := s.grounded; var r0 := s.riding; var sw0 := s._sw0; var air := s.air_time; var fini := s.crash_t > 0.0
				s.step(1.0 / 120.0, inp); var h := s.pos.y - hf.height(s.pos.x, s.pos.z); var u2: float = (Vector2(s.pos.x, s.pos.z) - e.o).dot(e.f); var v2: float = (Vector2(s.pos.x, s.pos.z) - e.o).dot(e.w)
				trace.append("%.2f s u %.1f v %.1f haut %.2f  %.0f km/h vy %.1f sol %s rail %s chute %.1f %s" % [q / 120.0, u2, v2, h, s.speed() * 3.6, s.vel.y, s.grounded, s.riding, s.crash_t, s.events]); if trace.size() > 7: trace.pop_front()
				if s.grounded and g0: top = s.pos.y
				else: top = maxf(top, s.pos.y)
				if g0 and not s.grounded: var tk := absf(wrapf(s.heading() - atan2(s.vel.x, s.vel.z), -PI, PI)); biais = tk if Vector2(s.vel.x, s.vel.z).length() > 2.0 else 9.0
				var saut := p0.distance_to(s.pos) - maxf(v0.length(), s.vel.length()) / 120.0
				if not s.pos.is_finite() or not s.vel.is_finite(): why = "position folle"
				elif s.vel.length() > 45.0: why = "vitesse"
				elif s.vel.y > 20.0: why = "montée"
				elif s.vel.length() > v0.length() + 1.8 and not s.events.has("jump") and s.crash_t <= 0.0 and s._free < 2.49: why = "élan sorti de rien"
				elif saut > 0.35 and s.crash_t <= 0.0: why = "saut de position"
				elif saut > 1.2: why = "saut de position, chute"
				elif h < -0.45 and s.crash_t <= 0.0: why = "sous la neige"
				elif s.riding and not r0 and absf(s._rail.v) > s.rail.hw + 0.55: why = "rail pris de loin"
				lent = lent + 1.0 / 120.0 if s.crash_t <= 0.0 and s.speed() < 0.5 and inp.push > 0.5 else 0.0
				if lent > 3.0: why = "coincé"
				for ev in s.events:
					if ev == "crash":
						chutes[s.crash_msg] = chutes.get(s.crash_msg, 0) + 1
						if s.crash_msg == "Réception trop violente" and top - s.pos.y < 3.5: why = "chute sans hauteur"; dep += ", tombé de %.1f m" % (top - s.pos.y)
						if s.crash_msg in ["Sapin !", "Rocher !"]: why = ""
					if ev == "jumped":
						var t: Dictionary = s.jump_info.trick; if t.pts > 0: figs[t.name] = figs.get(t.name, 0) + 1
						if not s.riding and s.crash_t <= 0.0 and t.flips == 0 and s.jump_info.d > 3.0 and biais < 0.5 and t.deg > 0 and t.deg % 180 == 0 and (t.deg % 360 == 180) != (s.switch != sw0): why = "demi-tour mal compté"; dep += " [%s] rotation %.2f, avant %s après %s, %.1f s, voulu %s" % [t.name, s.jump_info.spin, sw0, s.switch, s.jump_info.t, s.meant]
						if t.pts > 0 and s.jump_info.d < 3.0 and s.jump_info.t < 1.2 and m._jumped(s.jump_info) == null and m.figures.points > 0: why = "figure sans saut"; dep += " [%s] %.1f m" % [t.name, s.jump_info.d]
					if ev == "railed": raids += 1
				s.events.clear()
				if why != "": break
				if not fini and s.crash_t > 0.0 and s.crash_t < 0.5: break
			if why != "": _mal(why, dep + "\n   " + "\n   ".join(PackedStringArray(trace)))
	print("FOU hasard : %d départs sur %d modules, %d glissades, chutes %s\n   figures %s" % [n, ceili(P.mods.size() / float(part[1])), raids, chutes, figs])
