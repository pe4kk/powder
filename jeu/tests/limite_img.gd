extends SceneTree
# limite_img.gd préfixe "Piste:point:écart;…" : images de la limite du chrono en hors-piste, le skieur à tant de mètres de l'axe (avec un écran)
func _initialize() -> void:
	Relais.coupe = true; var m = load("res://main.tscn").instantiate(); root.add_child(m); await process_frame
	m.menu.close(); m._first_run = false; m._hint_t = 0.0; m.chrono.save = false; var a := OS.get_cmdline_user_args(); var n := 0
	for e in a[1].split(";"):
		var x := e.split(":"); var l: Dictionary = m.chrono.lines.filter(func(z): return z.name == x[0].replace("_", " "))[0]; var k := int(x[1]); var d: Vector2 = (l.p[k + 2] - l.p[k - 2]).normalized()
		RenderingServer.render_loop_enabled = false; m._start_race(l); m.skier.vel = Vector3(l.a[1].x, 0, l.a[1].y) * 12.0
		for i in 90: await process_frame; if not m.chrono.live.is_empty(): break
		if m.chrono.live.is_empty(): print("LIMITE pas parti"); continue
		var q: Vector2 = l.p[k] + Vector2(-d.y, d.x) * float(x[2]); m.chrono.live[0].k = k; m.chrono._prev = q; m.skier.place(q.x, q.y, atan2(d.x, d.y)); m.skier.vel = Vector3(d.x, 0, d.y) * 11.0; m._snap_view(); m.chrono.live[0].top = 1e5
		RenderingServer.render_loop_enabled = false      # sans carte graphique : on ne peint que la fin ; demande --fixed-fps
		for i in 65: await process_frame
		RenderingServer.render_loop_enabled = true
		for i in 10: await process_frame
		var r: Dictionary = m.chrono.vedette; var pr := 1e9
		if m.voie._lim.has("mi"): for v in m.voie._lim.mi.mesh.surface_get_arrays(0)[0]: pr = minf(pr, (v + m.voie._lim.mi.position).distance_to(m.skier.pos))
		print("LIMITE au plus près %.0f m ; %s à %.0f m, force %.2f, chrono %s, ligne %s" % [pr, x[0], r.get("bd", -1.0), m.voie._lim.get("force", 0.0), m.chrono.shown, m.voie._lim.has("mi")]); root.get_texture().get_image().save_png("%s_%d.png" % [a[0], n]); n += 1
	quit()
