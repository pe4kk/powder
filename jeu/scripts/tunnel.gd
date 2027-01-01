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
	elif s.pos.y > y + voute((Vector2(s.pos.x, s.pos.z) - a).dot(n)) - 1.9 and s.pos.y > y + 0.3: s.pos.y = maxf(y + voute((Vector2(s.pos.x, s.pos.z) - a).dot(n)) - 1.9, y + 0.3); s.vel.y = minf(s.vel.y, 0.0)

## voûte : murs droits jusqu'à PIED, puis un arrondi ; hauteur du plafond à la distance v de l'axe
const PIED := 1.1
func voute(v: float) -> float: return PIED + (h - PIED) * sqrt(maxf(1.0 - (v / l) * (v / l), 0.0))

## la caméra reste entre les murs et sous la voûte
func camera(c: Vector3, p: Vector3) -> Vector3:
	var q := Vector2(c.x, c.z) - a; var u := q.dot(t); var v := q.dot(n); var bord := l - 0.5
	if u < -3.0 or u > long + 3.0: return c
	v = clampf(v, -bord, bord); var w := a + t * u + n * v; var y := sol(w.x, w.y); return Vector3(w.x, clampf(c.y, y + 1.0, y + voute(absf(v) + 0.25) - 0.35), w.y)

## contour de la voûte, du pied gauche au pied droit, écarté de e vers le dehors
const ARC := 20
func _arche(e: float) -> Array:
	var o := [Vector2(-l - e, -0.5)]
	for i in ARC + 1: var x := PI * i / ARC; o.append(Vector2(-cos(x) * (l + e), PIED + sin(x) * (h - PIED + e)))
	o.append(Vector2(l + e, -0.5)); return o

const SORT := 1.3      # le tube dépasse de la neige
func build(tex: Dictionary, st: Node) -> void:
	var m := SurfaceTool.new(); var s := SurfaceTool.new(); var so_ := SurfaceTool.new(); var lu := SurfaceTool.new(); for e: SurfaceTool in [m, s, so_, lu]: e.begin(Mesh.PRIMITIVE_TRIANGLES)
	var blanc := Color(0.95, 0.96, 0.97); var orange := Color(0.96, 0.36, 0.05); var bl := Color(0.84, 0.88, 0.94); var A := _arche(0.0); var X := _arche(0.30); var N := int(long / 1.1)
	for i in N:      # dedans : blanc, en anneaux à peine marqués
		var u0 := -SORT + (long + 2.0 * SORT) * i / N; var u1 := -SORT + (long + 2.0 * SORT) * (i + 1) / N; var o0 := _ombre(u0); var o1 := _ombre(u1); var g := 1.0 if i % 2 else 0.955      # une teinte, pas un décalage : on voyait dehors par les fentes
		for k in A.size() - 1:
			var c: Vector2 = A[k]; var d: Vector2 = A[k + 1]; var v0 := g * (0.90 + 0.10 * clampf(c.y / h, 0.0, 1.0)); var v1 := g * (0.90 + 0.10 * clampf(d.y / h, 0.0, 1.0))
			_quad(m, [_p(u0, c.x, c.y), _p(u0, d.x, d.y), _p(u1, d.x, d.y), _p(u1, c.x, c.y)], [blanc * (o0 * v0), blanc * (o0 * v1), blanc * (o1 * v1), blanc * (o1 * v0)])
		if i % 4 == 2: _quad(lu, [_p(u0 - 0.4, -0.08, h - 0.07), _p(u0 + 0.4, -0.08, h - 0.07), _p(u0 + 0.4, 0.08, h - 0.07), _p(u0 - 0.4, 0.08, h - 0.07)], [Color.WHITE, Color.WHITE, Color.WHITE, Color.WHITE])
	for i in 16:      # neige tassée au sol, qui dépasse un peu dehors
		var u0 := -2.6 + (long + 5.2) * i / 16; var u1 := -2.6 + (long + 5.2) * (i + 1) / 16
		for j in 4:
			var v0 := -l + l * 0.5 * j; var v1 := v0 + l * 0.5
			var y := func(u: float) -> float: return 0.015 if u > -1.0 and u < long + 1.0 else -0.06
			_quad(so_, [_p(u0, v0, y.call(u0)), _p(u1, v0, y.call(u1)), _p(u1, v1, y.call(u1)), _p(u0, v1, y.call(u0))], [bl * _ombre(u0), bl * _ombre(u1), bl * _ombre(u1), bl * _ombre(u0)])
	var so: Solids = st.solids; var L := l + 2.9; var H := h + 1.12; var M := _arche(0.55)
	for bout in 2:
		var f := func(u: float) -> float: return u if bout == 0 else long - u
		for k in A.size() - 1:
			var c := [blanc * 0.9, blanc * 0.9, blanc * 0.9, blanc * 0.9]; var q := [orange, orange, orange, orange]
			_quad(m, [_p(f.call(-SORT), X[k].x, X[k].y), _p(f.call(-SORT), X[k + 1].x, X[k + 1].y), _p(f.call(1.0), X[k + 1].x, X[k + 1].y), _p(f.call(1.0), X[k].x, X[k].y)], c)      # dehors du tube
			for e in [[-SORT - 0.12, -0.03, -SORT - 0.12, 0.42], [-SORT - 0.12, 0.42, -SORT + 0.40, 0.42], [-SORT - 0.12, -0.03, -SORT + 0.40, -0.03], [-SORT + 0.40, 0.42, -SORT + 0.40, 0.29]]:      # bord orange, épais et arrondi
				var I := _arche(e[1]); var J := _arche(e[3]); _quad(m, [_p(f.call(e[0]), I[k].x, I[k].y), _p(f.call(e[0]), I[k + 1].x, I[k + 1].y), _p(f.call(e[2]), J[k + 1].x, J[k + 1].y), _p(f.call(e[2]), J[k].x, J[k].y)], q)
			# la neige autour : du tube jusqu'au talus, un peu bombée
			var g := func(v: Vector2) -> Vector2: var r := maxf(absf(v.x) / L, maxf(v.y, 0.0) / H); return Vector2(v.x / r, maxf(v.y, 0.0) / r) if v.y > -0.4 else Vector2(signf(v.x) * L, -0.8)
			var i0: Vector2 = X[k]; var i1: Vector2 = X[k + 1]; var e0: Vector2 = g.call(M[k]); var e1: Vector2 = g.call(M[k + 1]); var w0 := i0.lerp(e0, 0.45); var w1 := i1.lerp(e1, 0.45); var r_ := Color(1, 0, 0)
			_quad(s, [_p(f.call(-0.55), i0.x, i0.y), _p(f.call(-0.55), i1.x, i1.y), _p(f.call(-0.38), w1.x, w1.y), _p(f.call(-0.38), w0.x, w0.y)], [r_, r_, r_, r_]); _quad(s, [_p(f.call(-0.38), w0.x, w0.y), _p(f.call(-0.38), w1.x, w1.y), _p(f.call(0.15), e1.x, e1.y), _p(f.call(0.15), e0.x, e0.y)], [r_, r_, r_, r_])
		_bloc(s, f.call(0.12), f.call(7.6), -L, L, H - 0.05, H + 0.14, Color(1, 0, 0))      # neige posée dessus
		for sd: float in [-1.0, 1.0]:
			_bloc(s, f.call(0.12), f.call(7.4), sd * (l + 0.35), sd * L, -0.8, H, Color(1, 0, 0))
			var c: Vector2 = a + t * float(f.call(3.0)) + n * sd * (l + 1.5); so.box(Transform3D(Basis(Vector3(t.x, 0, t.y), Vector3.UP, Vector3(t.x, 0, t.y).cross(Vector3.UP)), Vector3(c.x, ya if bout == 0 else yb, c.y)), Vector2.ZERO, Vector2(3.4, 1.4), -1.0, h, "Mur !")
	for i in 6:
		var u := long * (i + 0.5) / 6.0; var c := a + t * u; var y := lerpf(ya, yb, (i + 0.5) / 6.0)
		for sd: float in [-1.0, 1.0]: so.box(Transform3D(Basis(Vector3(t.x, 0, t.y), Vector3.UP, Vector3(t.x, 0, t.y).cross(Vector3.UP)), Vector3(c.x + n.x * sd * (l + 0.5), y, c.y + n.y * sd * (l + 0.5))), Vector2.ZERO, Vector2(long / 12.0 + 0.4, 0.5), -1.0, h, "Mur !")
	var mat := StandardMaterial3D.new(); mat.vertex_color_use_as_albedo = true; mat.vertex_color_is_srgb = true; mat.roughness = 0.6; mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var ne := ShaderMaterial.new(); ne.shader = load("res://shaders/parc.gdshader"); ne.set_shader_parameter("sun_core", tex.sun_core)
	var sl := StandardMaterial3D.new(); sl.vertex_color_use_as_albedo = true; sl.roughness = 0.9; sl.cull_mode = BaseMaterial3D.CULL_DISABLED
	var la := StandardMaterial3D.new(); la.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; la.albedo_color = Color(1.0, 0.97, 0.90) * 1.4; la.cull_mode = BaseMaterial3D.CULL_DISABLED
	for e in [[m, mat], [s, ne], [so_, sl], [lu, la]]:
		(e[0] as SurfaceTool).generate_normals(); var mi := MeshInstance3D.new(); mi.mesh = e[0].commit(); mi.material_override = e[1]; mi.visibility_range_end = 900.0; add_child(mi)
		if e[1] == ne: mi.set_instance_shader_parameter("cotes", Vector4(0, 0, 0, 0)); mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for i in 3:
		var o := OmniLight3D.new(); o.position = _p(long * (i + 0.5) / 3.0, 0.0, h - 0.9); o.omni_range = 9.0; o.light_energy = 1.1; o.light_color = Color(1.0, 0.95, 0.88); o.distance_fade_enabled = true; o.distance_fade_begin = 60.0; o.distance_fade_length = 20.0; add_child(o)

## jour qui entre par les deux bouts
func _ombre(u: float) -> float: return 0.52 + 0.44 * exp(-maxf(minf(u, long - u), 0.0) / 5.0)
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
