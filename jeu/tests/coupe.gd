extends SceneTree
# coupe.gd : couper un lacet coûte plus de temps qu'il n'en fait gagner (« Raccourci : + 6 s »), skier la piste comme d'habitude (toutes les courses d'exemple fournies avec le jeu) ne coûte jamais rien. Dit la marge prise par chaque course.
var mal := 0
func ok(v: bool, t: String) -> void: print("COUPE %s  %s" % ["ok    " if v else "DÉFAUT", t]); mal += int(not v)
var m; var c: Chrono; var s: Skier
## le chrono voit passer ces points l'un après l'autre ; rend [arrêté ?, plus grand écart, parti ?, temps, payé]
func passe(l: Dictionary, pts: PackedVector2Array, v: float) -> Array:
	c.reset(); var mx := 0.0; var vu := false; var tr := 0.0; var t := 0.0
	for i in pts.size() - 1:
		var n := maxi(1, ceili(pts[i].distance_to(pts[i + 1]) / v * 60.0))
		for j in n:
			var q: Vector2 = pts[i].lerp(pts[i + 1], (j + 1.0) / n); s.pos = Vector3(q.x, m.core.height(q.x, q.y), q.y); c.step(1.0 / 60.0, s, m.run); var la := false; t += 1.0 / 60.0 if vu else 0.0
			for r in c.live: if r.line == l: la = true; mx = maxf(mx, r.coupe)
			vu = vu or la
			if str(c.shown.get("title", "")) == l.name + "  ·  arrivée": return [false, mx, vu, c.shown.time, c.shown.time - t]
			if vu and not la: return [true, mx, vu, 0.0, 0.0]
	return [true, mx, vu, 0.0, 0.0]
func _initialize() -> void:
	Relais.coupe = true; m = load("res://main.tscn").instantiate(); root.add_child(m); await process_frame; m.set_process(false); m.menu.close(); c = m.chrono; s = m.skier; c.save = false; c.best = {}; var pire := 0.0; var n := 0; var coupees := 0; var arretees := 0; var laissees := []
	for l in c.lines:
		if l.has("glade") or l.has("free"): continue
		var g: Array = c.guide.get(l.name, {}).get("ghost", []); var pts := PackedVector2Array([l.a[0] - l.a[1] * 10.0]); for e in g: pts.append(Vector2(e[0], e[2]))
		pts.append(l.b[0] + l.b[1] * 15.0)
		if not g.is_empty(): var r := passe(l, pts, 15.0); pire = maxf(pire, r[1]); n += 1; if r[0] or r[4] > 0.5: ok(false, "%s, course d'exemple arrêtée ou punie de %.1f s : %.0f m d'avance au plus" % [l.name, r[4], r[1]])
		# le plus gros lacet de la piste, coupé tout droit
		var gros := [0.0, 0, 0]
		for k in range(l.s0 + 4, l.s1 - 18, 2):
			for j in range(k + 12, mini(l.s1 - 4, k + 80), 2):
				var d: float = l.p[k].distance_to(l.p[j]); var gg: float = (j - k) * 6.0 - d * 1.15
				var dehors := 0
				if d < 130.0 and gg > gros[0]: for e in int(d / 2.0): var z: Vector2 = l.p[k].lerp(l.p[j], e * 2.0 / d); dehors += int(m.mask.piste(z.x, z.y) < 0.3)
				if dehors > 12 and gg > gros[0]: gros = [gg, k, j]
		if gros[0] < 90.0: continue
		var vo: float = (l.s1 - l.s0) * 6.0 / float(c.guide[l.name].or)
		pts = l.p.slice(maxi(0, l.s0 - 2), gros[1]); pts.append_array(l.p.slice(gros[2])); pts.append(l.b[0] + l.b[1] * 15.0); var x := passe(l, pts, vo); coupees += 1
		if x[0]: arretees += 1
		elif x[3] < float(c.guide[l.name].or) * 0.99: laissees.append("%s (%.0f m sautés, %.0f vus, %.1f s au lieu de %.1f, puni %.1f)" % [l.name, gros[0], x[1], x[3], c.guide[l.name].or, x[4]])
	print("COUPE %d courses d'exemple, %.0f m d'avance au plus (limite %.0f) ; %d lacets coupés à l'allure de l'or, %d arrêtés, payants : %d : %s" % [n, pire, Chrono.COUPE, coupees, arretees, laissees.size(), ", ".join(laissees)]); ok(laissees.is_empty(), "aucun lacet coupé n'est payant")
	print("COUPE bilan : %d défauts" % mal); quit()
