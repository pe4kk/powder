## Aisance : ce qui s'adapte à la puissance du PC. Nombre de pixels calculés, résolution qui suit la fluidité, distance d'affichage du décor, limite d'images par seconde.
class_name Aisance
extends Node

const NAMES := ["Très légère", "Légère", "Moyenne", "Haute"]
## choix détaillés : clef, nom, valeurs proposées, niveau (0 à 3) de chacune, ce que ça change. Sans choix, chacun suit la qualité générale.
const DETAILS := [
	["res", "Résolution", ["Très basse", "Basse", "Bonne", "Pleine"], [0, 1, 2, 3], "Le nombre de points calculés. C'est ce qui compte le plus si le jeu saccade."],
	["bords", "Contours", ["Simples", "Lissés", "Très lissés"], [1, 2, 3], "Adoucit les bords en escalier."],
	["neige", "Neige et matières", ["Simples", "Normales", "Détaillées", "Très belles"], [0, 1, 2, 3], "Le grain de la neige, de la pierre et des façades, et la lumière."],
	["ombres", "Ombres", ["Très courtes", "Courtes", "Longues", "Très longues"], [0, 1, 2, 3], "Jusqu'où l'on voit les ombres, et leur finesse."],
	["sapins", "Sapins", ["Simples", "Légers", "Détaillés", "Très détaillés"], [0, 1, 2, 3], "Jusqu'où les sapins gardent toutes leurs branches."],
	["decor", "Décor au loin", ["Proche", "Moyen", "Lointain"], [0, 1, 3], "Jusqu'où l'on voit les maisons, les rochers et les remontées."],
	["effets", "Neige soulevée", ["Légère", "Moyenne", "Complète"], [0, 1, 3], "La neige projetée par les skis, les flocons et l'éclat du soleil."],
	["monde", "Autres skieurs", ["Rares", "Quelques-uns", "Tous"], [0, 1, 3], "Le nombre de skieurs sur les pistes."]]
## niveau de chaque détail : le choix du joueur, sinon la qualité générale q
static func details(q: int, opts: Dictionary) -> Dictionary:
	var o := {}
	for d in DETAILS: var v := int(opts.get("d_" + d[0], -1)); o[d[0]] = v if v >= 0 and v <= 3 else q
	return o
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
var hold: Callable           # () -> bool : menu ou plan ouvert, on ne mesure pas
var _t := 0.0
var _n := 0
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
	level = l; _step = 0; k = 1.0; secours = 0; _shut.clear(); _wait = 3.0; _good = 0.0; _t = 0.0; _n = 0; _avant = 0.0; _sourd = 0.0; _petite(l == 0 or (l == 1 and RenderingServer.get_current_rendering_method() != "forward_plus")); _fit()      # en rendu complet, Légère garde son agrandissement FSR, plus net

## Niveaux légers : la montagne est peinte dans une petite image à part, lissage et couleurs compris, puis agrandie d'un coup sous l'interface.
## Dans la vue ordinaire, ces dernières passes couvrent tout l'écran : quatre fois plus de pixels en 1080p, sept en QHD.
var petite: SubViewport
var _toile: CanvasLayer
var _oeil: Camera3D
var _coupe := false          # plan ouvert : la montagne n'est plus calculée

func _petite(on: bool) -> void:
	if on == (petite != null): return
	if on:
		petite = SubViewport.new(); petite.gui_disable_input = true; petite.render_target_update_mode = SubViewport.UPDATE_ALWAYS; add_child(petite)
		vois(_oeil)
		var t := TextureRect.new(); t.texture = petite.get_texture(); t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; t.mouse_filter = Control.MOUSE_FILTER_IGNORE; t.set_anchors_preset(Control.PRESET_FULL_RECT)
		var m := ShaderMaterial.new(); m.shader = load("res://shaders/vue.gdshader"); t.material = m
		_toile = CanvasLayer.new(); _toile.layer = -100; _toile.add_child(t); add_child(_toile)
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
	var w := get_window().size; _size = w; var e := clampf(minf(SCALE[level], sqrt(PIXELS[level] / maxf(1.0, float(w.x) * w.y))) * k, 0.25, 1.0)
	if petite != null: petite.size = Vector2i((Vector2(w) * e).round()).max(Vector2i(2, 2))
	get_viewport().scaling_3d_scale = 1.0 if petite != null else e

## images par seconde : synchro de l'écran, valeur choisie, ou aucune limite
func limit(c: int) -> void:
	cap = c; Engine.max_fps = maxi(0, c)
	# niveaux légers : synchro souple. Avec la synchro stricte, un PC qui rate de peu les 60 images/s de l'écran peut tomber d'un coup à 30
	DisplayServer.window_set_vsync_mode((DisplayServer.VSYNC_ADAPTIVE if level < 2 else DisplayServer.VSYNC_ENABLED) if c == 0 else DisplayServer.VSYNC_DISABLED if c < 0 else DisplayServer.VSYNC_MAILBOX)

## description pour le test de fluidité
func label() -> String:
	var w := Vector2(get_window().size) * echelle()
	return "Qualité %s · 3D en %d × %d (%d %%) · rendu %s" % [nom, roundi(w.x), roundi(w.y), roundi(echelle() * 100.0), {"forward_plus": "complet", "mobile": "simplifié"}.get(RenderingServer.get_current_rendering_method(), RenderingServer.get_current_rendering_method())] + (" · décor allégé %d / %d" % [secours, SECOURS] if secours > 0 else "")

## Sous 42 images/s pendant plus d'une seconde (ou sous la limite choisie, si elle est plus basse), les pixels baissent d'un palier ; ils remontent après six secondes à l'aise.
## En Très légère, une fois la résolution au plancher, le décor s'allège à son tour.
## Entre 42 et 57 images/s, deux paliers doux seulement, et seulement s'ils servent : un PC à 50 images/s passe près de 60 pour une image à peine moins nette.
## Un palier qui n'a pas tenu n'est retenté qu'une minute plus tard (cinq pour le décor) : pas de va-et-vient. Rien ne baisse quand c'est le processeur qui peine.
func _process(dt: float) -> void:
	if get_window().size != _size: _fit()
	if level > 1 or dt > 0.25 or (hold.is_valid() and hold.call()): _t = 0.0; _n = 0; _g = 0.0; return
	for s in _shut: _shut[s] -= dt
	_sourd -= dt
	if _wait > 0.0: _wait -= dt; return
	if _n == 0: mesure(true)
	_t += dt; _n += 1; _g += carte()
	if _t < 1.2: return
	var ms := 1000.0 * _t / _n; var gpu := _g / _n; _t = 0.0; _n = 0; _g = 0.0; var rate := DisplayServer.screen_get_refresh_rate(); var top := rate if rate > 1.0 else 60.0
	if cap > 0: top = minf(top, cap)
	if cap < 0: top = 75.0
	var goal := minf(GOAL, top * 0.9); var vif := minf(VIF, top * 0.95); var av := _avant; _avant = 0.0
	if av > 0.0 and ms > av * 0.97 and ms <= 1000.0 / goal: _sourd = 120.0; _good = 0.0; _move(_step + 1)      # moins de pixels et pas plus vite : ce n'est pas l'image qui freine
	elif ms > 1000.0 / goal:
		_good = 0.0
		if (gpu <= 0.0 or gpu > ms * 0.55) and _step > _bas(): _shut[_step] = 60.0 if _step > -_plancher() else 300.0; _move(_step - 1)
	elif ms > 1000.0 / vif:
		_good = 0.0
		if _sourd <= 0.0 and _step > DOUX and (gpu <= 0.0 or gpu > ms * 0.55): _shut[_step] = 60.0; _avant = ms; _move(_step - 1)
	else:
		_good += 1.2
		if _good > 6.0 and (secours > 0 or k / 0.92 < HIGH[level] + 0.001) and _shut.get(_step + 1, 0.0) <= 0.0 and (gpu < ms * 0.7 if gpu > 0.0 else k < 0.99): _good = 0.0; _move(_step + 1)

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
