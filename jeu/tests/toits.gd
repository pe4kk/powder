extends SceneTree
# toits et remontées : le skieur est lâché au-dessus de 40 toits, des gares et de 12 câbles à plusieurs vitesses et dans plusieurs sens.
# On compte : posé, glissé (m), sorti (revenu sur la neige), tombé (et pourquoi), bloqué, secousses (hauteur qui saute d'un pas à l'autre).
var m; var s: Skier
const DT := 1.0 / 120.0
func _initialize() -> void:
	m = load("res://main.tscn").instantiate(); root.add_child(m); await process_frame; m.set_process(false); m.set_physics_process(false); s = m.skier
	var houses := []; var seen := {}
	for k in m.station._polys: for h in m.station._polys[k]: if not seen.has(h.c) and m.core.inside(h.c.x, h.c.y, 110.0): seen[h.c] = true; houses.append(h)
	var pick := []; for i in 40: pick.append(houses[i * houses.size() / 40])
	if not OS.get_cmdline_user_args().has("cables"): for kmh in [15.0, 30.0, 50.0, 80.0]: _series("TOITS %d km/h" % kmh, pick.map(func(h): return [h.c, h.axis, h.rp]), kmh)
	if OS.get_cmdline_user_args().has("cables"): _cables(); quit(); return
	var g := []; for q in m.station.gares: g.append([q, Vector2(0, 1), null])
	for kmh in [30.0, 50.0]: _series("GARES %d km/h" % kmh, g, kmh)
	if not OS.get_cmdline_user_args().has("toits"): _cables()
	quit()

func _inp(o := {}) -> Dictionary: return {"steer": 0.0, "tuck": 0.0, "brake": 0.0, "push": 0.0, "jump": false, "flip": 0.0}.merged(o, true)
func _series(nm: String, list: Array, kmh: float) -> void:
	var n := 0; var pose := 0; var out := 0; var stuck := 0; var ride := 0; var why := {}; var glide := 0.0; var jerk := 0; var worst := 0.0; var shown := 0; var named := {}; var after := {}
	for e in list:
		for k in 8:
			var d: Vector2 = (e[1] as Vector2).rotated(k * PI / 4.0); var p: Vector2 = e[0] - d * 2.0; var y: float = m.solids.ground(p.x, p.y, 9999.0)[0]
			if y < m.core.height(p.x, p.y) + 1.5: continue
			n += 1; s.place(p.x, p.y, atan2(d.x, d.y)); s._take_off(); s.pos.y = y + 1.5; s.vel = Vector3(d.x, 0, d.y) * kmh / 3.6; s.events.clear(); var on := false; var end := false; var dist := 0.0; var fell := false
			for i in 120 * 14:
				var p0 := s.pos; var v0 := s.vel; var was := s.grounded; var slow := s.grounded and s.speed() < 4.0 and s.vel.y > -0.3 and i > 120; var aval := wrapf(atan2(s.normal.x, s.normal.z) - s.yaw, -PI, PI) if s.normal.y < 0.995 else 0.0
				s.step(DT, _inp({"push": 1.0 if slow else 0.0, "steer": clampf(-aval * 2.0, -1.0, 1.0) if slow else s.redresse()}))      # presque arrêté : on se tourne vers la pente, comme un joueur
				var dy := absf(s.pos.y - p0.y - v0.y * DT); var lim := 0.05 + 1.2 * s.speed() * DT + absf(s.vel.y - v0.y) * DT
				if dy > lim and s.crash_t <= 0.0:
					jerk += 1; worst = maxf(worst, dy)
					if dy > 0.25 and shown < 5: shown += 1; print("    secousse %.2f m en (%.1f, %.1f) : y %.2f -> %.2f, vy %.1f -> %.1f, au sol %s -> %s, matière %d, neige %.2f, toit %.2f" % [dy, s.pos.x, s.pos.z, p0.y, s.pos.y, v0.y, s.vel.y, was, s.grounded, s.on_rock, m.core.height(s.pos.x, s.pos.z), m.solids.ground(s.pos.x, s.pos.z, 9999.0)[0]])
				if s.events.has("crash"): why[s.crash_msg + (" (sur le toit)" if on and was and s.on_rock == 2 else (" (en sortant)" if on else ""))] = why.get(s.crash_msg + (" (sur le toit)" if on and was and s.on_rock == 2 else (" (en sortant)" if on else "")), 0) + 1; fell = true; break
				if s.events.has("railed"): named[s.rail_info.name] = named.get(s.rail_info.name, 0) + 1
				s.events.clear()
				if s.grounded and s.on_rock == 2: on = true; dist += s.speed() * DT
				if end: break
				if on and s.grounded and s.on_rock != 2: end = true
			if on: pose += 1; glide += dist
			if end: out += 1
			elif s.riding: ride += 1
			elif on and not fell: stuck += 1; after[Vector2i(s.pos.x, s.pos.z)] = "%.1f m/s, air %s, y %.0f, neige %.0f, sens %d, parti de %s" % [s.speed(), not s.grounded, s.pos.y, m.core.height(s.pos.x, s.pos.z), k, e[0]]
	print("%s : %d essais, posé %d, sorti %d, tombé %s, encore sur un câble %d, toujours sur le toit après 14 s %d %s, glisse moyenne %.1f m, secousses %d (pire %.2f m), figures %s" % [nm, n, pose, out, why, ride, stuck, after if stuck < 16 else "", glide / maxf(1.0, pose), jerk, worst, named])

func _cables() -> void:
	var ls: Array = m.station.lines; var tot := {}; var bad := 0
	for i in ls.size():
		var l: Dictionary = ls[i]; var brins := []
		for k in m.station.cables: for r in m.station.cables[k]: if is_same(r.line, l) and not brins.has(r) and not r.has("arc"): brins.append(r)
		if brins.is_empty(): continue
		for c in [[0.15, 30.0, false], [0.5, 50.0, false], [0.85, 70.0, false], [0.5, 50.0, true]]:
			var r: Dictionary = brins[int(c[0] * (brins.size() - 1))]; var u := lerpf(r.a, r.b, 0.3); var q := Parc.rail_at(r, u); s.place(q.x, q.z, r.yaw); s._take_off(); s.pos = q + Vector3(r.w.x * 0.8, 1.2, r.w.y * 0.8); s.vel = (Parc.rail_at(r, u + 1.0) - q).normalized() * c[1] / 3.6; s.events.clear()
			var on := false; var t := 0.0; var res := ""; var pyl := 0; var vm := 0.0; var h := 0.0
			for j in 120 * 200:
				m.station._t += DT; s.step(DT, _inp({"steer": s.redresse(), "jump": c[2] and s.riding and t > 1.0 and t < 1.4}))
				if s.riding: on = true; t += DT; vm = maxf(vm, s.speed()); h = s.pos.y - m.core.height(s.pos.x, s.pos.z)
				if s.events.has("metal"): pyl += 1
				if s.events.has("crash"): res = "CHUTE " + s.crash_msg; break
				s.events.clear()
				if on and not s.riding and s.grounded: res = "posé"; break
				if not on and s.grounded: res = "manqué"; break
			var key: String = res if res != "" else "sans fin"; tot[key] = tot.get(key, 0) + 1
			if key != "posé" or i % 12 == 0: print("  %s %s : %s, %.0f m en %.0f s, %d pylônes, max %d km/h, quitté à %.0f m de haut" % ["ligne %d (haut. %.0f)" % [i, q.y - m.core.height(q.x, q.z)], "saute" if c[2] else "%d km/h" % c[1], key, s.rail_info.get("len", 0.0), t, pyl, vm * 3.6, h])
	print("CÂBLES : ", tot)
	# sièges : on vise un siège précis, à trois vitesses et deux écarts
	tot = {}; var len := []
	var vus := []; for k in m.station.cables: for r in m.station.cables[k]: if r.has("arc") and r.b - r.a > 40.0 and not vus.has(r): vus.append(r)
	for i in range(0, vus.size(), maxi(1, vus.size() / 25)):
		var r: Dictionary = vus[i]
		for c in [[20.0, 0.0], [40.0, 0.5], [60.0, 0.0]]:
			var u: float = (r.a + r.b) * 0.5; u -= m.station.ecart(r, u); var way := Parc.rail_at(r, u + 1.0) - Parc.rail_at(r, u); u -= (c[0] / 3.6 - 5.0) * 0.3; var q := Parc.rail_at(r, u); s.place(q.x, q.z, r.yaw); s._take_off(); s.pos = q + Vector3(r.w.x * c[1], 0.6, r.w.y * c[1]); s.vel = way.normalized() * c[0] / 3.6; s.events.clear(); var on := false; var res := "manqué"; var t := 0.0; var off := 0.0
			for j in 120 * 30:
				m.station._t += DT; s.step(DT, _inp({"steer": s.redresse(), "jump": s.riding and t > 3.0 and t < 3.4}))
				if s.riding: on = true; t += DT; off = maxf(off, absf(m.station.ecart(s.rail, s.rail_u)) if t > 0.6 and s.rail.has("arc") else 0.0)
				if s.events.has("crash"): res = "CHUTE " + s.crash_msg; break
				s.events.clear()
				if s.grounded: res = "posé" if on else "manqué"; break
				if on: res = "jamais descendu"
			res = "%d km/h %s" % [c[0], res]; tot[res] = tot.get(res, 0) + 1; if on: len.append(off)
	print("SIÈGES : ", tot, ", décalage maximal avec le siège %.2f m" % (len.max() if len.size() > 0 else 0.0))
