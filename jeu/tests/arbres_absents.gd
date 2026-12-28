extends SceneTree
# arbres_absents.gd [--qualite=0] [--ips=25] [--part=i/n] [--sec=45] : très vite, et en l'air au-dessus des cassures, un arbre qu'aucun relief ne cache est-il dessiné ?
# --charge=1 : en même temps, un secteur de neige plein de traces se recalcule sans arrêt (memoire_neige.gd), comme sur une piste très fréquentée
# Le chemin suit les pistes et les couloirs de forêt, en vol libre dès que la pente se dérobe ; le temps passe en vrai, pour que la tâche de fond (masquage.gd) ait son vrai retard.
func _initialize() -> void:
	Relais.coupe = true; MemoireNeige.coupe = true
	var m = load("res://main.tscn").instantiate(); root.add_child(m); await process_frame; await process_frame; m.menu.close(); m.set_process(false); m.set_physics_process(false)
	var f: Forest = m.forest; var ma: Masquage = m.masquage; var hf: HeightField = f._hf; var cam: Camera3D = m.camera; var dt := 1.0 / float(m.args.get("ips", "25"))
	var pt := String(m.args.get("part", "0/1")).split("/"); var fin := Time.get_ticks_msec() + int(float(m.args.get("sec", "45")) * 1000.0); var centre := {}; var bilan := {}; var vus := 0; var traj := 0
	var r := RandomNumberGenerator.new(); r.seed = 11 + int(pt[0]); var charge: bool = m.args.has("charge"); var plein := _plein(r) if charge else []; var tache := -1; var durees := []; var depuis := 0; var ages := []; var job := -1; var lance := 0; var pres := 0
	if charge: var t0 := Time.get_ticks_msec(); MemoireNeige._calcule({"s": MemoireNeige.secteur(2300.0, 1200.0)}, plein, m.core); print("ABSENTS un secteur plein : %d ms" % (Time.get_ticks_msec() - t0))
	var lieux := _cassures(m, f, hf); var nl := lieux.size(); lieux = lieux.filter(func(c): return c[2] % int(pt[1]) == int(pt[0])); print("ABSENTS %d cassures qui cachent des arbres" % nl)
	while Time.get_ticks_msec() < fin and traj < lieux.size() * 3:
		var l: Dictionary = lieux[traj / 3][0]; var V: float = [25.0, 40.0, 55.0][traj % 3]; traj += 1
		var n: int = l.p.size(); var s: float = maxf(0.0, lieux[(traj - 1) / 3][1] * 6.0 - V * 1.6); var q: Vector2 = l.p[0]; var y := -INF; var vy := 0.0; var absents := {}
		for i in int(3.0 / dt):
			var t0 := Time.get_ticks_usec(); s += V * dt; var u := s / 6.0; var a := int(u); if a >= n - 3: break
			q = (l.p[a] as Vector2).lerp(l.p[a + 1], u - a); var d: Vector2 = (l.p[mini(a + 3, n - 1)] - l.p[maxi(a - 1, 0)]).normalized(); var sol := hf.height(q.x, q.y)
			if y == -INF: y = sol
			vy -= 10.3 * dt; y += vy * dt
			if y < sol: vy = clampf((sol - y) / dt + vy, -V, V * 0.3); y = sol
			var e := Vector3(q.x - d.x * 6.0, 0.0, q.y - d.y * 6.0); e.y = maxf(y + 3.4, hf.height(e.x, e.z) + 1.2); cam.position = e; cam.look_at(Vector3(q.x, y + 1.0, q.y) + Vector3(d.x, 0, d.y) * 4.0)
			m.terrain.update(e); if not m.args.has("fige") or i < 10 or i % int(m.args.fige) == 0: ma._t = 0.0 if m.args.has("fige") else ma._t; ma.suit(dt, Vector3(d.x * V, vy, d.y * V))
			if ma._job != job: if job >= 0: ages.append(Time.get_ticks_msec() - lance)
			if ma._job != job: job = ma._job; lance = Time.get_ticks_msec()
			f.see_through(e, Vector3(q.x, y + 0.7, q.y))
			if i > 12:
				var e2 := Vector2(e.x, e.z)
				for c in _autour(f, e2, 400.0) if i % 3 == 0 else []:
					var o := Vector2(f.xs[c] - e.x, f.zs[c] - e.z); var dd := o.length(); if dd < 12.0 or o.dot(d) < dd * 0.82: continue
					var why := _absent(f, ma, f._rank[c], c, dd, e, centre)
					if why == "": absents.erase(c); vus += 1; continue
					pres += 1
					if not _libre(hf, e, Vector3(f.xs[c], hf.height(f.xs[c], f.zs[c]) + f.hs[c] * 0.7, f.zs[c])): continue
					absents[c] = absents.get(c, 0.0) + dt * 3.0; var b: Array = bilan.get_or_add(why, [0, 0.0, 1e9, {}]); b[0] += 1; b[1] = maxf(b[1], absents[c]); b[2] = minf(b[2], dd); b[3][V] = b[3].get(V, 0) + 1
			if charge and (tache < 0 or WorkerThreadPool.is_task_completed(tache)):
				if tache >= 0: WorkerThreadPool.wait_for_task_completion(tache); durees.append(Time.get_ticks_msec() - depuis)
				depuis = Time.get_ticks_msec(); tache = WorkerThreadPool.add_task(MemoireNeige._calcule.bind({"s": MemoireNeige.secteur(2300.0, 1200.0)}, plein, m.core), false)
			await process_frame
			var reste := int(dt * 1e6) - (Time.get_ticks_usec() - t0); if reste > 0: OS.delay_usec(reste)
	if tache >= 0: WorkerThreadPool.wait_for_task_completion(tache)
	if charge: print("ABSENTS charge : ", durees.slice(0, 12), " ms")
	ages.sort(); print("ABSENTS calcul du masquage : médiane %d ms, au pire %d ms ; arbres masqués regardés %d" % [ages[ages.size() / 2], ages[-1], pres] if not ages.is_empty() else "ABSENTS aucun calcul")
	var tot := 0
	for k in bilan: tot += bilan[k][0]; print("ABSENTS %s : %d fois, jusqu'à %.2f s, au plus près %d m ; par vitesse %s" % [k, bilan[k][0], bilan[k][1], bilan[k][2], bilan[k][3]])
	print("ABSENTS bilan : %d défauts sur %d arbres regardés, %d trajets" % [tot, vus, traj]); quit()

## 80 passages de 180 points : deux fois un secteur plein (96 ko), pour imiter un PC deux fois plus lent que celui-ci
func _plein(r: RandomNumberGenerator) -> Array:
	var l := []
	for z in 80:
		var b := PackedByteArray(); b.resize(MemoireNeige.TETE + 180 * MemoireNeige.PT); b.encode_u32(0, z); b.encode_u16(8, 180); var x := r.randf_range(5000, 60000); var g := r.randf_range(-60, 60)
		for i in 180:
			var k := MemoireNeige.TETE + i * MemoireNeige.PT; b.encode_u16(k, int(clampf(x + g * i, 0, 65535))); b.encode_u16(k + 2, i * 360); b.encode_s8(k + 6, 15); b.encode_s8(k + 7, -15); b[k + 8] = 20; b[k + 9] = 160; b[k + 10] = 90; b[k + 11] = 60; b[k + 12] = 60
		l.append([b, true, true])
	return l
## endroits d'où beaucoup d'arbres à moins de 400 m sont cachés par le relief, les plus chargés d'abord : [piste, point, rang]
func _cassures(m, f: Forest, hf: HeightField) -> Array:
	var o := []
	for l in m.chrono.lines:
		for a in range(12, l.p.size() - 14, 16):
			var q: Vector2 = l.p[a]; var d: Vector2 = (l.p[a + 3] - q).normalized(); var e := Vector3(q.x, hf.height(q.x, q.y) + 3.0, q.y); var n := 0
			if hf.height(q.x + d.x * 60.0, q.y + d.y * 60.0) > e.y - 3.0 + 60.0 * (hf.height(q.x + d.x * 12.0, q.y + d.y * 12.0) - e.y + 3.0) / 12.0 - 8.0: continue      # la pente ne se dérobe pas
			var vus := _autour(f, q, 400.0)
			for i in range(0, vus.size(), 25):
				var c: int = vus[i]; var v := Vector2(f.xs[c], f.zs[c]) - q; if v.length() < 45.0 or v.normalized().dot(d) < 0.85: continue
				n += int(not _libre(hf, e, Vector3(f.xs[c], hf.height(f.xs[c], f.zs[c]) + f.hs[c] * 0.7, f.zs[c])))
			if n > 8: o.append([l, a, n])
	o.sort_custom(func(x, y): return x[2] > y[2]); for i in o.size(): o[i][2] = i
	return o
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
## "" : dessiné. Refait ce que Godot décide avec les distances d'affichage
func _absent(f: Forest, ma: Masquage, k: int, c: int, d: float, e: Vector3, centre: Dictionary) -> String:
	var key := f._tile_of(f.xs[c], f.zs[c]); var t: Dictionary = f._tiles[key]
	for g in [t.mi, t.far]: if not centre.has(g): centre[g] = g.global_transform * Masquage.boite(g).get_center()
	if e.distance_to(centre[t.far]) >= t.far.visibility_range_begin: return "" if t.far.layers == 1 else "loin, masqué"
	if e.distance_to(centre[t.mi]) >= t.mi.visibility_range_begin: return "" if t.mi.layers == 1 else "moyen, masqué"
	for g in f._open.get(key, {"groups": []}).groups:
		if k < g.a or k >= g.b: continue
		if g.near and d < f.R2 + 1.0:
			if d > f.R2 - 2.5: return ""
			for q in f._near_was.size(): if q % 5 in [0, 4] and f._near_was[q].find(k) >= 0: return ""
			return "de près, pas choisi"
		return "" if g.mi.layers == 1 else "carré, masqué"
	return "carré, pas encore créé"
