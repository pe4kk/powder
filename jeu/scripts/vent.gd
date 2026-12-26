## Le vent sur les crêtes : panaches de neige (data/vent.bin, tools/make_vent.py) et neige qui file au ras du sol autour de l'œil. Affichage seulement ; Moyenne et Haute.
class_name Vent
extends Node3D

const FORCE := [0.0, 0.0, 0.8, 1.0]      # selon la qualité (neige soulevée)
var mats: Array[ShaderMaterial] = []

func _init(soleil: Texture2D, relief: Texture2D) -> void:
	var b := FileAccess.get_file_as_bytes("res://data/vent.bin").to_float32_array(); var sh: Shader = load("res://shaders/vent.gdshader"); var bas := Shader.new(); bas.code = sh.code.replace("shader_type spatial;", "shader_type spatial;\n#define SOL")
	var r := RandomNumberGenerator.new(); r.seed = 11; var sol := []
	for i in 90: sol.append([Vector3(r.randf(), 0, r.randf()), Color(r.randf_range(0.5, 1.0), r.randf_range(5.0, 11.0), r.randf())])
	var haut := []; for i in b.size() / 5: haut.append([Vector3(b[i * 5], b[i * 5 + 1], b[i * 5 + 2]), Color(b[i * 5 + 3], b[i * 5 + 4], r.randf())])
	for e in [[haut, sh, 10], [sol, bas, 5]]:
		var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_custom_data = true; mm.mesh = _ruban(e[2]); mm.instance_count = e[0].size()
		for i in e[0].size(): mm.set_instance_transform(i, Transform3D(Basis.IDENTITY, e[0][i][0])); mm.set_instance_custom_data(i, e[0][i][1])
		var m := ShaderMaterial.new(); m.shader = e[1]; m.set_shader_parameter("sun_core", soleil); m.set_shader_parameter("core_h", relief); mats.append(m)
		var n := MultiMeshInstance3D.new(); n.multimesh = mm; n.material_override = m; n.custom_aabb = AABB(Vector3.ONE * -1e5, Vector3.ONE * 2e5); n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; n.add_to_group("bouge"); add_child(n)

func _ruban(n: int) -> ArrayMesh:
	var s := SurfaceTool.new(); s.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in n + 1: for j in 2: s.set_uv(Vector2(float(i) / n, j)); s.add_vertex(Vector3(float(i) / n, j, 0))
	for i in n: for k in [0, 1, 2, 1, 3, 2]: s.add_index(i * 2 + k)
	return s.commit()

func regle(q: int) -> void:
	visible = FORCE[q] > 0.0
	for m in mats: m.set_shader_parameter("force", FORCE[q])

## même lumière que la poudre en l'air
func lumiere(bas: Vector3, haut: Vector3) -> void:
	for m in mats: m.set_shader_parameter("lit_low", bas); m.set_shader_parameter("lit_top", haut)
