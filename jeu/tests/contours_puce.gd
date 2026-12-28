extends SceneTree
# contours_puce.gd --forme=0 : sur une puce intégrée, le filtre léger remplace le lissage 4X en résolution basse ou à un palier de « Rester fluide », jamais si le joueur a choisi ses contours ; et le nom de la qualité dit ce qui est changé
# (--forme=1 : une grosse carte, rien ne change)
var m; var mal := 0
func dit(ok: bool, t: String) -> void: mal += int(not ok); print("PUCE %s  %s" % ["ok    " if ok else "DÉFAUT", t])
func regle(o: Dictionary, palier := 0) -> void:
	for d in Aisance.DETAILS: m.menu.opts.erase("d_" + d[0])
	m.menu.opts.merge(o, true); m._apply_options(); m.aisance._au_palier(palier, false); await process_frame
func _initialize() -> void:
	Relais.coupe = true; MemoireNeige.coupe = true
	m = load("res://main.tscn").instantiate(); root.add_child(m); await process_frame; m.slalom.save = false; m.chrono.save = false; root.disable_3d = true
	var puce: bool = Arbres.un_passage(); var vp: Viewport = m.aisance.vue(); m.menu.opts.fsr = 0
	print("PUCE rendu %s, puce intégrée : %s" % [RenderingServer.get_current_rendering_method(), puce])
	for c in [[2, {}, 0, false], [2, {"d_res": 1}, 0, true], [2, {}, 3, true], [2, {"d_res": 1, "d_bords": 3}, 0, false], [1, {}, 2, true], [2, {}, 0, false]]:
		m.menu.opts.quality = c[0]; await regle(c[1], c[2]); var filtre: bool = c[3] and puce
		var veut: int = Viewport.MSAA_DISABLED if filtre else Viewport.MSAA_4X if c[0] == 2 else Viewport.MSAA_2X
		dit(vp.msaa_3d == veut and (vp.screen_space_aa == Viewport.SCREEN_SPACE_AA_FXAA) == filtre, "%s, palier %d : lissage %d, filtre %d" % [m.aisance.nom, c[2], vp.msaa_3d, vp.screen_space_aa])
	await regle({"d_res": 1}); dit("Résolution : basse" in m.aisance.nom and not "Ombres" in m.aisance.nom, m.aisance.nom)
	# test détaillé : tout ce qu'on coupe est bien rendu
	var l: Array = m.bench.loupe._liste() if m.bench.loupe.m != null else []
	if l.is_empty(): m.bench.loupe.m = m; l = m.bench.loupe._liste()
	var f := "rendering/driver/depth_prepass/enable"; var av: bool = ProjectSettings.get_setting(f); var e: Array = l.filter(func(x): return "orme à part" in x[0])[0]
	e[1].call(true); var pendant: bool = ProjectSettings.get_setting(f); e[1].call(false); dit(pendant != av and ProjectSettings.get_setting(f) == av, "test détaillé, « %s » : changé puis rendu" % e[0])
	print("PUCE bilan : %d défauts" % mal); quit()
