extends SceneTree
# plan.gd : à chaque palier de zoom, noms affichés, chevauchements, noms posés plus près d'une autre piste que de la leur, durées ; nom donné en jeu le long de chaque piste
# plan.gd préfixe vue… : images du plan ; une vue = x,z,mètres par pixel[,souris x,souris y] (« --noir » : montagne masquée, bien plus rapide)
var m
func _rects(l: Dictionary, k: float) -> Array:      # boîtes orientées des lettres, en pixels du palier : [centre, demi-taille, angle]
	var o := []
	for g in l.t: var w: float = m.font_bold.get_string_size(g[0], HORIZONTAL_ALIGNMENT_LEFT, -1, l.fs).x; var h: float = l.fs * 0.66; o.append([(g[1] as Vector2) / k + (g[3] + Vector2(w / 2.0, -h / 2.0)).rotated(g[2]), Vector2(w / 2.0, h / 2.0), g[2]])
	return o
func _hit(a: Array, b: Array) -> bool:
	var pa := PackedVector2Array(); var pb := PackedVector2Array()
	for e in [[a, pa], [b, pb]]: for c in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]: e[1].append(e[0][0] + (c * e[0][1]).rotated(e[0][2]))
	return not Geometry2D.intersect_polygons(pa, pb).is_empty()
func _initialize() -> void:
	m = load("res://main.tscn").instantiate(); root.add_child(m); await process_frame; m.menu.close(); m.set_process(false); var v: MapView = m.map_view; var p: Plan = v.plan; var a := OS.get_cmdline_user_args()
	if a.size() > 1:
		if m.args.has("noir"): root.disable_3d = true
		m.monde.save = false; m.monde.found["Le Grand Col"] = true; m.monde.found["Aiguille Rouge"] = true; m.monde.found["Le yéti"] = true; m._toggle_map(true); await process_frame; p.wait(); await process_frame; var i := 0
		for s in a.slice(1):
			if s.begins_with("--"): continue
			var o := s.split(","); v.center = Vector2(float(o[0]), float(o[1])); v.mpp = float(o[2]); v._hover = Vector2(float(o[3]), float(o[4])) if o.size() > 4 else Vector2(-1, -1); v._on = {}; v._frame(); v._aim(); v.queue_redraw(); v._top.queue_redraw()
			await process_frame; await RenderingServer.frame_post_draw; root.get_texture().get_image().save_png("%s_%d.png" % [a[0], i]); i += 1
		quit(); return
	var names := {}; for c in p.chains: if c.kind != "foret": names[c.n] = true
	p.wait(); p.stop()
	for i in Plan.ZOOMS.size():
		var t := Time.get_ticks_usec(); var lv := p._layout(Plan.ZOOMS[i]); t = Time.get_ticks_usec() - t; var k: float = lv.m; var over := []; var wrong := []; var kinds := {}; var got := {}; var rs := []
		for l in lv.labels: kinds[l.kind] = kinds.get(l.kind, 0) + 1; rs.append(_rects(l, k)); if l.kind in ["piste", "freeride"]: got[l.n] = true
		for x in rs.size(): for y in range(x + 1, rs.size()):
			if not (lv.labels[x].box as Rect2).intersects(lv.labels[y].box): continue
			var h := false
			for g in rs[x]: for q in rs[y]: if (g[0] - q[0]).length() < g[1].length() + q[1].length() and _hit(g, q): h = true
			if h: over.append("%s × %s" % [lv.labels[x].n, lv.labels[y].n])
		for x in rs.size():
			var l: Dictionary = lv.labels[x]; if l.kind != "piste": continue
			var c: Vector2 = rs[x][rs[x].size() / 2][0] * k; var e := p.pick(c, 60.0 * k)
			if not e.is_empty() and e.n != l.n: wrong.append("%s (près de %s)" % [l.n, e.n])
		print("PLAN %.2f m/px : %d noms %s, %d flèches, %d ms ; chevauchements %d %s ; mal placés %d %s ; pistes nommées %d / %d%s" % [k, lv.labels.size(), kinds, lv.arrows.size(), t / 1000, over.size(), over.slice(0, 6), wrong.size(), wrong.slice(0, 8), got.size(), names.size(), " ; manquent " + str(names.keys().filter(func(n): return not got.has(n))) if k < Plan.MIDDLE else ""])
	# en jeu : le nom affiché en haut est-il celui de la piste où l'on est ?
	var bad := {}; var n := 0
	for c in p.chains:
		if c.kind != "piste": continue
		for q in range(2, c.p.size() - 2):
			var d: Vector2 = (c.p[q + 1] - c.p[q - 1]).normalized()
			for s in [-6.0, 0.0, 6.0]:
				var w: Vector2 = c.p[q] + Vector2(-d.y, d.x) * s; var r: Array = m._piste_at(w.x, w.y); n += 1
				if r.is_empty() or r[2] != c.n: var key := "%s -> %s" % [c.n, "rien" if r.is_empty() else r[2]]; bad[key] = bad.get(key, 0) + 1
	var list := bad.keys(); list.sort_custom(func(x, y): return bad[x] > bad[y]); print("PLAN nom en jeu : %d points, %d faux ; " % [n, bad.values().reduce(func(x, y): return x + y, 0)], ", ".join(list.slice(0, 25).map(func(x): return "%s %d" % [x, bad[x]])))
	for nm in ["Fond Blanc", "Bois de l'Ours"]: print("PLAN %s : " % nm, ", ".join(list.filter(func(x): return x.begins_with(nm)).map(func(x): return "%s %d" % [x, bad[x]])))
	quit()
