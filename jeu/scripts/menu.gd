## Menus (accueil, pause, réglages, carnet). Du texte blanc, sans cadre ; l'option où l'on se trouve grossit et porte une flèche de chaque côté. Clavier, souris et manette.
class_name GameMenu
extends Control

signal action(id: String)
signal chez(id: int)                    # se retrouver à côté d'un ami
const PALE := Color(1, 1, 1, 0.72)       # ce qui n'est pas choisi
const OMBRE := Color(0.08, 0.12, 0.27, 0.42)
var opts := {"quality": 2, "fps": false, "volume": 0.8, "sens": 1.0, "shake": true, "mood": 1, "trees": 0, "trees_v": 0, "cam": 0, "slow": 1, "bag": 1, "lens": 0, "souris": 0}
var page := ""
var result := ""
var bold: Font
var _box: VBoxContainer
var _shade: ColorRect
var _note: Label                        # à quoi sert le réglage choisi
var _aide: Label                        # rappel des touches, à droite de la pause
var ligne := ""                         # page « Tenue et matériel » : ligne choisie, le skieur se tourne en conséquence
var stars := 0                          # étoiles déjà ramassées (tenues)
var reseau: Reseau
var carnet: Callable                    # () -> [[secteur, lieux, étoiles], …]
var bilan: Callable                     # () -> texte : parcours, figures et exploits de la partie
var figures: Figures                    # la collection, les points et le rang
var _fam := 0                           # famille affichée
var _ex := false                        # page des exploits, et non des figures
var _from := "home"
const OPTS := "user://options.json"

func _init(font: Font, font_bold: Font) -> void:
	bold = font_bold
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var th := Theme.new(); th.default_font = font; th.default_font_size = 40; var vide := StyleBoxEmpty.new()
	for st in ["normal", "hover", "focus", "pressed", "disabled", "hover_pressed"]: th.set_stylebox(st, "Button", vide)
	for c in ["font_color", "font_disabled_color"]: th.set_color(c, "Button", PALE)
	for c in ["font_hover_color", "font_focus_color", "font_pressed_color", "font_hover_pressed_color"]: th.set_color(c, "Button", Color.WHITE)
	for c in ["Button", "Label"]: th.set_color("font_outline_color", c, OMBRE); th.set_constant("outline_size", c, 7)
	var ligne := StyleBoxFlat.new(); ligne.draw_center = false; ligne.border_width_bottom = 3; ligne.border_color = PALE; ligne.content_margin_bottom = 4; var fort: StyleBoxFlat = ligne.duplicate(); fort.border_color = Color.WHITE; fort.border_width_bottom = 5
	th.set_stylebox("normal", "LineEdit", ligne); th.set_stylebox("focus", "LineEdit", fort)
	theme = th
	_shade = ColorRect.new(); _shade.set_anchors_preset(Control.PRESET_FULL_RECT); _shade.mouse_filter = Control.MOUSE_FILTER_IGNORE; var sm := ShaderMaterial.new(); sm.shader = load("res://shaders/voile.gdshader"); _shade.material = sm; add_child(_shade)
	_box = VBoxContainer.new(); _box.set_anchors_preset(Control.PRESET_FULL_RECT); _box.offset_left = 114; _box.offset_right = -114; _box.offset_top = 70; _box.offset_bottom = -64
	_box.mouse_filter = Control.MOUSE_FILTER_IGNORE; _box.add_theme_constant_override("separation", 0); add_child(_box)
	_aide = Label.new(); _aide.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT); _aide.grow_horizontal = Control.GROW_DIRECTION_BEGIN; _aide.grow_vertical = Control.GROW_DIRECTION_BEGIN; _aide.offset_right = -110; _aide.offset_bottom = -76; _aide.add_theme_font_size_override("font_size", 28); _aide.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT; _aide.add_theme_constant_override("line_spacing", 4)
	_aide.text = "Tourner  ← →\nSchuss  ↑     Freiner  ↓\nSauter  Espace\nEn l'air : tourner  ← →     saltos  ↑ ↓     grab  Espace ou V\nRevoir son saut  B     puis  ralenti  Espace     autre vue  C\nRevenir sur la piste  T     Repartir d'en haut  R\nPlan  M     Caméra  C     Regarder un ami  F\nSon  N     Plein écran  F11"; add_child(_aide)
	# qualité : -1 très légère, 0 légère, 1 moyenne, 2 haute (les réglages déjà enregistrés gardent leur sens)
	var weak := RenderingServer.get_current_rendering_method() in ["mobile", "gl_compatibility"]; var chip := RenderingServer.get_video_adapter_type()      # version PC léger (tools/exporter.sh), ou puce intégrée au processeur
	if weak or chip == RenderingDevice.DEVICE_TYPE_INTEGRATED_GPU or (chip == RenderingDevice.DEVICE_TYPE_CPU and OS.get_cmdline_user_args().is_empty()): opts.quality = -1
	var j := lire(OPTS)
	for c in j: if typeof(j[c]) in [TYPE_BOOL, TYPE_INT, TYPE_FLOAT] and is_finite(float(j[c])): opts[c] = j[c]
	opts.mood = clampi(int(opts.mood), 0, Mood.NAMES.size() - 1); opts.volume = clampf(float(opts.volume), 0.0, 1.0); opts.sens = clampf(float(opts.sens), 0.5, 2.0)      # un fichier abîmé ne doit pas empêcher de jouer
	if j.get("nom") is String and String(j.nom).strip_edges() != "": opts.nom = Reseau.propre(j.nom)      # le pseudo est gardé d'une partie à l'autre
	else: opts.nom = au_hasard()
	if not Aisance.CAPS.has(int(opts.get("cap", 0))): opts.cap = 0
	if int(opts.get("quality_v", 0)) < 1:      # la version PC léger d'avant enregistrait « Légère », sa plus basse qualité
		opts.quality_v = 1
		if weak and int(opts.quality) == 0: opts.quality = -1
	if int(opts.trees_v) < 1: opts.trees_v = 1; opts.trees = 0      # les arbres variés remplacent une fois l'ancien choix
	if int(opts.trees_v) < 2: opts.trees_v = 2; if int(opts.trees) > 2: opts.trees = 1      # « Cônes nets », « Élancés » et « Étoilés », d'anciens dessins, ont disparu : des épicéas
	visible = false

func label(t: String, size: int, col := Color.WHITE, f: Font = null) -> Label:
	var l := Label.new(); l.text = t; l.add_theme_font_size_override("font_size", size); l.add_theme_color_override("font_color", col)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	if f: l.add_theme_font_override("font", f)
	_box.add_child(l); return l

func button(t: String, id: String) -> Button:
	return _ligne(t, 46, 62, 74, id)

## une ligne à choisir : pâle au repos, plus grande et bien blanche quand on est dessus, entre deux flèches
func _ligne(t: String, petit: int, grand: int, haut: int, id := "") -> Button:
	var b := Button.new(); b.text = t; b.alignment = HORIZONTAL_ALIGNMENT_LEFT; b.custom_minimum_size = Vector2(0, haut); b.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	b.add_theme_font_size_override("font_size", petit); b.mouse_entered.connect(b.grab_focus)
	b.focus_entered.connect(func(): b.add_theme_font_size_override("font_size", grand); b.add_theme_font_override("font", bold))
	b.focus_exited.connect(func(): b.add_theme_font_size_override("font_size", petit); b.remove_theme_font_override("font"))
	b.draw.connect(func(): if b.has_focus(): _fleche(b, Vector2(-32, b.size.y * 0.5 - 2), 1.0, grand * 0.25); _fleche(b, Vector2(b.size.x + 32, b.size.y * 0.5 - 2), -1.0, grand * 0.25))
	b.pressed.connect(func(): action.emit(id)); _box.add_child(b); return b

## pointe pleine, tournée vers la droite (1) ou la gauche (-1), avec son ombre
func _fleche(c: CanvasItem, p: Vector2, sens: float, r: float) -> void:
	var t := PackedVector2Array([p + Vector2(-r * 0.62 * sens, -r), p + Vector2(r * 0.88 * sens, 0), p + Vector2(-r * 0.62 * sens, r)])
	var o := t.duplicate(); o.append(t[0]); c.draw_polyline(o, OMBRE, 6.0, true); c.draw_colored_polygon(t, Color.WHITE); c.draw_polyline(o, Color.WHITE, 1.5, true)

## toutes les lignes de la page, de haut en bas (essais automatiques)
func boutons() -> Array: return _box.find_children("*", "Button", true, false)
## l'affiche : le skieur pose devant la vallée
func affiche() -> bool: return page == "home" or (_from == "home" and page in ["options", "image", "skieur"])

func close() -> void:
	applique(); visible = false; page = ""

func open(p: String, data := {}) -> void:
	applique(); page = p; visible = true;
	for c in _box.get_children(): _box.remove_child(c); c.queue_free()
	var first: Button; var liste := p in ["home", "pause"]
	_box.add_theme_constant_override("separation", 0); _box.alignment = BoxContainer.ALIGNMENT_END if liste else BoxContainer.ALIGNMENT_BEGIN
	(_shade.material as ShaderMaterial).set_shader_parameter("plein", 0.0 if p == "home" else 2.0 if p in ["image", "skieur"] else 1.0); _aide.visible = p == "pause"
	if is_instance_valid(_sheet): _sheet.queue_free()
	match p:
		"home":
			_from = p
			var tl := label("Powder", 120, Color.WHITE, bold); tl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT; var vide := Control.new(); vide.size_flags_vertical = Control.SIZE_EXPAND_FILL; vide.mouse_filter = Control.MOUSE_FILTER_IGNORE; _box.add_child(vide)
			first = button("Skier", "arc1600"); button("Choisir un départ", "map"); button("Slalom", "slalom"); button("Avec des amis", "amis"); button("Carnet", "carnet"); button("Réglages", "options"); button("Quitter", "quit"); _version()
		"pause":
			_from = p; var sl: bool = data.get("slalom", false)
			label("Pause", 92, Color.WHITE, bold); var vide := Control.new(); vide.size_flags_vertical = Control.SIZE_EXPAND_FILL; vide.mouse_filter = Control.MOUSE_FILTER_IGNORE; _box.add_child(vide)
			first = button("Reprendre", "resume"); button("Refaire le slalom" if sl else "Recommencer", "restart"); button("Changer de départ", "map"); button("Descente libre" if sl else "Slalom", "free" if sl else "slalom")
			button("Avec des amis", "amis"); button("Carnet", "carnet"); button("Réglages", "options"); button("Accueil", "home")
		"carnet":
			label("Carnet", 92, Color.WHITE, bold); _gap(14); _rank(); _gap(18)
			var h := HBoxContainer.new(); h.add_theme_constant_override("separation", 130); _box.add_child(h); var g := GridContainer.new(); g.columns = 3; g.add_theme_constant_override("h_separation", 60); g.add_theme_constant_override("v_separation", 2); h.add_child(g)
			for r in [["", "Lieux", "Étoiles"]] + (carnet.call() if carnet.is_valid() else []):
				for i in 3:
					var l := Label.new(); g.add_child(l); var full: bool = i > 0 and r[i] is Vector2i and r[i].x == r[i].y; var tout := str(r[0]) == "Tout le domaine"
					l.text = "%d / %d" % [r[i].x, r[i].y] if r[i] is Vector2i else str(r[i]); l.add_theme_font_size_override("font_size", 32)
					l.add_theme_color_override("font_color", Color.WHITE if full or tout else PALE if str(r[0]) == "" or i > 0 else Color(1, 1, 1, 0.9))
					if full or tout: l.add_theme_font_override("font", bold)
					if i > 0: l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			if bilan.is_valid(): var l := Label.new(); l.text = bilan.call(); l.size_flags_vertical = Control.SIZE_SHRINK_BEGIN; l.add_theme_font_size_override("font_size", 32); l.add_theme_color_override("font_color", Color(1, 1, 1, 0.9)); l.add_theme_constant_override("line_spacing", 6); h.add_child(l)
			_gap(18); label("Le point jaune de la petite carte montre le lieu inconnu le plus proche." + ("" if Monde.FREE_WEAR else " Les étoiles débloquent des tenues."), 28, PALE); _gap(22)
			var fc := figures.count() if figures else Vector2i.ZERO; first = button("Figures   %d / %d" % [fc.x, fc.y], "figures"); fc = figures.count(-1, Figures.EXPLOITS) if figures else Vector2i.ZERO; button("Exploits   %d / %d" % [fc.x, fc.y], "exploits"); button("Retour", "back")
		"figures", "exploits":
			_ex = p == "exploits"; var fams := Figures.EXPLOIT_FAMILIES if _ex else Figures.FAMILIES; _fam = mini(_fam, fams.size() - 1)
			label("Exploits" if _ex else "Figures", 92, Color.WHITE, bold); _gap(14); _rank(); _gap(30)
			_sheet = Control.new(); _sheet.set_anchors_preset(Control.PRESET_FULL_RECT); _sheet.offset_left = 860; _sheet.mouse_filter = Control.MOUSE_FILTER_IGNORE; _sheet.draw.connect(_draw_figures); add_child(_sheet)
			for i in fams.size():
				var c := figures.count(i, _liste()); var b := _ligne("%s   %d / %d" % [fams[i], c.x, c.y], 40, 48, 64)
				b.focus_entered.connect(func(): _fam = i; _sheet.queue_redraw())
				if i == _fam: first = b
			_gap(22); _ligne("Retour", 40, 48, 64, "back")
		"options":
			label("Réglages", 92, Color.WHITE, bold); _gap(26); var h := HBoxContainer.new(); h.add_theme_constant_override("separation", 172); h.mouse_filter = Control.MOUSE_FILTER_IGNORE; _box.add_child(h); var tout := _box
			for cote in 2:
				_box = VBoxContainer.new(); _box.add_theme_constant_override("separation", 0); _box.size_flags_horizontal = Control.SIZE_EXPAND_FILL; _box.mouse_filter = Control.MOUSE_FILTER_IGNORE; h.add_child(_box)
				if cote == 0:
					_titre("Image"); first = _cycle("Qualité", Aisance.NAMES, "quality"); _ligne("Choix détaillés", 38, 38, 55, "image"); _cycle("Limite d'images", Aisance.CAPS.map(func(c): return "Écran" if c == 0 else "Sans limite" if c < 0 else "%d par seconde" % c), "cap"); _cycle("Compteur d'images", ["Non", "Oui"], "fps"); _cycle("Lumière", Mood.ORDRE.map(func(i): return "%s, %s" % [Mood.NAMES[i], Mood.en_clair(Mood.HEURES[i])]), "mood"); _cycle("Heure", ["Fixe", "Avance en montant"], "jour"); _cycle("Afficher l'heure", ["Non", "Oui"], "montre"); _cycle("Sapins", Forest.ESSENCES, "trees")
					_gap(26); _titre("Montagne et son"); _cycle("Voir à travers les arbres", ["Non", "Oui"], "perce"); _cycle("Chemin des itinéraires", Voie.GENRES, "voie"); _cycle("Traces partagées", ["Non", "Oui"], "traces"); _cycle("Volume", ["0 %", "20 %", "40 %", "60 %", "80 %", "100 %"], "volume")
				else:
					_titre("Skieur"); _pseudo(); _ligne("Tenue et matériel", 38, 38, 55, "skieur")
					_gap(18); _titre("Conduite"); _cycle("Caméra", ["Proche", "Un peu plus loin", "Loin"], "cam"); _cycle("Souris", ["Tourne la caméra", "Tourne doucement", "Avec le clic droit", "Ne fait rien"], "souris"); _cycle("Secousses", ["Non", "Oui"], "shake"); _cycle("Virages", ["Doux", "Normaux", "Vifs"], "sens"); _cycle("Ralenti au snowpark", ["Non", "Oui"], "slow")
					_gap(18); _ligne("Tester la fluidité", 38, 46, 58, "bench"); _ligne("Retour", 38, 46, 58, "back")
			_box = tout; _enchaine()
		"image":      # la montagne reste visible à droite : chaque choix se voit tout de suite
			label("Image", 92, Color.WHITE, bold); _gap(14); first = _cycle("Qualité générale", Aisance.NAMES, "quality"); _gap(22)
			var dit := func(b: Button, t: String): b.focus_entered.connect(func(): _note.text = t)
			dit.call(first, "Règle tout d'un coup. Les lignes du dessous permettent ensuite de choisir une par une.")
			dit.call(_cycle("Rester fluide", ["Non", "Oui"], "tenir"), "Moyenne et Haute : si le jeu passe sous 40 images par seconde, l'image devient un peu moins fine, juste ce qu'il faut.")
			dit.call(_cycle("FSR 2", ["Non", "Qualité", "Équilibré", "Rapide"], "fsr"), "Moyenne et Haute : l'image est calculée plus petite, puis reconstruite. Plus d'images par seconde ; Rapide est le moins net.")
			for d in Aisance.DETAILS: dit.call(_cycle(d[1], d[2], "d_" + d[0]), d[4])
			_gap(14); _note = label("", 30, Color(1, 1, 1, 0.92)); _note.custom_minimum_size = Vector2(760, 96); dit.call(_ligne("Retour", 38, 46, 58, "back"), "")
			for c in _box.get_children(): if c is Button and c.text != "Retour": c.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN; c.custom_minimum_size.x = 804
			_note.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		"skieur":      # il se tient à droite (essayage.gd) : chaque choix se voit tout de suite
			label("Skieur", 92, Color.WHITE, bold); _gap(26); var suit := func(b: Button, k: String) -> Button: b.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN; b.custom_minimum_size.x = 804; b.focus_entered.connect(func(): ligne = k); return b
			first = suit.call(_cycle("Tenue", range(Monde.WEAR.size()).map(func(i): return Monde.WEAR[i][0] if wear_ok(i) else "%s (%s)" % [Monde.WEAR[i][0], "%d étoiles" % Monde.WEAR[i][1] if Monde.WEAR[i][1] > 0 else "rang " + str(Figures.RANKS[Monde.WEAR[i][2]][0])]), "wear"), "wear")
			suit.call(_cycle("Casque", Casques.LISTE.map(func(l): return l[0]), "casque"), "casque")
			suit.call(_cycle("Skis", Skis.LISTE.map(func(l): return l[0]), "skis"), "skis")
			suit.call(_cycle("Masque", SkierBody.LENS.map(func(l): return l[0]), "lens"), "lens")
			suit.call(_cycle("Sac à dos", ["Non", "Oui"], "bag"), "bag")
			_gap(26); suit.call(_ligne("Retour", 38, 46, 58, "back"), "")
		"amis": first = _page_amis()
		"pseudo":
			label("Pseudo", 92, Color.WHITE, bold); _gap(26); var e := _saisie("Affiché au-dessus de toi, sur le plan et avec tes figures, chez tes amis", "nom", "Skieur", 16, "pris"); _gap(40); button("Au hasard", "").pressed.connect(func(): opts.nom = au_hasard(); e.text = opts.nom; ecrire(OPTS, opts))
			button("Retour", "back"); (func(): if is_instance_valid(e) and e.is_inside_tree(): e.grab_focus(); e.caret_column = e.text.length()).call_deferred()
		"bench":
			result = data.get("text", ""); label("Fluidité", 92, Color.WHITE, bold); _gap(14); label(result.replace("\n\n", "\n"), 26, Color(1, 1, 1, 0.92)); _gap(14)
			first = button("Copier le résultat", "copy"); first.pressed.connect(func(): first.text = "Copié"); button("Test détaillé (une minute et demie)", "loupe"); button("Refaire le test", "bench"); button("Retour", "back")
	if first: (func(): if is_instance_valid(first) and first.is_inside_tree(): first.grab_focus()).call_deferred()

func _titre(t: String) -> void: label(t, 46, Color.WHITE, bold)

## deux colonnes au clavier : ↑ et ↓ parcourent la première puis la seconde (← et → changent la valeur)
func _enchaine() -> void:
	var l := boutons()
	for i in l.size():
		var a: Button = l[i]; var b: Button = l[(i + 1) % l.size()]; a.focus_neighbor_bottom = a.get_path_to(b); a.focus_next = a.focus_neighbor_bottom; b.focus_neighbor_top = b.get_path_to(a); b.focus_previous = b.focus_neighbor_top

func ecrit() -> bool: return visible and is_inside_tree() and get_viewport().gui_get_focus_owner() is LineEdit

func _saisie(t: String, key: String, vide: String, n: int, id := "") -> LineEdit:
	label(t, 32, PALE); var e := LineEdit.new(); e.text = str(opts.get(key, "")); e.placeholder_text = vide; e.max_length = n; e.custom_minimum_size = Vector2(620, 74); e.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN; e.add_theme_font_size_override("font_size", 46); e.context_menu_enabled = false; _box.add_child(e)
	e.text_changed.connect(func(v): opts[key] = v); e.focus_exited.connect(func(): ecrire(OPTS, opts))
	e.text_submitted.connect(func(_v): e.release_focus(); ecrire(OPTS, opts); if id != "": action.emit(id))
	return e

## skier à plusieurs : inviter donne un code, qu'un ami tape chez lui
func _page_amis() -> Button:
	var b: Button; label("Avec des amis", 92, Color.WHITE, bold); _gap(26)
	match reseau.etat:
		"seul":
			_saisie("Ton pseudo", "nom", "Skieur", 16); _gap(18)
			b = button("Inviter des amis", "inviter"); _gap(30)
			_saisie("Ou le code donné par un ami", "code", "ABC-DEF" if Relais.adresse() != "" else "ABCD-EFGH", 12, "rejoindre"); button("Rejoindre", "rejoindre")
		"ouvre": label("Un instant…", 36)
		"rejoint": label("Connexion…", 36)
		"invite":
			label("Donne ce code à tes amis :" if reseau.code != "" else "Code pour un ami sur le même wifi :", 36); label(reseau.code if reseau.code != "" else reseau.code_maison, 120, Color.WHITE, bold)
			b = button("Copier le code", "code"); b.pressed.connect(func(): b.text = "Copié")
			label("Il marche partout, chacun chez soi, tant que ta partie reste ouverte." if reseau.relaye() else ("Sur le même wifi, c'est plutôt " + reseau.code_maison + ". Le code contient ton adresse Internet : seulement à des amis.") if reseau.code != "" else "", 28, PALE)
	if reseau.souci != "": label(reseau.souci, 32)
	if reseau.etat in ["invite", "ami"]:
		_gap(18); label("Avec toi" if reseau.ensemble() else "Personne n'est encore là.", 36)
		for a: Reseau.Ami in reseau.amis.values(): var c := button("Retrouver " + a.nom, ""); var id := a.id; c.pressed.connect(func(): close(); chez.emit(id)); if b == null: b = c
		if reseau.ensemble(): var v := button("Je ne vois pas mon ami", "invisible"); v.pressed.connect(func(): v.text = "Refait, et état copié : colle-le à Claude")
	if reseau.ensemble(): button("Regarder tes amis skier", "regarder")
	_gap(8)
	if reseau.actif(): button("Quitter la partie à plusieurs", "separer")
	var r := button("Retour", "back"); return b if b != null else r

## une ligne des réglages qui montre le pseudo, et ouvre la page pour le changer
func _pseudo() -> void:
	var b := Button.new(); b.text = "Pseudo"; b.alignment = HORIZONTAL_ALIGNMENT_LEFT; b.custom_minimum_size = Vector2(0, 55); b.size_flags_horizontal = Control.SIZE_FILL; b.add_theme_font_size_override("font_size", 38); _box.add_child(b); b.pressed.connect(func(): action.emit("pseudo"))
	b.mouse_entered.connect(b.grab_focus); b.focus_entered.connect(func(): b.add_theme_font_override("font", bold)); b.focus_exited.connect(func(): b.remove_theme_font_override("font"))
	b.draw.connect(func():
		var v := Reseau.propre(str(opts.get("nom", ""))); var on := b.has_focus(); var f: Font = bold if on else theme.default_font; var x := b.size.x - 44.0 - f.get_string_size(v, HORIZONTAL_ALIGNMENT_LEFT, -1, 38).x; var y := b.size.y * 0.5 + 11.5
		b.draw_string_outline(f, Vector2(x, y), v, HORIZONTAL_ALIGNMENT_LEFT, -1, 38, 7, OMBRE); b.draw_string(f, Vector2(x, y), v, HORIZONTAL_ALIGNMENT_LEFT, -1, 38, Color.WHITE if on else Color(1, 1, 1, 0.86))
		if on: _fleche(b, Vector2(b.size.x - 18.0, b.size.y * 0.5 - 1.0), 1.0, 12.0))
## un pseudo de montagne, tant qu'on n'a pas choisi le sien : deux amis ne s'appellent plus tous les deux « Skieur »
static func au_hasard() -> String: return "%s %d" % [["Flocon", "Chamois", "Bouquetin", "Marmotte", "Mélèze", "Edelweiss", "Avalanche", "Poudreuse", "Lagopède", "Névé", "Cristal", "Piolet"].pick_random(), randi_range(2, 99)]

## tenues et masques gagnés : étoiles, collection ou rang
func wear_ok(i: int) -> bool: var w: Array = Monde.WEAR[i]; return Monde.FREE_WEAR or stars >= int(w[1]) and (w.size() < 3 or (figures != null and figures.rank() >= int(w[2])))

## rang, points et barre jusqu'au suivant
func _rank() -> void:
	if figures == null: return
	var i := figures.rank(); var last := i == Figures.RANKS.size() - 1; var b: int = 0 if last else Figures.RANKS[i + 1][1]
	label("%s   %s points" % [Figures.RANKS[i][0], Figures.spaced(figures.points)], 40, Color.WHITE)
	label("Dernier rang atteint" if last else "%s à %s points" % [Figures.RANKS[i + 1][0], Figures.spaced(b)] + (" : " + Figures.prize(i + 1) if Figures.prize(i + 1) != "" else ""), 28, PALE)

## les figures (ou les exploits) d'une famille : à gauche une pastille pleine si c'est fait, à droite le meilleur score et le nombre de fois ; les lignes se serrent quand il y en a beaucoup
var _sheet: Control
func _liste() -> Array: return Figures.EXPLOITS if _ex else Figures.LIST
func _draw_figures() -> void:
	var l := _liste().filter(func(e): return e[1] == _fam); var f := theme.default_font; var w := minf(_sheet.size.x - 114.0, 1000.0); var h := minf(84.0, (_sheet.size.y - 210.0) / l.size()); var y := 150.0; var a := h * 0.46; var b := h * 0.86; var t1 := mini(34, int(h * 0.44)); var t2 := mini(25, int(h * 0.35))
	for e in l:
		var ok: bool = figures.done.has(e[0]); var c := Vector2(14, y + a - t1 * 0.36)
		if ok: _sheet.draw_polyline(PackedVector2Array([c + Vector2(-11, 0), c + Vector2(-3, 9), c + Vector2(12, -9)]), Color.WHITE, 5.0, true)
		_sheet.draw_string(bold if ok else f, Vector2(52, y + a), e[3], HORIZONTAL_ALIGNMENT_LEFT, -1, t1, Color.WHITE if ok else PALE)
		_sheet.draw_string(f, Vector2(52, y + b), "%s : %s" % [Figures.LEVELS[e[2]], e[4]], HORIZONTAL_ALIGNMENT_LEFT, w - 60.0, t2, Color(1, 1, 1, 0.62))
		if ok:
			var d: Array = figures.done[e[0]]; var t := ("%s points" % Figures.spaced(d[1]) if d[1] > 0 else "") + ("   %d fois" % d[0])
			_sheet.draw_string(f, Vector2(w - 420.0, y + a), t, HORIZONTAL_ALIGNMENT_RIGHT, 420.0, t2, Color.WHITE)
		y += h

func _gap(h: int) -> void:
	var c := Control.new(); c.custom_minimum_size.y = h; _box.add_child(c)

## un réglage : son nom à gauche, sa valeur à droite. Dessus : deux flèches autour de la valeur ; ← et → (ou un clic sur une flèche) la changent, Entrée passe à la suivante
var _sens := 1
func _detail(key: String) -> Array: return Aisance.DETAILS.filter(func(d): return "d_" + d[0] == key)[0]
## version installée par Powder.exe (écrite par tools/publier.sh) ; rien quand on joue depuis Godot
func _version() -> void:
	var v := str(ProjectSettings.get_setting("application/config/version", "")); if v == "": return
	if Nouveau.version != "": v += "  ·  %s disponible, relance Powder" % Nouveau.version
	var l := label("Version " + v, 27, Color(1, 1, 1, 0.9)); l.add_theme_constant_override("outline_size", 0); l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT; _ver = l
var _ver: Label
## apprise pendant que le menu est ouvert : seul le texte change, le choix en cours reste où il est
func nouvelle() -> void: if is_instance_valid(_ver) and not _ver.is_queued_for_deletion(): _ver.text = "Version %s  ·  %s disponible, relance Powder" % [ProjectSettings.get_setting("application/config/version", ""), Nouveau.version]
func _niveau(key: String) -> int: return Aisance.details(clampi(int(opts.quality) + 1, 0, 3), opts)[key.substr(2)]
func modifiee() -> bool: return Aisance.DETAILS.any(func(d): return opts.has("d_" + d[0]))
func _cycle(t: String, names: Array, key: String) -> Button:
	var b := Button.new(); b.text = t; b.alignment = HORIZONTAL_ALIGNMENT_LEFT; b.custom_minimum_size = Vector2(0, 55); b.size_flags_horizontal = Control.SIZE_FILL; b.add_theme_font_size_override("font_size", 38); _box.add_child(b)
	b.mouse_entered.connect(b.grab_focus); b.focus_entered.connect(func(): b.add_theme_font_override("font", bold)); b.focus_exited.connect(func(): b.remove_theme_font_override("font"))
	var idx := func() -> int:
		if key.begins_with("d_"): var p := _detail(key); return maxi(0, p[3].rfind(p[3].filter(func(v): return v <= maxi(_niveau(key), p[3][0]))[-1]))
		match key:
			"fps": return int(opts.fps)
			"shake": return int(opts.shake)
			"slow": return clampi(int(opts.get("slow", 1)), 0, 1)
			"traces": return clampi(int(opts.get("traces", 1)), 0, 1)
			"perce": return clampi(int(opts.get("perce", 1)), 0, 1)
			"skis": return clampi(int(opts.get("skis", 0)), 0, Skis.LISTE.size() - 1)
			"casque": return clampi(int(opts.get("casque", 0)), 0, Casques.LISTE.size() - 1)
			"voie": return clampi(int(opts.get("voie", Voie.DEPART)), 0, Voie.GENRES.size() - 1)
			"bag": return clampi(int(opts.get("bag", 1)), 0, 1)
			"lens": return clampi(int(opts.get("lens", 0)), 0, SkierBody.LENS.size() - 1)
			"cam": return clampi(int(opts.get("cam", 0)), 0, 2)
			"souris": return clampi(int(opts.get("souris", 0)), 0, 3)
			"mood": return Mood.ORDRE.find(int(opts.mood))
			"fsr": return clampi(int(opts.get("fsr", 0)), 0, 3)
			"tenir": return clampi(int(opts.get("tenir", 1)), 0, 1)
			"montre": return clampi(int(opts.get("montre", 1)), 0, 1)
			"jour": return clampi(int(opts.get("jour", 1)), 0, 1)
			"wear": return clampi(int(opts.get("wear", 0)), 0, Monde.WEAR.size() - 1)
			"trees": return clampi(int(opts.trees), 0, Forest.ESSENCES.size() - 1)
			"volume": return roundi(opts.volume * 5.0)
			"sens": return [0.75, 1.0, 1.3].find(snappedf(opts.sens, 0.01)) if [0.75, 1.0, 1.3].has(snappedf(opts.sens, 0.01)) else 1
			"cap": return maxi(0, Aisance.CAPS.find(int(opts.get("cap", 0))))
		return clampi(int(opts.quality) + 1, 0, 4)
	var valeur := func() -> String: return str(names[idx.call()]) + (" modifiée" if key == "quality" and modifiee() else "")
	var large := 0.0; for v in names: large = maxf(large, bold.get_string_size(str(v) + (" modifiée" if key == "quality" else ""), HORIZONTAL_ALIGNMENT_LEFT, -1, 38).x)      # place de la plus longue valeur : les flèches ne bougent pas quand elle change
	var gauche := func() -> float: return b.size.x - large - 96.0 if DESSIN > 0 else b.size.x - bold.get_string_size(valeur.call(), HORIZONTAL_ALIGNMENT_LEFT, -1, 38).x - 86.0      # où commence la valeur, flèche comprise
	b.draw.connect(func():
		if DESSIN > 0: _valeur(b, names, idx.call(), valeur.call(), large); return
		var v: String = valeur.call(); var on := b.has_focus(); var f: Font = bold if on else theme.default_font; var x := b.size.x - 44.0 - f.get_string_size(v, HORIZONTAL_ALIGNMENT_LEFT, -1, 38).x; var y := b.size.y * 0.5 + 11.5
		b.draw_string_outline(f, Vector2(x, y), v, HORIZONTAL_ALIGNMENT_LEFT, -1, 38, 7, OMBRE); b.draw_string(f, Vector2(x, y), v, HORIZONTAL_ALIGNMENT_LEFT, -1, 38, Color.WHITE if on else Color(1, 1, 1, 0.86))
		if on: _fleche(b, Vector2(x - 26.0, b.size.y * 0.5 - 1.0), -1.0, 12.0); _fleche(b, Vector2(b.size.x - 18.0, b.size.y * 0.5 - 1.0), 1.0, 12.0))
	b.gui_input.connect(func(e: InputEvent):
		if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT and e.pressed: _sens = -1 if e.position.x > gauche.call() and e.position.x < gauche.call() + (40.0 if DESSIN == 0 else 48.0 + large * 0.5) else 1
		for d in [["ui_left", -1], ["ui_right", 1]]: if e.is_action_pressed(d[0], true): _sens = d[1]; b.pressed.emit(); b.accept_event())
	b.pressed.connect(func():
		var i: int = posmod(idx.call() + _sens, names.size()); _sens = 1
		if key.begins_with("d_"):      # choisir la même chose que la qualité générale, c'est la suivre de nouveau
			var p := _detail(key); var n: int = p[3][i]; opts.erase(key); if p[3].filter(func(v): return v <= maxi(_niveau(key), p[3][0]))[-1] != n: opts[key] = n
		else: match key:
			"fps": opts.fps = i == 1
			"shake": opts.shake = i == 1
			"slow": opts.slow = i
			"perce": opts.perce = i
			"traces": opts.traces = i
			"skis": opts.skis = i
			"casque": opts.casque = i
			"voie": opts.voie = i
			"bag": opts.bag = i
			"lens": opts.lens = i
			"cam": opts.cam = i
			"souris": opts.souris = i
			"mood": opts.mood = Mood.ORDRE[i]
			"fsr": opts.fsr = i
			"tenir": opts.tenir = i
			"montre": opts.montre = i
			"jour": opts.jour = i
			"trees": opts.trees = i
			"wear": opts.wear = i
			"volume": opts.volume = i / 5.0
			"sens": opts.sens = [0.75, 1.0, 1.3][i]
			"cap": opts.cap = Aisance.CAPS[i]
			_:
				opts.quality = i - 1
				for d in Aisance.DETAILS: opts.erase("d_" + d[0])
		for x in boutons(): x.queue_redraw()
		ecrire(OPTS, opts)
		if _lourd(key): _attend(b)
		else: applique(); action.emit("apply"))
	return b

## Réglages qui font recharger la montagne : on passe d'une valeur à l'autre sans attendre, et le chargement se fait une seule fois, quand on s'arrête sur une valeur ou qu'on quitte la page.
const PAUSE := 0.8
var _att := 0.0                        # secondes avant d'appliquer ; 0 : rien en attente
var _att_b: Button
static func _lourd(key: String) -> bool: return key in ["quality", "trees", "fsr"] or key.begins_with("d_")
func _attend(b: Button) -> void: _att = PAUSE; _att_b = b; set_process(true)
## applique tout de suite ce qui attend
func applique() -> void:
	if _att <= 0.0: return
	_att = 0.0; if is_instance_valid(_att_b): _att_b.queue_redraw()
	action.emit("apply")
func _process(dt: float) -> void:
	if _att <= 0.0: set_process(false); return
	_att = maxf(0.001, _att - minf(dt, 0.1))
	if _att <= 0.001: applique()

## la valeur d'un réglage, au milieu d'une place fixe, entre deux flèches qui ne bougent pas. DESSIN : 0, celui d'avant ; 1, chevrons ; 2, chevrons et position dans la liste ; 3, valeurs voisines
static var DESSIN := 2
func _valeur(b: Button, names: Array, i: int, v: String, large: float) -> void:
	var on := b.has_focus(); var f: Font = bold if on else theme.default_font; var x0 := b.size.x - large - 80.0; var x1 := b.size.x - 16.0; var c := (x0 + x1) * 0.5; var y := b.size.y * 0.5 + 11.5; var haut := -5.0 if DESSIN == 2 and on else 0.0
	var p := Vector2(c - f.get_string_size(v, HORIZONTAL_ALIGNMENT_LEFT, -1, 38).x * 0.5, y + haut)
	b.draw_string_outline(f, p, v, HORIZONTAL_ALIGNMENT_LEFT, -1, 38, 7, OMBRE); b.draw_string(f, p, v, HORIZONTAL_ALIGNMENT_LEFT, -1, 38, Color.WHITE if on else Color(1, 1, 1, 0.86))
	for s in [-1.0, 1.0]: _chevron(b, Vector2(x0 if s < 0.0 else x1, b.size.y * 0.5 - 1.0 + haut), s, on)
	if not on: return
	if DESSIN == 2:
		var n := names.size(); var pas := minf(22.0, (large + 40.0) / n); var g := c - pas * n * 0.5
		for k in n: b.draw_rect(Rect2(g + k * pas + 2.0, b.size.y - 8.0, pas - 4.0, 5.0 if k == i else 3.0), Color.WHITE if k == i else Color(1, 1, 1, 0.42))
	if DESSIN == 3:
		var a := str(names[posmod(i + 1, names.size())]); b.draw_string_outline(theme.default_font, Vector2(x1 + 24.0, y), a, HORIZONTAL_ALIGNMENT_LEFT, -1, 28, 6, OMBRE); b.draw_string(theme.default_font, Vector2(x1 + 24.0, y), a, HORIZONTAL_ALIGNMENT_LEFT, -1, 28, PALE)
		a = str(names[posmod(i - 1, names.size())]); var w := theme.default_font.get_string_size(a, HORIZONTAL_ALIGNMENT_LEFT, -1, 28).x; b.draw_string_outline(theme.default_font, Vector2(x0 - 24.0 - w, y), a, HORIZONTAL_ALIGNMENT_LEFT, -1, 28, 6, OMBRE); b.draw_string(theme.default_font, Vector2(x0 - 24.0 - w, y), a, HORIZONTAL_ALIGNMENT_LEFT, -1, 28, PALE)
## trait en pointe, tourné vers la droite (1) ou la gauche (-1) ; pâle quand la ligne n'est pas choisie : on voit d'avance ce qui se règle
func _chevron(c: CanvasItem, p: Vector2, sens: float, on: bool) -> void:
	var r := 13.0 if on else 9.0; var t := PackedVector2Array([p + Vector2(-r * 0.35 * sens, -r), p + Vector2(r * 0.5 * sens, 0), p + Vector2(-r * 0.35 * sens, r)])
	c.draw_polyline(t, OMBRE, 10.0 if on else 6.0, true); c.draw_polyline(t, Color.WHITE if on else Color(1, 1, 1, 0.5), 5.5 if on else 3.0, true)

## sauvegardes (réglages, records, lieux, points) : un fichier absent, vide ou coupé rend {} ; s'il manque ou ne se lit plus, on reprend la copie en cours d'écriture
static func lire(path: String) -> Dictionary:
	for p in [path, path + ".tmp"]:
		if not FileAccess.file_exists(p): continue
		var j := JSON.new()
		if j.parse(FileAccess.get_file_as_string(p)) == OK and j.data is Dictionary: return j.data
	return {}
## écrite à côté, puis mise en place d'un coup : une coupure pendant l'écriture ne vide rien
static func ecrire(path: String, d: Dictionary) -> void:
	var f := FileAccess.open(path + ".tmp", FileAccess.WRITE)
	if f == null: return
	var ok := f.store_string(JSON.stringify(d)); f.close()
	if ok: DirAccess.rename_absolute(path + ".tmp", path)
static func nombre(v, sinon := 0.0) -> float: return float(v) if (v is float or v is int) and is_finite(v) else sinon

static func fmt(t: float) -> String:
	var c := roundi(t * 100.0)
	return "%d:%02d.%02d" % [c / 6000, (c / 100) % 60, c % 100]
