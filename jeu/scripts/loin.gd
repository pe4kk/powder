## Montagnes au-delà de la zone skiable : une maille fixe, serrée sur les crêtes qui se découpent, lâche là où personne ne voit rien (data/loin.bin, tools/make_loin.py).
## Deux finesses ; douze secteurs et deux distances, pour ne dessiner que ce qui est devant l'œil.
class_name Loin
extends Node3D

const IMAGES := ["loin_pente", "loin_sol", "loin_soleil"]
var mats: Array[ShaderMaterial] = [ShaderMaterial.new(), ShaderMaterial.new()]      # près (à moins de 5 km du bord), loin : même matière, peinte ensuite
var _lots: Array = [[], []]      # finesse -> maillages

func _init() -> void:
	var b := _lit("res://data/loin.bin")
	var nb := b.decode_s32(4); var o := 8 + nb * 2 * 8
	for l in 2:
		for q in nb:
			var t := 8 + (l * nb + q) * 8; var v := b.decode_s32(t); var i := b.decode_s32(t + 4) * 3; var a := []; a.resize(Mesh.ARRAY_MAX)
			a[Mesh.ARRAY_VERTEX] = b.slice(o, o + v * 12).to_vector3_array(); o += v * 12; a[Mesh.ARRAY_INDEX] = b.slice(o, o + i * 4).to_int32_array(); o += i * 4
			var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a); _lots[l].append(m)
	for i in nb:
		var mi := MeshInstance3D.new(); mi.mesh = _lots[0][i]; mi.material_override = mats[i * 2 / nb]; mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(mi)

## vrais arbres au-delà du bord, à leur place relevée au lidar (data/loin_arbres.bin), par carrés de 512 m ; sans eux, la forêt s'arrêterait net au bord de la zone skiable.
## En Haute, une image par arbre (loin_arbre.gdshader) ; dans les autres qualités, des sapins à facettes, moins loin (loin_sapin.gdshader).
const PORTEE := 0.6      # hors Haute : distances de relève, en part de celles de Haute
var _bois := {}          # Haute ou non -> ses carrés d'arbres
func _arbres(haute: bool) -> void:
	var b := _lit("res://data/loin_arbres.bin"); var mesh: ArrayMesh; var mat := ShaderMaterial.new(); mat.shader = load("res://shaders/loin_arbre.gdshader" if haute else "res://shaders/loin_sapin.gdshader"); mat.set_shader_parameter("loin_soleil", load("res://data/loin_soleil.jpg"))
	if haute: mesh = ArrayMesh.new(); Arbres.carre(mesh); Arbres.matiere_loin(mat)
	else: mesh = SapinLoin._tree([[0.08, 0.64, 0.46], [0.40, 1.0, 0.31]], 2, SapinLoin.VERT, 0.62, 11); mat.set_shader_parameter("portee", PORTEE)
	var nb := b.decode_s32(0); var o := 4 + nb * 4; var l := []
	for k in nb:
		var n := b.decode_s32(4 + k * 4); var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.mesh = mesh; mm.instance_count = n; mm.buffer = b.slice(o, o + n * 48).to_float32_array(); o += n * 48
		var mi := MultiMeshInstance3D.new(); mi.multimesh = mm; mi.material_override = mat; mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; mi.visibility_range_end = 1800.0 * (1.0 if haute else PORTEE) + 362.0; add_child(mi); l.append(mi)
	_bois[haute] = l

static func _lit(p: String) -> PackedByteArray: var f := FileAccess.open(p, FileAccess.READ); var n := f.get_32(); return f.get_buffer(f.get_length() - 4).decompress(n, FileAccess.COMPRESSION_DEFLATE)
static func images(m: ShaderMaterial) -> void: for k in IMAGES: m.set_shader_parameter(k, load("res://data/%s.jpg" % k))

## leger : matière simplifiée ; n : finesse du sol, qui dit la qualité (160 en Haute ; sous 144, la moins fine des deux mailles)
func regle(leger: bool, n: int) -> void:
	var s: Shader = load("res://shaders/loin.gdshader")
	if leger: var l := Shader.new(); l.code = s.code.replace("shader_type spatial;", "shader_type spatial;\n#define LEGER"); s = l
	for i in 2:      # hors du rendu complet : peint après tout le reste, et du plus près au plus loin (voir Terrain._ordered)
		mats[i].shader = s; images(mats[i]); mats[i].render_priority = 12 + i if RenderingServer.get_current_rendering_method() != "forward_plus" else 0; mats[i].set_shader_parameter("portee", 1.0 if n >= 160 else PORTEE)
	for i in _lots[0].size(): (get_child(i) as MeshInstance3D).mesh = _lots[1 if n < 144 else 0][i]
	var haute := n >= 160
	if not _bois.has(haute): _arbres(haute)
	for k: bool in _bois: for m: MultiMeshInstance3D in _bois[k]: m.visible = k == haute
