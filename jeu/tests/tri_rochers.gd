extends SceneTree
# tri_rochers.gd : le tri des massifs (rocks.gd) et des carreaux de paroi (parois.gd) autour de l'œil n'en oublie aucun, même juste avant le tri suivant, et leurs boîtes les contiennent. --nb=essais ; --qualite=1..3
var m; var manque := 0; var dehors := 0; var vus := 0
func _initialize() -> void:
	Relais.coupe = true; m = load("res://main.tscn").instantiate(); root.add_child(m); await process_frame; m.menu.close(); m.set_process(false); for i in 3: await process_frame
	var R: Rocks = m.rocks; R.finish(); R.parois.finish(); var r := RandomNumberGenerator.new(); r.seed = 7
	var gros := []; for i in R.xs.size(): if R._raw[i * 6 + 2] > Rocks.GRAND: gros.append(i)
	var tri: Array = R.parois._gros.values(); var nb := int(m.args.get("nb", "250")); var t_suit := 0; var pire := 0
	for e in nb:
		var i: int = gros[r.randi() % gros.size()]; var p := Vector3(R.xs[i], 0, R.zs[i]) + Vector3(r.randf_range(-250, 250), 0, r.randf_range(-250, 250))
		if e % 2 == 1: var c: PackedFloat32Array = tri[r.randi() % tri.size()][0]; p = Vector3(c[3] + r.randf_range(-60, 60), 0, c[11] + r.randf_range(-60, 60))
		p.y = m.core.height(p.x, p.z) + r.randf_range(1.0, 25.0); var a := Time.get_ticks_usec(); R.suit(p); a = Time.get_ticks_usec() - a; t_suit += a; pire = maxi(pire, a)
		var d := Vector3(r.randf_range(-1, 1), r.randf_range(-0.5, 0.5), r.randf_range(-1, 1)).normalized()
		for i2 in 3: R.suit(p + d * (4.0 + i2 * 3.5))      # il avance, image par image
		_massifs(R, p + d * 11.5); _carreaux(R.parois, p + d * 11.5)
	var etat := func() -> Array: return (R._groupes[Rocks.M_MOYEN] + R._groupes[Rocks.M_LOIN] + R._groupes[Rocks.M_FOND] + R._relais[0] + R._relais[1]).map(func(n): return [n.visible, n.multimesh.mesh, n.multimesh.visible_instance_count if n.visible and n.has_meta("bouge") else n.multimesh.instance_count if not n.has_meta("bouge") else 0])
	var oeil := Vector3(1345, m.core.height(1345, 800) + 3, 800); R.suit(oeil); var avant: Array = etat.call()      # aller et retour par toutes les qualités : mêmes rochers montrés, jamais deux fois
	var reel: int = int(m.args.get("qualite", "3")); for q in [0, 1, 2, 0, reel]: R.accorde(m.terrain.N, q, q < 2); R.suit(oeil)
	var apres: Array = etat.call(); var diff := 0; for i in avant.size(): if avant[i] != apres[i]: diff += 1
	manque += diff; if diff > 0: print("TRI après un aller et retour des qualités : %d groupes changés" % diff)
	print("TRI bilan : %d essais, %d objets vus, %d oubliés, %d hors de leur boîte ; tri %.2f ms en moyenne, %.1f au pire" % [nb, vus, manque, dehors, t_suit / 1000.0 / nb, pire / 1000.0]); quit(0 if manque + dehors == 0 else 1)

func _cle(l: PackedFloat32Array, u: int) -> Vector3: return Vector3(l[u + 3], l[u + 7], l[u + 11]).snappedf(0.01)
func _liste(noeuds: Array, pas: int) -> Dictionary:
	var o := {}
	for n: MultiMeshInstance3D in noeuds:
		if not n.visible: continue
		var l := n.multimesh.buffer
		for j in n.multimesh.visible_instance_count: var k := _cle(l, j * pas); o[k] = n; if not n.multimesh.custom_aabb.has_point(k): dehors += 1
	return o
func _massifs(R: Rocks, oeil: Vector3) -> void:
	var pres: Array = R._groupes[Rocks.M_PRES].filter(func(n): return int(n.get_meta("k")) > 8)
	for a in [[pres, 0.0, Rocks.PRES_M], [R._ombres_pres, 0.0, Rocks.PRES_M], [R._relais[0], R._bords[0].x, R._bords[0].y], [R._relais[1], R._bords[1].x, R._bords[1].y]]:
		if a[1] < 0.0: continue
		var o := _liste(a[0], 16)
		for g in R._anneau[0]:
			if Vector2(oeil.x, oeil.z).distance_to((Vector2(g) + Vector2(0.5, 0.5)) * Rocks.ANNEAU[0]) > a[2] * 1.15 + 40.0: continue
			for l: PackedFloat32Array in R._anneau[0][g][0]:
				for u in range(0, l.size(), 16): var q := Vector3(l[u + 3], l[u + 7], l[u + 11]); var d := q.distance_to(oeil); if d >= a[1] * 0.85 and d < a[2] * 1.15: vus += 1; if not _dans(o, q): manque += 1
func _dans(o: Dictionary, q: Vector3) -> bool:      # à l'arrondi près : la même place, additionnée autrement
	for x in 3: for y in 3: for z in 3: if o.has((q + Vector3(x - 1, y - 1, z - 1) * 0.01).snappedf(0.01)): return true
	return false
func _carreaux(P: Parois, oeil: Vector3) -> void:
	for f in 3:
		if P.portee[f] <= 0.0: continue
		var o := _liste(P._mi.slice(f * Parois.PARTS, (f + 1) * Parois.PARTS), 12); var r0: float = P.portee[f - 1] if f > 0 else 0.0
		for k in P._cases:
			if Vector2(oeil.x, oeil.z).distance_to((Vector2(k) + Vector2(0.5, 0.5)) * 16.0) > P.portee[f] + 12.0: continue
			var l: PackedFloat32Array = P._cases[k][0]
			for u in range(0, l.size(), 12): var g := Vector3(l[u] + l[u + 1] + l[u + 2], l[u + 4] + l[u + 5] + l[u + 6], l[u + 8] + l[u + 9] + l[u + 10]) / 3.0 + Vector3(l[u + 3], l[u + 7], l[u + 11]); var d := g.distance_to(oeil); if d >= r0 and d < P.portee[f]: vus += 1; if not _dans(o, _cle(l, u)): manque += 1
