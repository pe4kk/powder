extends SceneTree
# remontees.gd [gare|haut|descente|hasard] [i/n] [--graine=1] : sauter d'un siège dans ou près des gares, sortie en haut, arrivée en bas par les câbles et sièges descendants, essais au hasard.
# Signale : vitesse, montée ou saut de position impossibles, sous le sol, coincé (4 s sans bouger en poussant), et compte les chutes par cause.
var m; var s: Skier; var st: Station; var L := []; var bad := {}; var part := [0, 1]; var rng := RandomNumberGenerator.new()
const DT := 1.0 / 120.0
func _initialize() -> void:
	m = load("res://main.tscn").instantiate(); root.add_child(m); await process_frame; m.set_process(false); m.set_physics_process(false); m.menu.close(); s = m.skier; st = m.station
	for l in st.lines: if l.has("places") and l.mms.size() == 5 and not l.tram: L.append(l)
	var a := OS.get_cmdline_user_args(); for x in a: if x.contains("/") and not x.begins_with("--"): part = [int(x.get_slice("/", 0)), int(x.get_slice("/", 1))]
	rng.seed = int(m.args.get("graine", 1)); seed(rng.seed); var all := not (a.has("gare") or a.has("haut") or a.has("descente") or a.has("hasard"))
	if all or a.has("gare"): _gare()
	if all or a.has("haut"): _haut()
	if all or a.has("descente"): _descente()
	if all or a.has("hasard"): _hasard()
	print("REMONTÉES anomalies : ", bad); quit()

func _inp(o := {}) -> Dictionary: return {"steer": 0.0, "tuck": 0.0, "brake": 0.0, "push": 0.0, "jump": false, "flip": 0.0}.merged(o, true)
## assis sur le siège i de la ligne l, à l'abscisse x
func _pose(l: Dictionary, x: float, i := 4) -> bool:
	st._t = (x - i * l.len / l.n) / l.speed + l.len / l.speed; st.nacelle = {}; var T := st.suspendu(l, x, (l.turn[st._sur(l, x)] as Basis).get_euler().y, 0.0); var q := T * (Station.PIEDS + Vector3(st.place_x(l, 0), 0.1, 0))
	s.place(q.x, q.z, T.basis.get_euler().y); s._take_off(); s.pos = q; s.vel = (st.cable(l, x + 0.5) - st.cable(l, x)).normalized() * l.speed; s._rail_no = 0.0; s.events.clear(); st._t += DT; s.step(DT, _inp()); return not s.assis.is_empty()
## avance ; rend l'anomalie, « CHUTE … », ou ""
var _p0 := Vector3.ZERO; var _still := 0.0
func _pas(o: Dictionary) -> String:
	var p0 := s.pos; var y0 := s.vel.y; st._t += DT; s.step(DT, _inp(o)); var w := ""; var h: float = s.pos.y - m.core.height(s.pos.x, s.pos.z)
	if not s.pos.is_finite() or not s.vel.is_finite(): w = "position folle"
	elif s.vel.length() > 42.0: w = "vitesse"
	elif s.vel.y > maxf(8.0, y0 + 5.0) and s.crash_t <= 0.0 and s.assis.is_empty() and not s.riding: w = "montée"
	elif h < -0.6 and s.crash_t <= 0.0: w = "sous le sol"
	elif p0.distance_to(s.pos) > s.speed() * DT + 0.65 and s.crash_t <= 0.0: w = "saut de position"
	if s.pos.distance_to(_p0) > 0.6 or s.crash_t > 0.0 or not s.assis.is_empty(): _p0 = s.pos; _still = 0.0
	elif o.get("push", 0.0) > 0.5: _still += DT
	if _still > 4.0 and m.core.reach(s.pos.x, s.pos.z) < m.core.half - Skier.EDGE - 15.0: w = "coincé"; _still = 0.0
	if w == "":
		if s.events.has("crash"): w = "CHUTE " + s.crash_msg
		elif s.events.has("bump"): w = "choc"
	s.events.clear(); return w
func _note(w: String, d: String) -> void:
	if w in ["", "choc"] or w.begins_with("CHUTE"): return
	bad[w] = bad.get(w, 0) + 1; if bad[w] <= 5: print("  ANOMALIE %s : %s, en %s, %.0f km/h, sol %s" % [w, d, s.pos.snappedf(0.1), s.speed() * 3.6, s.grounded])

func _gare() -> void:
	var tot := {}
	for j in range(part[0], L.size(), part[1]):
		var l: Dictionary = L[j]; var out := {}; var xs := []
		for x in [0.5, 2.0, 3.5, 5.0, 7.0, 9.0, 12.0, 16.0]: xs.append(x); xs.append(l.half - 14.5 - x)
		for x in [2.5, 4.0, 6.0, 8.0, 10.0, 12.0]: xs.append(-x)                      # assis plus bas, saut tout près de l'arrivée
		for x in xs:
			for tenu in [0.05, 0.4]:
				var x0: float = x if x > 0.0 else l.half - 16.0
				if not _pose(l, x0): out["pas assis"] = out.get("pas assis", 0) + 1; continue
				var k := 0
				while x < 0.0 and s.assis.s < l.half + x and k < 600: _pas({}); k += 1
				for q in int(tenu / DT): _pas({"jump": true})
				var res := "posé"; var air := true; _still = 0.0; var n := 0; var p := s.pos
				for q in 120 * 8:
					var w := _pas({"push": 1.0 if s.grounded and s.speed() < 4.0 else 0.0})
					if w != "": _note(w, "ligne %d, saut à %.1f m (%s)" % [j, x, tenu]); if res == "posé": res = w; if w == "choc": n += 1
					if w.begins_with("CHUTE"): res = w; break
					if not s.assis.is_empty(): res = "rassis"; break
				if n > 3: res = "chocs répétés"
				out[res] = out.get(res, 0) + 1; tot[res] = tot.get(res, 0) + 1
				if res != "posé" and res != "rassis": out[res + " @"] = str(out.get(res + " @", "")) + " %.1f" % x
		print("GARE ligne %2d : %s" % [j, out])
	print("GARE bilan : ", tot)

func _haut() -> void:
	var tot := {}
	for j in range(part[0], L.size(), part[1]):
		var l: Dictionary = L[j]; var o := ""; var ecart := 0.0
		for c in [["rien", 0.0, 0.0], ["pousse", 0.0, 1.0], ["gauche", -0.5, 1.0], ["droite", 0.5, 1.0], ["freine", 0.0, -1.0]]:
			if not _pose(l, l.half - 16.0): o += " pas assis"; continue
			while not s.assis.is_empty(): ecart = s.assis.get("sortie", 0.0); _pas({})
			var q := s.pos; var res := "ok"; _still = 0.0; var at := 0.0; var t := 0.0
			for k in 120 * 9:
				var w := _pas({"steer": c[1] if t < 1.6 else 0.0, "push": maxf(0.0, c[2]), "brake": maxf(0.0, -c[2])}); t += DT
				if w != "" and w != "choc" and not w.begins_with("CHUTE"): _note(w, "ligne %d en haut, %s" % [j, c[0]])
				if w != "" and res == "ok" or w.begins_with("CHUTE"): res = w; at = t; if w.begins_with("CHUTE"): break
			tot[res] = tot.get(res, 0) + 1; o += " | %s : %s%s, %.0f m, %.0f km/h" % [c[0], res, " à %.1f s" % at if at > 0.0 else "", Vector2(s.pos.x - q.x, s.pos.z - q.z).length(), s.speed() * 3.6]
		print("HAUT ligne %2d (écart %.2f)%s" % [j, ecart, o])
	print("HAUT bilan : ", tot)

## câbles, sièges et cabines qui descendent : pris 40 m avant la gare du bas, ou au départ de celle du haut
func _descente() -> void:
	var seen := []; var tot := {}
	for c in st.cables: for r in st.cables[c]: if not seen.has(r): seen.append(r)
	var ends := seen.filter(func(r): return r.end or r.a > 0.0); print("DESCENTE : %d brins, %d touchent une gare" % [seen.size(), ends.size()])
	for i in range(part[0], ends.size(), part[1]):
		var r: Dictionary = ends[i]
		for u in ([maxf(r.a + 0.2, r.b - 30.0), r.b - 6.0] if r.end else [r.a + 0.2]):
			for saute in [false, true]:
				if r.has("arc"): st._t = 0.0; st._t = (st.ecart(r, u) + r.line.len / r.line.n) / r.line.speed; if absf(st.ecart(r, u)) > 0.5: st._t = -st._t + 2.0 * r.line.len / r.line.n / r.line.speed
				var q := Parc.rail_at(r, u); s.place(q.x, q.z, r.yaw); s._take_off(); s.pos = q; s.events.clear(); s._grimpe(r, u, 0.0, 0.0, 9.0); var res := "posé"; _still = 0.0; var t := 0.0
				for k in 120 * 14:
					var w := _pas({"steer": s.redresse(), "jump": saute and s.riding and s.rail_u > r.b - 5.0 and s.rail_u < r.b - 1.5, "push": 1.0 if s.grounded and s.speed() < 4.0 else 0.0}); t += DT
					if w != "" and w != "choc" and not w.begins_with("CHUTE"): _note(w, "%s ligne %d (%s), u %.1f, saute %s" % [r.nom, st.lines.find(r.line), "bas" if r.end else "haut", u, saute])
					if w.begins_with("CHUTE"): res = w; break
					if w == "choc" and res == "posé": res = "choc"
					if s.riding and not is_same(s.rail, r) and not r.end: res = "suit"; break
					if s.grounded and t > 10.0: break
				if s.riding and res == "posé": res = "encore dessus"
				res = r.nom + (" bas " if r.end else " haut ") + res; tot[res] = tot.get(res, 0) + 1
				if res.contains("CHUTE") or res.contains("encore"): print("   %s : ligne %d, u %.0f/%.0f, saute %s, en %s" % [res, st.lines.find(r.line), u, r.b, saute, s.pos.round()])
	print("DESCENTE bilan : ", tot)

## n'importe quoi près des sièges, des câbles, des gares et des pylônes
func _hasard() -> void:
	var t0 := Time.get_ticks_msec(); var n := 0; var why := {}; var sat := 0; var rode := 0
	while Time.get_ticks_msec() - t0 < int(m.args.get("duree", 60)) * 1000:
		var l: Dictionary = st.lines[rng.randi() % st.lines.size()]; var x: float = rng.randf() * l.len if rng.randf() < 0.5 else (rng.randf_range(-12.0, 30.0) if rng.randf() < 0.5 else l.half + rng.randf_range(-30.0, 12.0)); x = fposmod(x, l.len); st._t = rng.randf() * 9000.0
		var c := st.cable(l, x); if not m.core.inside(c.x, c.z, 70.0): continue
		n += 1; var d := (st.cable(l, minf(x + 1.0, l.len)) - c); var yaw := atan2(d.x, d.z) + (rng.randf_range(-0.5, 0.5) if rng.randf() < 0.6 else rng.randf_range(-PI, PI)); var v := rng.randf_range(0.0, 20.0); var f := Vector3(sin(yaw), 0, cos(yaw))
		var p := c + Vector3(rng.randfn(0.0, 1.0), rng.randf_range(-3.5, 2.5), rng.randfn(0.0, 1.0)) - f * v * 0.3; s.place(p.x, p.z, yaw); var g := s._h(p.x, p.z)
		if p.y > g + 0.2: s._take_off(); s.pos = p
		s.vel = f * v + Vector3.UP * (rng.randf_range(-3.0, 3.0) if not s.grounded else 0.0); s.events.clear(); s._rail_no = 0.0; _still = 0.0; var o := _inp(); var was := false; var log := []
		for k in 120 * 12:
			if k % 36 == 0: o.steer = [0.0, 0.0, rng.randf_range(-1, 1)][rng.randi() % 3]; o.jump = rng.randf() < 0.3; o.tuck = float(rng.randf() < 0.3); o.brake = float(rng.randf() < 0.15); o.push = float(rng.randf() < 0.6); o.flip = [0.0, 0.0, 0.0, 1.0, -1.0][rng.randi() % 5]
			var w := _pas(o); was = was or s.riding or not s.assis.is_empty()
			if s.riding: rode += 1 if k % 120 == 0 else 0
			if not s.assis.is_empty(): sat += 1 if k % 120 == 0 else 0
			if w != "" and w != "choc":
				if w.begins_with("CHUTE"): why[w] = why.get(w, 0) + 1
				else: _note(w, "hasard ligne %d à %.0f m sur %.0f, cap %.2f" % [st.lines.find(l), x, l.half, yaw]); break
	print("HASARD : %d essais, %d s assis, %d s sur un câble ou un siège qui descend, chutes %s" % [n, sat, rode, why])
