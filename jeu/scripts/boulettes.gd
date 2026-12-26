## Boules de neige : un virage appuyé en poudreuse décroche de petites pelotes qui roulent dans la pente, ralentissent et restent là ; plus c'est raide, plus il en part (une petite coulée).
## Dans le carré de neige vive, chacune laisse son petit sillon. Affichage seulement : rien ne touche au skieur. La plus ancienne ressert, toujours loin derrière.
class_name Boulettes
extends MultiMeshInstance3D

const N := 72
var _core: HeightField
var _vive: NeigeVive
var _p := PackedVector3Array()
var _v := PackedVector3Array()
var _r := PackedFloat32Array()
var _dort := PackedByteArray()      # 1 : arrêtée, plus rien à calculer
var _tour: Array[Basis] = []
var _marque := PackedVector2Array()
var _i := 0
var _reste := 0.0
var _eveil := 0                     # boules encore en mouvement

func _init(core: HeightField, vive: NeigeVive) -> void:
	_core = core; _vive = vive; _p.resize(N); _v.resize(N); _r.resize(N); _dort.resize(N); _dort.fill(1); _marque.resize(N); _tour.resize(N); _tour.fill(Basis())
	var s := SphereMesh.new(); s.radius = 1.0; s.height = 2.0; s.radial_segments = 8; s.rings = 4; var m := ShaderMaterial.new(); m.shader = load("res://shaders/boulette.gdshader"); m.set_shader_parameter("sun_core", load("res://data/sun_core.png")); s.material = m
	multimesh = MultiMesh.new(); multimesh.transform_format = MultiMesh.TRANSFORM_3D; multimesh.mesh = s; multimesh.instance_count = N; cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; extra_cull_margin = 16000.0; efface()

func efface() -> void:
	_dort.fill(1); _eveil = 0; visible = false
	for k in N: _r[k] = 0.0; multimesh.set_instance_transform(k, Transform3D(Basis().scaled(Vector3.ONE * 0.001), Vector3(0, -900, 0)))

## o : sous la carre ; cote : vers où part la neige ; force : neige profonde x virage, 0..1
func suit(o: Vector3, cote: Vector3, vel: Vector3, force: float, dt: float) -> void:
	if force > 0.25 and vel.length() > 5.0:
		var raide := smoothstep(0.95, 0.80, _core.normal(o.x, o.z, 4.0).y); _reste = minf(_reste + dt * force * (2.0 + 26.0 * raide), 4.0)
		while _reste >= 1.0:
			_reste -= 1.0; var k := _i; _i = (_i + 1) % N; visible = true; var h := randf(); if _dort[k] == 1: _eveil += 1
			_r[k] = 0.012 + 0.036 * h * h * h; _dort[k] = 0; _p[k] = o + cote * randf_range(0.2, 0.8) - vel.normalized() * randf_range(0.0, 1.2) + Vector3(0, 0.1, 0); _marque[k] = Vector2(_p[k].x, _p[k].z)
			_v[k] = cote * randf_range(0.8, 3.6) + vel * randf_range(0.05, 0.30) + Vector3(0, randf_range(0.5, 2.2), 0)
	if _eveil <= 0: return
	for k in N:
		if _dort[k] == 1: continue
		var p := _p[k]; var v := _v[k]; var r := _r[k]; v.y -= 9.8 * dt; p += v * dt; var g := _core.height(p.x, p.z) + r * 0.45
		if p.y <= g:
			var n := _core.normal(p.x, p.z, 1.0); var vn := v.dot(n); v -= n * vn * (1.25 if vn < -1.2 else 1.0)      # elle rebondit à peine, puis roule
			var sp := v.length(); v *= maxf(0.0, 1.0 - dt * (3.6 + 0.7 * sp) / maxf(sp, 0.05)); p.y = g
			if sp < 0.12: _dort[k] = 1; _eveil -= 1
			elif _vive.actif and r > 0.022 and Vector2(p.x, p.z).distance_squared_to(_marque[k]) > r * r * 1.4: _marque[k] = Vector2(p.x, p.z); _vive.creuse(_marque[k], r * 2.6, r * 0.55, r * 0.10, 0.7)
		var axe := Vector3(v.z, 0, -v.x); var l := axe.length(); if l > 0.05: _tour[k] = (Basis(axe / l, minf(l * dt / r, 1.2)) * _tour[k]).orthonormalized()
		_p[k] = p; _v[k] = v; multimesh.set_instance_transform(k, Transform3D(_tour[k].scaled(Vector3.ONE * r), p))
