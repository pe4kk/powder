extends SceneTree
# pointe.gd [--scans] : peut-on descendre de chaque sommet, entre les rochers, sur 150 m de dénivelé ? (demandé le 2027-01-01 : « même si c'est très dur »)
# Cherche la ligne la plus large qui descend, puis y envoie un skieur au clavier prudent. --scans : avec les rochers d'Ultra. --sommet=mot pour un seul.
var m; var R: Rocks; var hf: HeightField; var bloc := {}
func plein(c: Vector2i) -> bool:
	if not bloc.has(c): var x := c.x * 2.0; var z := c.y * 2.0; var y := hf.height(x, z); bloc[c] = R.probe(Vector3(x, y + 0.9, z), 0.7) != Vector3.ZERO or R.probe(Vector3(x + 1.0, y + 0.9, z + 1.0), 0.7) != Vector3.ZERO
	return bloc[c]
func libre(c: Vector2i, w: int) -> bool:
	for i in range(-w, w + 1): for j in range(-w, w + 1): if i * i + j * j <= w * w and plein(c + Vector2i(i, j)): return false
	return true
func ligne(o: Vector2i, w: int, but: float) -> Array:      # tas par tranches de coût ; toujours vers le bas
	var h := func(c: Vector2i) -> float: return hf.height(c.x * 2.0, c.y * 2.0)
	var y0: float = h.call(o); var cout := {o: 0.0}; var pr := {}; var tas := {0: [o]}; var k := 0; var vide := 0
	while vide < 60:
		if not tas.has(k): k += 1; vide += 1; continue
		vide = 0; var c: Vector2i = tas[k].pop_back(); if tas[k].is_empty(): tas.erase(k)
		if int(cout[c]) < k: continue
		var y: float = h.call(c)
		if y0 - y > but: return _suite(pr, c)
		for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1), Vector2i(1, 1), Vector2i(-1, 1), Vector2i(1, -1), Vector2i(-1, -1)]:
			var q := c + d; var l := Vector2(d).length() * 2.0; var p: float = (y - h.call(q)) / l
			if p < (-0.10 if q.distance_to(o) > 8.0 else -0.6) or absi(q.x - o.x) > 220 or absi(q.y - o.y) > 220: continue
			if q.distance_to(o) > 4.0 and not libre(q, w): continue
			var e: float = cout[c] + l * (1.0 + 6.0 * maxf(0.0, p - 1.0)); if e < cout.get(q, 1e9): cout[q] = e; pr[q] = c; tas.get_or_add(int(e), []).append(q)
	if w == 0: var bas := y0; for c in cout: bas = minf(bas, h.call(c))
	if w == 0: print('  bloqué après ', cout.size(), ' cases')
	return []
func _suite(pr: Dictionary, c: Vector2i) -> Array:
	var l := [c]
	while pr.has(l[-1]): l.append(pr[l[-1]])
	l.reverse(); return l
func _initialize() -> void:
	m = load("res://main.tscn").instantiate(); root.add_child(m); await process_frame; m.set_process(false); m.menu.close(); m.monde.save = false; hf = m.core; R = m.rocks; R.finish(); var s: Skier = m.skier; var mot := ""
	for a in OS.get_cmdline_user_args():
		if a == "--scans": R._habille(true)
		if a.begins_with("--sommet="): mot = a.get_slice("=", 1)
	var bon := 0; var nb := 0
	for L in JSON.parse_string(FileAccess.get_file_as_string("res://data/monde.json")).lieux:
		if L.k != "sommet" or mot != "" and not (L.n as String).contains(mot): continue
		nb += 1; bloc.clear(); var o := Vector2i(roundi(L.x / 2.0), roundi(L.z / 2.0)); var l := []; var w := 3
		while l.is_empty() and w > 0: w -= 1; l = ligne(o, w, 150.0)
		if l.is_empty(): l = ligne(o, 2, 50.0); w = 2      # sommet doux, au milieu d'un plateau
		if l.is_empty(): print("POINTE ", L.n, " : AUCUN PASSAGE"); continue
		var pire := 0.0; for c: Vector2i in l: pire = maxf(pire, rad_to_deg(acos(hf.normal(c.x * 2.0, c.y * 2.0, 2.0).y)))
		var y0 := hf.height(o.x * 2.0, o.y * 2.0); var mieux := 99; var dit := ""
		for vise in [18.0, 28.0]:
			var ch := 0; var k := 1; var tt := 0; var bout := false; var d := Vector2(l[2] - l[0]); s.place(o.x * 2.0, o.y * 2.0, atan2(d.x, d.y)); s.events.clear(); s.vel = Vector3(d.x, 0, d.y).normalized() * 3.0
			while tt < 120 * 150 and not bout:
				tt += 1; var p := Vector2(s.pos.x, s.pos.z)
				var g0 := k; for i in range(g0, mini(g0 + 14, l.size())): if p.distance_to(Vector2(l[i]) * 2.0) <= p.distance_to(Vector2(l[k]) * 2.0): k = i
				bout = k >= l.size() - 2 or y0 - s.pos.y > 150.0; d = Vector2(l[mini(k + 2 + int(s.speed() * 0.3), l.size() - 1)]) * 2.0 - p; var e := wrapf(s.yaw - atan2(d.x, d.y), -PI, PI)
				s.step(1.0 / 120.0, {"steer": clampf(e * 2.4, -1, 1), "tuck": 0.0, "push": 1.0 if s.speed() < 3.0 else 0.0, "brake": clampf((s.speed() * 3.6 - vise) / 8.0, 0, 1), "jump": false})
				if s.events.has("crash"): ch += 1; var q: Vector2i = l[mini(k + 2, l.size() - 1)]; var g := Vector2(l[mini(k + 4, l.size() - 1)] - l[k]); s.place(q.x * 2.0, q.y * 2.0, atan2(g.x, g.y)); k = mini(k + 2, l.size() - 1)
				s.events.clear()
				if ch > 12: break
			dit += " ; à %d km/h %s, %d chutes" % [vise, "en bas" if bout else "ARRÊTÉ en %s (point %d, %s)" % [s.pos.round(), k, l[k] * 2], ch]; if bout: mieux = mini(mieux, ch)
		if mieux == 0: bon += 1
		print("POINTE ", L.n, " : passage de %d m au moins, %d m de long, %d° au plus raide%s" % [w * 4 + 2, l.size() * 2, pire, dit])
	print("POINTE bilan : %d sommets sur %d descendus sans tomber" % [bon, nb]); quit()
