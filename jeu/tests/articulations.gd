extends SceneTree
# articulations.gd : pendant une chute, le corps se traverse-t-il ou se désarticule-t-il ? Beaucoup de chutes (piste, poudreuse, saltos, troncs), chaque pas mesuré.
# Part du temps de chute où chaque défaut se voit, et part des chutes où il dure plus d'un dixième de seconde.
const HIP := 0; const SHO := 2; const HEAD := 4; const ELB := 5; const WRI := 7; const KNE := 9; const ANK := 11; const TIP := 13; const TAIL := 15
var duree_max := []; var sorte_ := 0
var temps := {}; var chutes := {}; var pas := 0; var nb := 0; var pire := {}
func _seg(a: Vector3, b: Vector3, c: Vector3, d: Vector3, r: float) -> float:
	var q := Geometry3D.get_closest_points_between_segments(a, b, c, d); return r - q[0].distance_to(q[1])
func _defauts(p: Array[Vector3]) -> Dictionary:
	var o := {}; var hm := (p[0] + p[1]) * 0.5; var sm := (p[2] + p[3]) * 0.5; var front := (p[1] - p[0]).cross(sm - hm).normalized()
	var buste := 0.0; var jambes := 0.0; var bras := 0.0; var tete := 0.0; var plie := 180.0; var genou := 180.0; var pied := 0.0; var chev := 0.0; var tib := 0.0; var dos := 0.0; var ecart := 0.0; var ski := 0.0
	for s in 2:
		var t := 1 - s; var main := p[WRI + s] + (p[WRI + s] - p[ELB + s]) * 0.3; var bas := p[ANK + s]
		for c in [[hm, sm, 0.14], [p[0], p[2], 0.10], [p[1], p[3], 0.10]]:
			buste = maxf(buste, _seg(p[ELB + s], main, c[0], c[1], 0.045 + c[2])); buste = maxf(buste, _seg(p[KNE + s], bas, c[0], c[1], 0.06 + c[2]))
		buste = maxf(buste, _seg(p[KNE + s], p[KNE + s], hm, sm, 0.07 + 0.14))
		jambes = maxf(jambes, _seg(p[KNE + s], bas, p[HIP + t], p[KNE + t], 0.06 + 0.08))
		if s == 0: jambes = maxf(jambes, maxf(_seg(p[KNE], p[ANK], p[KNE + 1], p[ANK + 1], 0.12), _seg((p[HIP] + p[KNE]) * 0.5, p[KNE], (p[HIP + 1] + p[KNE + 1]) * 0.5, p[KNE + 1], 0.15)))
		for u in 2: bras = maxf(bras, maxf(_seg(p[ELB + s], main, p[HIP + u], p[KNE + u], 0.045 + 0.08), _seg(p[ELB + s], main, p[KNE + u], p[ANK + u], 0.045 + 0.06)))
		if s == 0: bras = maxf(bras, _seg(p[ELB], main, p[ELB + 1], p[WRI + 1], 0.09))
		tete = maxf(tete, maxf(_seg(p[ELB + s], main, p[HEAD], p[HEAD], 0.045 + 0.13), maxf(_seg(p[KNE + s], bas, p[HEAD], p[HEAD], 0.06 + 0.13), _seg(p[KNE + s], p[KNE + s], p[HEAD], p[HEAD], 0.07 + 0.13))))
		ski = maxf(ski, maxf(maxf(_seg(p[TAIL + s], p[TIP + s], hm, sm, 0.17), _seg(p[TAIL + s], p[TIP + s], p[HEAD], p[HEAD], 0.16)), maxf(_seg(p[TAIL + s], p[TIP + s], p[KNE + t], p[ANK + t], 0.09), _seg(p[TAIL + s], p[TIP + s], p[HIP + t], p[KNE + t], 0.11))))
		var cu := p[KNE + s] - p[HIP + s]; var ti := p[ANK + s] - p[KNE + s]; var pi := p[TIP + s] - p[TAIL + s]
		plie = minf(plie, rad_to_deg(cu.angle_to(p[SHO + s] - p[HIP + s]))); genou = minf(genou, 180.0 - rad_to_deg(cu.angle_to(ti)))
		var w := pi.normalized().cross((p[ANK + s] - p[TAIL + s])).normalized(); chev = maxf(chev, rad_to_deg(asin(clampf(absf(ti.normalized().dot(w)), 0.0, 1.0))))
		var kf := p[KNE + s] - (p[HIP + s] + p[ANK + s]) * 0.5
		if kf.length() > 0.12: var ax := ti.normalized(); kf -= ax * kf.dot(ax); var f := pi - ax * pi.dot(ax); if kf.length() > 0.02 and f.length() > 0.02: pied = maxf(pied, rad_to_deg(kf.angle_to(f)))
		var lat := (p[1] - p[0]).normalized(); if genou < 120.0: tib = maxf(tib, rad_to_deg(asin(clampf(absf(ti.normalized().dot(lat)), 0.0, 1.0))))
		dos = maxf(dos, -(p[ELB + s] - p[SHO + s]).dot(front)); ecart = maxf(ecart, rad_to_deg(asin(clampf((cu.normalized()).dot(lat) * (1.0 if s == 1 else -1.0), -1.0, 1.0))))
	for e in [["membre dans le buste (cm)", buste * 100.0, 4.0], ["jambe dans jambe (cm)", jambes * 100.0, 4.0], ["bras dans jambe ou bras (cm)", bras * 100.0, 4.0], ["membre dans la tête (cm)", tete * 100.0, 4.0], ["ski ou chaussure dans le corps (cm)", ski * 100.0, 4.0], ["pied tourné (°)", pied, 55.0], ["cheville tordue (°)", chev, 25.0], ["tibia de côté (°)", tib, 60.0], ["coude dans le dos (cm)", dos * 100.0, 20.0], ["cuisse trop écartée (°)", ecart, 60.0]]:
		if e[1] > e[2]: o[e[0]] = e[1]
	if plie < 50.0: o["plié en deux (°)"] = 180.0 - plie
	if genou < 45.0: o["genou écrasé (°)"] = 180.0 - genou
	return o
func _suit(s: Skier) -> void:
	var Z := {"steer": 0.0, "tuck": 0.0, "brake": 0.0, "push": 0.0, "jump": false, "flip": 0.0}; var vu := {}; var i := 0; var d: Ragdoll = s.doll; if d == null: return
	while not s.rising and i < 900 and s.crash_t > 0.0:
		s.step(1.0 / 120.0, Z); i += 1; var o := _defauts(d.p); pas += 1
		for k in o: temps[k] = temps.get(k, 0) + 1; vu[k] = vu.get(k, 0) + 1; pire[k] = maxf(pire.get(k, 0.0), o[k])
	nb += 1; s.events.clear(); duree_max.append([i / 120.0, sorte_, nb]); if i > 600 and OS.has_environment("LONG"): print("LONG sorte %d, %.1f s, v %.1f, defauts %s" % [sorte_, i / 120.0, d.vel.length(), vu])
	for k in vu: if vu[k] > 12: chutes[k] = chutes.get(k, 0) + 1
func _initialize() -> void:
	var m = load("res://main.tscn").instantiate(); root.add_child(m); await process_frame; m.set_process(false); m.set_physics_process(false); m.menu.close(); m.monde.save = false; var s: Skier = m.skier; var c: HeightField = m.core; var F: Forest = m.forest; m.rocks.finish(); m.crowd.quiet = true
	var gr: int = int(m.args.get("graine", 5)); var rng := RandomNumberGenerator.new(); rng.seed = gr; var t0 := Time.get_ticks_msec(); var duree: float = float(m.args.get("duree", 45)) * 1000.0; var pts := []
	for l in m.chrono.lines: if l.p.size() > 60: pts.append(l.p[rng.randi_range(10, l.p.size() - 20)])
	var k := 0; var limite: int = int(m.args.get("chutes", 240))
	while nb < limite and Time.get_ticks_msec() - t0 < duree:
		k += 1; var sorte := k % 4; sorte_ = sorte; var v := rng.randf_range(7.0, 24.0); var x := 0.0; var z := 0.0; var cap := 0.0; var y := 0.0; s.doll = null; s.crash_t = 0.0; s.rising = false
		if sorte == 3:      # en plein tronc, plus ou moins au milieu
			var i := rng.randi_range(0, F.xs.size() - 1); var o := Vector2(F.xs[i], F.zs[i]); if not c.inside(o.x, o.y, 150.0): continue
			var n: Vector3 = c.normal(o.x, o.y, 5.0); if n.y > 0.985: continue
			var d := Vector2(n.x, n.z).normalized(); var q := o - d * 5.0 + Vector2(-d.y, d.x) * rng.randf_range(-0.4, 0.4); s.place(q.x, q.y, atan2(d.x, d.y)); s.vel = Vector3(d.x, 0, d.y) * v; var j := 0
			while s.crash_t <= 0.0 and j < 120: s.step(1.0 / 120.0, {"steer": 0.0, "tuck": 0.0, "brake": 0.0, "push": 0.0, "jump": false, "flip": 0.0}); j += 1
			_suit(s); continue
		var p: Vector2 = pts[rng.randi() % pts.size()]; x = p.x + (45.0 if sorte == 1 else 0.0); z = p.y; if not c.inside(x, z, 150.0): continue
		var nn: Vector3 = c.normal(x, z, 5.0); if nn.y > 0.985 or nn.y < 0.8: continue
		cap = atan2(nn.x, nn.z) + rng.randf_range(-0.6, 0.6); s.place(x, z, cap); s.normal = nn; s.vel = Vector3(sin(cap), 0, cos(cap)) * v; s.vel -= nn * s.vel.dot(nn); s.tuck = rng.randf()
		if sorte == 2: s.pos.y += rng.randf_range(0.5, 2.0); s.flip = rng.randf_range(-3.1, 3.1); s._crash("essai", s.vel + Vector3(0, -3, 0))
		else: s._crash("essai", s.vel, s.vel * 0.10 + nn.cross(s.vel.normalized()) * rng.randf_range(-2.0, 2.0), s.vel * -0.22)
		_suit(s)
	var L := []; for e in temps: L.append(e)
	L.sort(); var tot := 0.0
	for e in L: print("ARTI %-30s %5.1f %% du temps, %3d %% des chutes, pire %.0f" % [e, 100.0 * temps[e] / pas, 100 * chutes.get(e, 0) / nb, pire[e]]); tot += 100.0 * chutes.get(e, 0) / nb
	duree_max.sort_custom(func(a, b): return a[0] < b[0]); print("ARTI durée : médiane %.1f s, 9/10 sous %.1f, plus longue %.1f" % [duree_max[nb / 2][0], duree_max[nb * 9 / 10][0], duree_max[-1][0]])
	print("ARTI bilan : %d chutes, %.1f s chacune, %.2f défaut durable par chute" % [nb, pas / 120.0 / maxi(1, nb), tot / 100.0]); quit()
