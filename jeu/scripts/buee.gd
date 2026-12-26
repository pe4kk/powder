## Souffle visible dans le froid : de petites bouffées devant la bouche, calées sur la respiration du skieur (vivant.gd). Bien visibles à l'arrêt et sur le télésiège, plus fortes après un effort, presque rien à pleine vitesse.
## Une vingtaine de plaquettes au plus, un seul dessin ; rien en Très légère.
class_name Buee
extends MultiMeshInstance3D
const N := 22
const VIE := 1.15                # durée d'une bouffée, en secondes
var _b := []                     # bouffées : [place, vitesse, âge, hasard, force]
var _i := 0
var _reste := 0.0
var mat := ShaderMaterial.new()
func _init() -> void:
	mat.shader = load("res://shaders/buee.gdshader"); mat.set_shader_parameter("sun_core", load("res://data/sun_core.png"))
	var q := QuadMesh.new(); q.size = Vector2(2, 2); q.material = mat; multimesh = MultiMesh.new(); multimesh.transform_format = MultiMesh.TRANSFORM_3D; multimesh.use_custom_data = true; multimesh.mesh = q; multimesh.instance_count = N; multimesh.visible_instance_count = 0
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; top_level = true; custom_aabb = AABB(Vector3(-4, -4, -4), Vector3(8, 8, 8))
	for i in N: _b.append([Vector3.ZERO, Vector3.ZERO, 9.0, 0.0, 0.0])
func efface() -> void: for b in _b: b[2] = 9.0
## bouche, sens du regard, haut ; souffle : 0..1 pendant l'expiration ; v : vitesse du skieur ; clair : 1 au soleil, 0 dans l'ombre d'un arbre ou d'une montagne
func image(dt: float, bouche: Vector3, vers: Vector3, souffle: float, effort: float, v: Vector3, clair: float) -> void:
	dt = minf(dt, 0.1); var vit := v.length(); var f := souffle * (0.72 + 0.28 * effort) * (1.0 - 0.94 * smoothstep(2.5, 10.0, vit)); global_position = bouche
	_reste += dt * (9.0 + 4.0 * effort) * float(f > 0.04)
	while _reste > 1.0:
		_reste -= 1.0; var b: Array = _b[_i]; _i = (_i + 1) % N; var h := Vector3(randf() - 0.5, randf() - 0.5, randf() - 0.5)
		b[0] = bouche + vers * 0.02; b[1] = v * 0.75 + vers * (0.75 + 0.45 * effort) * (0.7 + 0.5 * souffle) + h * 0.16 + Vector3(0, -0.10, 0); b[2] = _reste * dt; b[3] = randf(); b[4] = f
	var n := 0; var frein := exp(-dt * 3.4)
	for b in _b:
		b[2] += dt
		if b[2] >= VIE: continue
		b[1] = (b[1] as Vector3 - Vector3(0.05, 0.10, 0.03)) * frein + Vector3(0.05, 0.10, 0.03); b[0] += (b[1] as Vector3) * dt      # l'air l'arrête vite, puis il monte à peine
		multimesh.set_instance_transform(n, Transform3D(Basis(), (b[0] as Vector3) - bouche)); multimesh.set_instance_custom_data(n, Color(b[2] / VIE, b[3], b[4], 1.0)); n += 1
	multimesh.visible_instance_count = n; visible = n > 0
	if n > 0: mat.set_shader_parameter("clair", clair)
