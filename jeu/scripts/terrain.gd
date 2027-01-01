## Terrain en anneaux concentriques (clipmap) : chaque niveau double la taille de maille,
## centré sur la caméra ; le relief est lu dans le shader. Détail constant à l'écran, coût fixe.
class_name Terrain
extends Node3D

var LEVELS := 8           # assez pour couvrir toute la zone skiable depuis son bord ; au-delà, maille fixe (loin.gd)
var N := 192              # mailles par côté et par niveau, multiple de 8 (moitié moins : quatre fois moins de triangles)
const BASE := 1.0         # taille de maille du niveau 0 (m)

var material: ShaderMaterial
var loin := Loin.new()     # montagnes du fond
var Q := N / 4            # côté d'un bloc
var vive := ShaderMaterial.new()          # même matière, pour le carré de neige fine autour du skieur (neige_vive.gd)
var trou := Vector4.ZERO                  # ce carré : milieu et demi-côté ; le sol ordinaire y plonge
var _trou := Vector4(1, 0, 0, 0)
var bouge := Callable()                   # appelé dès que des blocs ont changé de place (masquage.gd)
var mats: Array[ShaderMaterial] = []      # un matériau par niveau (voir _ordered), ou un seul pour tous
var _tex := {}
## Puce intégrée (Arbres.un_passage) : Godot dessine d'abord la forme de tout, puis les couleurs, ce qui évite de peindre dix fois les branches cachées ; mais cette puce ne retrouve pas la même
## hauteur les deux fois, et la neige passait derrière sa propre forme (sol noir). Le sol est donc peint à part, une seule fois, après tout le reste et du plus près au plus loin ;
## peint ainsi il ne porte plus d'ombre : des doubles invisibles (matières « _o ») s'en chargent.
var apart := false
var _plein_o: ShaderMaterial
var vive_o: ShaderMaterial
var _light := false
var _fond := false
var _ombre := true
const PISTE := ["piste_amas", "piste_etat", "raclures"]      # neige des pistes vue de près (tools/make_piste.py) ; pas chargée en version légère
const STRIP := 8
var rings: Array = []     # par niveau : [[MeshInstance3D, Rect2i], …]
var _last: Array[Vector2] = []
var _cache := {}
var _h: Array = []

func _init(core: HeightField, mid: HeightField, far: HeightField, tex: Dictionary) -> void:
	material = ShaderMaterial.new()
	material.shader = load("res://shaders/terrain.gdshader")
	_tex = {"core_h": core.texture, "mid_h": mid.texture, "mid_half": mid.half}; _tex.merge(tex); for k in Loin.IMAGES: _tex[k] = load("res://data/%s.jpg" % k)
	for k in PISTE: _tex[k] = _neige(k)
	for k in _tex: material.set_shader_parameter(k, _tex[k])
	_h = [core, mid, far]; add_child(loin)
	_rings(); _vive()

static func _neige(k: String) -> Texture2D: return Annexe.tex(k) if k == "piste_etat" else load("res://data/%s.png" % k)      # « état » : une carte du domaine ; « amas » : un motif

## finesse du maillage (qualité) ; on : version légère, matériau allégé (LEGER dans terrain.gdshader) ; fond : montagnes du fond allégées ; ombre : le terrain porte la sienne
func setup(n: int, on: bool, fond := on, ombre := not on, ap := false) -> void:
	if on == _light and n == N and fond == _fond and ombre == _ombre and ap == apart: return
	apart = ap; _light = on; _fond = fond; _ombre = ombre; N = n; Q = N / 4
	var sh: Shader = load("res://shaders/terrain.gdshader")
	if on: var l := Shader.new(); l.code = sh.code.replace("shader_type spatial;", "shader_type spatial;\n#define LEGER"); sh = l
	material.shader = _a_part(sh); _tex.core_mask = _allege() if on else Annexe.tex("core_mask_low")
	for k in PISTE: _tex[k] = null if on else _neige(k)
	for k in _tex: material.set_shader_parameter(k, _tex[k])
	_plein_o = null; vive_o = null
	if apart: _plein_o = ShaderMaterial.new(); _plein_o.shader = sh; vive_o = ShaderMaterial.new(); for k in _tex: _plein_o.set_shader_parameter(k, _tex[k])
	for r in rings: for b in r: b[0].queue_free(); if b[4] != null: b[4].queue_free()
	rings = []; _tiles = []; _last = []; _cache = {}; _trou.x = INF; _co = [-1, null, null]; _rings(); _vive(); loin.regle(fond, n); mats.append_array(loin.mats); if apart: mats.append_array([_plein_o, vive_o])
	_dit()

## « Neige détaillée » sur Oui : relief fin, creux bleutés et cristaux, jusqu'au fond ; f : voir finesse (terrain.gdshader)
var _fine := 1.0
var _f := 1.0
func beau(on: bool) -> void: _fine = 1.0 if on else 0.0; _dit()
func finesse(f: float) -> void: _f = f; _dit()
func _dit() -> void: for m in [material, vive] + mats + loin.mats: m.set_shader_parameter("neige_fine", _fine); m.set_shader_parameter("finesse", _f)

## les anneaux entièrement au-delà des ombres portées (portee, en mètres) ne les cherchent plus : même image, moins de calcul par pixel
func sans_ombre(portee: float) -> void:
	if not _ordered(): return
	var nu := Shader.new(); nu.code = (material.shader as Shader).code.replace("render_mode ", "render_mode shadows_disabled, ")
	for l in range(1, LEVELS): mats[l].shader = nu if N * BASE * pow(2.0, l - 1) * 0.5 > portee + 20.0 else material.shader

func _a_part(s: Shader) -> Shader:
	if not apart: return s
	var o := Shader.new(); o.code = s.code.replace("depth_draw_opaque", "depth_draw_always").replace("void fragment() {", "void fragment() {\n	ALPHA = 1.0;"); return o
## réglage du carré de neige vive, et de son double qui porte l'ombre
func dit_vive(k: String, v: Variant) -> void: vive.set_shader_parameter(k, v); if vive_o != null: vive_o.set_shader_parameter(k, v)
func _vive() -> void:
	var s := Shader.new(); s.code = (material.shader as Shader).code.replace("shader_type spatial;", "shader_type spatial;\n#define VIVE"); vive.shader = s
	vive.render_priority = -128 if apart else 0
	if apart: var o := Shader.new(); o.code = _plein_o.shader.code.replace("shader_type spatial;", "shader_type spatial;\n#define VIVE"); vive_o.shader = o
	for k in _tex: dit_vive(k, _tex[k])
	for k in ["woods", "sous_bois", "snow_sun", "snow_cool"]: vive.set_shader_parameter(k, material.get_shader_parameter(k))

## version légère : le masque réduit à ce que le sol y lit, piste et forêt (32 Mo au lieu de 64, et moitié moins à lire en mémoire par pixel)
var masque: Mask
func _allege() -> Texture2D:
	var i := Image.create_from_data(masque.n, masque.n, false, Image.FORMAT_RGBA8, masque.px); i.convert(Image.FORMAT_RG8); return ImageTexture.create_from_image(i)

## Hors du rendu complet, rien ne trie les objets opaques du plus proche au plus lointain : le sol, le plus cher à calculer, était peint d'abord, puis recouvert
## par les arbres. Avec un ordre par niveau, il passe après tout le reste, et du plus près au plus loin : mêmes images, moins de pixels calculés pour rien.
func _ordered() -> bool: return apart or RenderingServer.get_current_rendering_method() != "forward_plus"

func _rings() -> void:
	LEVELS = 1; while N * BASE * pow(2.0, LEVELS - 1) * 0.5 < Annexe.DEMI * 2.0 + 140.0: LEVELS += 1
	mats = [material]
	if _ordered():
		mats = []
		for l in LEVELS: var m: ShaderMaterial = material.duplicate(); m.render_priority = l - 128 if apart else 1 + l; mats.append(m)
	# chaque anneau = 4 × 4 blocs (les 4 du centre retirés : couverts par le niveau plus fin), éliminés hors champ un par un
	for l in LEVELS:
		var blocks := []
		for bj in 4:
			for bi in 4:
				var inner := bi in [1, 2] and bj in [1, 2]
				if l > 0 and inner: continue
				var r := Rect2i(bi * Q - N / 2, bj * Q - N / 2, Q, Q)
				if l > 0:
					# les blocs voisins du trou débordent de 3 mailles : l'anneau fin est recalé par pas de 2
					if bj in [1, 2]: r = r.grow_side(SIDE_RIGHT, 3) if bi == 0 else r.grow_side(SIDE_LEFT, 3)
					elif bi in [1, 2]: r = r.grow_side(SIDE_BOTTOM, 3) if bj == 0 else r.grow_side(SIDE_TOP, 3)
				var mi := MeshInstance3D.new()
				mi.mesh = _block(r); mi.material_override = mats[l % mats.size()]
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if l < 2 and _ombre else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				add_child(mi); var om: MeshInstance3D = null
				if apart and mi.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_ON:
					om = MeshInstance3D.new(); om.mesh = mi.mesh; om.material_override = _plein_o; om.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY; mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(om)
				blocks.append([mi, r, Rect2i(), Vector2.ZERO, om])
		rings.append(blocks); _tiles.append({})
		_last.append(Vector2(INF, INF))

## bloc de mailles unitaires
func _block(r: Rect2i) -> ArrayMesh:
	if _cache.has(r): return _cache[r]
	var w := r.size.x + 1
	var verts := PackedVector3Array()
	var idx := PackedInt32Array()
	for j in range(r.position.y, r.end.y + 1):
		for i in range(r.position.x, r.end.x + 1): verts.append(Vector3(i, 0, j))
	for i0 in range(0, r.size.x, STRIP):      # par bandes étroites : la carte garde les sommets de la rangée précédente en mémoire
		for j in r.size.y:
			for i in range(i0, mini(i0 + STRIP, r.size.x)):
				var a := j * w + i
				idx.append_array(PackedInt32Array([a, a + 1, a + w, a + 1, a + w + 1, a + w]))
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_INDEX] = idx
	var normals := PackedVector3Array(); normals.resize(verts.size()); normals.fill(Vector3.UP)
	arr[Mesh.ARRAY_NORMAL] = normals
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	_cache[r] = m
	return m

## altitudes extrêmes d'un carreau d'un demi-bloc (3 × 3 sondages), gardées en mémoire : se recentrer ne resonde que les carreaux nouveaux
var _tiles: Array[Dictionary] = []
func _tile(l: int, k: Vector2i, t: float) -> Vector2:
	var d: Dictionary = _tiles[l]
	var v = d.get(k)
	if v != null: return v
	var lo := INF; var hi := -INF
	for j in 3:
		for i in 3:
			var x := (k.x + i * 0.5) * t; var z := (k.y + j * 0.5) * t; var h: float
			if _h[0].inside(x, z, 38.0): h = _h[0].height(x, z)
			elif _h[1].inside(x, z, 1000.0): h = _h[1].height(x, z)
			else: h = _h[2].height(x, z)
			lo = minf(lo, h); hi = maxf(hi, h)
	if d.size() > 4000: d.clear()
	d[k] = Vector2(lo, hi)
	return d[k]

## boîte englobante d'un bloc, avec une marge selon sa taille
func _bounds(l: int, b: Array, s: float, c: Vector2) -> AABB:
	var r: Rect2i = b[1]; var t := s * Q / 2.0
	var x0 := c.x + r.position.x * s; var z0 := c.y + r.position.y * s; var size := Vector2(r.size) * s
	var i0 := floori(x0 / t); var j0 := floori(z0 / t); var span := Rect2i(i0, j0, ceili((x0 + size.x) / t) - i0, ceili((z0 + size.y) / t) - j0)
	if span != b[2]:                      # mêmes carreaux qu'au recentrage précédent : mêmes altitudes
		var a := INF; var z := -INF
		for j in range(span.position.y, span.end.y):
			for i in range(span.position.x, span.end.x):
				var v := _tile(l, Vector2i(i, j), t)
				a = minf(a, v.x); z = maxf(z, v.y)
		b[2] = span; b[3] = Vector2(a, z)
	var lo: float = b[3].x; var hi: float = b[3].y
	var pad := minf(size.x * 0.22 + 4.0, 900.0); var deep := 400.0 if s > 100.0 else 0.0
	return AABB(Vector3(r.position.x * s, lo - pad - deep, r.position.y * s), Vector3(size.x, hi - lo + 2.0 * pad + deep, size.y)).grow(s * 2.0)

## ombres douces sous les skis et sous le panache (contact.gdshaderinc) : les huit skis les plus proches de l'œil, amis compris
var panache := [Transform3D(), 0.0]      # place, force
var _co := [0, PackedVector4Array(), PackedVector4Array()]
func _ombres(cam: Vector3) -> void:
	var l := []; var sk := PackedVector4Array(); var pa := PackedVector4Array()
	for i in range(SkierBody.contacts.size() - 1, -1, -1):
		var c: Variant = SkierBody.contacts[i]; if not is_instance_valid(c): SkierBody.contacts.remove_at(i); continue
		if c.is_inside_tree() and c.is_visible_in_tree(): var d: float = c.global_position.distance_squared_to(cam); if d < 1500.0: l.append([d, c.global_transform])
	if l.size() > 8: l.sort_custom(func(a, b): return a[0] < b[0]); l.resize(8)
	for e in l: _axes(sk, e[1], 0.0)
	_axes(pa, panache[0], panache[1]); sk.resize(24)
	var n := [l.size(), sk, pa]; if n == _co: return
	_co = n; for m: ShaderMaterial in ([vive] if mats.has(material) else [material, vive]) + mats: _dit_ombres(m)
func _dit_ombres(m: ShaderMaterial) -> void: m.set_shader_parameter("co_nb", _co[0]); m.set_shader_parameter("co_ski", _co[1]); m.set_shader_parameter("co_panache", _co[2])
static func _axes(o: PackedVector4Array, t: Transform3D, w: float) -> void:
	var x := t.basis.x.normalized(); var z := t.basis.z.normalized(); o.append(Vector4(t.origin.x, t.origin.y, t.origin.z, w)); o.append(Vector4(x.x, x.y, x.z, 0.0)); o.append(Vector4(z.x, z.y, z.z, 0.0))

## ce qui est peint à part l'est d'ordinaire du plus loin au plus près : l'inverse évite de peindre ce qu'une bosse va cacher
func _du_pres(cam: Vector3) -> void:
	var c := get_viewport().get_camera_3d(); if c == null: return
	var av := -c.global_basis.z
	for l in LEVELS: for b in rings[l]: if b[0].visible: var mi: MeshInstance3D = b[0]; mi.sorting_offset = 2.0 * av.dot(mi.position + mi.custom_aabb.get_center() - cam)

## recentre les anneaux sur la caméra (alignés sur la maille double de chaque niveau)
func update(cam: Vector3) -> void:
	_ombres(cam)
	var prev_c := Vector2.ZERO
	var prev_e := 0.0
	var moved := false; var un := false
	if trou != _trou:
		_trou = trou; for b in rings[0]: b[0].set_instance_shader_parameter("inner_info", trou); if b[4] != null: b[4].set_instance_shader_parameter("inner_info", trou)
	for l in LEVELS:
		var s := BASE * pow(2.0, l)
		var snap := 2.0 * s
		var c := Vector2(floorf(cam.x / snap + 0.5) * snap, floorf(cam.z / snap + 0.5) * snap)
		var e := N * s * 0.5
		var me := c != _last[l]; var first := _last[l].x == INF
		if me or moved:
			for b in rings[l]:
				var mi: MeshInstance3D = b[0]
				if first: mi.set_instance_shader_parameter("level_info", Vector4(s, e, 0, 0))
				if l > 4: var r: Rect2i = b[1]; mi.visible = Rect2(c + Vector2(r.position) * s, Vector2(r.size) * s).grow(2.0 * s).intersects(Annexe.rect()); if not mi.visible: continue      # tout entier hors de la zone skiable
				if me:
					mi.position = Vector3(c.x, 0.0, c.y); Aisance.saute(mi)
					mi.custom_aabb = _bounds(l, b, s, c)
				mi.set_instance_shader_parameter("inner_info", Vector4(prev_c.x, prev_c.y, prev_e, 0) if l > 0 else trou)
				if b[4] != null: var om: MeshInstance3D = b[4]; om.position = mi.position; om.custom_aabb = mi.custom_aabb; om.set_instance_shader_parameter("level_info", Vector4(s, e, 0, 0)); om.set_instance_shader_parameter("inner_info", mi.get_instance_shader_parameter("inner_info"))
		_last[l] = c
		moved = me; un = un or me
		prev_c = c
		prev_e = e
	if un and bouge.is_valid(): bouge.call()
	if apart: _du_pres(cam)
