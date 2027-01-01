extends SceneTree
# recompenses.gd : skis et tenues gagnés par les énormes figures (absents du menu avant, offerts une seule fois, portés, gardés, vus par les amis, sans fin), étoiles peu nombreuses, lieux sans collection
var mal := 0
func ok(c: bool, t: String) -> void:
	if not c: mal += 1; print("RECOMPENSES ERREUR : ", t)
func _initialize() -> void:
	Relais.coupe = true; var m = load("res://main.tscn").instantiate(); root.add_child(m); await process_frame; m.set_process(false)
	var f: Figures = m.figures; f.save = false; f.done.clear(); m.monde.save = false
	var menu: GameMenu = m.menu; var n0: int = menu._tenues().size()
	ok(n0 == 22 and Skis.miens(f).size() == 10, "au départ, 22 tenues et 10 skis libres : %d, %d" % [n0, Skis.miens(f).size()])
	ok(Skis.porte(14, f) == 0 and not menu.wear_ok(24), "rien de gagné ne se porte avant la figure")
	for k in Skis.FIGURES + Monde.WEAR.filter(func(w): return w.size() > 3).map(func(w): return w[3]): ok(Figures.LIST.any(func(e): return e[0] == k), "figure inconnue : " + k)
	ok(Monde.WEAR.size() == SkierBody.WEAR.size(), "autant de noms que de tenues")
	for c in [["Septuple Cork 360", 7], ["Octuple Cork 360", 8], ["Octuple Cork 360", 8], [Skier.fois(9) + "Cork 360", 9], [Skier.fois(12) + "Cork 360", 12]]:
		m._find_t = 0.0; var t := {"name": c[0], "pts": 9000, "deg": 360, "flips": c[1], "back": true, "grabs": [], "switch": false, "genre": "Cork", "rewind": false, "late": false}
		m._new_tricks(f.jump({"d": 60.0, "t": 6.0, "clean": true, "net": 1.0, "trick": t}, 9000, false, 1)); print("RECOMPENSES %s : « %s »" % [c[0], m.hud_found.text.replace("\n", " / ") if m._find_t > 0.0 else "rien de neuf"])
	ok(f.done.has("x9cork") and f.done.has("x12cork"), "corks au-delà de huit comptés : %s" % [f.done.keys()])
	ok(Skis.miens(f).slice(10) == [14, 15, 16, 19], "skis gagnés : %s" % [Skis.miens(f)]); print("RECOMPENSES skis : ", Skis.miens(f).map(Skis.nom)); ok(menu.wear_ok(24) and not menu.wear_ok(22), "tenue Obsidienne seule gagnée")
	m._find_t = 5.0; m.hud_found.text = "Rang Guide"; m._new_tricks(PackedStringArray(["x6cork"])); ok(m.hud_found.text == "Rang Guide\nSkis « Éclipse » gagnés", "cadeau et rang ensemble : " + m.hud_found.text)
	menu.figures = f; menu.open("skieur"); await process_frame; await process_frame
	menu.opts.skis = 19; menu.opts.wear = 24; menu.open("skieur"); await process_frame
	for i in 40: Skis.poser(m.body.skis, i)
	Skis.poser(m.body.skis, 255); ok(Skis.porte(19, f) == 19, "ski gagné porté")
	menu.open("carnet"); await process_frame
	ok(m.monde.stars.size() == 120, "%d étoiles" % m.monde.stars.size()); ok(m.monde.places.all(func(l): return l.k == "secret" or m.monde.found.has(l.n)), "tous les lieux nommés d'office"); ok(not m.monde.found.has("Le yéti"), "le yéti reste un secret")
	print("RECOMPENSES %d défaut(s), %d lieux sur le plan" % [mal, m.monde.places.size()]); quit()
