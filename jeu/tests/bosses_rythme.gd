extends SceneTree
# bosses_rythme.gd [i/n] : allure que les bosses donnent toutes seules, sans frein : en godille, tout droit, et en sautant de l'une à l'autre en 180 ; par piste, donc par type de bosses
var m; var s: Skier; var hf: HeightField
const DT := 1.0 / 120.0
func _line(p) -> Array:
	var r := []; var pts: Array = p.pts.duplicate(); if hf.height(pts[0][0], pts[0][1]) < hf.height(pts[-1][0], pts[-1][1]): pts.reverse()
	for i in pts.size() - 1:
		var a := Vector2(pts[i][0], pts[i][1]); var b := Vector2(pts[i + 1][0], pts[i + 1][1]); var L := a.distance_to(b); var u := 0.0
		while u < L: r.append(a.lerp(b, u / L)); u += 4.0
	return r.filter(func(q): return hf.inside(q.x, q.y, 75.0))
## sauter maintenant : se poserait-on au dos d'une bosse ?
func _dos() -> bool:
	var v := s.vel + s.normal * (3.0 + 3.4 * s.compress); var p := s.pos; var t := 0.0
	while t < 1.5:
		t += 0.03; v.y -= 9.81 * 0.03; p += v * 0.03
		if p.y <= hf.height(p.x, p.z) and t > 0.2: break
	var u := Vector2(v.x, v.z).normalized() * 0.7
	return hf.bump(p.x + u.x, p.z + u.y) - hf.bump(p.x - u.x, p.z - u.y) < -0.30
func _run(l: Array, k: int, mode: String) -> Dictionary:
	var d: Vector2 = (l[k + 2] - l[k]).normalized(); s.place(l[k].x, l[k].y, atan2(d.x, d.y)); s.vel = Vector3(d.x, 0, d.y) * 8.0; s.events.clear()
	var o := {"v": 0.0, "n": 0, "vac": 0, "chute": 0, "sauts": 0, "t": 0.0}; var held := 0.0; var wait := 0.5; var tour := false
	while o.t < 15.0 and k < l.size() - 6:
		var at := Vector2(s.pos.x, s.pos.z)
		for j in range(k, mini(k + 10, l.size())): if l[j].distance_squared_to(at) < l[k].distance_squared_to(at): k = j
		var q: Vector2 = l[mini(k + 4 + int(s.speed() * 0.25), l.size() - 1)]; var e := wrapf(atan2(q.x - at.x, q.y - at.y) - s.heading(), -PI, PI); var i := {"steer": 0.0, "tuck": 0.0, "push": 1.0 if s.speed() < 4.0 else 0.0, "brake": 0.0, "jump": false, "flip": 0.0}
		if mode == "godille": i.steer = clampf(-wrapf(e + 0.62 * signf(sin(o.t * TAU / 2.0)), -PI, PI) * 2.6, -0.8, 0.8)
		else: i.steer = clampf(-e * 1.2, -0.3, 0.3)
		if mode == "180 visé" and s.grounded and held <= 0.0: i.steer = clampf(-wrapf(e + 0.62 * signf(sin(o.t * TAU / 2.0)), -PI, PI) * 2.6, -0.8, 0.8)      # entre deux sauts, il tourne
		if mode.begins_with("180"):
			if s.grounded: 
				wait -= DT; tour = false
				if wait <= 0.0: held += DT; i.jump = held < 0.35 or (mode == "180 visé" and held < 1.6 and not _dos()); if not i.jump: held = 0.0; wait = 1.0
			else: 
				held = 0.0; wait = 1.0 if mode == "180 visé" else 0.45; tour = tour or absf(s.spin) > 1.4; i.steer = 0.0 if tour else 1.0
		s.step(DT, i); o.t += DT; o.v += s.speed() * 3.6; o.n += 1
		if s.events.has("stagger"): o.vac += 1
		if s.events.has("jump"): o.sauts += 1
		if s.events.has("crash"): o.chute = 1; o.msg = s.crash_msg; break
		s.events.clear()
	return o
func _initialize() -> void:
	m = load("res://main.tscn").instantiate(); root.add_child(m); await process_frame
	m.set_process(false); m.menu.close(); s = m.skier; hf = m.core; var a := OS.get_cmdline_user_args(); var part := 0; var nb := 1; var F := {}
	for x in a: if "/" in x: part = int(x.get_slice("/", 0)); nb = int(x.get_slice("/", 1))
	for p in m.features.pistes:
		if p.get("area", false) or p.name == "": continue
		var l := _line(p); var k := 0
		while k < l.size() - 30:
			var all := true; for j in range(k, k + 24, 4): if hf.bumpy(l[j].x, l[j].y) < 0.35: all = false; break
			if all: F.get_or_add(p.name, []).append([l, k]); k += 15
			else: k += 5
	var noms := F.keys()
	if a.has("court"): for k in noms: F[k] = F[k].slice(0, 5)
	for z in noms.size():
		if z % nb != part: continue
		for mode in (["godille", "droit", "180", "180 visé"] if not a.has("sauts") else ["180", "180 visé"]):
			var v := 0.0; var n := 0; var vac := 0; var ch := 0; var t := 0.0; var sa := 0; var why := {}
			for f in F[noms[z]]:
				var o := _run(f[0], f[1], mode); v += o.v; n += o.n; vac += o.vac; ch += o.chute; t += o.t; sa += o.sauts
				if o.has("msg"): why[o.msg] = why.get(o.msg, 0) + 1
			print("RYTHME %-16s %-8s %2d départs : %2.0f km/h, vacille %.1f fois par 10 s, chutes %2d %s, %d sauts" % [noms[z], mode, F[noms[z]].size(), v / maxi(1, n), vac * 10.0 / maxf(t, 0.1), ch, why, sa])
	quit()
