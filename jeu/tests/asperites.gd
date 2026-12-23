extends SceneTree
# petites formes des pistes (tools/make_asperites.py), chaque essai fait avec puis sans elles :
# (« --descentes » ou « --rebords » : la première ou la seconde moitié seulement)
# descentes au pilote à 40, 60, 80 km/h (petits envols, chutes), puis traversées des rebords (sortie, frôlement, retour sur la piste, saut voulu)
const STILL := {"steer": 0.0, "tuck": 0.0, "brake": 0.0, "push": 0.0, "jump": false}
var m; var s: Skier

func _initialize() -> void:
	m = load("res://main.tscn").instantiate(); root.add_child(m); await process_frame
	m.set_process(false); s = m.skier; var bn: int = m.core._bn
	if not m.args.has("rebords"):
		var only: String = m.args.get("pistes", "Belvédère,Mont-Blanc,Arpette,Aiguille Rouge,Secret,Grand Renard,Myrtilles,Edelweiss,Tuffes,Crêtes,Saint-Jacques,Cachette")
		for nm in only.split(","):
			for v in [40, 60, 80]:
				var a := []
				for on in [true, false]: m.core._bn = bn if on else 0; a.append(_run(nm, v))
				print("ASP %-14s %d km/h : %4.0f m, moyenne %2.0f (sans : %2.0f), envols %d (sans : %d), %.1f par km en plus, médian %.2f s, plus long %.2f (%.2f), chutes %d %s (sans : %d), vacille %d (%d)" % [nm, v, a[0].d, a[0].v, a[1].v, a[0].f.size(), a[1].f.size(), (a[0].f.size() - a[1].f.size()) / maxf(0.1, a[0].d / 1000.0), _med(a[0].f), a[0].f[-1] if a[0].f.size() else 0.0, a[1].f[-1] if a[1].f.size() else 0.0, a[0].c, a[0].w, a[1].c, a[0].s, a[1].s])
	if m.args.has("descentes"): quit(); return
	m.core._bn = bn; var pts := _edges(); print("REBORD %d endroits" % pts.size())
	for e in [["sortie 90°", 90.0, 1.0, false], ["sortie 45°", 45.0, 1.0, false], ["frôle 15°", 15.0, 1.0, false], ["retour 45°", 45.0, -1.0, false], ["saut 45°", 45.0, 1.0, true]]:
		for v in ([40, 60, 80] if e[1] < 90.0 else [30, 50]):
			var t := []
			for on in [true, false]:
				m.core._bn = bn if on else 0; var r := {"f": [], "h": 0.0, "c": 0, "w": {}, "s": 0, "v": 0.0}
				for q in pts: _cross(q, e, v, r)
				r.f.sort(); t.append(r)
			var n := pts.size(); print("REBORD %-10s %d km/h : envols %d/%d (sans : %d), médian %.2f s (%.2f), plus long %.2f (%.2f), vitesse après %.0f (%.0f), chutes %d %s (sans : %d %s), vacille %d (%d)" % [e[0], v, t[0].f.size(), n, t[1].f.size(), _med(t[0].f), _med(t[1].f), t[0].f[-1] if t[0].f.size() else 0.0, t[1].f[-1] if t[1].f.size() else 0.0, t[0].v / n * 3.6, t[1].v / n * 3.6, t[0].c, t[0].w, t[1].c, t[1].w, t[0].s, t[1].s])
	quit()

func _med(a: Array) -> float: return a[a.size() / 2] if a.size() else 0.0

func _run(nm: String, v: int) -> Dictionary:
	var best = null; var bl := 0.0
	for q in m.features.pistes:
		if q.name != nm or q.get("area", false): continue
		var l := 0.0; for i in q.pts.size() - 1: l += Vector2(q.pts[i][0], q.pts[i][1]).distance_to(Vector2(q.pts[i + 1][0], q.pts[i + 1][1]))
		if l > bl: bl = l; best = q
	var pts: Array = best.pts.duplicate(); if m.core.base(pts[0][0], pts[0][1]) < m.core.base(pts[-1][0], pts[-1][1]): pts.reverse()
	m._route.clear(); m._route_i = 0
	for q in pts:
		if m.core.inside(q[0], q[1], 75.0): m._route.append(Vector2(q[0], q[1]))
	var a: Vector2 = m._route[0]; var b: Vector2 = m._route[1]; s.place(a.x, a.y, atan2(b.x - a.x, b.y - a.y)); s.vel = Vector3(sin(s.yaw), 0, cos(s.yaw)) * 6.0; m.args["vmax"] = str(v); s.events.clear()
	var t := 0.0; var r := {"d": 0.0, "v": 0.0, "f": [], "c": 0, "w": "", "s": 0}; var air := 0.0
	while t < 260.0 and Vector2(s.pos.x, s.pos.z).distance_to(m._route[-1]) > 20.0:
		var p := s.pos; s.step(1.0 / 120.0, m._pilot()); t += 1.0 / 120.0; r.d += Vector2(s.pos.x - p.x, s.pos.z - p.z).length()
		for ev in s.events:
			if ev == "crash": r.c += 1; r.w += "%s (%.0f, %.0f) " % [s.crash_msg, s.pos.x, s.pos.z]
			if ev == "stagger": r.s += 1
		s.events.clear()
		if not s.grounded: air = s.air_time
		elif air > 0.0:
			if air > 0.12: r.f.append(air)
			air = 0.0
	r.v = r.d / t * 3.6; r.f.sort(); return r

## endroits où un rebord borde la piste, un tous les 40 m environ : [point, vers le hors-piste, vers l'aval]
func _edges() -> Array:
	var out := []; var c: HeightField = m.core; var used := {}
	for q in m.features.pistes:
		if q.get("area", false) or str(q.name) == "": continue
		for i in q.pts.size() - 1:
			var a := Vector2(q.pts[i][0], q.pts[i][1]); var b := Vector2(q.pts[i + 1][0], q.pts[i + 1][1]); var d := (b - a).normalized(); var u := 0.0
			while u < a.distance_to(b):
				for sd in [-1.0, 1.0]:
					var w: Vector2 = Vector2(-d.y, d.x) * sd; var o: Vector2 = a + d * u
					for e in range(5, 25):
						var p: Vector2 = o + w * e
						if c.bump(p.x, p.y) > 0.46 and c.bumpy(p.x, p.y) == 0.0 and m.mask.piste(p.x, p.y) < 0.62 and not used.has(Vector2i(p / 40.0)):
							used[Vector2i(p / 40.0)] = true; var g: float = c.base(p.x - d.x * 5.0, p.y - d.y * 5.0) - c.base(p.x + d.x * 5.0, p.y + d.y * 5.0); out.append([p, w, d if g > 0.0 else -d]); break
				u += 12.0
	var few := []; for i in range(0, out.size(), maxi(1, out.size() / 200)): few.append(out[i])
	return few

func _cross(q: Array, e: Array, v: int, r: Dictionary) -> void:
	var a: float = deg_to_rad(e[1]); var f: Vector2 = q[2] * cos(a) + q[1] * sin(a) * e[2]; var p: Vector2 = q[0] - f * minf(9.0, 5.0 / maxf(0.3, sin(a)))
	s.place(p.x, p.y, atan2(f.x, f.y)); s.vel = Vector3(f.x, 0, f.y) * v / 3.6; s.events.clear(); var air := 0.0; var top := 0.0; var fell := false
	for k in 200:
		var near := Vector2(s.pos.x, s.pos.z).distance_to(q[0]) < 1.6
		s.step(1.0 / 120.0, STILL if not e[3] else {"steer": 0.0, "tuck": 0.0, "brake": 0.0, "push": 0.0, "jump": not near and k < 100 and s.grounded and (Vector2(s.pos.x, s.pos.z) - q[0]).dot(f) < 0.0})
		if s.events.has("stagger"): r.s += 1
		if s.events.has("crash"): r.c += 1; r.w[s.crash_msg] = r.w.get(s.crash_msg, 0) + 1; fell = true; break
		s.events.clear()
		if not s.grounded: air = s.air_time; top = maxf(top, air)
	if top > 0.12: r.f.append(top)
	if not fell: r.v += s.speed()
