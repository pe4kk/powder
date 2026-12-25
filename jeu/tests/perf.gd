extends SceneTree
# perf.gd (avec image) : temps de dessin, triangles et appels, à quatre endroits, vue figée. Réglages : --qualite=0..3 --n=images --sans=a,b (mesure aussi sans chaque famille)
#   . tests/env.sh; ecran --rendering-method mobile --fixed-fps 30 -s tests/perf.gd -- --sim=0.01 --perf=1 --qualite=0
const PLACES := [["piste", 377.0, 807.0, -1.75], ["forêt dense", 154.0, -1345.0, 0.0], ["station", -560.0, -560.0, -2.6], ["poudreuse", 690.0, 390.0, -1.0]]
var m: Node
func _initialize() -> void:
	m = load("res://main.tscn").instantiate(); root.add_child(m); await process_frame; m.menu.close()
	var q := int(m.args.get("qualite", "0"))      # 0 à 3 ; le jeu lit lui-même --qualite
	var n := int(m.args.get("n", "7")); var r: RID = m.aisance.vue().get_viewport_rid(); m.aisance.mesure(true)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED); var only := String(m.args.get("lieux", "0,1,2,3")).split(",")
	print("PERF %s, qualité %d, échelle %.2f, %s" % [RenderingServer.get_current_rendering_method(), q, m.aisance.echelle(), root.size])
	m._depart(Vector3(154.0, 0, -1345.0), 0.0); for i in 6: await process_frame      # premières images : préparation des shaders, hors mesure
	for k in only:
		var p: Array = PLACES[int(k)]; m.set_process(true); m._depart(Vector3(p[1], 0, p[2]), p[3])
		m.aisance.coupe(true); for i in 24: await process_frame
		m.aisance.coupe(false); for i in 2: await process_frame
		m.set_process(false); if k == only[0]: await _measure(n, r)      # la première fois, des shaders se préparent encore
		var o := await _measure(n, r); _row(p[0], o, 0.0)
		if m.args.has("image"): root.get_texture().get_image().save_png("%s_%s.png" % [m.args.image, k])
		for g in String(m.args.get("sans", "")).split(",", false):
			var back := _hide(g); await process_frame; await _measure(1, r); var a := await _measure(n, r)
			if m.args.has("image") and m.args.has("toutes"): root.get_texture().get_image().save_png("%s_%s_%s.png" % [m.args.image, k, g])
			back.call(); _row("   sans " + g, a, o[0])
	var i := RenderingServer; print("PERF fini ; mémoire : textures %d Mo, total carte %d Mo, processeur %d Mo" % [i.get_rendering_info(i.RENDERING_INFO_TEXTURE_MEM_USED) / 1048576, i.get_rendering_info(i.RENDERING_INFO_VIDEO_MEM_USED) / 1048576, OS.get_static_memory_usage() / 1048576])
	quit()

func _row(t: String, o: Array, ref: float) -> void:
	print("PERF %-20s %7.1f ms%s   image %4d k tri %4d appels, ombres %4d k tri %4d appels, processeur %.2f ms" % [t, o[0], "  (%+.1f)" % (o[0] - ref) if ref > 0.0 else "", o[2] / 1000, o[3], o[4] / 1000, o[5], o[1]])

func _measure(n: int, r: RID) -> Array:
	var g := []; var c := []; var o := []; var t0 := 0.0
	for i in n + 2:
		await process_frame
		if i == 1: t0 = _used()
		if i > 1: g.append(m.aisance.carte()); c.append(m.aisance.dessin() + RenderingServer.get_frame_setup_time_cpu())
	g.sort(); c.sort()
	for ty in 2: o.append(RenderingServer.viewport_get_render_info(r, ty, RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME)); o.append(RenderingServer.viewport_get_render_info(r, ty, RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME))
	return [(_used() - t0) / n if t0 > 0.0 else g[n / 2], c[n / 2]] + o

## temps de calcul pris par le programme sur tous les cœurs (ms) : avec le rendu logiciel, c'est le coût du dessin, et les autres programmes de la machine ne le faussent pas
func _used() -> float:
	var f := FileAccess.open("/proc/self/stat", FileAccess.READ)
	if f == null: return 0.0
	var w := f.get_line().get_slice(") ", 1).split(" "); return (float(w[11]) + float(w[12])) * 10.0

func _hide(g: String) -> Callable:
	var e: Environment = m.env; var v: Viewport = m.aisance.vue()
	match g:
		"ombres": m.sun.shadow_enabled = false; return func(): m.sun.shadow_enabled = true
		"ciel": e.background_mode = Environment.BG_COLOR; return func(): e.background_mode = Environment.BG_SKY
		"etalonnage": e.adjustment_enabled = false; return func(): e.adjustment_enabled = true
		"fxaa": var a := v.screen_space_aa; v.screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED; return func(): v.screen_space_aa = a
		"ssao": e.ssao_enabled = false; return func(): e.ssao_enabled = true
		"lueur": e.glow_enabled = false; return func(): e.glow_enabled = true
		"rayons": var c: Compositor = m.camera.compositor; m.camera.compositor = null; return func(): m.camera.compositor = c
		"msaa": var a := v.msaa_3d; v.msaa_3d = Viewport.MSAA_DISABLED; return func(): v.msaa_3d = a
		"msaa2": var a := v.msaa_3d; v.msaa_3d = Viewport.MSAA_2X; return func(): v.msaa_3d = a
		"cascades": m.sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS; return func(): m.sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
		"ombre_terrain": for r in m.terrain.rings: for b in r: b[0].cast_shadow = 0
		"masquage": m.masquage.montre_tout(); return func(): m.masquage.maintenant()
		"moitie": var s := v.scaling_3d_scale; v.scaling_3d_scale = s * 0.7071; return func(): v.scaling_3d_scale = s
		"interface": m.ui.visible = false; return func(): m.ui.visible = true
		"3d": v.disable_3d = true; return func(): v.disable_3d = false
	if g == "ombre_terrain": return func(): for l in 2: for b in m.terrain.rings[l]: b[0].cast_shadow = 1
	var n: Node3D = {"terrain": m.terrain, "sapins": m.forest, "rochers": m.rocks, "station": m.station, "skieurs": m.crowd, "joueur": m.body, "neige": m.plume, "nuage": m.cloud, "flocons": m.flakes, "lieux": m.monde, "chrono": m.chrono}[g]
	n.visible = false; return func(): n.visible = true
