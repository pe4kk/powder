## Ultra : petits cailloux et touffes d'herbe givrée sur les bosses soufflées par le vent et au pied des barres rocheuses, d'après ses photos des Arcs. Autour de l'œil seulement, par cases de 16 m, toujours les mêmes au même endroit.
## Affichage seulement : aucun n'atteint 30 cm de rayon, taille en dessous de laquelle les rochers du jeu n'arrêtent pas les skis non plus (Rocks._index). Jamais sur une piste ni à moins de 8 m.
class_name Cailloux
extends Node3D

const COTE := 16.0
const PORTEE := 80.0
const HERBE := 62.0
var _r: Rocks
var _hf: HeightField
var _mask: Mask
var _faites := {}      # case -> ses nœuds ([] : rien ici)
var _pierres: Array[ArrayMesh] = []
var _touffes: Array[ArrayMesh] = []
var _mat := ShaderMaterial.new()
var _mat_h := ShaderMaterial.new()
var _ici := Vector2i(1 << 20, 0)
var _attente: Array[Vector2i] = []
var _vent := FastNoiseLite.new()

func _init(r: Rocks) -> void:
	_r = r; _hf = r._hf; _mask = Mask.new("res://data/core_mask_low.png", _hf); set_meta("bouge", true); _vent.seed = 5; _vent.frequency = 1.0 / 70.0; _vent.fractal_octaves = 3
	var g := RandomNumberGenerator.new(); g.seed = 11
	for k in 5: _pierres.append(_pierre(g))
	for k in 3: _touffes.append(_touffe(g))
	_mat_h.shader = load("res://shaders/herbe.gdshader"); _mat_h.set_shader_parameter("sun_core", load("res://data/sun_core.png")); _mat_h.set_shader_parameter("core_h", _hf.texture); _mat_h.set_shader_parameter("fin", HERBE)

func regle(on: bool) -> void:
	visible = on; _fini()
	if not on: for k in _faites: _vide(k)
	if not on: _faites.clear(); _attente.clear(); _ici = Vector2i(1 << 20, 0)

func _vide(k: Vector2i) -> void: for n in _faites[k]: n.queue_free()

## même matière que les blocs de près, réglée à part
func _accorde() -> void:
	var m: ShaderMaterial = _r.mats[Rocks.M_PRES]; if _mat.shader != m.shader: _mat.shader = m.shader
	for u in m.shader.get_shader_uniform_list(): _mat.set_shader_parameter(u.name, m.get_shader_parameter(u.name))
	_mat.set_shader_parameter("plage", Vector2(0.0, 1e6)); _mat.set_shader_parameter("fin", PORTEE); _mat.set_shader_parameter("souffle", 0.44)
	for n in ["snow_sun", "snow_cool"]: _mat_h.set_shader_parameter(n, m.get_shader_parameter(n))

func suit(oeil: Vector3) -> void:
	var c := Vector2i(floori(oeil.x / COTE), floori(oeil.z / COTE))
	if c != _ici:
		_ici = c; _accorde(); _attente.clear(); var n := ceili(PORTEE / COTE) + 1
		for k in _faites.keys(): if Vector2(k - c).length() > n + 1.5: _vide(k); _faites.erase(k)
		for i in range(-n, n + 1): for j in range(-n, n + 1):
			var k := c + Vector2i(i, j); if Vector2(i, j).length() <= n and not _faites.has(k): _attente.append(k)
		for k in _faites: _ombre(k)
		_attente.sort_custom(func(a, b): return (a - c).length_squared() > (b - c).length_squared())
	if _job >= 0:
		if not WorkerThreadPool.is_task_completed(_job): return
		_fini(); for k in _prets: if not _faites.has(k) and Vector2(k - c).length() <= PORTEE / COTE + 3.5: _faites[k] = _place(_prets[k]); _ombre(k)
	if _attente.is_empty(): return
	var l: Array[Vector2i] = []; while l.size() < 12 and not _attente.is_empty(): var k: Vector2i = _attente.pop_back(); if not _faites.has(k): l.append(k)
	_prets = {}; _job = WorkerThreadPool.add_task(func(): for k in l: _prets[k] = _case(k), true)      # sur un autre cœur : une case demande 2 à 5 ms

var _job := -1
var _prets := {}
func _fini() -> void:
	if _job >= 0: WorkerThreadPool.wait_for_task_completion(_job); _job = -1
## ombres de près seulement : chaque passe les redessine, et à 30 m celle d'un caillou ne fait plus que deux points
func _ombre(k: Vector2i) -> void:
	for n in _faites[k]: if n.material_override == _mat: n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if (k - _ici).length_squared() < 4 else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
func _exit_tree() -> void: _fini()

## Combien de cailloux ici, de 0 à 1. Sa règle (2026-12-31) : nombreux sur les falaises et les pentes très raides, très rares ailleurs en hors-piste, aucun sur les pistes
func dose(x: float, z: float) -> float:
	var n := _hf.normal(x, z, 6.0); if n.y < 0.38 or n.y > 0.985 or _mask.building(x, z) > 0.02 or _mask.forest(x, z) > 0.55: return 0.0
	for d in [Vector2.ZERO, Vector2(9, 0), Vector2(-9, 0), Vector2(0, 9), Vector2(0, -9), Vector2(5, 5), Vector2(-5, -5)]: if _mask.piste(x + d.x, z + d.y) > 0.04: return 0.0
	var h := _hf.height(x, z); var bosse := h - (_hf.height(x + 14, z) + _hf.height(x - 14, z) + _hf.height(x, z + 14) + _hf.height(x, z - 14)) * 0.25; var v := _vent.get_noise_2d(x, z)
	var raide := 1.0 - smoothstep(0.74, 0.84, n.y)      # plein à partir de 42 degrés, plus rien sous 33
	var souffle := maxf(raide * smoothstep(0.1, 0.8, bosse) * smoothstep(-0.05, 0.12, v), smoothstep(0.7, 1.5, bosse) * smoothstep(0.38, 0.46, v) * 0.35)
	var pied := 0.0; var g := Vector2i(floori(x / Rocks.GCELL), floori(z / Rocks.GCELL))
	for i in range(-1, 2): for j in range(-1, 2):
		for id in _r._grid.get(g + Vector2i(i, j), PackedInt32Array()):
			var e := Vector2(_r.xs[id] - x, _r.zs[id] - z).length(); var t: float = _r.rs[id]; if t > 1.0: pied = maxf(pied, 1.0 - smoothstep(t * 1.3, t * 1.5 + lerpf(2.0, 6.0, raide), e))
	return clampf(maxf(souffle, pied * lerpf(smoothstep(0.1, 0.3, v) * 0.15, smoothstep(-0.2, 0.08, v), raide)), 0.0, 1.0)

func _case(k: Vector2i) -> Array:
	var g := RandomNumberGenerator.new(); g.seed = hash(k); var o := Vector2(k) * COTE; var m := o + Vector2.ONE * COTE * 0.5
	var ds := []; var tout := 0.0      # la dose change lentement : seize mesures par case suffisent
	for i in 4: for j in 4: ds.append(dose(o.x + (i + 0.5) * 4.0, o.y + (j + 0.5) * 4.0)); tout += ds[-1]
	if tout < 0.15: return []
	var hm := _hf.height(m.x, m.y); var ou := Vector3(m.x, hm, m.y); var p := PackedFloat32Array(); var t := PackedFloat32Array(); var amas := []
	for i in 9: amas.append(o + Vector2(g.randf(), g.randf()) * COTE)
	for i in 1100:
		var a: Vector2 = o + Vector2(g.randf(), g.randf()) * COTE; var herbe := i % 8 == 7
		if g.randf() < 0.82: a = amas[g.randi() % 9] + Vector2(g.randfn(), g.randfn()) * (1.1 if herbe else 1.5)      # en groupes, comme sur les photos : jamais un semis régulier
		var c := ((a - o) / 4.0).floor(); if g.randf() > ds[clampi(int(c.x), 0, 3) * 4 + clampi(int(c.y), 0, 3)]: continue
		var n := _hf.normal(a.x, a.y, 1.5); var h := _hf.height(a.x, a.y); var cap := g.randf() * TAU
		if herbe:
			var r := g.randf_range(0.4, 0.85); var b := _repere(n.lerp(Vector3.UP, 0.4), cap).scaled_local(Vector3(r, r * g.randf_range(0.7, 1.1), r)); t.append_array(_ligne(b, Vector3(a.x, h - 0.03, a.y) - ou, g.randf(), 0.0))
		else:
			var r := 0.035 + 0.155 * pow(g.randf(), 1.9); var b := _repere(n, cap) * Basis(Vector3(g.randf() - 0.5, 0, g.randf() - 0.5).normalized(), g.randf_range(0.1, 0.75)); var f := r * g.randf_range(0.0, 0.22)
			p.append_array(_ligne(b.scaled_local(Vector3.ONE * r), Vector3(a.x, h - f, a.y) - ou, 0.8 + g.randf() * 1.3, f))
	return [p, t, ou, g.randi() % 5, g.randi() % 3]

func _place(e: Array) -> Array:
	var l := []; if e.is_empty(): return l
	if not e[0].is_empty(): l.append(_pose(_pierres[e[3]], e[0], _mat, e[2], true))
	if not e[1].is_empty(): l.append(_pose(_touffes[e[4]], e[1], _mat_h, e[2], false))
	return l

func _repere(up: Vector3, cap: float) -> Basis: up = up.normalized(); var x := up.cross(Vector3(sin(cap), 0, cos(cap))).normalized(); return Basis(x, up, x.cross(up))
func _ligne(b: Basis, o: Vector3, teinte: float, f: float) -> PackedFloat32Array: return PackedFloat32Array([b.x.x, b.y.x, b.z.x, o.x, b.x.y, b.y.y, b.z.y, o.y, b.x.z, b.y.z, b.z.z, o.z, teinte, 0.0, 0.0, f])
func _pose(me: ArrayMesh, l: PackedFloat32Array, mat: Material, ou: Vector3, ombre: bool) -> MultiMeshInstance3D:
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_custom_data = true; mm.mesh = me; mm.instance_count = l.size() / 16; mm.buffer = l
	var mi := MultiMeshInstance3D.new(); mi.multimesh = mm; mi.material_override = mat; mi.position = ou; mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if ombre else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; mi.visibility_range_end = PORTEE + 12.0; mi.set_meta("bouge", true); add_child(mi); return mi

## éclat de schiste : plaque anguleuse, dessus en biais
func _pierre(g: RandomNumberGenerator) -> ArrayMesh:
	var n := g.randi_range(5, 7); var v := PackedVector3Array(); var c := PackedColorArray(); var ix := PackedInt32Array(); var al := g.randf_range(0.5, 0.8); var ep := g.randf_range(0.28, 0.55); var bi := Vector2(g.randfn(), g.randfn()) * 0.16
	for e in 3:
		for i in n:
			var a := TAU * (i + g.randf_range(-0.28, 0.28)) / n; var q: float = [0.95, 1.0, 0.72][e] * g.randf_range(0.86, 1.1); var p := Vector2(cos(a) * q, sin(a) * q * al); v.append(Vector3(p.x, [-0.45, ep * 0.35, ep][e] + (p.dot(bi) if e > 0 else 0.0), p.y)); c.append(Color([0.35, 0.8, 1.0][e], 0, 0))
	for e in 2: for i in n: var j := (i + 1) % n; var b: int = e * n; ix.append_array([b + i, b + j, b + n + i, b + j, b + n + j, b + n + i])
	for i in range(1, n - 1): ix.append_array([2 * n, 2 * n + i, 2 * n + i + 1])
	return _maille(v, c, ix)
func _touffe(g: RandomNumberGenerator) -> ArrayMesh:
	var v := PackedVector3Array(); var c := PackedColorArray(); var ix := PackedInt32Array()
	for i in 64:
		var a := g.randf() * TAU; var d := Vector3(cos(a), 0, sin(a)); var pied := d * g.randf() * 0.13; var l := g.randf_range(0.14, 0.34); var pen := g.randf_range(0.25, 1.1); var w := Vector3(-d.z, 0, d.x) * g.randf_range(0.003, 0.007); var cl := g.randf()
		var m := pied + (d * sin(pen * 0.5) + Vector3.UP * cos(pen * 0.5)) * l * 0.55; var b := m + (d * sin(pen * 1.5) + Vector3.UP * cos(pen * 1.5)) * l * 0.5; var k := v.size()
		v.append_array([pied - w, pied + w, m - w * 0.8, m + w * 0.8, b]); for h in [0.0, 0.0, 0.5, 0.5, 1.0]: c.append(Color(h, cl, 0))
		ix.append_array([k, k + 1, k + 2, k + 1, k + 3, k + 2, k + 2, k + 3, k + 4])
	return _maille(v, c, ix)
func _maille(v: PackedVector3Array, c: PackedColorArray, ix: PackedInt32Array) -> ArrayMesh:
	var n := PackedVector3Array(); for p in v: n.append((p * Vector3(1, 0.4, 1) + Vector3(0, 0.1, 0)).normalized())
	var a := []; a.resize(Mesh.ARRAY_MAX); a[Mesh.ARRAY_VERTEX] = v; a[Mesh.ARRAY_NORMAL] = n; a[Mesh.ARRAY_COLOR] = c; a[Mesh.ARRAY_INDEX] = ix; var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a); return m
