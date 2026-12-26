extends SceneTree
# cout_village.gd [avant=dossier shaders d'avant] : coût du décor des villages, avec écran : tout alterné dans le même programme, le minimum gardé. « façades d'avant » : anciens shaders, si on donne leur dossier
var m
func _mesure(n: int) -> float:
	var b := INF
	for i in n: var t := Time.get_ticks_usec(); await process_frame; await RenderingServer.frame_post_draw; b = minf(b, (Time.get_ticks_usec() - t) / 1000.0)
	return b
func _initialize() -> void:
	m = load("res://main.tscn").instantiate(); root.add_child(m); await process_frame; m.menu.close(); m._first_run = false; m.rocks.finish(); var st: Station = m.station; var d: Decor = st.decor
	var q := int(m.args.get("qualite", "3")); m.menu.opts.quality = q; m._apply_options(); m.aisance.coupe(false); var av := ""; for a in OS.get_cmdline_user_args(): if a.begins_with("--avant="): av = a.trim_prefix("--avant=")
	var paires := []      # [matériau, shader neuf, shader d'avant]
	if av != "":
		var inc := FileAccess.get_file_as_string(av + "/facade.gdshaderinc")
		for x in st.reliefs.mats + [st.reliefs._mat]:
			var s := Shader.new(); s.code = (x.shader as Shader).code.replace("#include \"res://shaders/facade.gdshaderinc\"", inc); paires.append([x, x.shader, s])
	for v in String(m.args.get("lieux", "2096,1945,-2.84;2109,1893,2.4;2430,2000,2.6")).split(";"):
		var o := v.split_floats(","); m._depart(Vector3(o[0], 0, o[1]), o[2]); for i in 6: await process_frame
		m.set_process(false); m.set_physics_process(false); var oeil: Vector3 = m.camera.global_position; st.reliefs.maintenant(oeil); var r := {}; var g := {}
		for tour in 5:
			for c in ["tout", "sans décor", "façades d'avant"]:
				if c == "façades d'avant" and paires.is_empty(): continue
				d.regle(0 if c == "sans décor" else q); d.maintenant(oeil); for p in paires: p[0].shader = p[2 if c == "façades d'avant" else 1]
				await _mesure(2); r[c] = minf(r.get(c, INF), await _mesure(3)); var vp: RID = m.aisance.vue().get_viewport_rid(); g[c] = [0, 1].map(func(t): return [RenderingServer.viewport_get_render_info(vp, t, RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME) / 1000, RenderingServer.viewport_get_render_info(vp, t, RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME)])
		var s := "COUT qualité %d, %s :" % [q, v]
		for c in r: s += "  %s %.0f ms (%+.1f %%) image/ombres [k tri, appels] %s" % [c, r[c], (r["tout"] / r[c] - 1.0) * 100.0, g[c]]
		print(s); m.set_process(true); m.set_physics_process(true)
	quit()
