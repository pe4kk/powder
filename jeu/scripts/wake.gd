## Sillons laissés dans la poudreuse : la mémoire de tout ce qui a été creusé (2,5 km et plus). Au-delà du carré de neige vive (neige_vive.gd), un ruban posé au sol les montre avec leur vrai profil (sillage.gdshader) ;
## quand on revient à côté, les mêmes morceaux sont redessinés dans l'image des creux (rappel.gdshader) et la neige se recreuse pour de bon.
## Morceaux de 32 tranches (une tous les 40 cm), à la place réservée d'avance.
class_name Wake
extends Node3D

const PAS := 0.4
const PART := 32
const KEEP := 260
const COLS := 9
const FORMAT := (Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT) | (Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT)
var fin := false: set = _finesse      # Haute : ombre d'un bord sur le fond, mottes
var _mat: ShaderMaterial
var _core: HeightField
var _parts: Array[MeshInstance3D] = []
var _box := AABB()
var _n := 0
var _coupe := true
var _last := Vector2.INF
var _ix := PackedInt32Array()
var _code := ""

func _init(core: HeightField, sun_core: Texture2D) -> void:
	_core = core; _code = (load("res://shaders/sillage.gdshader") as Shader).code
	_mat = ShaderMaterial.new(); _mat.render_priority = -1; _mat.set_shader_parameter("sun_core", sun_core); _mat.set_shader_parameter("core_h", core.texture); fin = false
	for j in PART: for i in COLS - 1: var a := j * COLS + i; _ix.append_array(PackedInt32Array([a, a + 1, a + COLS, a + 1, a + COLS + 1, a + COLS]))
	_part()

func _finesse(on: bool) -> void:
	if _mat.shader != null and on == fin: return
	fin = on; var s := Shader.new(); s.code = _code if on else _code.replace("shader_type spatial;", "shader_type spatial;\n#define LEGER"); _mat.shader = s

func _part() -> void:
	var p: MeshInstance3D; _n = 0; _coupe = true
	if _parts.size() >= KEEP: p = _parts.pop_front()      # le plus ancien resservira
	else:
		var arr := []; arr.resize(Mesh.ARRAY_MAX); var nb := (PART + 1) * COLS; var v := PackedVector3Array(); var u := PackedVector2Array(); var c := PackedFloat32Array(); v.resize(nb); u.resize(nb); c.resize(nb * 4)
		arr[Mesh.ARRAY_VERTEX] = v; arr[Mesh.ARRAY_TEX_UV] = u; arr[Mesh.ARRAY_CUSTOM0] = c; arr[Mesh.ARRAY_CUSTOM1] = c; arr[Mesh.ARRAY_INDEX] = _ix; var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr, [], {}, FORMAT)
		p = MeshInstance3D.new(); p.mesh = m; p.material_override = _mat; p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; p.visibility_range_end = 220.0; add_child(p)
	p.visible = false; _parts.append(p)

## plus de suite avec la tranche précédente (saut, téléportation)
func cut() -> void: _coupe = true; _last = Vector2.INF

## t : tranche de neige_vive.gd (o : milieu, d : sens de la marche, s : écart et demi-largeur de chaque ski, n : profondeur, bourrelets) ; chute : creusée par le corps
func trace(t: Dictionary, chute := false) -> void:
	var o: Vector2 = t.o; var d := o.distance_to(_last)
	if d < PAS: return
	if d > 6.0: _coupe = true
	if _coupe and _n > 1: _part()
	elif _coupe: _n = 0
	var k: Vector4 = t.n; var s: Vector4 = t.s; if _coupe: k = Vector4.ZERO      # un sillon commence à fleur de neige
	var x := Vector2(t.d.y, -t.d.x); var g0 := minf(s.x - s.y, s.z - s.w); var g1 := maxf(s.x + s.y, s.z + s.w); var c0 := 0.14 + 0.5 * k.y; var c1 := 0.14 + 0.5 * k.z
	var v := PackedVector3Array(); var a := PackedFloat32Array(); var j := 0
	for w: float in [g0 - c0 - 0.55, g0 - c0 - 0.16, g0 - c0, g0, (g0 + g1) * 0.5, g1, g1 + c1, g1 + c1 + 0.16, g1 + c1 + 0.55]:
		var q := o + x * w; var h := _core.height(q.x, q.y) + 0.012 + (0.62 * (k.y if j < 4 else k.z) if j == 2 or j == 6 else 0.0); v.append(Vector3(q.x, q.y, h)); j += 1
		a.append_array(PackedFloat32Array([w, 0.0, s.x, s.y, s.z, s.w, k.x, k.y, k.z, 1.0 if chute else 0.0]))
	_pose(v, a); _coupe = false; _last = o
	if _n > PART: _part(); _coupe = false; _pose(v, a)      # la suite reprend exactement là

func _pose(v: PackedVector3Array, a: PackedFloat32Array) -> void:
	if _n == 0: _box = AABB(Vector3(v[0].x, v[0].z, v[0].y), Vector3.ZERO)
	for q in v: _box = _box.expand(Vector3(q.x, q.z, q.y))
	var p := _parts[-1]; var m := p.mesh as ArrayMesh; var vb := v.to_byte_array(); var ab := a.to_byte_array(); var vt := PackedByteArray(); var at := PackedByteArray()
	for i in PART + 1 - _n: vt.append_array(vb); at.append_array(ab)      # les tranches à venir sont repliées sur celle-ci
	m.surface_update_vertex_region(0, _n * vb.size(), vt); m.surface_update_attribute_region(0, _n * ab.size(), at)
	_n += 1; p.custom_aabb = _box.grow(0.4); p.visible = _n > 1

## morceaux qui touchent un carré du monde (milieu c, demi-côté d) : [maillage, …]
var anciens: MemoireNeige              # sillons gardés d'une partie à l'autre
func autour(c: Vector2, d: float) -> Array:
	var o := anciens.autour(c, d) if anciens != null else []; var r := Rect2(c - Vector2(d, d), Vector2(d, d) * 2.0)
	for p in _parts: if p.visible and r.intersects(Rect2(p.custom_aabb.position.x, p.custom_aabb.position.z, p.custom_aabb.size.x, p.custom_aabb.size.z)): o.append(p.mesh)
	return o

## m : milieu et demi-côté du carré de neige vive : dedans, le ruban s'efface
func carre(m: Vector4) -> void: _mat.set_shader_parameter("carre", m)
