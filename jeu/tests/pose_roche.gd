extends SceneTree
# pose_roche.gd : les skis sont-ils posés sur ce qu'on voit, parois et grands rochers compris ? Des skieurs lâchés aux endroits où un défaut a été vu, puis autour de grands rochers tirés au sort.
# Mesures : arrêts nets sans cause visible (plus de 15 km/h perdus en un dixième de seconde sans chute, et aucune roche dessinée devant lui), skis plus bas ou plus haut que la surface dessinée, sauts de hauteur d'un pas à l'autre.
const LIEUX := [[1331.0, 793.0, -2.41, 13.0], [1360.0, 830.0, 1.73, 1.5], [4745.0, 5892.0, 0.0, 12.0], [4745.0, 5892.0, 1.57, 12.0], [4745.0, 5892.0, -1.57, 12.0], [4745.0, 5892.0, 3.1, 12.0]]
var m; var s: Skier; var R: Rocks; var _f := {}
func _initialize() -> void:
	m = load("res://main.tscn").instantiate(); root.add_child(m); await process_frame; m.set_process(false); m.set_physics_process(false); m.menu.close(); m.monde.save = false; s = m.skier; R = m.rocks; if "--scans" in OS.get_cmdline_user_args(): R.finish(); R._habille(true)      # rochers d'Ultra
	for l in LIEUX: _essai(Vector2(l[0], l[1]), l[2], l[3], true)
	var rng := RandomNumberGenerator.new(); rng.seed = 5; var n := 0; var t := [0, 0, 0, 0.0]; var t0 := Time.get_ticks_msec()
	while n < 400 and Time.get_ticks_msec() - t0 < 60000:
		var i := rng.randi() % R.xs.size(); var r: float = R._raw[i * 6 + 2]; if r < 3.3: continue
		var a := rng.randf() * TAU; var p := Vector2(R.xs[i], R.zs[i]) + Vector2(sin(a), cos(a)) * r * rng.randf_range(1.6, 2.4); if not m.core.inside(p.x, p.y, 60.0): continue
		var e := _essai(p, atan2(R.xs[i] - p.x, R.zs[i] - p.y) + rng.randf_range(-0.7, 0.7), rng.randf_range(4.0, 14.0), false); n += 1
		for k in 3: t[k] += e[k]
		t[3] = maxf(t[3], e[3])
	print("POSE bilan : %d passages, %d arrêts nets sans cause visible (%d contre une roche qu'on voit), skis enfoncés de plus de 35 cm dans la roche dessinée %d pas sur mille, sauts de plus de 60 cm en un pas : %d ; pire enfoncement %.2f m" % [n, t[0], murs, 1000 * t[1] / maxi(1, _pas), t[2], t[3]]); quit()
var _pas := 0; var murs := 0
func _essai(p: Vector2, cap: float, v: float, dit: bool) -> Array:
	s.place(p.x, p.y, cap); s.events.clear(); s.vel = Vector3(sin(cap), 0, cos(cap)) * v; var o := [0, 0, 0, 0.0]; var vs := []; var y0 := s.pos.y; var p1 := s.pos; var av := s.vel.normalized(); var txt := ""
	for i in 240:
		s.step(1.0 / 120.0, {"steer": 0.0, "tuck": 0.0, "push": 0.0, "brake": 0.0, "jump": false}); vs.append(s.speed() * 3.6); if s.crash_t > 0.0: txt += " chute à %.2f s : %s" % [i / 120.0, s.crash_msg]; break
		_pas += 1; if vs.size() > 12 and vs[-13] - vs[-1] > 15.0: var vu := _devant(s.pos, av); o[0] += int(not vu); murs += int(vu); txt += ("" if vu else " SANS CAUSE") + " arrêt net à %.2f s en %.0f,%.0f (%.0f à %.0f)" % [i / 120.0, s.pos.x, s.pos.z, vs[-13], vs[-1]]; vs.clear()
		if i > 12 and absf(s.pos.y - y0) > 0.6: o[2] += 1; txt += " saut de %.2f m à %.2f s en %.1f,%.1f (sol %s, roche %d, poussée %s)" % [s.pos.y - y0, i / 120.0, s.pos.x, s.pos.z, s.grounded, s.on_rock, Vector2(s.pos.x, s.pos.z) - Vector2(p1.x, p1.z)]
		y0 = s.pos.y; p1 = s.pos; if s.vel.length() > 3.0: av = s.vel.normalized()
		if s.grounded and i % 4 == 0:
			var e := _dessus(s.pos) - s.pos.y; o[3] = maxf(o[3], e); if e > 0.35: o[1] += 4
	if dit or o[0] > 0 or o[2] > 0: print("POSE lieu ", p, " cap ", cap, " :", txt if txt != "" else " rien", " ; enfoncement au pire ", snappedf(o[3], 0.01), " m, fin ", Vector2(s.pos.x, s.pos.z).round(), " à ", roundi(s.speed() * 3.6), " km/h")
	s.crash_t = 0.0; s.doll = null; s.rising = false; return o
## surface dessinée à la verticale des pieds, sous la taille : neige, paroi, maillage le plus fin des rochers
func _dessus(q: Vector3) -> float:
	var out: float = maxf(m.core.height(q.x, q.z), m.solids.paroi(q.x, q.z))
	for i in R._near.get(Vector2i(floori(q.x / 8.0), floori(q.z / 8.0)), PackedInt32Array()):
		var r: float = R._raw[i * 6 + 2]; var fr := R._frame(i); var k: int = R._forme(i) if R.has_method("_forme") else int(R._raw[i * 6 + 5]); if not _f.has(k): _f[k] = (R._scan if R.scans else R._modeles)[0][k].get_faces()
		var a: Vector3 = (fr[0] as Basis) * (q + Vector3(0, 0.9, 0) - fr[2]) / r; var d: Vector3 = (fr[0] as Basis) * Vector3.DOWN; var f: PackedVector3Array = _f[k]
		for t in range(0, f.size(), 3):
			var h = Geometry3D.ray_intersects_triangle(a, d, f[t], f[t + 1], f[t + 2]); if h != null: out = maxf(out, q.y + 0.9 - (h - a).length() * r)
	return out

## une roche dessinée devant lui, entre les genoux et la tête ?
func _devant(q: Vector3, d: Vector3) -> bool:
	if m.forest.nearest(q.x, q.z, 3.0).d < 1.2: return true      # un arbre
	d = Vector3(d.x, 0, d.z).normalized()
	for i in R._near.get(Vector2i(floori(q.x / 8.0), floori(q.z / 8.0)), PackedInt32Array()):
		var r: float = R._raw[i * 6 + 2]; var fr := R._frame(i); var k: int = R._forme(i) if R.has_method("_forme") else int(R._raw[i * 6 + 5]); if not _f.has(k): _f[k] = (R._scan if R.scans else R._modeles)[0][k].get_faces()
		var f: PackedVector3Array = _f[k]
		for up in [0.2, 0.5, 0.9, 1.4]: for an in [-0.8, 0.0, 0.8]:
			var a: Vector3 = (fr[0] as Basis) * (q + Vector3(0, up, 0) - d * 0.6 - fr[2]) / r; var e: Vector3 = (fr[0] as Basis) * d.rotated(Vector3.UP, an)
			for t in range(0, f.size(), 3): var h = Geometry3D.ray_intersects_triangle(a, e, f[t], f[t + 1], f[t + 2]); if h != null and (h - a).length() * r < 1.8: return true
	return maxf(m.solids.paroi(q.x + d.x, q.z + d.z), m.core.height(q.x + d.x, q.z + d.z)) > q.y + 0.5
