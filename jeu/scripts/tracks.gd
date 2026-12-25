## Traces de skis creusées : rubans continus par paquets de 256 segments. Chaque paquet a sa place réservée dès le départ :
## un ajout n'envoie que le nouveau segment. Éclairées selon le soleil dans le shader.
class_name Tracks
extends Node3D

const BATCH := 256
var max_batches := 60
const LOIN := 420.0                    # au-delà, une trace ne se voit plus (tracks.gdshader) : elle n'est plus dessinée
const LONG := 2.4                      # en ligne droite, un seul segment s'allonge jusque-là au lieu d'en ajouter tous les 30 cm : huit fois moins de place, donc des traces qui restent
var material: ShaderMaterial
var _batches: Array[MeshInstance3D] = []
var _cur: MeshInstance3D
var _box := AABB()
var _n := 0
var _last := {}      # clé -> dernier point
var _seg := {}       # clé -> segment qu'on peut encore allonger : {m, i, p : départ, a, b, l : [largeur, force], mid : points avalés}
var _edge := {}      # clé -> [gauche, droite] du segment précédent
var min_step := 0.3
var mien := false      # nos traces : en poudreuse, elles laissent la place au sillon creusé

func _init(sun_dir: Vector3) -> void:
	material = ShaderMaterial.new()
	material.shader = load("res://shaders/tracks.gdshader")
	material.set_shader_parameter("sun_dir", sun_dir.normalized())
	_new_batch()

## même matière que d'autres traces
func partage(m: ShaderMaterial) -> void:
	material = m; for b in _batches: b.material_override = m

func _new_batch() -> void:
	if _cur != null: _cur.visibility_range_end = LOIN + _box.size.length() * 0.5
	_n = 0; _box = AABB()
	if _batches.size() >= max_batches:      # le plus ancien paquet resservira : vidé, puis rempli à nouveau
		_cur = _batches.pop_front(); _cur.visibility_range_end = 0.0; for k in _seg.keys(): if _seg[k].m == _cur: _seg.erase(k)
		var zero := PackedByteArray(); zero.resize(BATCH * 72 + 72); (_cur.mesh as ArrayMesh).surface_update_vertex_region(0, 0, zero)
	else:
		var arr := []; arr.resize(Mesh.ARRAY_MAX); var p := PackedVector3Array(); var u := PackedVector2Array(); p.resize(BATCH * 6 + 6); u.resize(BATCH * 6 + 6)
		arr[Mesh.ARRAY_VERTEX] = p; arr[Mesh.ARRAY_TEX_UV] = u; arr[Mesh.ARRAY_TEX_UV2] = u; var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		_cur = MeshInstance3D.new(); _cur.mesh = m; _cur.material_override = material; _cur.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(_cur); if mien: _cur.set_instance_shader_parameter("mien", 1.0)
	_cur.visible = false; _batches.append(_cur)

func reset(key := 0) -> void:
	_last.erase(key * 2); _last.erase(key * 2 + 1); _seg.erase(key * 2); _seg.erase(key * 2 + 1); _edge.erase(key * 2); _edge.erase(key * 2 + 1)

## poudre : part de poudreuse, 0 sur piste. points : un point par ski ; side : vecteur latéral horizontal ; width en m ; strength 0..1
func add(points: Array, side: Vector3, width: float, strength: float, key := 0, poudre := 0.0) -> void:
	var first := _n; var pos := PackedVector3Array(); var uv := PackedFloat32Array()
	side = Vector3(side.x, 0, side.z).normalized(); var su := side * (1.0 + poudre)
	for s in points.size():
		var slot: int = key * 2 + s
		var p: Vector3 = points[s] + Vector3(0, 0.03, 0)
		if not _last.has(slot):
			_last[slot] = p; _edge.erase(slot); _seg.erase(slot); continue
		var prev: Vector3 = _last[slot]
		var d2 := prev.distance_squared_to(p)
		if d2 < min_step * min_step: continue
		if d2 > 36.0:
			_last[slot] = p; _edge.erase(slot); _seg.erase(slot); continue
		var w := width * 0.5
		if _seg.has(slot) and _allonge(_seg[slot], p, side, width, strength, 1.0 + poudre):
			_edge[slot] = [p - side * w, p + side * w]; _last[slot] = p; continue
		var a: Vector3; var b: Vector3
		if _edge.has(slot):
			a = _edge[slot][0]; b = _edge[slot][1]
		else:
			a = prev - side * w; b = prev + side * w
		var c := p - side * w
		var e := p + side * w
		for q in [[a, -1.0], [b, 1.0], [c, -1.0], [b, 1.0], [e, 1.0], [c, -1.0]]:
			pos.append(q[0]); uv.append(q[1]); uv.append(strength); uv.append(su.x); uv.append(su.z)
		_edge[slot] = [c, e]; _seg[slot] = {"m": _cur, "i": _n, "p": prev, "a": a, "b": b, "l": [width, strength, 1.0 + poudre], "mid": [p]}
		_last[slot] = p
		_n += 1
	if pos.size() > 0:      # par segment : 6 sommets de 12 octets, et 6 fois 16 octets de coordonnées
		var m := _cur.mesh as ArrayMesh; m.surface_update_vertex_region(0, first * 72, pos.to_byte_array()); m.surface_update_attribute_region(0, first * 96, uv.to_byte_array())
		if first == 0: _box = AABB(pos[0], Vector3.ZERO)
		for q in pos: _box = _box.expand(q)
		_cur.custom_aabb = _box; _cur.visible = true
		if _n >= BATCH: _new_batch()

## tout droit, même largeur, même neige : le dernier segment s'étire jusqu'à p. Faux si la trace s'écarterait de plus d'un centimètre et demi de ce que les skis ont suivi
func _allonge(g: Dictionary, p: Vector3, side: Vector3, width: float, strength: float, lon: float) -> bool:
	if absf(width - g.l[0]) > 0.015 or absf(strength - g.l[1]) > 0.06: return false
	var d: Vector3 = p - g.p; var l2 := d.length_squared()
	if l2 > LONG * LONG or l2 < 0.01: return false
	for q: Vector3 in g.mid:
		var h: float = (q - g.p).dot(d) / l2
		if h > 1.0 or h < 0.0 or (g.p + d * h).distance_squared_to(q) > 0.000225: return false
	g.mid.append(p); var w := width * 0.5; var c := p - side * w; var e := p + side * w; var pos := PackedVector3Array([g.a, g.b, c, g.b, e, c]); var uv := PackedFloat32Array()
	for x in [-1.0, 1.0, -1.0, 1.0, 1.0, -1.0]: uv.append(x); uv.append(strength); uv.append(side.x * lon); uv.append(side.z * lon)
	var mi: MeshInstance3D = g.m; var m := mi.mesh as ArrayMesh; m.surface_update_vertex_region(0, g.i * 72, pos.to_byte_array()); m.surface_update_attribute_region(0, g.i * 96, uv.to_byte_array())
	mi.custom_aabb = mi.custom_aabb.expand(c).expand(e); if mi == _cur: _box = mi.custom_aabb
	return true
