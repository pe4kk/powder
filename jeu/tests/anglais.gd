extends SceneTree
# anglais.gd --anglais : le jeu en anglais. Noms des pistes et des remontées intacts, tout le reste traduit (menus, figures, exploits, messages, lieux), rien d'enregistré ne change. Dit chaque texte resté en français.
var bad := 0
func ok(b: bool, t: String) -> void: bad += int(not b); print("ANGLAIS ", "ok      " if b else "DÉFAUT  ", t)
var noms := {}
var mots := RegEx.create_from_string("(?i)[éèêàçùôîœ«»]|\\b(le|la|les|des|du|de|un|une|et|ou|sur|dans|avec|pour|tu|ton|ta|est|en|au|aux|plus|sans|pas)\\b")
## reste-t-il du français, une fois les vrais noms retirés ?
func francais(t: String) -> bool:
	var u := t
	for n in _tri: if n.length() > 2: u = u.replace(n, "#")
	return mots.search(u) != null
var _tri := []
func vois(l: Array, quoi: String) -> void:
	var r := []
	for t in l: Langue.manque.clear(); var d := Langue.dit(str(t)); if francais(d): r.append("%s → %s" % [t, d])
	ok(r.is_empty(), "%s : %d textes%s" % [quoi, l.size(), "" if r.is_empty() else ", restés en français :\n      " + "\n      ".join(PackedStringArray(r.slice(0, 40)))])
func textes(n: Node) -> Array:
	var o := []
	for c in n.find_children("*", "", true, false):
		if (c is Label or c is Button or c is Label3D) and str(c.text) != "" and c.auto_translate_mode != Node.AUTO_TRANSLATE_MODE_DISABLED: o.append(c.text)
		if c is LineEdit and c.placeholder_text != "": o.append(c.placeholder_text)
		if c.has_meta("note"): o.append(c.get_meta("note"))
	return o
func _initialize() -> void:
	Relais.coupe = true; var m = load("res://main.tscn").instantiate(); root.add_child(m); for i in 5: await process_frame
	ok(Langue.on, "le jeu est en anglais"); m.figures.save = false; m.monde.save = false; m.chrono.save = false
	var f: Dictionary = m.features; var pistes := []
	for p in f.pistes + f.lifts: if str(p.name) != "": pistes.append(str(p.name))
	for l in m.chrono.lines: pistes.append(str(l.name))
	for l in m.lifts: pistes.append(str(l.name))
	for i in 40: pistes.append("Forêt %d" % (i + 1))
	var change := {}
	for n in pistes: for v in [n, n.to_upper(), "Télésiège " + n, "Départ " + n]: var d := Langue.dit(v); if not d.contains(n) and not d.contains(n.to_upper()): change[v] = d
	ok(change.is_empty(), "%d noms de pistes et de remontées gardés %s" % [pistes.size(), change if not change.is_empty() else ""])
	for n in pistes: noms[n] = true; noms[n.to_upper()] = true
	for e in Plan.SECTORS: noms[Langue.dit(e[0])] = true
	for l in m.monde.places: if l.k not in ["trouvaille", "decor", "secret", "lieu"]: noms[l.n] = true; noms[l.s] = true
	for t in f.get("places", []): noms[str(t.name)] = true
	for n in ["Les Arcs", "La Gurraz", "Kilomètre Lancé", "La Crête du Dragon"]: noms[n] = true
	noms.erase("La Crête du Dragon"); noms.erase("Ancien glacier de Turio"); _tri = noms.keys(); _tri.sort_custom(func(a, b): return a.length() > b.length())
	var l := []; for e in Figures.LIST + Figures.EXPLOITS: l.append(e[3]); l.append(e[4])
	vois(l, "figures et exploits"); vois(Figures.LEVELS + Figures.FAMILIES + Figures.EXPLOIT_FAMILIES + Figures.RANKS.map(func(r): return r[0]) + Figures.RANKS.map(func(r): return r[2]), "rangs et familles")
	vois(m.monde.places.map(func(x): return x.n), "lieux du domaine")
	l = GameMenu.NOTES.values() + Aisance.NAMES + Mood.NAMES + Forest.ESSENCES + Voie.GENRES + Monde.WEAR.map(func(x): return x[0]) + Casques.LISTE.map(func(x): return x[0]) + Skis.LISTE.map(func(x): return x[0]) + SkierBody.LENS.map(func(x): return x[0]) + Monde.HIT.values() + Decor.DUR.values().map(func(x): return x[6]) + Plan.LIFT.values().map(func(x): return x[0] + " Vagère")
	for d in Aisance.DETAILS: l.append(d[1]); l.append(d[4]); l.append_array(d[2])
	for t in GameMenu.TOUCHES: l.append_array(t)
	for t in Decor.MOTS: l.append_array(t)
	vois(l, "réglages, tenues, touches, chocs")
	for p in ["home", "pause", "options", "image", "montagne", "skieur", "conduite", "touches", "carnet", "figures", "exploits", "amis", "pseudo"]:
		m._menu("home"); await process_frame; m.menu.open(p, {"slalom": p == "pause"}); await process_frame; await process_frame; vois(textes(m.menu), "page « %s »" % p)
	for e in ["invite", "ouvre", "rejoint"]: m.reseau.etat = e; m.menu.open("amis"); await process_frame; vois(textes(m.menu), "amis, " + e)
	m.reseau.etat = "seul"; m.menu.close(); vois(textes(root), "tout ce qui est affiché dans la scène")
	for i in 30: await process_frame
	# phrases composées, telles que le code les écrit
	vois(["Triple Cork 1440 Mute + Nose sur câble", "270 in, Slide sur rail + 2 swaps", "Switch 50-50 sur box", "180 out", "Or 1:02.33     Argent 1:05.10     Bronze 1:12.00", "Cachette   record 1:02.33  (or)   à battre : argent 1:00.00", "+1,2 s sur ton record", "Médaille d'or\nNouveau record !   1,3 s de mieux\nmax 87 km/h   1 chute   3 sauts   figures 12\nR : recommencer", "Cachette  ·  arrivée", "À 2,1 s de ton record",
		"Or 1:02     Argent 1:03\nLe fantôme bleu fait 1:04.20 (ton record)", "Porte manquée  +3 s", "Porte 3 / 34   Record 1:02.10", "E : prendre la remontée   ·   Vagère   ·   2300 m   ·   ou monte sur le quai et attends un siège", "Sommet découvert   ·   Aiguille Grive   ·   3 / 80", "Les renards des Têtes   ·   secteur Arc 1600 complet !", "3 étoiles sur 624   ·   2 à la suite", "1 étoile sur 624", "Rang Étoile d'argent", "Nouvelles figures   ·   Deux grabs, 360 posé net, Cork 720   ·   12 / 111",
		"Hors-piste   ·   Aiguille Grive", "Snowpark  ·  5 figures  ·  1200 points\nrecord 4500", "Snowpark  ·  1 figure  ·  1200 points\nnouveau record", "12 sapins frôlés", "9 virages dans les bosses", "Départ Cachette\nOr 1:02     Argent 1:10", "Départ hors-piste", "Hors-piste   ·   2310 m   ·   pente 31°", "Cachette   ·   piste bleue, 1,8 km", "Forêt 3   ·   couloir en forêt, 320 m", "Ici   ·   2310 m   ·   pente 31°", "Sommet   ·   Télécabine Varet", "Joshua : Triple Cork 1080 sur câble", "Joshua arrive", "Joshua est parti", "← → : un autre ami   ·   C : changer de vue   ·   Échap : revenir à ton skieur",
		"Powder 0.6.0 disponible", "Version 0.5.6  ·  0.6.0 disponible, relance Powder", "Préparation de l'image  34 %", "cinq saltos et six tours", "huit saltos et sept tours et demi", "Quintuple Cork 1800", "9 saltos et au moins un tour", "11 saltos arrière", "8 tours et demi", "Décuple Cork 1800", "Rang Mythe des neiges", "Chrono arrêté : sortie de piste", "Haute modifiée (Résolution : basse, Neige détaillée : non)", "12 500 points", "Flocon à 2 000 points", "RECORD  181,2      JEUX 1992  229,299",
		"Qualité Haute modifiée (Ombres : longues) · 3D en 1920 × 1080 (100 %) · rendu complet · FSR 2 · palier 1 / 4 · décor allégé 1 / 3\nMontagne contours natifs · essai : native 3.1 ms, contours natifs 2.2, agrandie 1.0", "Forêt : 62 images/s, au pire 41 (carte 3.1, processeur 4.0, en 23 -45)\n   carte 9.0 ms · jeu 2.0 ms · préparation du dessin 1.0 ms · pic 40 ms · 3D à 100 %", "Test de fluidité  1 / 5 · Forêt        Échap : arrêter", "Test détaillé  12 % · Poudreuse        Échap : arrêter", "Carte graphique, image entière : forêt 3.1 ms, poudreuse 2.0 ms\nTriangles (millions, vue + ombres) : forêt 1.00 + 2.00, poudreuse 1.00 + 2.00\nTemps gagné sans chaque partie, en ms : forêt | poudreuse\n\nCiel : 1.0 | 2.0        Lueur : 0.1 | 0.2"], "phrases composées")
	if m.bench.loupe.m == null: m.bench.loupe.m = m
	vois(m.bench.loupe._liste().map(func(x): return x[0] + " : 1.0 | 2.0"), "test détaillé")
	for e in [["12 500 points", "12,500 points"], ["100 000 000 points", "100,000,000 points"], ["9 saltos et au moins un tour", "9 flips and at least one spin"], ["Grand bleu, 15 h 30", "Bluebird, 15:30"], ["RECORD  181,2", "RECORD  181.2"], ["Joshua : Toit à toit", "Joshua: Roof to roof"], ["Télésiège Vagère", "Vagère chairlift"], ["Médaille d'or !", "Gold medal!"], ["Flow", Anglais.ELAN], ["40 %", "40%"], ["2 h 05", "2:05"]]: ok(Langue.dit(e[0]) == e[1], "%s → %s" % [e[0], Langue.dit(e[0])])
	var mal := []; for c in root.find_children("*", "Label", true, false): if c.is_inside_tree() and c.text != "" and not c.text.contains("\n") and c.auto_translate_mode != Node.AUTO_TRANSLATE_MODE_DISABLED and c.get_total_character_count() != Langue.dit(c.text).length(): mal.append(c.text)
	ok(mal.is_empty() and m.hud.get_total_character_count() < m.hud.text.length() - 10, "les textes posés avant le menu sont traduits aussi %s" % [mal])
	# le code continue de se reconnaître en français
	m.menu.open("home"); await process_frame; m._menu("options"); await process_frame; m._menu("back"); await process_frame; await process_frame; ok(root.gui_get_focus_owner() != null and root.gui_get_focus_owner().text == "Réglages", "retour sur la ligne d'où l'on était parti")
	Langue.choisit(false); ok(Langue.dit("Réglages") == "Réglages" and m.menu.boutons()[0].atr("Skier") == "Skier", "retour au français possible"); Langue.choisit(true); ok(m.menu.boutons()[0].atr("Réglages") == "Settings", "les textes affichés passent bien par la table")
	# le réglage : vraie ligne du menu, plan compris
	m.menu.open("options"); await process_frame; var b: Button = m.menu.boutons().filter(func(x): return x.text == "Langue / Language")[0]; var noms_plan := func() -> String:
		var p: Plan = m.map_view.plan
		while p._task >= 0 and not WorkerThreadPool.is_task_completed(p._task): await process_frame
		for i in 3: await process_frame
		return str(p._done)
	b.pressed.emit(); var fr: String = await noms_plan.call(); ok(not Langue.on and int(m.menu.opts.langue) == 0 and fr.contains("Télésiège") and not fr.contains("chairlift") and b.atr(b.text) == b.text, "réglage sur Français : menu et plan en français")
	b.pressed.emit(); var en: String = await noms_plan.call(); ok(Langue.on and int(GameMenu.lire(GameMenu.OPTS).langue) == 1 and en.contains("chairlift") and not en.contains("Télésiège"), "réglage sur English : menu et plan en anglais, choix enregistré")
	print("ANGLAIS bilan : %d défauts" % bad); quit()
