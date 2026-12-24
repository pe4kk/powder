extends SceneTree
# traces.gd : les traces restent. 1) longueur de trace gardée et place prise, le long de vraies pistes ; 2) écart entre la trace dessinée et le passage des skis ; 3) un ami simulé et les skieurs du domaine en laissent aussi, qui survivent à un changement d'endroit ; 4) coût par image
var m; var bad := 0
func _ok(b: bool, t: String) -> void: print("TRACES %s %s" % ["ok " if b else "NON", t]); if not b: bad += 1
func _segs(t: Tracks) -> int: return (t._batches.size() - 1) * Tracks.BATCH + t._n
func _initialize() -> void:
	m = load("res://main.tscn").instantiate(); root.add_child(m); await process_frame; m.set_process(false); m.set_physics_process(false); m.menu.close(); var core: HeightField = m.core
	var t: Tracks = m.tracks; var km := 0.0; var pire := 0.0; var us := 0; var n := 0
	for l in m.chrono.lines.slice(0, 14):                                 # deux skis à 16 m/s le long du tracé, avec de vrais virages
		t.reset(); var k := 1.0; var av := Vector2.INF
		while k < l.p.size() - 2:
			var i := int(k); var d: Vector2 = (l.p[i + 1] - l.p[i]).normalized(); var w := Vector2(-d.y, d.x); var c: Vector2 = l.p[i].lerp(l.p[i + 1], k - i) + w * sin(k * 0.6) * 4.0; k += 16.0 / 60.0 / 6.0
			if av == Vector2.INF: av = c; continue
			var f := (c - av).normalized(); km += c.distance_to(av) / 1000.0; av = c; var x := Vector3(-f.y, 0, f.x); var pts := []
			for q in 2: var o := Vector3(c.x, 0, c.y) + x * (0.11 - 0.22 * q); o.y = core.height(o.x, o.z); pts.append(o)
			var t0 := Time.get_ticks_usec(); t.add(pts, x, 0.1, 0.9); us += Time.get_ticks_usec() - t0; n += 1
			for g in t._seg.values(): for q: Vector3 in g.mid: var e: Vector3 = t._last[0 if g == t._seg.get(0) else 1]; pire = maxf(pire, Geometry3D.get_closest_point_to_segment(q, g.p, e).distance_to(q))
	var s := _segs(t); var garde: float = km * t.max_batches * Tracks.BATCH / s
	_ok(garde > 12.0, "%.1f km skiés en %d segments (avant : %d) ; %.0f km de traces gardés, %.0f Mo au plus" % [km, s, int(km * 1000.0 / 0.533) * 2, garde, t.max_batches * Tracks.BATCH * 168 / 1048576.0])
	_ok(pire < 0.02, "écart entre la trace et les skis : %.1f mm au pire" % (pire * 1000.0)); print("TRACES     %.0f µs par image pour nos deux skis" % (float(us) / n))
	# un ami qui descend, puis disparaît ; les autres skieurs
	var a := Reseau.Ami.new(); a.id = 7; a.corps = SkierBody.new(); m.add_child(a.corps); a.poses = [{"vel": Vector3(0, 0, 12)}]; m.reseau.amis[7] = a; var c: Vector2 = m.chrono.lines[0].p[10]
	for i in 400: var z := c.y + i * 0.2; a.corps.global_transform = Transform3D(Basis(), Vector3(c.x, core.height(c.x, z) + (0.0 if i < 300 else 1.5), z)); m._traces_amis()
	var la := _segs(m.traces_amis); m.reseau.amis.erase(7); a.corps.queue_free(); _ok(la > 40 and la < 260, "un ami laisse %d segments sur 60 m, rien pendant ses 20 m en l'air" % la)
	m.skier.place(c.x, c.y, 0.0); us = 0
	for i in 900: m.crowd.update(1.0 / 60.0, m.skier.pos); m.frames += 1; var t0 := Time.get_ticks_usec(); m._traces_foule(); us += Time.get_ticks_usec() - t0
	_ok(_segs(m.traces_foule) > 30, "les autres skieurs : %d segments en 15 s, %.0f µs par image" % [_segs(m.traces_foule), us / 900.0])
	var x := _segs(t); m._restart(); _ok(_segs(t) == x, "changer d'endroit n'efface rien"); print("TRACES bilan : %d défauts" % bad); quit()
