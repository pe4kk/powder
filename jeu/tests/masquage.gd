extends SceneTree
# masquage.gd : rien de visible n'est caché. Descentes simulées ; à intervalles réguliers, pour chaque objet masqué, des rayons fins vers ses points les plus hauts : aucun ne doit passer au-dessus du relief.
var m: Node
func _initialize() -> void:
	m = load("res://main.tscn").instantiate(); root.add_child(m); await process_frame; m.menu.close(); m.crowd.few = 0.0
	var ma: Masquage = m.masquage; var hf: HeightField = m.forest._hf; var fautes := 0; var vus := 0; var part := []; var r := RandomNumberGenerator.new(); r.seed = int(m.args.get("graine", "1")); var pire := 0.0; var noms := {}; var temps := []
	for lieu in int(m.args.get("lieux", "14")):
		var p := Vector2.ZERO
		while true:
			p = Vector2(r.randf_range(-1700, 5800), r.randf_range(-1700, 5800))
			if hf.normal(p.x, p.y, 6.0).y < 0.96 and hf.normal(p.x, p.y, 6.0).y > 0.7: break
		var n := hf.normal(p.x, p.y, 8.0); m._depart(Vector3(p.x, 0, p.y), atan2(n.x, n.z)); m.skier.vel = Vector3(n.x, 0, n.z).normalized() * r.randf_range(5, 30)
		for i in 150:
			await process_frame
			if i < 20 or i % 8 != 0: continue
			var e: Vector3 = m.camera.global_position; var f: Array = m.camera.get_frustum(); var caches := 0; var total := 0
			for k in ma._objets.size():
				var g: GeometryInstance3D = ma._objets[k]; var b := AABB(Vector3(ma._boites[k * 6] - ma._boites[k * 6 + 2], ma._boites[k * 6 + 3], ma._boites[k * 6 + 1] - ma._boites[k * 6 + 2]), Vector3(ma._boites[k * 6 + 2] * 2, ma._boites[k * 6 + 4] - ma._boites[k * 6 + 3], ma._boites[k * 6 + 2] * 2))
				if (g.layers == Masquage.CACHE) != (ma._caches[k] == 1): fautes += 1; noms["calque"] = true
				var d := e.distance_to(b.get_center()); if d > 3000.0 or g.visibility_range_end > 0.0 and d > g.visibility_range_end + ma._boites[k * 6 + 2]: continue
				total += 1; if ma._caches[k] == 0: continue
				caches += 1
				if r.randf() > 0.12: continue
				var vrai := g.global_transform * Masquage.boite(g)
				for q in 5:
					var c := vrai.position + vrai.size * Vector3([0.0, 1.0, 0.0, 1.0, 0.5][q], 1.0, [0.0, 0.0, 1.0, 1.0, 0.5][q])
					if f.any(func(pl): return pl.distance_to(c) > 0.0): continue
					vus += 1; var libre := true; var l := e.distance_to(c); var s := 6.0; var haut := -INF
					while s < l - 4.0:
						var u := e.lerp(c, s / l); haut = maxf(haut, hf.height(u.x, u.z) - u.y); if haut > 0.0: libre = false; break
						s += maxf(2.0, s * 0.01)
					if libre: fautes += 1; pire = maxf(pire, -haut); noms[g.get_parent().get_script().get_global_name() if g.get_parent().get_script() else str(g.name)] = noms.get(g.get_parent().get_script().get_global_name() if g.get_parent().get_script() else str(g.name), 0) + 1
			part.append(float(caches) / maxi(1, total))
		var t0 := Time.get_ticks_usec(); Masquage.juge(hf, m.camera.global_position, 0.0, ma._boites, Masquage.proches(m.camera.global_position, ma._boites)); temps.append((Time.get_ticks_usec() - t0) / 1000.0)
	part.sort(); temps.sort(); print("MASQUAGE %d objets, part cachée : médiane %d %%, de %d à %d %% ; calcul en tâche de fond %.1f ms" % [ma._objets.size(), part[part.size() / 2] * 100, part[0] * 100, part[-1] * 100, temps[temps.size() / 2]])
	# rien d'immobile n'a bougé depuis l'inscription
	var bouges := 0
	for k in ma._objets.size():
		var g: GeometryInstance3D = ma._objets[k]; if ma._places.has(g): continue
		var b := g.global_transform * Masquage.boite(g); var c := b.get_center(); var rr := Vector2(b.size.x, b.size.z).length() * 0.5
		if absf(c.x - ma._boites[k * 6]) + rr > ma._boites[k * 6 + 2] + 2.0 or b.end.y > ma._boites[k * 6 + 4] + 2.0: bouges += 1; print("MASQUAGE bouge : ", g.get_path())
	print("MASQUAGE bilan : %d fautes sur %d points regardés (au pire %.1f m au-dessus du relief) %s ; %d objets déplacés" % [fautes, vus, pire, noms, bouges]); quit()
