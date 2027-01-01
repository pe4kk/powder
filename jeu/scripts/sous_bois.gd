## Sous-bois des forêts serrées, d'après ses photos : arbustes et gaules givrés, brindilles qui percent, troncs couchés sous leur coussin de neige. Autour de l'œil seulement, par cases de 16 m, toujours les mêmes au même endroit.
## Affichage seulement : rien qui arrêterait les skis. Jamais sur une piste, un couloir, un itinéraire ou sous une remontée.
class_name SousBois
extends Node3D
const COTE := 16.0
var portee := 64.0
var _f: Forest
var _hf: HeightField
var _mask: Mask
var _libres := {}
var _gaules: Array[ArrayMesh] = []
var _brins: Array[ArrayMesh] = []
var _troncs: Array[ArrayMesh] = []
var _tas: Array[ArrayMesh] = []
var _mat := ShaderMaterial.new()
var _faites := {}
var _attente: Array[Vector2i] = []
var _ici := Vector2i(1 << 20, 0)

func _init(f: Forest) -> void:
	_f = f; _hf = f._hf; _mask = f._mask; _libres = f._paths(); set_meta("bouge", true)
	var g := RandomNumberGenerator.new(); g.seed = 23
	for k in 5: _gaules.append(_gaule(g, 6, 1.0))
	for k in 3: _brins.append(_gaule(g, 3, 0.55))
	for k in 4: _troncs.append(_tronc(g))
	for k in 5: _tas.append(_coussin(g))
	_mat.shader = load("res://shaders/sous_bois.gdshader"); _mat.set_shader_parameter("sun_core", load("res://data/sun_core.png"))

func regle(p: float, neige: ShaderMaterial, sol: ShaderMaterial) -> void:      # portée en mètres ; 0 : rien
	visible = p > 0.0; portee = p; _mat.set_shader_parameter("fin", p)
	for n in ["snow_sun", "snow_cool"]: _mat.set_shader_parameter(n, neige.get_shader_parameter(n))
	for n in ["ombre_claire", "penombre", "ombrage"]: _mat.set_shader_parameter(n, sol.get_shader_parameter(n))
	_mat.set_shader_parameter("t_grain", load("res://data/grain.png"))
	for k in _faites: for n in _faites[k]: n.queue_free()
	_faites.clear(); _attente.clear(); _ici = Vector2i(1 << 20, 0)

func suit(oeil: Vector3) -> void:
	if not visible: return
	var c := Vector2i(floori(oeil.x / COTE), floori(oeil.z / COTE)); var n := ceili(portee / COTE) + 1
	if c != _ici:
		_ici = c; _attente.clear()
		for k in _faites.keys(): if Vector2(k - c).length() > n + 1.5: for q in _faites[k]: q.queue_free(); _faites.erase(k)
		for i in range(-n, n + 1): for j in range(-n, n + 1): if Vector2(i, j).length() <= n and not _faites.has(c + Vector2i(i, j)): _attente.append(c + Vector2i(i, j))
		_attente.sort_custom(func(a, b): return (a - c).length_squared() > (b - c).length_squared())
	for q in 2: if not _attente.is_empty(): var k: Vector2i = _attente.pop_back(); _faites[k] = _case(k)

func _case(k: Vector2i) -> Array:
	var o := Vector2(k) * COTE; var m := o + Vector2.ONE * COTE * 0.5; var serre := _f.serre(m.x, m.y); if serre < 0.15: return []
	var g := RandomNumberGenerator.new(); g.seed = hash(k) ^ 77; var l := [PackedFloat32Array(), PackedFloat32Array(), PackedFloat32Array(), PackedFloat32Array()]; var ou := Vector3(m.x, _hf.height(m.x, m.y), m.y)
	var nid := o + Vector2(g.randf(), g.randf()) * COTE; var touffu := g.randf() < 0.24      # les arbustes poussent en fourrés, pas partout
	for i in 52:
		var a: Vector2 = nid + Vector2(g.randfn(), g.randfn()) * 2.6 if i < 11 and touffu else o + Vector2(g.randf(), g.randf()) * COTE; var s := 0 if i < 11 and touffu or i == 12 else 1 if i < 23 else 2 if i < 26 else 3; var u := g.randf(); var cap := g.randf() * TAU; var t := g.randf()
		if s == 3: a = nid.lerp(a, 0.35) if i % 3 == 0 else a      # les coussins se touchent par endroits
		if i < 11 and not touffu or s == 2 and u > 0.40 * smoothstep(0.4, 0.9, serre) or s == 1 and u > 0.7 or s == 3 and u > 0.9 * serre or not _ok(a, 5.0 if s == 2 else 3.0): continue
		if s >= 2:      # un coussin ou un tronc couché ne se touche pas : on ne le trouve donc qu'au pied d'un arbre, là où les skis ne passent pas
			var q := _f.nearest(a.x, a.y, 9.0); if q.i < 0 or q.d > 9.0: continue
			var v := a - Vector2(_f.xs[q.i], _f.zs[q.i]); a = Vector2(_f.xs[q.i], _f.zs[q.i]) + v.normalized() * (0.9 if s == 2 else minf(q.d, 0.35 + 0.5 * t))
			if s == 2:
				for z in 8: if not _pris(a, cap): cap += TAU / 16.0
				if not _pris(a, cap): continue
		var h := _hf.height(a.x, a.y); var b: Basis
		if s == 2:
			var n := _hf.normal(a.x, a.y, 3.0); var d := Vector3(cos(cap), 0, sin(cap)); var y1 := _hf.height(a.x + d.x * 2.5, a.y + d.z * 2.5); var y0 := _hf.height(a.x - d.x * 2.5, a.y - d.z * 2.5); d.y = (y1 - y0) / 5.0 + g.randf_range(-0.02, 0.02); d = d.normalized(); var w := d.cross(n).normalized(); var r := g.randf_range(0.17, 0.29)
			b = Basis(d * g.randf_range(4.5, 8.0), w.cross(d) * r, w * r); h = (y0 + y1) * 0.5 - r * 0.25; if absf(_hf.height(a.x, a.y) - (y0 + y1) * 0.5) > 0.22 or absf(d.y) > 0.5: continue      # un creux ou une bosse dessous : il serait en l'air
		elif s == 3: var n := _hf.normal(a.x, a.y, 2.0); var x := n.cross(Vector3(sin(cap), 0, cos(cap))).normalized(); var e := 0.7 + 0.7 * u; b = Basis(x * e * g.randf_range(0.8, 1.35), Vector3(n.x * 0.4, 1, n.z * 0.4) * minf(e * 0.55, 0.75) * g.randf_range(0.55, 1.0), x.cross(n) * e); h -= 0.02
		else: var e := g.randf_range(0.8, 2.3) if s == 0 else g.randf_range(0.35, 0.95); b = Basis(Vector3.UP, cap).scaled(Vector3(e * 0.8, e, e * 0.8)); h -= 0.05
		l[s].append_array(PackedFloat32Array([b.x.x, b.y.x, b.z.x, a.x - ou.x, b.x.y, b.y.y, b.z.y, h - ou.y, b.x.z, b.y.z, b.z.z, a.y - ou.z, t, [0.0, 0.0, 1.0, 2.0][s], 0.0, 0.0]))
	var out := []
	for s in 4:
		if l[s].is_empty(): continue
		var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_custom_data = true; mm.mesh = [_gaules, _brins, _troncs, _tas][s][g.randi() % [5, 3, 4, 5][s]]; mm.instance_count = l[s].size() / 16; mm.buffer = l[s]
		var mi := MultiMeshInstance3D.new(); mi.multimesh = mm; mi.material_override = _mat; mi.position = ou; mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if s == 2 else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; mi.visibility_range_end = portee + 14.0; mi.set_meta("bouge", true); add_child(mi); out.append(mi)
	return out
func _pris(a: Vector2, cap: float) -> bool:      # les deux bouts du tronc couché touchent presque un arbre : personne ne passe entre
	var d := Vector2(cos(cap), sin(cap))
	for k in [-2.8, 2.8]: var q := _f.nearest(a.x + d.x * k, a.y + d.y * k, 9.0); if q.i < 0 or q.d > 2.2: return false
	return true
func _ok(a: Vector2, e: float) -> bool:
	if _libres.has(Vector2i(floori(a.x / 6.0), floori(a.y / 6.0))) or _mask.building(a.x, a.y) > 0.02: return false
	for d in [Vector2(e, 0), Vector2(-e, 0), Vector2(0, e), Vector2(0, -e)]: if _mask.piste(a.x + d.x, a.y + d.y) > 0.04 or _mask.building(a.x + d.x, a.y + d.y) > 0.04: return false
	return true

# COLOR : r neige (1) ou bois (0), g hauteur, b tirage
func _gaule(g: RandomNumberGenerator, n: int, large: float) -> ArrayMesh:
	var v := PackedVector3Array(); var no := PackedVector3Array(); var c := PackedColorArray(); var ix := PackedInt32Array()
	for i in n:
		var a := TAU * (i + g.randf()) / n; var p := Vector3(cos(a), 0, sin(a)) * g.randf() * 0.10; var d := (Vector3(cos(a), 0, sin(a)) * g.randf_range(0.08, 0.5) * large + Vector3.UP).normalized(); var l := g.randf_range(0.55, 1.05); var e := 0.0070 / large * 0.9
		_rame(g, v, no, c, ix, p, d, l, e, 5, 0)
	return _maille(v, no, c, ix)
func _rame(g: RandomNumberGenerator, v: PackedVector3Array, no: PackedVector3Array, c: PackedColorArray, ix: PackedInt32Array, p: Vector3, d: Vector3, l: float, e: float, m: int, niv: int) -> void:
	var teinte := g.randf(); var x := d.cross(Vector3(0.31, 0.2, 0.93)).normalized(); var base := v.size(); var branches := []
	for j in m + 1:
		var t := float(j) / m; var r := e * (1.0 - 0.72 * t)
		for k in 3: var q := x.rotated(d, TAU * k / 3.0); v.append(p + q * r); no.append(q); c.append(Color(0, clampf(p.y, 0, 1), teinte))
		if j < m: for k in 3: var s := base + j * 3; var k2 := (k + 1) % 3; ix.append_array([s + k, s + k2, s + 3 + k, s + k2, s + 3 + k2, s + 3 + k])
		if niv < 2 and j > 0 and j < m: for z in (2 if niv == 0 and j % 2 == 1 else 1): branches.append([p, t])
		p += d * l / m; d = (d + Vector3(g.randfn(), g.randf_range(-0.6, 0.25) if niv else 0.15, g.randfn()) * (0.13 if niv == 0 else 0.24)).normalized()
	for b in branches: var a := g.randf() * TAU; var w := (d * 0.75 + Vector3(cos(a), g.randf_range(-0.1, 0.5), sin(a)) * 0.9).normalized(); _rame(g, v, no, c, ix, b[0], w, l * (0.42 if niv == 0 else 0.45) * (1.15 - 0.6 * b[1]) * g.randf_range(0.6, 1.2), e * 0.55, 2 if niv == 0 else 1, niv + 1)
## tronc couché, de -0,5 à 0,5 en x ; rayon 1 ; sa neige en coussin, qui déborde et se casse par endroits
func _tronc(g: RandomNumberGenerator) -> ArrayMesh:
	var v := PackedVector3Array(); var no := PackedVector3Array(); var c := PackedColorArray(); var ix := PackedInt32Array(); var f := g.randf() * 9.0; const N := 12; const K := 8
	for i in N + 1:
		var t := float(i) / N; var r := 1.0 - 0.45 * t + 0.05 * sin(t * 9.0 + f)
		for k in K + 1: var a := TAU * k / K; var q := Vector3(0, cos(a), sin(a)); v.append(Vector3(t - 0.5, q.y * r + sin(t * 2.6 + f) * 0.35, q.z * r + sin(t * 3.7 + f) * 0.8)); no.append(q); c.append(Color(0, t, float(k) / K))
	for i in N: for k in K: var s := i * (K + 1) + k; ix.append_array([s, s + K + 1, s + 1, s + 1, s + K + 1, s + K + 2])
	var b := v.size(); var M := 7
	for i in N * 2 + 1:
		var t := float(i) / (N * 2); var r := 1.0 - 0.45 * t; var bout := sqrt(clampf(minf(t, 1.0 - t) * 9.0, 0.0, 1.0)); var ep := (1.35 + 0.35 * sin(t * 13.0 + f) + 0.22 * sin(t * 31.0 + f * 2.0)) * bout; var la := (1.28 + 0.16 * sin(t * 17.0 + f * 3.0)) * r * (0.5 + 0.5 * bout)
		for k in M: var u := float(k) / (M - 1) * 2.0 - 1.0; var z := u * la; v.append(Vector3(t - 0.5, r * 0.15 + (r * 0.55 + ep) * pow(1.0 - absf(u) ** 2.6, 0.55) + sin(t * 2.6 + f) * 0.35, z + sin(t * 3.7 + f) * 0.8)); no.append(Vector3(0, 1.0 - 0.75 * absf(u), u * 0.95).normalized()); c.append(Color(1, t, 0.5))
	for i in N * 2: for k in M - 1: var s := b + i * M + k; ix.append_array([s, s + 1, s + M, s + 1, s + M + 1, s + M])
	return _maille(v, no, c, ix)
## coussin de neige posé sur ce qu'elle a recouvert (souche, pierre, arbuste) : rayon 1, hauteur 1, le bord rejoint le sol sans marche
func _coussin(g: RandomNumberGenerator) -> ArrayMesh:
	var v := PackedVector3Array(); var no := PackedVector3Array(); var c := PackedColorArray(); var ix := PackedInt32Array(); const R := 6; const S := 13; var f := g.randf() * 9.0; var o := Vector2(g.randf_range(-0.25, 0.25), g.randf_range(-0.25, 0.25))
	var h := func(p: Vector2) -> float: var a := p.angle(); var r := p.length() * (1.0 + 0.10 * sin(a * 2.0 + f) + 0.07 * sin(a * 3.0 + f * 2.0)); var q := (p - o * (1.0 - r)).length(); return pow(clampf(1.0 - pow(q, 2.2), 0.0, 1.0), 2.0) * (1.0 + 0.10 * sin(p.x * 4.0 + f) * cos(p.y * 3.7 + f))
	for i in R + 1: for k in S + 1:
		var t := float(i) / R; var a := TAU * k / S; var p := Vector2(cos(a), sin(a)) * t; var y: float = h.call(p); const E := 0.04
		v.append(Vector3(p.x, y, p.y)); no.append(Vector3((h.call(p - Vector2(E, 0)) - h.call(p + Vector2(E, 0))) / (2.0 * E), 1.0, (h.call(p - Vector2(0, E)) - h.call(p + Vector2(0, E))) / (2.0 * E)).normalized()); c.append(Color(1, t, 0.5))
	for i in R: for k in S: var s := i * (S + 1) + k; ix.append_array([s, s + S + 1, s + 1, s + 1, s + S + 1, s + S + 2])
	return _maille(v, no, c, ix)
func _maille(v: PackedVector3Array, no: PackedVector3Array, c: PackedColorArray, ix: PackedInt32Array) -> ArrayMesh:
	var a := []; a.resize(Mesh.ARRAY_MAX); a[Mesh.ARRAY_VERTEX] = v; a[Mesh.ARRAY_NORMAL] = no; a[Mesh.ARRAY_COLOR] = c; a[Mesh.ARRAY_INDEX] = ix; var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a); return m
