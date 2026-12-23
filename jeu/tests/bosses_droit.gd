extends SceneTree
# bosses_droit.gd : ce que les bosses pardonnent. 1) allure tenue, 20 s, tout droit ou en virages en rythme ; 2) ↑ tenue du haut en bas, et la même piste en virages (piste entière)
var m; var s: Skier; var hf: HeightField
const DT := 1.0 / 120.0
func _dn(p: Vector2) -> Vector2: var n := hf.normal(p.x, p.y, 8.0); return Vector2(n.x, n.z).normalized()
func _line(p) -> Array:
	var r := []; var pts: Array = p.pts.duplicate(); if hf.height(pts[0][0], pts[0][1]) < hf.height(pts[-1][0], pts[-1][1]): pts.reverse()
	for i in pts.size() - 1:
		var a := Vector2(pts[i][0], pts[i][1]); var b := Vector2(pts[i + 1][0], pts[i + 1][1]); var L := a.distance_to(b); var u := 0.0
		while u < L: r.append(a.lerp(b, u / L)); u += 4.0
	return r.filter(func(q): return hf.inside(q.x, q.y, 75.0))
## conduite : vise 14 m devant ; en virages, balance de part et d'autre toutes les 1,1 s ; key = clavier (0,7 au plus sans freiner)
func _drive(l: Array, k: int, t: float, turn: bool, vmax: float, schuss: bool, slow := false) -> Dictionary:
	var q: Vector2 = l[mini(k + 4 + int(s.speed() * 0.25), l.size() - 1)]; var e := wrapf(atan2(q.x - s.pos.x, q.y - s.pos.z) - s.yaw, -PI, PI); var sp := s.speed() * 3.6
	if turn: e = wrapf(e + 0.62 * signf(sin(t * TAU / 2.2)), -PI, PI)
	return {"steer": clampf(-e * (2.6 if turn else 1.2), -0.7, 0.7) if turn else clampf(-e * 1.2, -0.3, 0.3), "tuck": 1.0 if schuss else 0.0, "push": 1.0 if schuss or sp < 15.0 else 0.0, "brake": clampf((sp - vmax) / 8.0, 0.0, 1.0) if turn or slow else 0.0, "jump": false, "flip": 0.0}
func _near(l: Array, k: int) -> int:
	var at := Vector2(s.pos.x, s.pos.z)
	for j in range(k, mini(k + 10, l.size())): if l[j].distance_squared_to(at) < l[k].distance_squared_to(at): k = j
	return k
func _initialize() -> void:
	m = load("res://main.tscn").instantiate(); root.add_child(m); await process_frame
	m.set_process(false); m.menu.close(); s = m.skier; hf = m.core; var full := {}; var fields := []
	for p in m.features.pistes:
		if p.get("area", false): continue
		var l := _line(p); var n := 0; for q in l: if hf.bumpy(q.x, q.y) > 0.5: n += 1
		if n * 4 > 120: full["%s (%d m de bosses)" % [p.name, n * 4]] = l
		var k := 0
		while k < l.size() - 45:
			var all := true; for j in range(k, k + 40, 4): if hf.bumpy(l[j].x, l[j].y) < 0.35: all = false; break
			if all: fields.append([l, k]); k += 20
			else: k += 5
	print("BOSSES %d départs dans les bosses" % fields.size())
	for turn in [false, true]:
		for v in [35.0, 50.0, 65.0, 90.0]:
			var falls := 0; var other := 0; var first := []; var fall_t := []; var wob := 0; var time := 0.0; var lost := []; var inside := 0.0
			for f in fields:
				var l: Array = f[0]; var k: int = f[1]; var d: Vector2 = (l[k + 2] - l[k]).normalized(); s.place(l[k].x, l[k].y, atan2(d.x, d.y)); s.vel = Vector3(d.x, 0, d.y) * v / 3.6; s.events.clear(); var t := 0.0; var fs := 0.0; var vs := 0.0; var n := 0
				while t < 20.0 and k < l.size() - 6:
					k = _near(l, k); s.step(DT, _drive(l, k, t, turn, v, false)); s.vel = s.vel.limit_length(v / 3.6); t += DT; vs += s.speed() * 3.6; n += 1
					if s.mogul > 0.3: inside += DT
					if s.wobble > 0.25 and fs == 0.0: fs = t; first.append(t)
					if s.events.has("stagger"): wob += 1
					if s.events.has("crash"):
						if s.crash_msg.begins_with("Secoué"): falls += 1; fall_t.append(t)
						else: other += 1
						break
					s.events.clear()
				time += t; lost.append(vs / maxi(1, n))
			first.sort(); fall_t.sort(); lost.sort()
			print("BOSSES %s %2.0f km/h : déséquilibré %2d/%d (après %.1f s), chutes %2d/%d (après %.1f s ; %d sur autre chose), vacille %.1f fois par 10 s, allure moyenne %2.0f km/h" % ["virages   " if turn else "tout droit", v, first.size(), fields.size(), first[first.size() / 2] if first.size() else 0.0, falls, fields.size(), fall_t[fall_t.size() / 2] if fall_t.size() else 0.0, other, wob / maxf(1.0, inside) * 10.0, lost[lost.size() / 2]])
	for nm in full:
		for c in [["↑ tenue ", false, 200.0, true], ["freiné 40 ", false, 40.0, false], ["virages 40", true, 40.0, false], ["virages 50", true, 50.0, false], ["virages 60", true, 60.0, false]]:
			var l: Array = full[nm]; var d: Vector2 = (l[2] - l[0]).normalized(); s.place(l[0].x, l[0].y, atan2(d.x, d.y)); s.events.clear(); var t := 0.0; var k := 0; var falls := 0; var wob := 0; var vs := 0.0; var n := 0; var vx := 0.0; var why := {}; var runs := []
			while t < 240.0 and k < l.size() - 6:
				k = _near(l, k); s.step(DT, _drive(l, k, t, c[1], c[2], c[3], c[0].begins_with("freiné"))); t += DT
				if s.mogul > 0.3: vs += s.speed() * 3.6; n += 1; vx = maxf(vx, s.speed() * 3.6)
				if s.events.has("stagger"): wob += 1
				if s.events.has("moguls"): runs.append(s.mogul_run)
				if s.events.has("crash"): falls += 1; why[s.crash_msg] = why.get(s.crash_msg, 0) + 1
				s.events.clear()
			print("DESCENTE %-36s %s : %5.1f s, dans les bosses %2.0f km/h (max %3.0f), vacille %2d, chutes %d %s, séries %s" % [nm, c[0], t, vs / maxi(1, n), vx, wob, falls, why, runs])
	quit()
