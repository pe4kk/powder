## Menus (accueil, pause, réglages, résultat du slalom) et thème commun de l'interface. Clavier, souris et manette.
class_name GameMenu
extends Control

signal action(id: String)
signal chez(id: int)                    # se retrouver à côté d'un ami
const ACCENT := Color(1.0, 0.48, 0.12)
const INK := Color(0.045, 0.085, 0.14)
var opts := {"quality": 2, "fps": false, "volume": 0.8, "sens": 1.0, "shake": true, "mood": 1, "trees": 0, "trees_v": 0, "cam": 0, "slow": 1, "bag": 1, "lens": 0}
var page := ""
var result := ""
var bold: Font
var _box: VBoxContainer
var _shade: TextureRect
var stars := 0                          # étoiles déjà ramassées (tenues)
var reseau: Reseau
var carnet: Callable                    # () -> [[secteur, lieux, étoiles], …]
var figures: Figures                    # la collection, les points et le rang
var _fam := 0                           # famille affichée
var _ex := false                        # page des exploits, et non des figures
var _from := "home"
const OPTS := "user://options.json"

func _init(font: Font, font_bold: Font) -> void:
	bold = font_bold
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var th := Theme.new(); th.default_font = font; th.default_font_size = 28
	for st in [["normal", Color(1, 1, 1, 0.10)], ["hover", Color(1, 1, 1, 0.22)], ["focus", Color(0, 0, 0, 0)], ["pressed", ACCENT]]:
		var sb := StyleBoxFlat.new(); sb.bg_color = st[1]; sb.set_corner_radius_all(6); sb.content_margin_left = 24; sb.content_margin_right = 24; sb.content_margin_top = 11; sb.content_margin_bottom = 11
		if st[0] == "focus": sb.set_border_width_all(3); sb.border_color = ACCENT; sb.draw_center = false
		th.set_stylebox(st[0], "Button", sb)
	th.set_color("font_color", "Button", Color.WHITE); th.set_color("font_hover_color", "Button", Color.WHITE); th.set_color("font_focus_color", "Button", Color.WHITE)
	theme = th
	_shade = TextureRect.new(); _shade.set_anchors_preset(Control.PRESET_FULL_RECT); _shade.anchor_right = 0.55; _shade.stretch_mode = TextureRect.STRETCH_SCALE; _shade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	var g := Gradient.new(); g.offsets = PackedFloat32Array([0.0, 0.45, 1.0]); g.colors = PackedColorArray([Color(INK, 0.90), Color(INK, 0.74), Color(INK, 0.0)])
	var gt := GradientTexture2D.new(); gt.gradient = g; gt.width = 256; gt.height = 4; _shade.texture = gt; add_child(_shade)
	_box = VBoxContainer.new(); _box.set_anchors_preset(Control.PRESET_LEFT_WIDE); _box.offset_left = 90; _box.offset_right = 610; _box.alignment = BoxContainer.ALIGNMENT_CENTER
	_box.add_theme_constant_override("separation", 14); add_child(_box)
	# qualité : -1 très légère, 0 légère, 1 moyenne, 2 haute (les réglages déjà enregistrés gardent leur sens)
	var weak := RenderingServer.get_current_rendering_method() in ["mobile", "gl_compatibility"]; var chip := RenderingServer.get_video_adapter_type()      # version PC léger (tools/exporter.sh), ou puce intégrée au processeur
	if weak or chip == RenderingDevice.DEVICE_TYPE_INTEGRATED_GPU or (chip == RenderingDevice.DEVICE_TYPE_CPU and OS.get_cmdline_user_args().is_empty()): opts.quality = -1
	var j := lire(OPTS)
	for c in j: if typeof(j[c]) in [TYPE_BOOL, TYPE_INT, TYPE_FLOAT] and is_finite(float(j[c])): opts[c] = j[c]
	opts.mood = clampi(int(opts.mood), 0, Mood.NAMES.size() - 1); opts.volume = clampf(float(opts.volume), 0.0, 1.0); opts.sens = clampf(float(opts.sens), 0.5, 2.0)      # un fichier abîmé ne doit pas empêcher de jouer
	if not Aisance.CAPS.has(int(opts.get("cap", 0))): opts.cap = 0
	if int(opts.get("quality_v", 0)) < 1:      # la version PC léger d'avant enregistrait « Légère », sa plus basse qualité
		opts.quality_v = 1
		if weak and int(opts.quality) == 0: opts.quality = -1
	if int(opts.trees_v) < 1: opts.trees_v = 1; opts.trees = 0      # les arbres variés remplacent une fois l'ancien choix
	visible = false

func label(t: String, size: int, col := Color.WHITE, f: Font = null) -> Label:
	var l := Label.new(); l.text = t; l.add_theme_font_size_override("font_size", size); l.add_theme_color_override("font_color", col)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	if f: l.add_theme_font_override("font", f)
	_box.add_child(l); return l

func button(t: String, id: String) -> Button:
	var b := Button.new(); b.text = t; b.alignment = HORIZONTAL_ALIGNMENT_LEFT; b.custom_minimum_size = Vector2(520, 0)
	b.pressed.connect(func():
		action.emit(id)); _box.add_child(b); return b

func close() -> void:
	visible = false; page = ""

func open(p: String, data := {}) -> void:
	page = p; visible = true;
	for c in _box.get_children(): _box.remove_child(c); c.queue_free()
	var first: Button
	_box.add_theme_constant_override("separation", 14); _shade.anchor_right = 0.95 if p in ["figures", "exploits"] else 0.55
	if is_instance_valid(_sheet): _sheet.queue_free()
	match p:
		"home":
			_from = p
			_crest(); var tl := label("POWDER", 176, Color.WHITE, bold); tl.autowrap_mode = TextServer.AUTOWRAP_OFF; tl.add_theme_constant_override("line_spacing", -40); label("Les Arcs · " + ["plein soleil", "fin d'après-midi", "dernière descente", "au-dessus des nuages"][int(opts.mood)], 34, Color(1, 1, 1, 0.8))
			_gap(26)
			first = button("Descente libre · Arc 1600", "arc1600"); button("Aiguille Rouge · 3 226 m, la grande descente", "aiguille"); button("Slalom chronométré · Cachette", "slalom"); button("Choisir mon départ sur le plan", "map"); button("Skier à plusieurs", "amis"); button("Carnet de découvertes", "carnet"); button("Réglages", "options"); button("Quitter", "quit")
			if data.get("best", 0.0) > 0.0: _gap(10); label("Record du slalom : " + fmt(data.best), 26, ACCENT)
		"pause":
			_from = p
			label("Pause", 76, Color.WHITE, bold); _gap(4)
			_rank()
			if data.has("feats"): label(data.feats, 23, ACCENT); _gap(4)
			first = button("Reprendre", "resume")
			button("Refaire le slalom" if data.get("slalom", false) else "Recommencer · " + str(data.get("start", "")), "restart")
			button("Descente libre" if data.get("slalom", false) else "Slalom chronométré · Cachette", "free" if data.get("slalom", false) else "slalom")
			button("Changer de départ (plan)", "map"); button("Skier à plusieurs", "amis"); button("Carnet de découvertes", "carnet"); button("Réglages", "options"); button("Écran d'accueil", "home")
			_gap(12); label("←→ tourner   ↑ schuss   ↓ freiner   Espace saut\nC caméra   clic droit : regarder   molette : zoom\nEn l'air :  ←→ rotation   ↓ backflip   ↑ frontflip   Espace grab\nR recommencer d'en haut   T revenir sur la piste\nM plan   N son   F11 fenêtre", 23, Color(1, 1, 1, 0.72))
		"carnet":
			label("Carnet", 76, Color.WHITE, bold); _gap(6)
			var g := GridContainer.new(); g.columns = 3; g.add_theme_constant_override("h_separation", 46); g.add_theme_constant_override("v_separation", 7); _box.add_child(g)
			for r in [["", "Lieux", "Étoiles"]] + (carnet.call() if carnet.is_valid() else []):
				for i in 3:
					var l := Label.new(); g.add_child(l); var full: bool = i > 0 and r[i] is Vector2i and r[i].x == r[i].y
					l.text = "%d / %d" % [r[i].x, r[i].y] if r[i] is Vector2i else str(r[i]); l.add_theme_font_size_override("font_size", 29 if str(r[0]) != "" else 24)
					l.add_theme_color_override("font_color", ACCENT if full else Color(1, 1, 1, 0.55) if str(r[0]) == "" else Color.WHITE)
					if str(r[0]) == "Tout le domaine": l.add_theme_font_override("font", bold)
					if i > 0: l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			_gap(8); label("Le point d'or de la petite carte montre le lieu inconnu le plus proche." + ("" if Monde.FREE_WEAR else " Les étoiles débloquent des tenues (Réglages).") + "", 23, Color(1, 1, 1, 0.72)); _gap(8)
			var fc := figures.count() if figures else Vector2i.ZERO; first = button("Collection de figures :  %d / %d" % [fc.x, fc.y], "figures"); fc = figures.count(-1, Figures.EXPLOITS) if figures else Vector2i.ZERO; button("Exploits :  %d / %d" % [fc.x, fc.y], "exploits"); button("Retour", "back")
		"figures", "exploits":
			_ex = p == "exploits"; var fams := Figures.EXPLOIT_FAMILIES if _ex else Figures.FAMILIES; _fam = mini(_fam, fams.size() - 1)
			_box.add_theme_constant_override("separation", 10); var all := figures.count(-1, _liste()); label("%s  %d / %d" % ["Exploits" if _ex else "Figures", all.x, all.y], 76, Color.WHITE, bold); _rank(); _gap(8)
			_sheet = Control.new(); _sheet.set_anchors_preset(Control.PRESET_FULL_RECT); _sheet.offset_left = 690; _sheet.mouse_filter = Control.MOUSE_FILTER_IGNORE; _sheet.draw.connect(_draw_figures); add_child(_sheet)
			for i in fams.size():
				var c := figures.count(i, _liste()); var b := button("%s :  %d / %d" % [fams[i], c.x, c.y], "")
				b.focus_entered.connect(func(): _fam = i; _sheet.queue_redraw()); b.mouse_entered.connect(b.grab_focus)
				if c.x == c.y: b.add_theme_color_override("font_color", Color(1.0, 0.80, 0.35))
				if i == _fam: first = b
			_gap(8); button("Retour", "back")
		"options":
			_box.add_theme_constant_override("separation", 6); label("Réglages", 76, Color.WHITE, bold); _gap(8)
			first = _cycle("Lumière", Mood.NAMES, "mood"); _cycle("Sapins", ["Variés (détaillés)", "Épicéas", "Enneigés", "Cônes nets", "Élancés", "Étoilés (anciens)"], "trees"); _cycle("Qualité", Aisance.NAMES, "quality"); _cycle("Images par seconde", ["Masquées", "Affichées"], "fps"); _cycle("Limite d'images par seconde", Aisance.CAPS.map(func(c): return "Écran" if c == 0 else "Sans limite" if c < 0 else str(c)), "cap"); _cycle("Volume", ["0 %", "20 %", "40 %", "60 %", "80 %", "100 %"], "volume"); _cycle("Sensibilité des virages", ["Douce", "Normale", "Vive"], "sens")
			_cycle("Tenue", range(Monde.WEAR.size()).map(func(i): return Monde.WEAR[i][0] if wear_ok(i) else "%s (%s)" % [Monde.WEAR[i][0], "%d étoiles" % Monde.WEAR[i][1] if Monde.WEAR[i][1] > 0 else "rang " + str(Figures.RANKS[Monde.WEAR[i][2]][0])]), "wear"); _cycle("Skis", Skis.LISTE.map(func(l): return l[0]), "skis"); _cycle("Sac à dos", ["Non", "Oui"], "bag"); _cycle("Masque", range(SkierBody.LENS.size()).map(func(i): return SkierBody.LENS[i][0] if lens_ok(i) else "%s (%s)" % [SkierBody.LENS[i][0], "%d figures et exploits" % SkierBody.LENS[i][3] if SkierBody.LENS[i][3] > 0 else "rang " + str(Figures.RANKS[SkierBody.LENS[i][4]][0])]), "lens"); _cycle("Caméra", ["Proche du skieur", "Un peu plus loin", "Loin"], "cam"); _cycle("Secousses de caméra", ["Non", "Oui"], "shake"); _cycle("Ralenti au snowpark", ["Non", "Oui"], "slow")
			button("Tester la fluidité (40 s)", "bench"); _gap(12); button("Retour", "back")
		"amis": first = _page_amis()
		"bench":
			result = data.get("text", ""); label("Fluidité", 76, Color.WHITE, bold); label(result, 23, Color(1, 1, 1, 0.9)); _gap(8)
			first = button("Copier le résultat", "copy"); first.pressed.connect(func(): first.text = "Copié"); button("Refaire le test", "bench"); button("Retour", "back")
	if first: (func(): if is_instance_valid(first) and first.is_inside_tree(): first.grab_focus()).call_deferred()

func ecrit() -> bool: return visible and is_inside_tree() and get_viewport().gui_get_focus_owner() is LineEdit

func _saisie(t: String, key: String, vide: String, n: int, id := "") -> LineEdit:
	label(t, 23, Color(1, 1, 1, 0.72)); var e := LineEdit.new(); e.text = str(opts.get(key, "")); e.placeholder_text = vide; e.max_length = n; e.custom_minimum_size = Vector2(520, 58); e.context_menu_enabled = false; _box.add_child(e)
	e.text_changed.connect(func(v): opts[key] = v); e.focus_exited.connect(func(): ecrire(OPTS, opts))
	e.text_submitted.connect(func(_v): e.release_focus(); ecrire(OPTS, opts); if id != "": action.emit(id))
	return e

## skier à plusieurs : inviter donne un code de huit signes, qu'un ami tape chez lui
func _page_amis() -> Button:
	var b: Button; label("Skier à plusieurs", 76, Color.WHITE, bold); _gap(4)
	match reseau.etat:
		"seul":
			_saisie("Ton nom, vu par les autres", "nom", "Skieur", 16); _gap(6)
			b = button("Inviter des amis", "inviter"); _gap(10)
			_saisie("Ou le code donné par un ami", "code", "ABCD-EFGH", 12, "rejoindre"); button("Rejoindre", "rejoindre")
		"ouvre": label("Ouverture du passage dans ta box, quelques secondes…", 28)
		"rejoint": label("Connexion…", 28)
		"invite":
			label("Donne ce code à tes amis :" if reseau.code != "" else "Code pour un ami sur le même wifi :", 28); label(reseau.code if reseau.code != "" else reseau.code_maison, 92, ACCENT, bold)
			b = button("Copier le code", "code"); b.pressed.connect(func(): b.text = "Copié")
			label(("Sur le même wifi, c'est plutôt " + reseau.code_maison + ". Le code contient ton adresse Internet : seulement à des amis.") if reseau.code != "" else "", 21, Color(1, 1, 1, 0.65))
	if reseau.souci != "": label(reseau.souci, 26, Color(1.0, 0.80, 0.35))
	if reseau.etat in ["invite", "ami"]:
		_gap(6); label("Avec toi" if reseau.ensemble() else "Personne n'est encore là.", 28)
		for a: Reseau.Ami in reseau.amis.values(): var c := button("Retrouver " + a.nom, ""); var id := a.id; c.pressed.connect(func(): close(); chez.emit(id)); if b == null: b = c
	_gap(8)
	if reseau.actif(): button("Quitter la partie à plusieurs", "separer")
	var r := button("Retour", "back"); return b if b != null else r

## tenues et masques gagnés : étoiles, collection ou rang
func wear_ok(i: int) -> bool: var w: Array = Monde.WEAR[i]; return Monde.FREE_WEAR or stars >= int(w[1]) and (w.size() < 3 or (figures != null and figures.rank() >= int(w[2])))
func lens_ok(i: int) -> bool: var l: Array = SkierBody.LENS[i]; return l.size() < 5 or (figures != null and figures.total() >= int(l[3]) and figures.rank() >= int(l[4]))

## rang, points et barre jusqu'au suivant
func _rank() -> void:
	if figures == null: return
	var i := figures.rank(); var last := i == Figures.RANKS.size() - 1; var a: int = Figures.RANKS[i][1]; var b: int = a if last else Figures.RANKS[i + 1][1]
	var c := Control.new(); c.custom_minimum_size = Vector2(520, 76); _box.add_child(c)
	c.draw.connect(func():
		c.draw_string(bold, Vector2(0, 28), Figures.RANKS[i][0], HORIZONTAL_ALIGNMENT_LEFT, -1, 32, Color.WHITE); c.draw_string(theme.default_font, Vector2(220, 28), Figures.spaced(figures.points) + " points", HORIZONTAL_ALIGNMENT_RIGHT, 300, 26, Color(1, 1, 1, 0.85))
		c.draw_rect(Rect2(0, 39, 520, 6), Color(1, 1, 1, 0.18)); c.draw_rect(Rect2(0, 39, 520.0 * (1.0 if last else float(figures.points - a) / (b - a)), 6), ACCENT)
		c.draw_string(theme.default_font, Vector2(0, 70), "Dernier rang atteint" if last else "%s à %s points" % [Figures.RANKS[i + 1][0], Figures.spaced(b)] + (" : " + Figures.prize(i + 1) if Figures.prize(i + 1) != "" else ""), HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color(1, 1, 1, 0.72)))

## les figures (ou les exploits) d'une famille : à gauche une pastille pleine si c'est fait, à droite le meilleur score et le nombre de fois ; les lignes se serrent quand il y en a beaucoup
var _sheet: Control
const NIVEAUX := [Color(0.45, 0.88, 0.55), Color(0.50, 0.75, 1.0), Color(1.0, 0.52, 0.45), Color(0.80, 0.62, 1.0), Color(1.0, 0.80, 0.35)]
func _liste() -> Array: return Figures.EXPLOITS if _ex else Figures.LIST
func _draw_figures() -> void:
	var l := _liste().filter(func(e): return e[1] == _fam); var f := theme.default_font; var w := minf(_sheet.size.x - 60.0, 800.0); var h := minf(76.0, (_sheet.size.y - 130.0) / l.size()); var y := (_sheet.size.y - h * l.size()) / 2.0 + 26.0; var a := h * 0.43; var b := h * 0.79
	_sheet.draw_string(bold, Vector2(0, y - 22.0), (Figures.EXPLOIT_FAMILIES if _ex else Figures.FAMILIES)[_fam], HORIZONTAL_ALIGNMENT_LEFT, -1, 44, Color.WHITE)
	for e in l:
		var ok: bool = figures.done.has(e[0]); var c := Vector2(15, y + h * 0.5)
		_sheet.draw_line(Vector2(0, y), Vector2(w, y), Color(1, 1, 1, 0.14), 1.5)
		if ok: _sheet.draw_circle(c, 13.0, ACCENT, true, -1.0, true); _sheet.draw_polyline(PackedVector2Array([c + Vector2(-6, 0), c + Vector2(-1.5, 5), c + Vector2(6.5, -5)]), Color.WHITE, 3.0, true)
		else: _sheet.draw_arc(c, 12.0, 0, TAU, 32, Color(1, 1, 1, 0.45), 2.0, true)
		_sheet.draw_string(bold, Vector2(48, y + a), e[3], HORIZONTAL_ALIGNMENT_LEFT, -1, 28, Color.WHITE if ok else Color(1, 1, 1, 0.72))
		var lv: String = Figures.LEVELS[e[2]]; _sheet.draw_string(bold, Vector2(48, y + b), lv, HORIZONTAL_ALIGNMENT_LEFT, -1, 21, NIVEAUX[e[2]])
		_sheet.draw_string(f, Vector2(48 + bold.get_string_size(lv, HORIZONTAL_ALIGNMENT_LEFT, -1, 21).x + 14, y + b), e[4], HORIZONTAL_ALIGNMENT_LEFT, -1, 21, Color(1, 1, 1, 0.70))
		if ok:
			var d: Array = figures.done[e[0]]; var fois := "%d fois" % d[0] + ("   ·   " if d[1] > 0 else ""); var pts := Figures.spaced(d[1]) + " points" if d[1] > 0 else ""; var x := w - bold.get_string_size(pts, HORIZONTAL_ALIGNMENT_LEFT, -1, 26).x
			_sheet.draw_string(bold, Vector2(x, y + a), pts, HORIZONTAL_ALIGNMENT_LEFT, -1, 26, Color(1.0, 0.80, 0.35)); _sheet.draw_string(f, Vector2(x - f.get_string_size(fois, HORIZONTAL_ALIGNMENT_LEFT, -1, 21).x, y + a), fois, HORIZONTAL_ALIGNMENT_LEFT, -1, 21, Color(1, 1, 1, 0.70))
		y += h

## la crête des Arcs, au trait, au-dessus du titre
func _crest() -> void:
	var c := Control.new(); c.custom_minimum_size = Vector2(520, 84); _box.add_child(c)
	c.draw.connect(func():
		c.draw_polyline(PackedVector2Array([Vector2(4, 80), Vector2(70, 40), Vector2(104, 56), Vector2(176, 6), Vector2(214, 42), Vector2(244, 28), Vector2(330, 80)]), Color.WHITE, 7.0, true)
		c.draw_polyline(PackedVector2Array([Vector2(150, 80), Vector2(196, 58), Vector2(172, 44), Vector2(186, 24)]), ACCENT, 7.0, true))

func _gap(h: int) -> void:
	var c := Control.new(); c.custom_minimum_size.y = h; _box.add_child(c)

func _cycle(t: String, names: Array, key: String) -> Button:
	var b := Button.new(); b.alignment = HORIZONTAL_ALIGNMENT_LEFT; b.custom_minimum_size = Vector2(520, 0); _box.add_child(b)
	var idx := func() -> int:
		match key:
			"fps": return int(opts.fps)
			"shake": return int(opts.shake)
			"slow": return clampi(int(opts.get("slow", 1)), 0, 1)
			"skis": return clampi(int(opts.get("skis", 0)), 0, Skis.LISTE.size() - 1)
			"bag": return clampi(int(opts.get("bag", 1)), 0, 1)
			"lens": return clampi(int(opts.get("lens", 0)), 0, SkierBody.LENS.size() - 1)
			"cam": return clampi(int(opts.get("cam", 0)), 0, 2)
			"mood": return int(opts.mood)
			"wear": return clampi(int(opts.get("wear", 0)), 0, Monde.WEAR.size() - 1)
			"trees": return clampi(int(opts.trees), 0, 5)
			"volume": return roundi(opts.volume * 5.0)
			"sens": return [0.75, 1.0, 1.3].find(snappedf(opts.sens, 0.01)) if [0.75, 1.0, 1.3].has(snappedf(opts.sens, 0.01)) else 1
			"cap": return maxi(0, Aisance.CAPS.find(int(opts.get("cap", 0))))
		return clampi(int(opts.quality) + 1, 0, 3)
	var show := func(): b.text = "%s :  %s" % [t, names[idx.call()]]
	show.call()
	b.pressed.connect(func():
		var i: int = (idx.call() + 1) % names.size()
		match key:
			"fps": opts.fps = i == 1
			"shake": opts.shake = i == 1
			"slow": opts.slow = i
			"skis": opts.skis = i
			"bag": opts.bag = i
			"lens": opts.lens = i
			"cam": opts.cam = i
			"mood": opts.mood = i
			"trees": opts.trees = i
			"wear": opts.wear = i
			"volume": opts.volume = i / 5.0
			"sens": opts.sens = [0.75, 1.0, 1.3][i]
			"cap": opts.cap = Aisance.CAPS[i]
			_: opts.quality = i - 1
		show.call()
		ecrire(OPTS, opts)
		action.emit("apply"))
	return b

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
