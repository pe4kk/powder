extends SceneTree
# coupe.gd : couper un lacet arrête le chrono, skier la piste comme d'habitude (toutes les courses d'exemple fournies avec le jeu, et l'axe) ne l'arrête jamais. Dit la marge prise par chaque course.
var mal := 0
func ok(v: bool, t: String) -> void: print("COUPE %s  %s" % ["ok    " if v else "DÉFAUT", t]); mal += int(not v)
var m; var c: Chrono; var s: Skier
## le chrono voit passer ces points l'un après l'autre ; rend [arrêté ?, plus grand écart]
func passe(l: Dictionary, pts: PackedVector2Array, v: float) -> Array:
	c.reset(); var mx := 0.0; var vu := false
	for i in pts.size() - 1:
		var n := maxi(1, ceili(pts[i].distance_to(pts[i + 1]) / v * 60.0))
		for j in n:
			var q: Vector2 = pts[i].lerp(pts[i + 1], (j + 1.0) / n); s.pos = Vector3(q.x, m.core.height(q.x, q.y), q.y); c.step(1.0 / 60.0, s, m.run); var la := false
			for r in c.live: if r.line == l: la = true; mx = maxf(mx, r.coupe)
			vu = vu or la
			if str(c.shown.get("title", "")) == l.name + "  ·  arrivée": return [false, mx, vu]
			if vu and not la: return [true, mx, vu]
	return [false, mx, vu]
func _initialize() -> void:
	Relais.coupe = true; m = load("res://main.tscn").instantiate(); root.add_child(m); await process_frame; m.set_process(false); m.menu.close(); c = m.chrono; s = m.skier; c.save = false; c.best = {}; var pire := 0.0; var n := 0; var coupees := 0; var laissees := []
	for l in c.lines:
		if l.has("glade") or l.has("free"): continue
		var g: Array = c.guide.get(l.name, {}).get("ghost", []); var pts := PackedVector2Array([l.a[0] - l.a[1] * 10.0]); for e in g: pts.append(Vector2(e[0], e[2]))
		pts.append(l.b[0] + l.b[1] * 15.0)
		if not g.is_empty(): var r := passe(l, pts, 15.0); pire = maxf(pire, r[1]); n += 1; if r[1] > 50.0: print("COUPE        %s : %.0f m pris sur la piste" % [l.name, r[1]])
		if not g.is_empty(): var r := [false, 0.0]; if r[0]: ok(not r[0], "%s, course d'exemple : %.0f m d'avance au plus" % [l.name, r[1]])
		# le plus gros lacet de la piste, coupé tout droit
		var gros := [0.0, 0, 0]
		for k in range(l.s0 + 4, l.s1 - 18, 2):
			for j in range(k + 12, mini(l.s1 - 4, k + 80), 2):
				var d: float = l.p[k].distance_to(l.p[j]); var gg: float = (j - k) * 6.0 - d * 1.15
				var dehors := 0
				if d < 130.0 and gg > gros[0]: for e in int(d / 2.0): var z: Vector2 = l.p[k].lerp(l.p[j], e * 2.0 / d); dehors += int(m.mask.piste(z.x, z.y) < 0.3)
				if dehors > 12 and gg > gros[0]: gros = [gg, k, j]
		if gros[0] < 90.0: continue
		pts = l.p.slice(maxi(0, l.s0 - 2), gros[1]); pts.append_array(l.p.slice(gros[2])); var x := passe(l, pts, 15.0)
		if x[0]: coupees += 1
		else: laissees.append("%s (%.0f m sautés, %.0f vus)" % [l.name, gros[0], x[1]])
	print("COUPE %d courses d'exemple, %.0f m d'avance au plus (limite %.0f) ; lacets coupés : %d arrêtés, %d non : %s" % [n, pire, Chrono.COUPE, coupees, laissees.size(), ", ".join(laissees)]); ok(laissees.is_empty(), "aucun lacet coupé ne passe")
	print("COUPE bilan : %d défauts" % mal); quit()
