extends SceneTree
# pages.gd préfixe page… [--noir] : images des pages du menu en un seul lancement (collection à moitié remplie ; « figures:2 » ouvre la famille 2, « exploits:1 » de même) ; « jeu » : l'écran de jeu
func _initialize() -> void:
	var a := OS.get_cmdline_user_args(); var m = load("res://main.tscn").instantiate(); root.add_child(m); await process_frame; var f: Figures = m.figures; f.save = false; m.monde.save = false; f.done.clear(); f.points = 14250
	var tout := Figures.LIST + Figures.EXPLOITS
	for i in tout.size(): if i % 3 != 2 and i % 7 != 4: f.done[tout[i][0]] = [1 + i * 5 % 17, 200 + i * 370 % 3100]
	m.chrono.save = false; m.feats = {"style": 12850, "jump": 34.0, "pts": 2310, "trick": "Double Cork 720 Mute", "near": 9}; m._restart(true); m._hint_t = 0.0; if m.args.has("noir"): root.disable_3d = true
	for n in 6: await process_frame
	for p in a.slice(1):
		if p.begins_with("--"): continue
		var q := p.split(":")
		if q[0] == "jeu": m.menu.close()
		else: m.menu.stars = 20; m.menu._fam = int(q[1]) if q.size() > 1 else 0; m.menu.open(q[0], {"start": "départ Belvédère", "feats": m._feats(), "slalom": false})
		for n in 4: await process_frame
		await RenderingServer.frame_post_draw; root.get_texture().get_image().save_png("%s_%s.png" % [a[0], p.replace(":", "")]); print("PAGE %s : contenu %d px sur %d" % [p, m.menu._box.get_combined_minimum_size().y, root.get_visible_rect().size.y])
	quit()
