## Mini tunnel entre le haut de Combettes et la fin de Mont-Blanc, sous la piste Cachette (data/tunnel.json, tools/make_lieux.py).
## Le sol y a deux étages : HeightField répond celui du dessous tant que le skieur est entré par un portail (« sous »), celui de la piste sinon.
class_name Tunnel
extends Node3D

var a := Vector2.ZERO; var b := Vector2.ZERO      # milieu des deux portails, haut puis bas
var t := Vector2.RIGHT; var n := Vector2.DOWN     # le long du tunnel, et en travers
var long := 0.0; var ya := 0.0; var yb := 0.0; var l := 3.0; var h := 3.6      # longueur, hauteur du sol à chaque bout, demi-largeur, hauteur sous plafond
var hf: HeightField

func _init(c: HeightField) -> void:
	hf = c; var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/tunnel.json"))
	a = Vector2(d.a[0], d.a[1]); b = Vector2(d.b[0], d.b[1]); long = a.distance_to(b); t = (b - a) / long; n = Vector2(-t.y, t.x); ya = d.ya; yb = d.yb; l = d.l; h = d.h

func dedans(x: float, z: float) -> bool:
	var u := (x - a.x) * t.x + (z - a.y) * t.y; return u > -1.0 and u < long + 1.0 and absf((x - a.x) * n.x + (z - a.y) * n.y) < l + 0.6
func sol(x: float, z: float) -> float: return lerpf(ya, yb, clampf(((x - a.x) * t.x + (z - a.y) * t.y) / long, 0.0, 1.0))

## au début de chaque pas du skieur : entré par un portail, il y reste jusqu'à l'autre bout ; il ne traverse pas le plafond
func suit(s: Skier) -> void:
	if not dedans(s.pos.x, s.pos.z): hf.sous = false; return
	var y := sol(s.pos.x, s.pos.z)
	if not hf.sous: hf.sous = s.pos.y < y + 2.4
	elif s.pos.y > y + h - 1.9: s.pos.y = y + h - 1.9; s.vel.y = minf(s.vel.y, 0.0)

## la caméra reste entre les murs et sous le plafond
func camera(c: Vector3, p: Vector3) -> Vector3:
	var q := Vector2(c.x, c.z) - a; var u := q.dot(t); var v := q.dot(n); var bord := l - 0.5
	if u < -3.0 or u > long + 3.0: return c
	var w := a + t * u + n * clampf(v, -bord, bord); var y := sol(w.x, w.y); return Vector3(w.x, clampf(c.y, y + 1.0, y + h - 0.45), w.y)

func build(tex: Dictionary, st: Node) -> void:
	var m := SurfaceTool.new(); m.begin(Mesh.PRIMITIVE_TRIANGLES); var s := SurfaceTool.new(); s.begin(Mesh.PRIMITIVE_TRIANGLES); var so_ := SurfaceTool.new(); so_.begin(Mesh.PRIMITIVE_TRIANGLES); var lu := SurfaceTool.new(); lu.begin(Mesh.PRIMITIVE_TRIANGLES)
	var N := 12; var gris := Color(0.50, 0.49, 0.47); var bl := Color(0.84, 0.88, 0.94)
	var coupe := [[-l, -0.4], [-l, h - 0.9], [-l + 0.9, h], [l - 0.9, h], [l, h - 0.9], [l, -0.4]]      # coins du plafond coupés
	for i in N:
		var u0 := long * i / N; var u1 := long * (i + 1) / N; var o0 := _ombre(u0); var o1 := _ombre(u1)
		for k in coupe.size() - 1:
			var c: Array = coupe[k]; var d: Array = coupe[k + 1]; var bas := 0.72 if k in [0, 4] else 0.55
			_quad(m, [_p(u0, c[0], c[1]), _p(u0, d[0], d[1]), _p(u1, d[0], d[1]), _p(u1, c[0], c[1])], [gris * (o0 * bas), gris * (o0 * 0.6), gris * (o1 * 0.6), gris * (o1 * bas)])
		if i % 2 == 1:      # éclairé, comme le vrai : de petites lampes au plafond
			var u := u0; _quad(lu, [_p(u - 0.5, -0.09, h - 0.02), _p(u + 0.5, -0.09, h - 0.02), _p(u + 0.5, 0.09, h - 0.02), _p(u - 0.5, 0.09, h - 0.02)], [Color.WHITE, Color.WHITE, Color.WHITE, Color.WHITE])
	for i in 16:      # neige tassée au sol, qui dépasse un peu dehors
		var u0 := -2.6 + (long + 5.2) * i / 16; var u1 := -2.6 + (long + 5.2) * (i + 1) / 16
		for j in 4:
			var v0 := -l + l * 0.5 * j; var v1 := v0 + l * 0.5; var e := 0.0 if i > 0 and i < 15 else -0.10
			var y := func(u: float) -> float: return 0.015 if u > -1.0 and u < long + 1.0 else -0.06
			_quad(so_, [_p(u0, v0, y.call(u0)), _p(u1, v0, y.call(u1)), _p(u1, v1, y.call(u1)), _p(u0, v1, y.call(u0))], [bl * _ombre(u0), bl * _ombre(u1), bl * _ombre(u1), bl * _ombre(u0)])
	var so: Solids = st.solids
	for bout in 2:      # portails : mur de tête, retour sur la neige du dessus, murs en aile qui s'abaissent
		var f := func(u: float) -> float: return u if bout == 0 else long - u
		var L := l + 2.6; var H := h + 1.12
		for sd: float in [-1.0, 1.0]:
			_bloc(m, f.call(-0.35), f.call(7.4), sd * l, sd * L, -0.8, H, gris)      # joues
			_aile(m, so, bout, sd, gris)
		_bloc(m, f.call(-0.35), f.call(7.4), -l, l, h, H, gris)
		_bloc(s, f.call(-0.30), f.call(7.6), -L - 0.1, L + 0.1, H, H + 0.16, Color(1, 0, 0))      # neige posée dessus
	for i in 6:
		var u := long * (i + 0.5) / 6.0; var c := a + t * u; var y := lerpf(ya, yb, (i + 0.5) / 6.0)
		for sd: float in [-1.0, 1.0]: so.box(Transform3D(Basis(Vector3(t.x, 0, t.y), Vector3.UP, Vector3(t.x, 0, t.y).cross(Vector3.UP)), Vector3(c.x + n.x * sd * (l + 0.5), y, c.y + n.y * sd * (l + 0.5))), Vector2.ZERO, Vector2(long / 12.0 + 0.4, 0.5), -1.0, h, "Mur !")
	var mat := StandardMaterial3D.new(); mat.vertex_color_use_as_albedo = true; mat.vertex_color_is_srgb = true; mat.roughness = 0.95; mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.uv1_triplanar = true; mat.uv1_world_triplanar = true; mat.uv1_scale = Vector3.ONE * 0.35; mat.albedo_texture = _beton()
	var ne := ShaderMaterial.new(); ne.shader = load("res://shaders/parc.gdshader"); ne.set_shader_parameter("sun_core", tex.sun_core)
	var sl := StandardMaterial3D.new(); sl.vertex_color_use_as_albedo = true; sl.roughness = 0.9; sl.cull_mode = BaseMaterial3D.CULL_DISABLED
	var la := StandardMaterial3D.new(); la.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; la.albedo_color = Color(1.0, 0.86, 0.62) * 1.5; la.cull_mode = BaseMaterial3D.CULL_DISABLED
	for e in [[m, mat], [s, ne], [so_, sl], [lu, la]]:
		(e[0] as SurfaceTool).generate_normals(); var mi := MeshInstance3D.new(); mi.mesh = e[0].commit(); mi.material_override = e[1]; mi.visibility_range_end = 900.0; add_child(mi)
		if e[1] == ne: mi.set_instance_shader_parameter("cotes", Vector4(0, 0, 0, 0)); mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for i in 3:
		var o := OmniLight3D.new(); o.position = _p(long * (i + 0.5) / 3.0, 0.0, h - 0.5); o.omni_range = 9.0; o.light_energy = 0.9; o.light_color = Color(1.0, 0.84, 0.62); o.distance_fade_enabled = true; o.distance_fade_begin = 60.0; o.distance_fade_length = 20.0; add_child(o)

## jour qui entre par les deux bouts
func _ombre(u: float) -> float: return 0.20 + 0.66 * exp(-maxf(minf(u, long - u), 0.0) / 5.0)
func _p(u: float, v: float, y: float) -> Vector3: var c := a + t * u + n * v; return Vector3(c.x, lerpf(ya, yb, clampf(u / long, 0.0, 1.0)) + y, c.y)
func _quad(m: SurfaceTool, p: Array, c: Array) -> void:
	for k in [0, 1, 2, 0, 2, 3]: m.set_color(c[k]); m.set_uv(Vector2(0.5, 0.5)); m.set_uv2(Vector2(1, 0)); m.add_vertex(p[k])
func _bloc(m: SurfaceTool, u0: float, u1: float, v0: float, v1: float, y0: float, y1: float, c: Color) -> void:
	var q := func(u: float, v: float, y: float) -> Vector3: var w := a + t * u + n * v; return Vector3(w.x, (ya if absf(u) < long * 0.5 else yb) + y, w.y)
	var uu := [u0, u1]; var vv := [v0, v1]; var yy := [y0, y1]; var k := [c, c, c, c]
	for i in 2:
		_quad(m, [q.call(uu[i], v0, y0), q.call(uu[i], v1, y0), q.call(uu[i], v1, y1), q.call(uu[i], v0, y1)] if (i == 1) == (u1 > u0) == (v1 > v0) else [q.call(uu[i], v0, y1), q.call(uu[i], v1, y1), q.call(uu[i], v1, y0), q.call(uu[i], v0, y0)], k)
		_quad(m, [q.call(u0, vv[i], y0), q.call(u1, vv[i], y0), q.call(u1, vv[i], y1), q.call(u0, vv[i], y1)] if (i == 0) == (u1 > u0) == (v1 > v0) else [q.call(u0, vv[i], y1), q.call(u1, vv[i], y1), q.call(u1, vv[i], y0), q.call(u0, vv[i], y0)], k)
		if i == 1: _quad(m, [q.call(u0, v0, y1), q.call(u0, v1, y1), q.call(u1, v1, y1), q.call(u1, v0, y1)] if (u1 > u0) != (v1 > v0) else [q.call(u1, v0, y1), q.call(u1, v1, y1), q.call(u0, v1, y1), q.call(u0, v0, y1)], k)

## mur en aile : il part du portail vers le dehors, s'écarte et s'abaisse avec le talus
func _aile(m: SurfaceTool, so: Solids, bout: int, sd: float, c: Color) -> void:
	var sens := -1.0 if bout == 0 else 1.0; var o := 0.0 if bout == 0 else long; var y := ya if bout == 0 else yb; var K := 5
	for i in K:
		var r0 := 11.0 * i / K; var r1 := 11.0 * (i + 1) / K; var p := []
		for r: float in [r0, r1]:
			var w := a + t * (o + sens * (0.3 + r)) + n * sd * (l + 0.15 + r * 0.24); var haut := minf(lerpf(h + 1.0, 0.5, r / 11.0), maxf(hf.height(w.x + n.x * sd * 2.4, w.y + n.y * sd * 2.4) - y + 0.35, 0.3)); var e := w + n * sd * 0.45
			p.append([Vector3(w.x, y - 0.8, w.y), Vector3(w.x, y + haut, w.y), Vector3(e.x, y + haut, e.y), Vector3(e.x, y - 0.8, e.y)])
		for k in 3: _quad(m, [p[0][k], p[0][k + 1], p[1][k + 1], p[1][k]] if (sd > 0.0) == (sens > 0.0) else [p[1][k], p[1][k + 1], p[0][k + 1], p[0][k]], [c, c, c, c])
		if i == K - 1: _quad(m, [p[1][0], p[1][1], p[1][2], p[1][3]], [c, c, c, c])
		var mi: Vector3 = (p[0][0] + p[1][3]) * 0.5; var d: Vector3 = p[1][0] - p[0][0]; d.y = 0.0; d = d.normalized(); so.box(Transform3D(Basis(d, Vector3.UP, d.cross(Vector3.UP)), Vector3(mi.x, y, mi.z)), Vector2.ZERO, Vector2(11.0 / K * 0.52, 0.22), -0.8, minf(p[0][1].y, p[1][1].y) - y, "Mur !")

func _beton() -> ImageTexture:
	var f := FastNoiseLite.new(); f.seed = 4; f.frequency = 0.02; f.fractal_octaves = 5; var i := f.get_seamless_image(256, 256); i.convert(Image.FORMAT_RGB8)
	for y in 256:
		for x in 256:
			var k := (0.76 + 0.24 * i.get_pixel(x, y).r) * (0.82 if y % 64 == 0 else 1.0)
			i.set_pixel(x, y, Color(k, k, k))
	i.generate_mipmaps(); return ImageTexture.create_from_image(i)
