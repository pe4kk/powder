extends SceneTree
# voie.gd : le film des itinéraires : collé au relief, jamais sur une piste, sans trou ni double couche, présent seulement près des tracés, et ce qu'il coûte
var bad := 0
func ok(b: bool, t: String) -> void: bad += int(not b); print("VOIE ", "ok      " if b else "DÉFAUT  ", t)
func _initialize() -> void:
	Relais.coupe = true
	var m = load("res://main.tscn").instantiate(); root.add_child(m); await process_frame; m.menu.close(); m.set_process(false); m.set_physics_process(false)
	var v: Voie = m.voie; var c: HeightField = m.core; v.regle(0, 3)
	ok(v._l.size() == 52, "%d itinéraires, %d morceaux" % [v._l.size(), v._bouts.size()])
	var haut := 0.0; var piste := 0.0; var tri := 0; var pire := 0.0; var total := 0.0; var mailles := {}; var double := 0; var vides := 0; var plein := 0
	for k in v._bouts.size():
		var t := Time.get_ticks_usec(); var a := v._taille(k); var ms := (Time.get_ticks_usec() - t) / 1000.0; total += ms; pire = maxf(pire, ms)
		if a.is_empty(): vides += 1; continue
		var P: PackedVector3Array = a[0][Mesh.ARRAY_VERTEX]; var C: PackedColorArray = a[0][Mesh.ARRAY_COLOR]; var U: PackedVector2Array = a[0][Mesh.ARRAY_TEX_UV]; var I: PackedInt32Array = a[0][Mesh.ARRAY_INDEX]; tri += I.size() / 3
		for i in P.size():
			var q: Vector3 = P[i] + a[1]; haut = maxf(haut, absf(q.y - c.height(q.x, q.z)))
			if C[i].r > 0.0 and absf(U[i].x) < 1.0: piste = maxf(piste, m.mask.piste(q.x, q.z) * C[i].r)
		for i in range(0, I.size(), 6):
			var q: Vector3 = P[I[i]] + a[1]; var e := Vector2i(roundi(q.x), roundi(q.z)); var o: Array = mailles.get(e, [])
			for z in o: if z[0] == v._bouts[k].l: double += 1
			var f := 0.0; for j in 3: f += C[I[i + j]].r * maxf(0.0, 1.0 - absf(U[I[i + j]].x)) / 3.0
			mailles[e] = o + [[v._bouts[k].l, f]]
	for e in mailles: if mailles[e].filter(func(z): return z[1] > 0.35).size() > 1: plein += 1
	ok(haut < 0.001, "écart au relief : %.4f m au plus" % haut); ok(piste < 0.05, "sur une piste balisée : %.3f" % piste); ok(double < 40, "mailles peintes deux fois par le même tracé : %d sur %d" % [double, mailles.size()]); ok(plein < 60, "mailles bien visibles de deux itinéraires à la fois : %d" % plein)
	ok(vides < 12, "morceaux vides : %d" % vides); print("VOIE         %d triangles en tout ; un morceau : %.1f ms en moyenne, %.1f ms au pire, sur un autre cœur" % [tri, total / v._bouts.size(), pire])
	# trous : l'axe de chaque tracé est couvert partout
	var trous := 0
	for l in v._l: for i in range(l.a + 1, l.b): var q: Vector2 = l.p[i]; if not mailles.has(Vector2i(q.floor())): trous += 1
	ok(trous == 0, "trous dans l'axe : %d" % trous)
	var l: Dictionary = m.chrono.lines.filter(func(x): return x.name == "Forêt 1")[0]; var va := func(q: Vector2): v.finir(Vector3(q.x, c.height(q.x, q.y), q.y)); return v._vus.size()
	var ici: int = va.call(l.p[20]); ok(ici >= 5 and v.get_child_count() == ici, "au milieu de Forêt 1 : %d morceaux posés" % ici)
	var loin: int = va.call(Vector2(377.0, 807.0)); await process_frame; ok(loin == 0 and v.get_child_count() == 0, "sur une piste, loin de tout itinéraire : %d" % loin)
	v.regle(3, 3); ok(not v.visible, "« Non » : rien"); v.regle(0, 0)
	var t := Time.get_ticks_usec(); var p := Vector3(l.p[20].x, 0, l.p[20].y); v.finir(p); t = Time.get_ticks_usec(); for i in 500: v.update(0.016, p + Vector3(i * 0.01, 0, 0))
	print("VOIE         à chaque image : %.3f ms de processeur ; %d morceaux en Très légère" % [(Time.get_ticks_usec() - t) / 500000.0, v._vus.size()])
	print("VOIE bilan : %d défauts" % bad); quit()
