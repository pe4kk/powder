extends SceneTree
# arbres.gd : arbres réalistes (Haute). Modèles complets et légers, aller-retour entre les deux familles sans rien perdre ni laisser traîner, relève d'un niveau à l'autre sans trou, chaque arbre proche a une ombre et une seule
var bad := 0
func ok(b: bool, t: String) -> void: bad += int(not b); print("ARBRES ", "ok      " if b else "DÉFAUT  ", t)
func _initialize() -> void:
	Relais.coupe = true
	var m: Node = load("res://main.tscn").instantiate(); root.add_child(m); await process_frame; root.disable_3d = true; m.menu.close(); var f: Forest = m.forest
	var tri := func(me: Mesh) -> int: return me.surface_get_array_index_len(0) / 3
	var mo := Arbres.modeles(); var t := []; for g in [3, 4, 0, 5]: t.append(range(4).map(func(i): return tri.call(mo[g * 4 + i])))
	ok(t[0].max() < 14500 and t[1].max() < 2000 and t[2].max() < 450 and t[3].max() < 450, "triangles : près %s, moyen %s, tuile %s, ombre %s" % t)
	var enfants := []; var avant := ""
	for tour in 3:
		for q in [3, 1]:
			m.menu.opts.quality = q - 1; for d in Aisance.DETAILS: m.menu.opts.erase(d[0])
			m._apply_options(); await process_frame; await process_frame
			for w in 40: f.see_through(m.camera.position, m.v_pos)
			await process_frame; enfants.append(f.get_child_count())
			if tour == 0 and q == 3: avant = _controle(m, f)
			if tour == 2 and q == 3: ok(_controle(m, f) == avant, "après trois allers-retours, même forêt qu'au début")
			if q == 1: ok(not f.vrai and f._mat.shader.resource_path.ends_with("sapin.gdshader") and f._near_mi[1].material_override == f.cast_mat and f._open.values().all(func(o): return o.groups.all(func(g): return g.om == null)), "qualité Légère : anciens sapins")
	ok(enfants[4] == enfants[0] and enfants[5] == enfants[1], "aucun objet oublié : %s" % [enfants])
	m._depart(Vector3(154.0, 0, -1345.0), 0.0); m.menu.opts.quality = 2; m._apply_options(); await process_frame; for w in 60: f.see_through(m.camera.position, m.v_pos)
	print("ARBRES en forêt dense : ", _controle(m, f)); print("ARBRES bilan : %d défauts" % bad); quit()

func _controle(m: Node, f: Forest) -> String:
	var e: Vector3 = m.camera.position; var n := 0; var sans := 0; var ombre := 0; var pas := 0
	var groupes := {}; for o in f._open.values(): for g in o.groups: for k in range(g.a, g.b): groupes[k] = g
	for i in f.count:
		var d := Vector2(f.xs[i] - e.x, f.zs[i] - e.z).length()
		if d > f.SHOW0 + 15.0: continue
		n += 1; var k := f._rank[i]
		if not groupes.has(k): sans += 1; continue
		var g: Dictionary = groupes[k]; var q: Vector2 = g.box.get_center(); var c := Vector3(q.x, m.core.base(q.x, q.y) + 8.0, q.y)      # sans écran, Godot ne donne pas le volume des groupes
		if c.distance_to(e) > g.mi.visibility_range_end: pas += 1
		if g.om == null or g.mi.cast_shadow != 0: ombre += 1
	ok(f.vrai and n > 0 and sans == 0, "%d arbres à moins de %d m, tous présents" % [n, f.SHOW0 + 15.0]); ok(pas == 0, "aucun caché avant d'avoir passé la main à son image (%d)" % pas); ok(ombre == 0, "ombre par losanges seulement, jamais en double (%d)" % ombre)
	var loin := true; for t in f._tiles.values(): loin = loin and t.mi.visibility_range_begin == 0.0 and t.mi.material_override.shader.resource_path.ends_with("arbre_loin.gdshader")
	ok(loin, "images de loin prêtes partout"); return "%d arbres, %d groupes" % [n, f._open.size()]
