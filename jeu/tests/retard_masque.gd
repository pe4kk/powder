extends SceneTree
# retard_masque.gd [--part=i/n] [--v=40] [--sec=45] : si le calcul du masquage (masquage.gd) a du retard, quels arbres visibles manquent, et à quelle distance ? Pistes entières à vive allure, vol compris, calcul refait dixième par dixième.
const RETARDS := [2, 4, 8, 14, 26]      # dixièmes de seconde
func _initialize() -> void:
	Relais.coupe = true; MemoireNeige.coupe = true
	var m = load("res://main.tscn").instantiate(); root.add_child(m); await process_frame; m.menu.close(); m.set_process(false); m.set_physics_process(false)
	var f: Forest = m.forest; var ma: Masquage = m.masquage; var hf: HeightField = f._hf; var V := float(m.args.get("v", "40")); var pt := String(m.args.get("part", "0/1")).split("/"); var fin := Time.get_ticks_msec() + int(float(m.args.get("sec", "45")) * 1000.0)
	# boîtes : les carrés de près, faits d'avance pour toute la forêt, puis ceux de loin
	var bo := PackedFloat32Array(); var de := {}; var centre := {}
	for key in f._tiles:
		var t: Dictionary = f._tiles[key]
		for g in [t.mi, t.far]:
			if centre.has(g): continue
			var i: int = ma._rang[g]; centre[g] = [g.global_transform * Masquage.boite(g).get_center(), bo.size() / 6]; bo.append_array(ma._boites.slice(i * 6, i * 6 + 6)); bo[-1] = 600.0
		var l := []
		for r: PackedInt32Array in t.runs:
			var lo := Vector3(INF, INF, INF); var hi := -lo
			for k in range(r[1], r[2]): var o := k * 16; var p := Vector3(f._buf[o + 3], f._buf[o + 7], f._buf[o + 11]); var w: float = f._buf[o + 5] * 0.25; lo = lo.min(p - Vector3(w, 1, w)); hi = hi.max(p + Vector3(w, f._buf[o + 5] * 1.02, w))
			l.append([r[1], r[2], bo.size() / 6]); bo.append_array(PackedFloat32Array([(lo.x + hi.x) * 0.5, (lo.z + hi.z) * 0.5, Vector2(hi.x - lo.x, hi.z - lo.z).length() * 0.5, lo.y, hi.y, 200.0]))
		de[key] = l
	var res := {}; for q in RETARDS: res[q] = {"arbres": {}, "n": 0, "pres": 1e9, "ex": ""}
	var ordre: Array = m.chrono.lines.duplicate(); seed(4); ordre.shuffle(); var faites := 0; var vus := 0
	for z in range(int(pt[0]), ordre.size(), int(pt[1])):
		if Time.get_ticks_msec() > fin: break
		var l: Dictionary = ordre[z]; var y := -INF; var vy := 0.0; var hist := []; var s := 0.0; faites += 1
		while s < (l.p.size() - 6) * 6.0 and Time.get_ticks_msec() < fin + 5000:
			s += V * 0.1; var a := int(s / 6.0); var q: Vector2 = l.p[a].lerp(l.p[a + 1], s / 6.0 - a); var d: Vector2 = (l.p[a + 3] - l.p[maxi(a - 1, 0)]).normalized(); var sol := hf.height(q.x, q.y)
			if y == -INF: y = sol
			vy -= 1.03; y += vy * 0.1
			if y < sol: vy = clampf((sol - y) * 10.0 + vy, -V, V * 0.3); y = sol
			var e := Vector3(q.x - d.x * 6.0, 0, q.y - d.y * 6.0); e.y = maxf(y + 3.4, hf.height(e.x, e.z) + 1.2)
			var oeil := e + Vector3(d.x * V, vy, d.y * V) * 0.12 + Vector3(0, Masquage.HAUT + maxf(0.0, vy) * 0.3, 0); hist.append(Masquage.juge(hf, oeil, atan2(d.x, d.y), bo, Masquage.proches(oeil, bo)))
			if hist.size() > 30: hist.pop_front()
			if hist.size() < 27 or hist.size() % 2 == 1 and int(s) % 2 == 0: continue
			for c in _autour(f, Vector2(e.x, e.z), 250.0):
				var o := Vector2(f.xs[c] - e.x, f.zs[c] - e.z); var dd := o.length(); if dd < 12.0 or o.dot(d) < dd * 0.82: continue
				var k := f._rank[c]; var key := f._tile_of(f.xs[c], f.zs[c]); var t: Dictionary = f._tiles[key]; var b := -1; vus += 1
				if e.distance_to(centre[t.far][0]) >= t.far.visibility_range_begin: b = centre[t.far][1]
				elif e.distance_to(centre[t.mi][0]) >= t.mi.visibility_range_begin: b = centre[t.mi][1]
				else: for g in de[key]: if k >= g[0] and k < g[1]: b = g[2]
				var cache := RETARDS.filter(func(w): return hist[hist.size() - 1 - w][b] == 1)
				if cache.is_empty() or not _libre(hf, e, Vector3(f.xs[c], hf.height(f.xs[c], f.zs[c]) + f.hs[c] * 0.7, f.zs[c])): continue
				for w in cache: var u: Dictionary = res[w]; u.arbres[c] = minf(u.arbres.get(c, 1e9), dd); if dd < u.pres: u.pres = dd; u.ex = "%s à %d m du départ" % [l.name, s]
	for w in RETARDS:
		var u: Dictionary = res[w]; var ds: Array = u.arbres.values(); print("RETARD %.1f s : %d arbres manquants, dont %d à moins de 150 m et %d à moins de 80 m ; au plus près %d m (%s)" % [w * 0.1, ds.size(), ds.filter(func(x): return x < 150.0).size(), ds.filter(func(x): return x < 80.0).size(), u.pres if u.ex != "" else -1, u.ex])
	print("RETARD bilan : %d pistes, %d regards" % [faites, vus]); quit()
func _autour(f: Forest, c: Vector2, ray: float) -> Array:
	var o := []; var g := Forest.GCELL
	for i in range(floori((c.x - ray) / g), floori((c.x + ray) / g) + 1):
		for j in range(floori((c.y - ray) / g), floori((c.y + ray) / g) + 1): o.append_array(f._grid.get(Vector2i(i, j), PackedInt32Array()))
	return o
func _libre(hf: HeightField, e: Vector3, c: Vector3) -> bool:
	var l := e.distance_to(c); var s := 3.0
	while s < l - 3.0:
		var u := e.lerp(c, s / l); if hf.height(u.x, u.z) > u.y - 0.3: return false
		s += 1.5
	return true
