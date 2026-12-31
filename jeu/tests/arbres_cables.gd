extends SceneTree
# arbres_cables.gd : un sapin touche-t-il un câble ou un siège ? Compare la taille affichée (hs) et la taille relevée par l'IGN (bs).
func _initialize() -> void:
	var m = load("res://main.tscn").instantiate(); root.add_child(m); await process_frame; var F: Forest = m.forest; var n := [0, 0]; var par := {}; var vus := []; var haut := 0.0
	for i in F.count:
		var q := Vector2(F.xs[i], F.zs[i]); var y: float = m.core.height(q.x, q.y); var bas := INF; var nom := ""
		for r in m.station.cables.get(Vector2i(floori(q.x / 8.0), floori(q.y / 8.0)), []):
			var u: float = (q - r.o).dot(r.f); var w: float = absf((q - r.o).dot(r.w)); if u < r.a or u > r.b or w > 1.5: continue
			var k := 0
			while k < r.pts.size() - 2 and r.pts[k + 1].x < u: k += 1
			var h: float = lerpf(r.pts[k].y, r.pts[k + 1].y, clampf((u - r.pts[k].x) / (r.pts[k + 1].x - r.pts[k].x), 0.0, 1.0)) - y
			if h < bas: bas = h; nom = str(r.line.get("name", r.line.get("nom", "?")))
		if bas == INF: continue
		if F.bs[i] > bas: n[0] += 1
		if F.hs[i] > bas: n[1] += 1; par[nom] = par.get(nom, 0) + 1; vus.append([snappedf(F.hs[i] - bas, 0.1), roundi(q.x), roundi(q.y), snappedf(bas, 0.1), nom])
	vus.sort_custom(func(a, b): return a[0] > b[0])
	print("CABLES sapins plus hauts que le câble ou le siège : %d à la taille relevée, %d à la taille affichée %s" % [n[0], n[1], par]); print("CABLES pires (dépassement, x, z, hauteur libre) ", vus.slice(0, 8)); quit()
