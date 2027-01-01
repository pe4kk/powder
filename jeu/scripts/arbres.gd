## Arbres réalistes de la qualité Haute : modèles (data/arbres.bin), matières et images de loin. Faits par tools/make_arbres.py et tools/bake_arbres_loin.gd.
class_name Arbres
extends RefCounted
const FICHIER := "res://data/arbres.bin"

## qualité Ultra : arbres de près, à mi-distance, leur ombre, puis le niveau « tuile » ; neige en paquets, sur les troncs et à leur pied (make_arbres.py ultra)
static func ultra() -> Array:
	var f := FileAccess.open("res://data/arbres_ultra.bin", FileAccess.READ); var o := []; o.resize(16); if f == null: return []
	for sp in 4: o[sp] = _modele(f); o[4 + sp] = _modele(f); o[8 + sp] = _modele(f); o[12 + sp] = _modele(f)
	return o
static func _modele(f: FileAccess) -> ArrayMesh:
	var v := f.get_32(); var k := f.get_32(); var a := []; a.resize(Mesh.ARRAY_MAX); a[Mesh.ARRAY_VERTEX] = f.get_buffer(v * 12).to_vector3_array(); a[Mesh.ARRAY_NORMAL] = f.get_buffer(v * 12).to_vector3_array(); a[Mesh.ARRAY_TEX_UV] = f.get_buffer(v * 8).to_vector2_array()
	a[Mesh.ARRAY_COLOR] = f.get_buffer(v * 16).to_color_array(); a[Mesh.ARRAY_INDEX] = f.get_buffer(k * 4).to_int32_array(); var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a); return m

## six groupes de quatre essences, dans l'ordre attendu par Forest : tuile, (loin, très loin : images), près, moyen, ombre
static func modeles() -> Array:
	var f := FileAccess.open(FICHIER, FileAccess.READ); var o := []; o.resize(24)
	for sp in 4:
		for n in 4:
			o[[12, 16, 0, 20][n] + sp] = _modele(f)
	return o

## puce intégrée : la forme n'est pas dessinée à part (voir main.gd) ; sans elle, le bord fondu des sapins laisse voir les aiguilles à travers leur neige : bord franc
static func un_passage() -> bool:
	for a in OS.get_cmdline_user_args(): if a.begins_with("--forme="): return a == "--forme=0"
	return RenderingServer.get_video_adapter_type() == RenderingDevice.DEVICE_TYPE_INTEGRATED_GPU
## sol peint à part (Terrain.apart) : la passe de forme revient pour tout le reste, sans la neige que cette puce rate ; --apart=0|1 pour comparer. FSR 2 suit mal ce qui est peint à part : avec lui, un seul passage
static func sol_a_part(fsr2: bool) -> bool: return un_passage() and not fsr2 and RenderingServer.get_current_rendering_method() == "forward_plus" and not OS.get_cmdline_user_args().has("--apart=0")
static func _franc(c: String) -> String: return c.replace(", alpha_to_coverage", "").replace("ALPHA_ANTIALIASING_EDGE = 0.36; ALPHA_TEXTURE_COORDINATE = UV;", "") if un_passage() else c
## les six variantes : [niveau « tuile », le même entre l'œil et le skieur, le même loin des arbres détaillés, près, moyen, petits sapins du bord des pistes] (voir arbre.gdshader)
static func shaders(simple := false) -> Array:
	var code := FileAccess.get_file_as_string("res://shaders/arbre.gdshader") if FileAccess.file_exists("res://shaders/arbre.gdshader") else (load("res://shaders/arbre.gdshader") as Shader).code
	code = _simple(code) if simple else _franc(code)
	return ["#define RELAIS", "#define RELAIS\n#define FONDU", "#define RELAIS\n#define SEUL", "#define PRES\n#define FONDU", "#define FONDU", "#define JEUNE"].map(func(d): var s := Shader.new(); s.code = code.replace("//DEFINIR", d); return s)

## sans lissage 4X, le bord adouci ferait du grain : bord franc, et filtre d'image ordinaire (niveaux légers)
static func _simple(code: String) -> String:
	return code.replace(", alpha_to_coverage", "").replace("ALPHA_ANTIALIASING_EDGE = 0.36; ALPHA_TEXTURE_COORDINATE = UV;", "").replace("ALPHA_SCISSOR_THRESHOLD = 0.32", "ALPHA_SCISSOR_THRESHOLD = 0.40").replace("_mipmap_anisotropic", "_mipmap").replace("#define PRES", "")
static func shader_loin(simple: bool) -> Shader:
	var s: Shader = load("res://shaders/arbre_loin.gdshader"); if not simple and not un_passage(): return s
	var o := Shader.new(); o.code = _simple(s.code) if simple else _franc(s.code); return o

## ombre des arbres au niveau « tuile » : des losanges pleins, sans image à lire ; tout près, l'arbre fait la sienne, aiguilles comprises
const OMBRE := """shader_type spatial;
#include "res://shaders/bois.gdshaderinc"
#include "res://shaders/arbre.gdshaderinc"
global uniform vec3 g_eye;
uniform float r_pres = 26.0;
uniform float r_loin = 120.0;
void vertex() {
	vec3 o = MODEL_MATRIX[3].xyz; float d = distance(o.xz, g_eye.xz); if (COLOR.a > 0.25) VERTEX = bois_monte(VERTEX, bois_nu(INSTANCE_CUSTOM.a));
	vec2 off = (MODEL_MATRIX * vec4(VERTEX.x, 0.0, VERTEX.z, 0.0)).xz; VERTEX.y += dot(INSTANCE_CUSTOM.gb, off) / length(MODEL_MATRIX[1].xyz) * (1.0 - smoothstep(0.02, 0.10, VERTEX.y));
	if (COLOR.b * 0.96 + 0.02 >= smoothstep(r_pres - 4.0, r_pres + 4.0, d) || arbre_relais(d, r_loin, fract(o.x * 0.37 + o.z * 0.61)) >= 0.5) VERTEX = vec3(0.0);
}"""

## image de loin : un carré, de -1 à 1 en largeur et de 0 à 1 en hauteur (arbre_loin.gdshader)
static func carre(out: ArrayMesh) -> void:
	var a := []; a.resize(Mesh.ARRAY_MAX); a[Mesh.ARRAY_VERTEX] = PackedVector3Array([Vector3(-1, 0, 0), Vector3(-1, 1, 0), Vector3(1, 1, 0), Vector3(1, 0, 0)]); a[Mesh.ARRAY_INDEX] = PackedInt32Array([0, 1, 2, 0, 2, 3])
	out.clear_surfaces(); out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a); out.custom_aabb = AABB(Vector3(-0.8, -0.05, -0.8), Vector3(1.6, 1.15, 1.6))

static func matiere(m: ShaderMaterial) -> void:
	m.set_shader_parameter("t_col", load("res://models/arbres_col.webp")); m.set_shader_parameter("t_aig", load("res://data/aiguilles.png")); m.set_shader_parameter("t_nor", load("res://models/arbres_nor.webp")); m.set_shader_parameter("t_nei", load("res://models/arbres_neige.webp")); m.set_shader_parameter("t_eco", load("res://models/arbres_ecorce.webp"))

static func matiere_loin(m: ShaderMaterial) -> void:
	m.set_shader_parameter("l_col", load("res://models/arbres_loin_col.webp")); m.set_shader_parameter("l_nor", load("res://models/arbres_loin_nor.webp"))
