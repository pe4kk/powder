## Changer de qualité demande à la carte graphique une centaine de programmes neufs. D'un coup, l'image reste figée le temps de tous les faire : sur une puce intégrée, Windows annonce « Powder ne répond pas » (Aspire, 2026-12-31).
## Ici, la montagne est cachée, puis revient sorte d'objet par sorte d'objet, une image à la fois : le menu répond toujours. Rien n'est changé aux objets eux-mêmes (seulement leur double chez le moteur de rendu).
class_name Prepare
extends CanvasLayer

const COURT := 60.0           # ms : tant que l'image reste plus courte, on montre deux fois plus de sortes à la suivante
const ATTEND := 3             # images laissées aux réglages remis à plus tard (call_deferred)
signal fini
var on := false
var racine: Node
var dernier := ""           # pour tests/fige.gd
var _lots := []               # par sorte : les objets à remontrer
var _total := 0
var _n := 1
var _image := 0
var _avant := 0
var _voile := ColorRect.new()
var _mot := Label.new()

func _init() -> void:
	layer = -50; process_mode = Node.PROCESS_MODE_ALWAYS; visible = false
	_voile.color = Color(0.66, 0.70, 0.78); _voile.set_anchors_preset(Control.PRESET_FULL_RECT); _voile.mouse_filter = Control.MOUSE_FILTER_IGNORE; add_child(_voile)

func pose(r: Node, police: Font) -> void:
	var sur := CanvasLayer.new(); sur.layer = 60; add_child(sur); _mot.add_theme_font_override("font", police)      # le mot d'attente, au-dessus des menus
	racine = r; _mot.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM, Control.PRESET_MODE_MINSIZE, 40); _mot.grow_horizontal = Control.GROW_DIRECTION_BOTH; _mot.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_mot.add_theme_font_size_override("font_size", 30); _mot.add_theme_constant_override("outline_size", 6); _mot.add_theme_color_override("font_outline_color", Color(0.1, 0.14, 0.22, 0.5)); _mot.mouse_filter = Control.MOUSE_FILTER_IGNORE; _mot.visible = false; sur.add_child(_mot); set_process(false)

func lance() -> void:
	if racine == null or DisplayServer.get_name() == "headless": return
	if on: _tout()
	on = true; visible = true; _mot.visible = true; _mot.text = "Préparation de l'image"; _image = 0; _n = 1; _lots = []; _cache(); set_process(true)

func _objets() -> Array: return racine.find_children("*", "GeometryInstance3D", true, false)
func _cache() -> void: for g: GeometryInstance3D in _objets(): RenderingServer.instance_set_visible(g.get_instance(), false)
func _montre(l: Array) -> void: for r in l: if is_instance_valid(r): RenderingServer.instance_set_visible(r.get_instance(), r.is_visible_in_tree())
func _tout() -> void: _montre(_objets()); _lots = []

## deux objets de même sorte se dessinent avec les mêmes programmes : mêmes matières, même genre d'objet
static func sorte(g: GeometryInstance3D) -> String:
	var o := g.get_class() + str(g.cast_shadow); var m: Mesh = null
	if g is MeshInstance3D: m = g.mesh; if g.skin != null: o += "s"
	elif g is MultiMeshInstance3D and g.multimesh != null: m = g.multimesh.mesh; o += "%s%s" % [g.multimesh.use_colors, g.multimesh.use_custom_data]
	elif g is GPUParticles3D: m = g.draw_pass_1
	if g.material_override != null: o += _mat(g.material_override)
	if m != null: for i in m.get_surface_count():
		if g.material_override == null: var x: Material = g.get_surface_override_material(i) if g is MeshInstance3D else null; o += _mat(x if x != null else m.surface_get_material(i))
		o += "f%d" % (m.surface_get_format(i) if m is ArrayMesh else 0)
	return o
static func _mat(m: Material) -> String: return "-" if m == null else "m%d" % (m.shader.get_instance_id() if m is ShaderMaterial and m.shader != null else m.get_instance_id())

func _process(_dt: float) -> void:
	var t := Time.get_ticks_usec(); var ms := (t - _avant) / 1000.0; _avant = t; _image += 1
	if _image <= ATTEND: _cache(); return
	if _image == ATTEND + 1:
		var par := {}
		for g: GeometryInstance3D in _objets():
			if not g.is_visible_in_tree(): RenderingServer.instance_set_visible(g.get_instance(), false); continue
			var k := sorte(g); if not par.has(k): par[k] = []
			par[k].append(g)
		_lots = par.values(); _total = maxi(1, _lots.size())
	if _lots.is_empty(): finis(); return
	_n = mini(_n * 2, 16) if ms < COURT else 1
	dernier = ""
	for i in mini(_n, _lots.size()):
		var l: Array = _lots.pop_back().filter(is_instance_valid); if l.is_empty(): continue
		dernier += "%s ×%d, " % [l[0].name, l.size()]; _montre(l)
	_mot.text = "Préparation de l'image  %d %%" % roundi(100.0 * (_total - _lots.size()) / _total)

func finis() -> void: _tout(); on = false; visible = false; _mot.visible = false; set_process(false); fini.emit()
