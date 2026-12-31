extends SceneTree
# fige.gd : combien de temps le jeu reste figé quand on change de qualité (Windows dit « ne répond pas » après cinq secondes). Durée de l'appel, puis pire image qui suit.
#   tests/banc.sh fige, ou avec un écran (les programmes de la carte comptent alors) : . tests/env.sh; ecran -s tests/fige.gd -- [--suite=3,2,1,0,2,3] [--avant] (tout d'un coup, comme avant la 0.3.2)
var m
func progs() -> Array: return [RenderingServer.PIPELINE_SOURCE_CANVAS, RenderingServer.PIPELINE_SOURCE_MESH, RenderingServer.PIPELINE_SOURCE_SURFACE, RenderingServer.PIPELINE_SOURCE_DRAW, RenderingServer.PIPELINE_SOURCE_SPECIALIZATION].map(func(x): return RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_CANVAS + x))
func pire(n: int) -> Array:
	var w := 0.0; var tot := 0.0
	var i := 0
	while i < n or m.prepare.on:
		i += 1; var t := Time.get_ticks_usec(); await process_frame; var d := (Time.get_ticks_usec() - t) / 1000.0; w = maxf(w, d); tot += d
		if d > 1000.0: print("FIGE      image %d (%s) : %.0f ms, %s" % [i, m.prepare._mot.text if m.prepare.on else "en jeu", d, m.prepare.dernier])
	return [w, tot]
func _initialize() -> void:
	Relais.coupe = true; m = load("res://main.tscn").instantiate(); root.add_child(m); await process_frame; await process_frame
	m.args.erase("qualite"); var suite := "3,2,1,0,2,3"
	for a in OS.get_cmdline_user_args(): if a.begins_with("--suite="): suite = a.trim_prefix("--suite=")
	await pire(60); var mal := 0
	for q in suite.split(","):
		m.menu.opts.quality = int(q) - 1; var g := progs(); var t := Time.get_ticks_usec(); m._apply_options(); if not OS.get_cmdline_user_args().has("--avant"): m.prepare.lance()
		var d := (Time.get_ticks_usec() - t) / 1000.0; var p: Array = await pire(30)
		var ok: bool = d < 2500.0 and p[0] < maxf(2500.0, p[1] * 0.25);      # sans carte graphique, un seul programme prend déjà trois secondes : on juge la part du total
		mal += int(not ok); print("FIGE %s  %s : appel %.0f ms, pire image ensuite %.0f ms, 30 images %.0f ms, programmes de la carte [toile, modèles, matières, dessin, réglages fins] %s" % ["ok " if ok else "DÉF", Aisance.NAMES[int(q)], d, p[0], p[1], range(5).map(func(i): return progs()[i] - g[i])])
	for a in OS.get_cmdline_user_args(): if a.begins_with("--image="):      # la même vue juste après la préparation, puis tout remontré de force : rien ne doit manquer
		m.menu.open("options"); m.menu.opts.quality = int(suite.split(",")[0]) - 1; m._apply_options(); m.prepare.lance(); while m.prepare.on and m.prepare._lots.size() * 2 > m.prepare._total or m.prepare._image < 6: await process_frame
		await RenderingServer.frame_post_draw; root.get_texture().get_image().save_png(a.trim_prefix("--image=") + "_pendant.png"); await pire(3)
		m.menu.close(); m.process_mode = Node.PROCESS_MODE_DISABLED; await pire(3); await RenderingServer.frame_post_draw; root.get_texture().get_image().save_png(a.trim_prefix("--image=") + "_0.png")
		m.prepare._tout(); await pire(3); await RenderingServer.frame_post_draw; root.get_texture().get_image().save_png(a.trim_prefix("--image=") + "_1.png")
	print("FIGE bilan : %d défauts" % mal); quit()
