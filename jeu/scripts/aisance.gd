## Aisance : ce qui s'adapte à la puissance du PC. Nombre de pixels calculés, résolution qui suit la fluidité, distance d'affichage du décor, limite d'images par seconde.
class_name Aisance
extends Node

const NAMES := ["Très légère", "Légère", "Moyenne", "Haute", "Ultra"]      # Ultra : Haute, plus _ultra dans main.gd
## choix détaillés : clef, nom, valeurs proposées, niveau (0 à 3) de chacune, ce que ça change. Sans choix, chacun suit la qualité générale.
const DETAILS := [
	["res", "Résolution", ["Automatique", "Basse", "Bonne", "Native"], [0, 1, 2, 3], "Automatique : la plus nette que ton PC tient sans saccader. Native : toujours celle de l'écran, plus belle mais plus lourde."],
	["bords", "Contours", ["Simples", "Lissés", "Très lissés"], [1, 2, 3], "Adoucit les bords en escalier."],
	["sol", "Neige détaillée", ["Non", "Oui"], [0, 1], "La belle neige : relief fin, creux bleutés et cristaux qui scintillent. Lourde pour un PC sans carte graphique."],
	["neige", "Pierre et façades", ["Simples", "Normales", "Détaillées", "Très belles"], [0, 1, 2, 3], "Le grain de la pierre, du bois et des façades, et la lumière."],
	["ombres", "Ombres", ["Très courtes", "Courtes", "Longues", "Très longues"], [0, 1, 2, 3], "Jusqu'où l'on voit les ombres, et leur finesse."],
	["sapins", "Sapins", ["Simples", "Légers", "Détaillés", "Très détaillés"], [0, 1, 2, 3], "Jusqu'où les sapins gardent toutes leurs branches."],
	["decor", "Décor au loin", ["Proche", "Moyen", "Lointain"], [0, 1, 3], "Jusqu'où l'on voit les maisons, les rochers et les remontées."],
	["effets", "Neige soulevée", ["Légère", "Moyenne", "Complète"], [0, 1, 3], "La neige projetée par les skis, les flocons et l'éclat du soleil."],
	["monde", "Autres skieurs", ["Rares", "Quelques-uns", "Tous"], [0, 1, 3], "Le nombre de skieurs sur les pistes."]]
## niveau de chaque détail : le choix du joueur, sinon la qualité générale q
static func details(q: int, opts: Dictionary) -> Dictionary:
	var o := {}
	for d in DETAILS: var v := int(opts.get("d_" + d[0], -1)); o[d[0]] = v if v >= 0 and v <= 3 else depart(d[0], q)
	return o
## Légère sur une puce intégrée : résolution « Automatique » d'office (« basse je ne supporte pas », 2026-12-31), voir _nettete
static func depart(clef: String, q: int) -> int: return 0 if clef == "res" and q == 1 and Arbres.un_passage() else q
## ce que le joueur a changé, en clair, pour le test de fluidité : « Résolution basse, Ombres courtes »
static func changes(q: int, d: Dictionary) -> String:
	var l := PackedStringArray()
	for e in DETAILS:
		if d[e[0]] == depart(e[0], q): continue
		var i := 0
		for k in e[3].size(): if e[3][k] <= d[e[0]]: i = k
		l.append("%s : %s" % [e[1], str(e[2][i]).to_lower()])
	return ", ".join(l)
const CAPS := [0, 30, 60, 90, 120, 144, -1]      # 0 : celle de l'écran (synchro verticale) ; -1 : sans limite
const SCALE := [1.0, 0.67, 0.85, 1.0]            # part de la définition de l'écran, au plus
const PIXELS := [0.5184e6, 1.3e6, 1e9, 1e9]        # et nombre de pixels calculés, au plus : un écran plus grand ne coûte pas plus cher
const LOW := [0.77, 0.77]                        # résolution dynamique (deux premiers niveaux) : bornes, en part de la valeur de départ
const HIGH := [1.25, 1.0]
const SECOURS := 2                               # Très légère, résolution au plancher et toujours trop lent : le décor s'allège en deux fois (voir main.gd, _secours)
const GOAL := 42.0                               # images par seconde sous lesquelles la résolution baisse
const VIF := 57.0                                # niveaux légers : on vise 60 ; entre GOAL et VIF, l'image perd un peu de netteté (DOUX paliers au plus), jamais davantage
const DOUX := -2
const GARE := [0.0, 45.0, 85.0, 95.0]             # portée des gares détaillées (station.gd, _gare) ; aucune en Très légère
const NEAR := [0.55, 0.8, 1.0, 1.0]              # petits objets (affichés à moins de 1 500 m)
const FAR := [0.7, 0.9, 1.0, 1.0]                # grands
const VALLEY := [3500.0, 5000.0, 0.0, 0.0]        # immeubles de la vallée, un ou deux pixels à cette distance (0 : toujours)
var level := 3               # résolution
var loin := 3                # distance du décor
var nom := ""                # qualité générale, pour le test de fluidité
var k := 1.0                 # résolution dynamique : facteur en cours
var cap := 0
var essaie: Callable         # () -> bool : menu ouvert, on peut essayer les façons de peindre
var attend: Callable          # () -> bool : l'image se prépare (prepare.gd), ni mesure ni essai
var hold: Callable           # () -> bool : menu ou plan ouvert, on ne mesure pas
var _t := 0.0
var _n := 0
var _g3 := 0.0               # et de la montagne seule
var _g := 0.0                # temps de la carte graphique sur la même période
var _good := 0.0
var _wait := 0.0
var _shut := {}              # palier qui n'a pas tenu -> secondes avant de le réessayer
var _step := 0
var _avant := 0.0            # durée d'image avant le dernier palier doux : s'il n'a rien rapporté, on rend la netteté
var _sourd := 0.0            # secondes pendant lesquelles on ne réessaie pas
var secours := 0             # allègements en cours (0 à SECOURS)
var allege: Callable         # (n: int) : applique l'allègement n
var _size := Vector2i.ZERO

## niveau de qualité choisi (0 à 3)
func setup(l: int) -> void:
	_lent = 0; _bien = 0; _mur = 2.0; level = l; _step = 0; k = 1.0; secours = 0; _shut.clear(); _wait = 3.0; _good = 0.0; _t = 0.0; _n = 0; _avant = 0.0; _sourd = 0.0; _petite(l == 0 or (l == 1 and RenderingServer.get_current_rendering_method() != "forward_plus")); _fit()      # en rendu complet, Légère garde son agrandissement FSR, plus net

## Niveaux légers : la montagne est peinte dans une petite image à part, lissage et couleurs compris, puis agrandie d'un coup sous l'interface.
## Dans la vue ordinaire, ces dernières passes couvrent tout l'écran : quatre fois plus de pixels en 1080p, sept en QHD.
var petite: SubViewport
var _toile: CanvasLayer
var _oeil: Camera3D
var _coupe := false          # plan ouvert : la montagne n'est plus calculée

## Très légère : trois façons de peindre la montagne, de la plus belle à la plus légère. Laquelle tient dépend de la puce : le jeu les essaie lui-même derrière le menu (_essaie), puis choisit en skiant (_choisit).
enum {NATIVE, CONTOURS, AGRANDIE}      # tout à la taille de l'écran ; calculée en petit, contours à la taille de l'écran (contours.gd) ; calculée en petit, puis agrandie
const FACONS := ["native", "contours natifs", "agrandie"]
const AISE := 0.80                     # part de l'image que la carte peut prendre avant de passer à plus beau
var facon := AGRANDIE
var couts := []                        # durée de la montagne sur cette carte pour chaque façon, au même endroit (ms) ; vide : pas encore mesurée
var contours: Contours
var _rect: TextureRect
var _env: Environment
var _libre := false                    # le jeu choisit la façon ; faux : agrandie, comme avant
var _essai := -1                       # image de l'essai en cours
var _notes := [[], [], []]
var _pres := {NATIVE: 0.0, CONTOURS: 0.0}      # façon qui n'a pas tenu -> secondes avant de la réessayer
const TIENS := "user://facon.json"

func natif(on: bool, env: Environment) -> void:
	_env = env; _libre = on and level == 0 and not net and petite != null and _oeil != null; _essai = -1; couts = []
	if _libre and FileAccess.file_exists(TIENS): var d = JSON.parse_string(FileAccess.get_file_as_string(TIENS)); if d is Dictionary and d.get("clef") == _clef() and d.get("couts") is Array and d.couts.size() == 3: couts = d.couts; _vue = true      # déjà mesuré sur ce PC : pas d'essai à chaque lancement
	_peins(_debut())
var sol := 0                 # niveau de « Neige détaillée » : il change le prix de l'image, donc ce qui a été mesuré
func _clef() -> String: return "%s %s %d" % [RenderingServer.get_video_adapter_name(), get_window().size, 1 + mini(sol, 1)]
## les contours natifs valent-ils leur prix ici ? Bien moins chers que le natif, et pas beaucoup plus que l'image agrandie
func vaut() -> bool: return couts.size() == 3 and couts[CONTOURS] < couts[NATIVE] * 0.85 and couts[CONTOURS] < couts[AGRANDIE] * 1.6

## Puce où les pixels ne coûtent presque rien (Aspire, mesuré le 2026-12-31 : native 10,2 ms, agrandie 6,5, pour cinq fois moins de pixels) : baisser la netteté n'y fait pas gagner grand-chose.
## La montagne y est native tant qu'elle tient GOAL images/s, au lieu de viser 60 avec une image floue.
const DOUCE := 1.75
const NET := 48.0                      # images/s prévues qui suffisent pour y revenir au natif
func legers() -> bool: return couts.size() == 3 and couts[NATIVE] < couts[AGRANDIE] * DOUCE
func _debut() -> int: return NATIVE if legers() and _pres[NATIVE] <= 0.0 else CONTOURS if vaut() else AGRANDIE

func _peins(f: int) -> void:
	facon = f; if petite == null: return
	if f == CONTOURS and contours == null and _oeil != null: contours = Contours.new(); contours.env = _env; var c := Compositor.new(); c.compositor_effects = [contours]; _oeil.compositor = c
	elif f != CONTOURS and contours != null: _rect.texture = petite.get_texture(); _oeil.compositor = null; contours = null
	petite.msaa_3d = Viewport.MSAA_4X if f == CONTOURS else Viewport.MSAA_DISABLED; petite.screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED if f == CONTOURS else Viewport.SCREEN_SPACE_AA_FXAA; _fit()

func carte_3d() -> float: return RenderingServer.viewport_get_measured_render_time_gpu(petite.get_viewport_rid()) if petite != null else 0.0

## une image de l'essai, derrière le menu : chaque façon deux fois, 24 images, les 12 premières pour laisser la carte s'installer
const TOURS := [AGRANDIE, CONTOURS, NATIVE, AGRANDIE, CONTOURS, NATIVE]
func _essaie() -> void:
	if _essai < 0: _essai = 0; _notes = [[], [], []]; mesure(true)
	var n := _essai / 24; var f: int = TOURS[n]
	if _essai % 24 == 0: _peins(f)
	elif _essai % 24 >= 12: _notes[f].append(carte_3d())
	_essai += 1
	if _essai < TOURS.size() * 24: return
	_essai = -1; couts = _notes.map(func(l): l.sort(); return l[l.size() / 2])
	if couts.min() <= 0.0: couts = []; _libre = false      # carte qui ne donne pas ses temps : on reste à l'image agrandie
	else: var o := FileAccess.open(TIENS, FileAccess.WRITE); if o != null: o.store_string(JSON.stringify({"clef": _clef(), "couts": couts}))
	_vue = true; _peins(_debut())
var _vue := false                      # essai fait depuis le lancement

## durée de la montagne si elle était peinte autrement, d'après celle d'à présent
func prevu(f: int, ms: float) -> float:
	var a: float = couts[AGRANDIE]; var part: float = (couts[NATIVE] - a) / 3.0      # le prix des pixels : la façon native en a quatre fois plus
	var ici: float = couts[NATIVE] if facon == NATIVE else maxf(couts[facon] + part * (k * k - 1.0), 0.1); return ms * couts[f] / ici

func _petite(on: bool) -> void:
	if on == (petite != null): return
	if not on: _libre = false; _peins(AGRANDIE)
	if on:
		petite = SubViewport.new(); petite.gui_disable_input = true; petite.render_target_update_mode = SubViewport.UPDATE_ALWAYS; add_child(petite)
		vois(_oeil)
		var t := TextureRect.new(); t.texture = petite.get_texture(); t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; t.mouse_filter = Control.MOUSE_FILTER_IGNORE; t.set_anchors_preset(Control.PRESET_FULL_RECT)
		var m := ShaderMaterial.new(); m.shader = load("res://shaders/vue.gdshader"); t.material = m
		_rect = t; _toile = CanvasLayer.new(); _toile.layer = -100; _toile.add_child(t); add_child(_toile)
	else:
		petite.queue_free(); petite = null; _toile.queue_free(); _toile = null
	coupe(_coupe)

## la caméra du jeu, prêtée à la petite vue : aucune copie à tenir à jour
func vois(c: Camera3D) -> void:
	_oeil = c
	if petite != null and c != null: RenderingServer.viewport_attach_camera(petite.get_viewport_rid(), c.get_camera_rid())

## vue qui calcule la montagne (réglages d'image à poser ici)
func vue() -> Viewport: return petite if petite != null else get_viewport()
func echelle() -> float: return float(petite.size.x) / maxf(1.0, _size.x) if petite != null else get_viewport().scaling_3d_scale

## plan ouvert ou fermé
func coupe(on: bool) -> void:
	_coupe = on; get_viewport().disable_3d = on or petite != null
	if petite != null: petite.render_target_update_mode = SubViewport.UPDATE_DISABLED if on else SubViewport.UPDATE_ALWAYS; _toile.visible = not on

## temps de la carte graphique, montagne et interface
func mesure(on: bool) -> void: for v in [get_viewport(), petite]: if v != null: RenderingServer.viewport_set_measure_render_time(v.get_viewport_rid(), on)
func carte() -> float: return RenderingServer.viewport_get_measured_render_time_gpu(get_viewport().get_viewport_rid()) + (RenderingServer.viewport_get_measured_render_time_gpu(petite.get_viewport_rid()) if petite != null else 0.0)
func dessin() -> float: return RenderingServer.viewport_get_measured_render_time_cpu(get_viewport().get_viewport_rid()) + (RenderingServer.viewport_get_measured_render_time_cpu(petite.get_viewport_rid()) if petite != null else 0.0)

func _fit() -> void:
	var w := get_window().size; _size = w; var e := clampf(minf(SCALE[level], sqrt(PIXELS[level] / maxf(1.0, float(w.x) * w.y))) * k, 0.25, 1.0) if facon != NATIVE or petite == null else 1.0; if net and level == 0: e = nette
	if petite != null: petite.size = Vector2i((Vector2(w) * e).round()).max(Vector2i(2, 2))
	if contours != null: contours.taille = w
	get_viewport().scaling_3d_scale = 1.0 if petite != null else e * (part() if level > 1 else 1.0)

## Moyenne et Haute sur un PC trop juste : l'image s'allège par paliers, du moins visible au plus visible, seulement quand la carte ne tient plus TENIR images/s ; un PC à l'aise reste au palier 0, l'image pleine.
## Chaque palier (posé par main.gd, _palier) : part de la définition de l'écran (agrandie par FSR), ombres (1 : un quart moins loin, image des ombres plus petite d'autant, donc aussi fines de près). Lissage des bords, douceur des ombres et sapins ne changent jamais (essayé : grain au bord des ombres, sapins qui changent de forme, pour presque rien) : l'image réduite reste propre, et la carte n'a aucun programme à refaire en route.
const TENIR := 40.0
const PALIERS := [[1.0, 0], [0.85, 0], [0.75, 1], [0.67, 1], [0.59, 1]]
var prix := [1.0, 0.80, 0.65, 0.55, 0.47]      # part du travail de la carte à chaque palier : une estimation, corrigée par ce qu'on mesure en changeant
## « FSR 2 » (rendu complet, Moyenne et Haute) : l'image est calculée plus petite et reconstruite avec les précédentes ; le plus proche du DLSS qui marche sur toutes les cartes. Les paliers la réduisent encore, jamais sous la moitié.
## Tout objet déplacé d'un coup sans que l'image bouge (sol qui suit la caméra) doit le dire : Aisance.saute, sinon FSR 2 croit à un mouvement et l'image bave.
const FSR := [1.0, 0.67, 0.59, 0.5]
var fsr := 0
func part() -> float: return PALIERS[palier][0] if fsr == 0 else maxf(0.5, FSR[fsr] * PALIERS[palier][0])
func grain() -> float: return pow(part(), 0.8)
static func saute(o: GeometryInstance3D) -> void: RenderingServer.instance_teleport(o.get_instance())
var souple := false          # réglage « Rester fluide »
var palier := 0
var pose: Callable           # (n: int) : applique le palier n
var occupe: Callable         # () -> bool : plan ouvert ou essai, on ne mesure pas
var _lent := 0; var _bien := 0; var _mur := 0.0
var _ferme := {}             # palier plus beau qui n'a pas tenu -> secondes avant de le réessayer
var _echecs := 0
var _venu := -1; var _venu_ms := 0.0      # palier d'avant et sa durée, pour corriger les prix
const CLEF := "user://paliers.json"
func assouplis(on: bool) -> void:
	souple = on and level > 1; var n := 0
	if souple and FileAccess.file_exists(CLEF): var d = JSON.parse_string(FileAccess.get_file_as_string(CLEF)); if d is Dictionary and d.get("clef") == _clef() and int(d.get("niveau", -1)) == loin: n = clampi(int(d.get("palier", 0)), 0, PALIERS.size() - 1)
	_au_palier(n, false)
func _au_palier(n: int, garde := true) -> void:
	palier = n; _lent = 0; _bien = 0; _mur = 1.5; _t = 0.0; _n = 0; _g = 0.0
	if pose.is_valid(): pose.call(n)
	if garde: var o := FileAccess.open(CLEF, FileAccess.WRITE); if o != null: o.store_string(JSON.stringify({"clef": _clef(), "niveau": loin, "palier": n}))

func _tiens(dt: float) -> void:
	if get_window().size != _size: _fit()
	if not souple or dt > 0.25 or (occupe.is_valid() and occupe.call()): _t = 0.0; _n = 0; _g = 0.0; return
	for f in _ferme: _ferme[f] -= dt
	if _mur > 0.0: _mur -= dt; return
	if _n == 0: mesure(true)
	_t += dt; _n += 1; _g += carte()
	if _t < 1.5: return
	var ms := 1000.0 * _t / _n; var gpu := _g / _n; _t = 0.0; _n = 0; _g = 0.0; juge(ms, gpu)

## ms : durée d'une image ; gpu : part de la carte (0 : inconnue)
func juge(ms: float, gpu: float) -> void:
	var c := gpu if gpu > 0.0 else ms; var rate := DisplayServer.screen_get_refresh_rate(); var top := rate if rate > 1.0 else 60.0
	if _venu >= 0: prix[palier] = clampf(lerpf(prix[palier], prix[_venu] * c / _venu_ms, 0.5), prix[palier] * 0.7, prix[palier] * 1.4); _venu = -1
	if cap > 0: top = minf(top, cap)
	var but := minf(TENIR, top * 0.9)
	if ms > 1000.0 / but and (gpu <= 0.0 or gpu > ms * 0.55):
		_bien = 0; _lent += 1
		if _lent < 2 or palier == PALIERS.size() - 1: return
		var n := palier + 1; while n < PALIERS.size() - 1 and c * prix[n] / prix[palier] > 930.0 / but: n += 1      # tout de suite le bon palier, sans passer par les autres
		if _monte_de == palier + 1: _echecs += 1; _ferme[palier] = minf(60.0 * _echecs * _echecs, 1200.0)      # on venait d'essayer plus beau
		_monte_de = -1; _venu = palier; _venu_ms = c; _au_palier(n); return
	_lent = 0
	if palier == 0 or _ferme.get(palier - 1, 0.0) > 0.0 or c * prix[palier - 1] / prix[palier] > 800.0 / but or ms > 1000.0 / but: _bien = 0; return
	_bien += 1
	if _bien >= 6: _monte_de = palier; _venu = palier; _venu_ms = c; _au_palier(palier - 1)
var _monte_de := -1

## Powder n'est plus la fenêtre active (Alt+Tab) : trente images par seconde suffisent, la carte et la batterie se reposent ; rendu à l'instant du retour. Jamais pendant un test de fluidité
const ABSENT := 30
var absent := false
func _notification(q: int) -> void:
	if q != NOTIFICATION_APPLICATION_FOCUS_OUT and q != NOTIFICATION_APPLICATION_FOCUS_IN: return
	var b: Variant = get_parent().get("bench") if is_inside_tree() else null; if b != null and b.on or cap > 0 and cap <= ABSENT: absent = false; return
	absent = q == NOTIFICATION_APPLICATION_FOCUS_OUT; Engine.max_fps = ABSENT if absent else maxi(0, cap)

## images par seconde : synchro de l'écran, valeur choisie, ou aucune limite
func limit(c: int) -> void:
	cap = c; Engine.max_fps = ABSENT if absent else maxi(0, c)
	# niveaux légers : synchro souple. Avec la synchro stricte, un PC qui rate de peu les 60 images/s de l'écran peut tomber d'un coup à 30
	DisplayServer.window_set_vsync_mode((DisplayServer.VSYNC_ADAPTIVE if level < 2 or palier > 0 else DisplayServer.VSYNC_ENABLED) if c == 0 else DisplayServer.VSYNC_DISABLED if c < 0 else DisplayServer.VSYNC_MAILBOX)

## description pour le test de fluidité
func label() -> String:
	var w := Vector2(get_window().size) * echelle(); var meth := RenderingServer.get_current_rendering_method()
	var t: String = ("" if str(ProjectSettings.get_setting("application/config/version", "")) == "" else "Powder %s · " % ProjectSettings.get_setting("application/config/version", "")) + "Qualité %s · 3D en %d × %d (%d %%) · rendu %s" % [nom, roundi(w.x), roundi(w.y), roundi(echelle() * 100.0), {"forward_plus": "complet", "mobile": "simplifié"}.get(meth, meth)]
	if fsr > 0: t += " · FSR 2"
	if level > 1 and souple: t += " · palier %d / %d" % [palier, PALIERS.size() - 1]
	if secours > 0: t += " · décor allégé %d / %d" % [secours, SECOURS]
	if petite != null and level == 0: t += "\nMontagne " + FACONS[facon] + (" · essai : native %.1f ms, contours natifs %.1f, agrandie %.1f" % couts if couts.size() == 3 else "")
	return t

## Sous 42 images/s pendant plus d'une seconde (ou sous la limite choisie, si elle est plus basse), les pixels baissent d'un palier ; ils remontent après six secondes à l'aise.
## En Très légère, une fois la résolution au plancher, le décor s'allège à son tour.
## Entre 42 et 57 images/s, deux paliers doux seulement, et seulement s'ils servent : un PC à 50 images/s passe près de 60 pour une image à peine moins nette.
## Un palier qui n'a pas tenu n'est retenté qu'une minute plus tard (cinq pour le décor) : pas de va-et-vient. Rien ne baisse quand c'est le processeur qui peine.
func _process(dt: float) -> void:
	if absent: _t = 0.0; _n = 0; _g = 0.0; _g3 = 0.0; return      # cadence voulue : elle ne dit rien du PC
	if level > 1: _tiens(dt); return
	if attend.is_valid() and attend.call(): _t = 0.0; _n = 0; _g = 0.0; _g3 = 0.0; return
	if get_window().size != _size: _fit(); if _libre and _vue: _vue = false; couts = []; _peins(AGRANDIE)      # autre taille d'écran, autre prix
	if contours != null and contours.prete and _rect.texture != contours.image: _rect.texture = contours.image
	if _libre and not _vue and dt < 0.25 and not _coupe and essaie.is_valid() and essaie.call(): _essaie(); return
	if _essai >= 0: _essai = -1; _peins(_debut())      # menu refermé avant la fin : on recommencera au prochain
	if dt > 0.25 or (hold.is_valid() and hold.call()): _t = 0.0; _n = 0; _g = 0.0; return
	for s in _shut: _shut[s] -= dt
	_sourd -= dt
	_net_non -= dt
	for f in _pres: _pres[f] -= dt
	if _wait > 0.0: _wait -= dt; return
	if _n == 0: mesure(true)
	_t += dt; _n += 1; _g += carte(); _g3 += carte_3d()
	if _t < 1.2: return
	var ms := 1000.0 * _t / _n; var gpu := _g / _n; var g3 := _g3 / _n; _t = 0.0; _n = 0; _g = 0.0; _g3 = 0.0; var rate := DisplayServer.screen_get_refresh_rate(); var top := rate if rate > 1.0 else 60.0
	if cap > 0: top = minf(top, cap)
	if cap < 0: top = 75.0
	var goal := minf(GOAL, top * 0.9); var vif := minf(VIF, top * 0.95); var av := _avant; _avant = 0.0
	if net: _nettete(ms, gpu, minf(NET_IMAGES, top * 0.9)); return
	if _choisit(ms, gpu, g3, vif) or facon == NATIVE and petite != null: return
	if av > 0.0 and ms > av * 0.97 and ms <= 1000.0 / goal: _sourd = 120.0; _good = 0.0; _move(_step + 1)      # moins de pixels et pas plus vite : ce n'est pas l'image qui freine
	elif ms > 1000.0 / goal:
		_good = 0.0
		if (gpu <= 0.0 or gpu > ms * 0.55) and _step > _bas(): _shut[_step] = 60.0 if _step > -_plancher() else 300.0; _move(_step - 1)
	elif ms > 1000.0 / vif:
		_good = 0.0
		if _sourd <= 0.0 and _step > DOUX and not legers() and (gpu <= 0.0 or gpu > ms * 0.55): _shut[_step] = 60.0; _avant = ms; _move(_step - 1)
	else:
		_good += 1.2
		if _good > 6.0 and (secours > 0 or k / 0.92 < HIGH[level] + 0.001) and _shut.get(_step + 1, 0.0) <= 0.0 and (gpu < maxf(ms, 1000.0 / top) * 0.7 if gpu > 0.0 else k < 0.99): _good = 0.0; _move(_step + 1)

## la plus belle façon qui tient : le natif s'il reste de la marge, sinon les contours natifs, sinon l'image agrandie. Rend vrai si elle vient de changer
func _choisit(ms: float, gpu: float, g3: float, vif: float) -> bool:
	if not _libre or couts.size() < 3 or g3 <= 0.0: return false
	if facon == NATIVE:      # il ne tient plus : tout de suite moins cher
		if ms > 1000.0 / (minf(GOAL, vif * 0.9) if legers() else vif * 0.9) and gpu > ms * 0.55: _rates += 1; _pres[NATIVE] = minf(60.0 * _rates * _rates, 900.0); _change(CONTOURS if vaut() and _pres[CONTOURS] <= 0.0 else AGRANDIE); return true
		return false
	var large := 1000.0 / vif * AISE; var ailleurs := gpu - g3
	_aise = _aise + 1 if _pres[NATIVE] <= 0.0 and secours == 0 and ailleurs + prevu(NATIVE, g3) < (maxf(large, 1000.0 / NET) if legers() else large) else 0
	if _aise >= (2 if legers() else 4): _change(NATIVE); return true
	if facon == CONTOURS and _step <= DOUX and ms > 1000.0 / GOAL and gpu > ms * 0.55: _pres[CONTOURS] = 300.0; _change(AGRANDIE); return true      # même un peu moins nets, ils coûtent trop ici
	if facon == AGRANDIE and vaut() and _pres[CONTOURS] <= 0.0 and _step >= 0 and ailleurs + prevu(CONTOURS, g3) < large: _change(CONTOURS); return true
	return false
var _aise := 0
var _rates := 0      # fois où le natif n'a pas tenu : on le réessaie de moins en moins souvent, pour que l'image ne change pas sans arrêt
func _change(f: int) -> void: _aise = 0; _step = 0; k = 1.0; _good = 0.0; _avant = 0.0; _wait = 1.0; _peins(f)

## Automatique sur une puce intégrée, au-dessus de Très légère : la plus nette qui tienne NET_IMAGES images/s, jusqu'à la taille de l'écran, au lieu de viser 60 avec une image floue (choix du joueur sur l'Aspire, 2026-12-31).
const NET_IMAGES := 45.0
const NET_BAS := 0.6
var net := false
var nette := 0.84                      # part de la définition de l'écran
var _net_non := 0.0                    # secondes pendant lesquelles elle ne remonte pas : elle vient de baisser
## Jugée sur le temps de la carte, pas sur la durée de l'image : un à-coup (chargement, programme neuf) faisait tomber la netteté au plancher, et elle y restait une minute (0.3.3 sur l'Aspire : 60 % avec 14 ms de carte).
func _nettete(ms: float, gpu: float, but: float) -> void:
	var c := gpu if gpu > 0.0 else ms; var large := 1000.0 / but
	if c > large * 1.03:
		if nette > NET_BAS: _net_non = 8.0; _nette(c, large * 0.97)
		return
	if nette >= 1.0 or _net_non > 0.0 or ms > large * 1.1: return
	_nette(c, large * 0.95)
## la netteté qui tient dans cible (ms), d'après ce que coûte celle d'à présent ; les deux tiers du travail suivent les pixels (compté large : 40 à 60 % mesurés sur l'Aspire)
func _nette(c: float, cible: float) -> void:
	var e := clampf(nette * sqrt(maxf(0.0, (cible / c - 0.35) / 0.65)), nette - 0.16, nette + 0.16); e = clampf(floorf(e / 0.04 + 0.01) * 0.04, NET_BAS, 1.0)
	if absf(e - nette) < 0.039: return
	nette = e; _wait = 0.8; _fit()

func _move(s: int) -> void:
	_step = s; k = pow(0.92, mini(-s, _plancher())); _wait = 0.6; var n := maxi(0, -s - _plancher())
	if n != secours:
		secours = n; _wait = 1.5
		if allege.is_valid(): allege.call(n)
	_fit()

## paliers de résolution sous la valeur de départ, puis palier le plus bas de tous
func _plancher() -> int: return int(log(LOW[level]) / log(0.92))
func _bas() -> int: return -_plancher() - (SECOURS if level == 0 else 0)

## distances d'affichage du décor, raccourcies aux niveaux légers ; les valeurs d'origine sont gardées avec chaque objet
func reach(roots: Array) -> void:
	for r: Node in roots:
		for g: GeometryInstance3D in r.find_children("*", "GeometryInstance3D", true, false) if not r is GeometryInstance3D else [r]:
			if g is Label3D or g.has_meta("fixe"): continue      # « fixe » : portée dictée par le dessin lui-même, la même partout
			if not g.has_meta("fin"): g.set_meta("fin", Vector2(g.visibility_range_begin, g.visibility_range_end))
			var v: Vector2 = g.get_meta("fin"); g.visibility_range_begin = _cut(v.x); g.visibility_range_end = _cut(v.y)
			if g.has_meta("gare"):      # gares : modèle détaillé de près seulement, le simple prend la suite
				if g.get_meta("gare"): g.visible = GARE[loin] > 0.0; g.visibility_range_end = GARE[loin]
				else: g.visibility_range_begin = GARE[loin]
			if loin == 0 and g.has_meta("sobre"): g.visibility_range_end = minf(g.visibility_range_end, float(g.get_meta("sobre")))
			if v.y == 0.0 and g is MeshInstance3D and r is Station and g.get_aabb().size.x > 300.0: g.visibility_range_end = VALLEY[loin]

func _cut(v: float) -> float: return v * (NEAR[loin] if v <= 1500.0 else FAR[loin])

## un maillage étendu à tout le domaine (portes des chronos) était dessiné en entier à chaque image : on le coupe en carrés de 512 m, éliminés hors champ
func split(r: Node) -> void:
	for mi: MeshInstance3D in r.find_children("*", "MeshInstance3D", false, false):
		if mi.mesh == null or mi.mesh.get_surface_count() != 1 or mi.mesh.get_aabb().get_longest_axis_size() < 2000.0: continue
		var a := mi.mesh.surface_get_arrays(0); var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]; var idx = a[Mesh.ARRAY_INDEX]; var cells := {}
		if idx == null or idx.is_empty(): idx = PackedInt32Array(range(v.size()))
		for i in range(0, idx.size(), 3):
			var p := v[idx[i]]; var c := Vector2i(floori(p.x / 512.0), floori(p.z / 512.0))
			if not cells.has(c): cells[c] = PackedInt32Array()
			var o: PackedInt32Array = cells[c]; o.append(idx[i]); o.append(idx[i + 1]); o.append(idx[i + 2]); cells[c] = o
		for c in cells:
			var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
			for i in cells[c]:
				if a[Mesh.ARRAY_COLOR]: st.set_color(a[Mesh.ARRAY_COLOR][i])
				if a[Mesh.ARRAY_NORMAL]: st.set_normal(a[Mesh.ARRAY_NORMAL][i])
				if a[Mesh.ARRAY_TEX_UV]: st.set_uv(a[Mesh.ARRAY_TEX_UV][i])
				st.add_vertex(v[i])
			var part := MeshInstance3D.new(); part.mesh = st.commit(); part.material_override = mi.material_override; part.cast_shadow = mi.cast_shadow; part.visibility_range_end = 2500.0; mi.add_child(part)
		mi.mesh = null
