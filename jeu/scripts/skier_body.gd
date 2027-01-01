## Skieur articulé : personnage réaliste MakeHuman (CC0) en tenue de ski (voir tools/make_human.py), animé chaque image par un
## squelette « pilote » calculé depuis la physique (flexion, angulation, schuss, chasse-neige, planté de bâton)
## puis recopié sur les os : visée des membres et IK des jambes vers les chaussures fixées aux skis.
## Repère du skieur : +X gauche, +Y haut, +Z avant (identique à l'espace du squelette importé).
class_name SkierBody
extends Node3D

var sk: Skeleton3D
var mesh: MeshInstance3D
var rest := {}           # nom -> Transform3D de repos (espace squelette)
var bi := {}             # nom -> index d'os
var dims := {}
var skis: Array[Node3D] = []
var poles: Array[Node3D] = []
var _curl := {}
var _fist := {}
var m2s := Transform3D()        # repère du skieur -> espace du squelette
var meshes: Array[MeshInstance3D] = []
var cuffs: Array[Node3D] = []          # colliers des chaussures : suivent le tibia
const ANKLE := Vector3(0, 0.173, -0.045)   # pivot de cheville dans le repère du ski

## tenues débloquées avec les étoiles : [veste, pantalon, bandes]
const WEAR := [[Color(0.108, 0.113, 0.128), Color(0.100, 0.105, 0.119), Color(0.066, 0.069, 0.080)], [Color(0.72, 0.07, 0.09), Color(0.05, 0.055, 0.07), Color(0.05, 0.06, 0.08)], [Color(0.045, 0.07, 0.20), Color(0.045, 0.05, 0.07), Color(0.80, 0.42, 0.05)], [Color(0.03, 0.22, 0.13), Color(0.20, 0.15, 0.10), Color(0.75, 0.66, 0.45)],
	[Color(0.85, 0.62, 0.04), Color(0.06, 0.07, 0.10), Color(0.06, 0.07, 0.10)], [Color(0.42, 0.68, 0.82), Color(0.70, 0.75, 0.80), Color(0.03, 0.14, 0.36)], [Color(0.85, 0.24, 0.03), Color(0.24, 0.03, 0.05), Color(0.95, 0.68, 0.10)], [Color(0.80, 0.50, 0.10), Color(0.06, 0.05, 0.05), Color(0.97, 0.86, 0.55)],
	[Color(0.20, 0.25, 0.31), Color(0.09, 0.10, 0.12), Color(0.45, 0.53, 0.60)], [Color(0.30, 0.03, 0.07), Color(0.07, 0.06, 0.07), Color(0.62, 0.46, 0.30)], [Color(0.46, 0.29, 0.15), Color(0.13, 0.09, 0.06), Color(0.80, 0.70, 0.54)], [Color(0.20, 0.09, 0.36), Color(0.05, 0.04, 0.10), Color(0.95, 0.38, 0.16)], [Color(0.82, 0.10, 0.05), Color(0.70, 0.08, 0.05), Color(0.95, 0.80, 0.08)], [Color(0.82, 0.83, 0.85), Color(0.09, 0.09, 0.10), Color(0.78, 0.56, 0.16)],
	[Color(0.80, 0.74, 0.62), Color(0.20, 0.125, 0.075), Color(0.42, 0.26, 0.15)], [Color(0.36, 0.10, 0.055), Color(0.50, 0.41, 0.29), Color(0.66, 0.55, 0.40)], [Color(0.02, 0.17, 0.21), Color(0.045, 0.055, 0.07), Color(0.40, 0.50, 0.52)], [Color(0.15, 0.17, 0.08), Color(0.42, 0.26, 0.08), Color(0.075, 0.085, 0.045)], [Color(0.42, 0.36, 0.50), Color(0.10, 0.045, 0.12), Color(0.16, 0.08, 0.19)], [Color(0.03, 0.06, 0.15), Color(0.72, 0.72, 0.70), Color(0.72, 0.72, 0.70)], [Color(0.34, 0.40, 0.335), Color(0.03, 0.05, 0.10), Color(0.10, 0.15, 0.13)], [Color(0.58, 0.26, 0.27), Color(0.10, 0.115, 0.15), Color(0.80, 0.68, 0.62)],
	[Color(0.02, 0.27, 0.27), Color(0.07, 0.03, 0.15), Color(0.13, 0.46, 0.35)], [Color(0.50, 0.53, 0.57), Color(0.15, 0.165, 0.19), Color(0.50, 0.15, 0.03)], [Color(0.022, 0.014, 0.036), Color(0.014, 0.010, 0.022), Color(0.095, 0.05, 0.25)]]      # ces huit derniers : manteau et pantalon de couleurs différentes, accordées
var _wear := {}
## Très légère et Légère : tissu sans ce qui est trop petit pour s'y voir (trame, grains fins, plis des articulations). Vaut pour tous les corps, nos amis compris.
static var _fin := true
static var _tissus := {}
static func _tissu() -> Shader:
	if not _tissus.has(_fin):
		var o: Shader = load("res://shaders/ski_wear.gdshader")
		if _fin: _tissus[true] = o
		else: var l := Shader.new(); l.code = o.code.replace("shader_type spatial;", "shader_type spatial;\n#define LEGER"); _tissus[false] = l
	return _tissus[_fin]
## ombre de contact : la neige s'assombrit juste sous la semelle, sinon le ski a l'air de flotter ; sans effet dès qu'il décolle de 15 cm
var _contacts := []
static var contacts := []      # un repère au milieu de chaque ski, de tous les corps : son ombre de contact est dessinée par la neige (Terrain._ombres)
func tissu(fin: bool) -> void:
	for d in _contacts: d.visible = fin
	var change := _fin != fin; _fin = fin
	for mi in meshes: if mi.name == "Pantalon": mi.lod_bias = 1.0 if fin else 0.6      # le nouveau modèle garde deux fois plus de triangles au même éloignement : pas en Légère ni en Très légère
	for nm in _wear: if _wear[nm].shader != _tissu(): _wear[nm].shader = _tissu()
	if change or _pieces[0].mesh != _maille("Ski"): _materiel()
	casque(porte)
var worn := 0
func wear(i: int) -> void:
	worn = i
	for nm in _wear:
		if nm in ["Gants", "Cagoule"]: continue
		var up: bool = nm != "Pantalon" and nm != "Sac"
		_wear[nm].set_shader_parameter("main_color", WEAR[i][0 if up else 1]); _wear[nm].set_shader_parameter("accent", WEAR[i][2] if up or i == 0 else (WEAR[i][1] as Color) * 1.5)

## sac à dos : avec lui, la capuche retombe par-dessus
var bag := true
func set_bag(on: bool) -> void: bag = on; _show()

## verre du masque : [reflet de face, reflet sur les bords]
const LENS := [["Or", Color(1.0, 0.66, 0.20), Color(1.0, 0.24, 0.05)], ["Argent", Color(0.86, 0.90, 0.96), Color(0.42, 0.52, 0.70)], ["Bleu glacier", Color(0.30, 0.78, 1.0), Color(0.16, 0.20, 0.95)], ["Noir", Color(0.13, 0.13, 0.15), Color(0.05, 0.05, 0.07)],
	["Aurore", Color(0.20, 0.95, 0.62), Color(0.45, 0.10, 0.90)], ["Magma", Color(1.0, 0.16, 0.10), Color(0.55, 0.0, 0.35)], ["Cuivre", Color(0.92, 0.45, 0.24), Color(0.40, 0.14, 0.10)], ["Émeraude", Color(0.08, 0.80, 0.42), Color(0.02, 0.30, 0.36)], ["Opale", Color(0.96, 0.86, 1.0), Color(0.35, 0.75, 0.95)]]      # tous libres (demandé le 2026-12-29)
var _lens := ShaderMaterial.new()
func lens(i: int) -> void: _lens.set_shader_parameter("face", LENS[i][1]); _lens.set_shader_parameter("bord", LENS[i][2])

## casque choisi (casques.gd) : accroché à l'os de la tête, il la suit dans toutes les poses et les chutes ; chaque modèle porte son masque ou sa visière, avec le verre choisi
var porte := 0
var _detail := false
var _casque_fin := false
var _tete: BoneAttachment3D
func casque(i: int) -> void:
	i = clampi(i, 0, Casques.LISTE.size() - 1)
	if i == porte and _casque_fin == _fin: return
	porte = i; _casque_fin = _fin; _detail = _fin and i == 0; _poudre = -1.0      # casque noir : la version détaillée remplace celle de human.glb
	if _tete == null:
		_tete = BoneAttachment3D.new(); _tete.bone_name = "head"; sk.add_child(_tete)
	for c: MeshInstance3D in _tete.get_children():
		for k in c.mesh.get_surface_count(): c.set_surface_override_material(k, null)
		_tete.remove_child(c); c.queue_free()
	for mi: MeshInstance3D in Casques.pieces(i, _lens, _fin): mi.transform = _pose_tete; _tete.add_child(mi); if _detail: mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_lueur.x = -1.0
	_show()
## soleil reçu par le skieur, pour son liseré à contre-jour (lisere.gdshaderinc)
var _lueur := Vector3(-1, 0, 0)
func lueur(c: Vector3) -> void:
	if c.distance_squared_to(_lueur) < 1e-4: return
	_lueur = c; for nm in _wear: _wear[nm].set_shader_parameter("lueur", c)
	for mi in _pieces: for f in mi.mesh.get_surface_count(): var g := mi.get_surface_override_material(f) as ShaderMaterial; if g != null: g.set_shader_parameter("lueur", c)
	if _tete != null: for mi: MeshInstance3D in _tete.get_children(): var m := mi.get_surface_override_material(0) as ShaderMaterial; if m != null: m.set_shader_parameter("lueur", c)
var _pose_tete := Transform3D()         # du repère des vêtements à celui de l'os

## poudre accrochée au tissu (0..1) et vent (0..1), réglés à chaque image par main.gd
func weather(snow: float, wind: float) -> void:
	for nm in _wear: _wear[nm].set_shader_parameter("neige", snow); _wear[nm].set_shader_parameter("vent", wind)
	if not _fin or absf(snow - _poudre) < 0.004: return
	_poudre = snow; if _tete != null: for mi: MeshInstance3D in _tete.get_children(): var c := mi.get_surface_override_material(0) as ShaderMaterial; if c != null: c.set_shader_parameter("neige", snow)
	var s := clampf(0.20 + snow * 1.1, 0.0, 1.0)      # skis et chaussures : toujours un peu de neige dessus
	for mi in _pieces: for f in mi.mesh.get_surface_count(): var m := mi.get_surface_override_material(f) as ShaderMaterial; if m != null: m.set_shader_parameter("neige", s)
var _poudre := -1.0

## le tissu suit les articulations : place, sens du membre et creux de chaque genou, coude et hanche, pour les plis du shader
const PLIS := [["thigh_r", "calf_r", "foot_r"], ["thigh_l", "calf_l", "foot_l"], ["upperarm_r", "lowerarm_r", "hand_r"], ["upperarm_l", "lowerarm_l", "hand_l"], ["spine_03", "thigh_r", "calf_r"], ["spine_03", "thigh_l", "calf_l"]]
var air := Vector3(0, 0, -1)          # sens de l'air de la course (repère du skieur)
func _plis() -> void:
	var p := PackedVector4Array(); var a := PackedVector3Array(); var c := PackedVector3Array(); var M := m2s.affine_inverse()
	for q in PLIS:
		var A := M * _gpose(q[0]).origin; var B := M * _gpose(q[1]).origin; var C := M * _gpose(q[2]).origin; var u := (B - A).normalized(); var v := (C - B).normalized(); var cr := v - u; var f := u.angle_to(v)
		p.append(Vector4(B.x, B.y, B.z, smoothstep(0.25, 1.7, f))); a.append((u + v).normalized()); c.append(cr.normalized() if cr.length() > 0.05 else Vector3(0, 0, -1))
	for nm in ["Veste", "Pantalon", "Col", "Capuche"]:
		var m: ShaderMaterial = _wear[nm]; m.set_shader_parameter("air", air)
		if nm == "Veste" or nm == "Pantalon": m.set_shader_parameter("pli", p); m.set_shader_parameter("axe", a); m.set_shader_parameter("creux", c)

## mains de la vue subjective : mêmes tissus que le skieur, ils changent avec la tenue
func dress_hand(h: MeshInstance3D) -> void:
	h.set_surface_override_material(0, _wear["Gants"]); h.set_surface_override_material(1, _wear["Veste"])
	var q := poles[0].find_children("*", "MeshInstance3D", true, false); if poles[0] is MeshInstance3D: q.push_front(poles[0]); q = q.filter(func(x): return x.name != &"Ombre")
	var i := 2
	for m in q:
		for f in m.mesh.get_surface_count():
			if i < h.mesh.get_surface_count(): h.set_surface_override_material(i, m.get_active_material(f)); i += 1

func _init() -> void:
	var sc: Node3D = load("res://models/human.glb").instantiate()
	add_child(sc)
	sk = sc.find_children("*", "Skeleton3D", true, false)[0]
	for i in sk.get_bone_count():
		bi[sk.get_bone_name(i)] = i
		rest[sk.get_bone_name(i)] = sk.get_bone_global_rest(i)
	# passage espace squelette -> repère du modèle : déduit des poses de liaison du skinning
	# (le maillage est recalé par elles ; le squelette importé est décalé d'environ 1 m)
	var t := Transform3D()
	for mi in sc.find_children("*", "MeshInstance3D", true, false):
		var skin: Skin = mi.skin
		if skin == null: continue
		for k in skin.get_bind_count():
			if skin.get_bind_name(k) == "pelvis":
				var rest_in_mesh := skin.get_bind_pose(k).affine_inverse()
				for h in skin.get_bind_count(): if skin.get_bind_name(h) == "head": _pose_tete = skin.get_bind_pose(h)
				t = (mi as Node3D).transform * rest_in_mesh * (rest["pelvis"] as Transform3D).affine_inverse()
				break
		if t != Transform3D(): break
	m2s = t.affine_inverse()
	var mat_for := {}
	for nm in ["Veste", "Col", "Capuche", "Pantalon", "Gants", "Cagoule", "Sac"]:
		var m := ShaderMaterial.new(); var part: int = {"Veste": 0, "Col": 0, "Capuche": 3, "Pantalon": 1, "Gants": 2, "Cagoule": 4, "Sac": 5}[nm]
		m.shader = _tissu(); m.set_shader_parameter("part", part)
		if part < 2: var tx := "res://models/tenue_%s_" % ("pantalon" if part == 1 else "veste"); m.set_shader_parameter("relief", load(tx + "relief.png")); m.set_shader_parameter("matiere", load(tx + "matiere.png"))
		if part == 2 or part == 4: m.set_shader_parameter("main_color", Color(0.088, 0.091, 0.102)); m.set_shader_parameter("accent", Color(0.088, 0.091, 0.102))
		mat_for[nm] = m
	for mi in sc.find_children("*", "MeshInstance3D", true, false):
		meshes.append(mi)
		var big := ["Veste", "Capuche", "Pantalon", "Casque", "Sac"].any(func(q): return String(mi.name).begins_with(q))
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if big else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		for nm in mat_for:
			if String(mi.name).begins_with(nm): mi.material_override = mat_for[nm]
	if compact: leger(true)
	_wear = mat_for; wear(0); _lens.shader = load("res://shaders/masque.gdshader"); lens(0); _show()
	for mi in meshes:
		if String(mi.name).begins_with("Masque"):
			for f in mi.mesh.get_surface_count():
				if mi.mesh.surface_get_material(f).resource_name == "ecran": mi.set_surface_override_material(f, _lens)
	var P := func(nb: String) -> Vector3: return t * (rest[nb] as Transform3D).origin
	var pelvis: Vector3 = P.call("pelvis")
	var head_j: Vector3 = P.call("head")
	var top := head_j.y + 0.154
	dims = {
		"thigh": P.call("calf_l").distance_to(P.call("thigh_l")), "shin": P.call("foot_l").distance_to(P.call("calf_l")),
		"upper": P.call("lowerarm_l").distance_to(P.call("upperarm_l")), "fore": P.call("hand_l").distance_to(P.call("lowerarm_l")),
		"shoulder": P.call("upperarm_l") - pelvis, "head": Vector3(0, (head_j.y + top) / 2.0 + 0.035 - pelvis.y, head_j.z - pelvis.z + 0.01),
		"ankle": P.call("foot_l").y + 0.02, "foot_len": Vector2(P.call("ball_l").x - P.call("foot_l").x, P.call("ball_l").z - P.call("foot_l").z).length(),
		"foot_drop": P.call("foot_l").y - P.call("ball_l").y, "head_r": (top - head_j.y) * 0.86,
	}
	_find_curls()
	_gear()

# ------------------------------------------------------------------ équipement (modélisé par tools/make_outfit.py)
func _gear() -> void:
	var part := func(nm: String) -> MeshInstance3D: var o := MeshInstance3D.new(); o.set_meta("piece", nm); _pieces.append(o); return o
	for s in 2:
		var side := "_r" if s == 0 else "_l"
		var ski := Node3D.new()
		ski.add_child(part.call("Ski"))
		ski.add_child(part.call("Chaussure" + side))
		var cuff: Node3D = part.call("Tige" + side)
		cuff.position = ANKLE
		ski.add_child(cuff); cuffs.append(cuff)
		var d := Node3D.new(); d.position = Vector3(0, -0.05, 0.06); d.visible = _fin; ski.get_child(0).add_child(d); _contacts.append(d); contacts.append(d)
		add_child(ski); skis.append(ski)
		var pole: Node3D = part.call("Baton")
		add_child(pole); poles.append(pole)
	_materiel(); casque(0)

## matériel détaillé (tools/make_materiel.py, materiel.gdshader) en Moyenne et Haute ; en dessous, le modèle simple d'origine (gear_leger.glb). Skis.poser remet ensuite la couleur choisie
var _pieces: Array[MeshInstance3D] = []
static var _mailles := {}
static func _maille(nm: String, fin := _fin) -> Mesh:
	var k := "gear" if fin else "gear_leger"
	if not _mailles.has(k):
		var g: Node3D = load("res://models/%s.glb" % k).instantiate(); var d := {}
		for o: MeshInstance3D in g.find_children("*", "MeshInstance3D", true, false): d[String(o.name)] = o.mesh
		g.free(); _mailles[k] = d
	return _mailles[k][nm]
static func _matiere(genre: int, dessin: Texture2D) -> ShaderMaterial:
	var m := ShaderMaterial.new(); m.shader = load("res://shaders/materiel.gdshader"); m.set_shader_parameter("genre", genre)
	if dessin != null: m.set_shader_parameter("dessin", dessin)
	return m
func _materiel() -> void:
	var simple := {}; _poudre = -1.0; _lueur.x = -1.0
	for o in _pieces:
		for f in o.get_surface_override_material_count(): o.set_surface_override_material(f, null)
		o.mesh = _maille(o.get_meta("piece"))
		o.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if _fin else GeometryInstance3D.SHADOW_CASTING_SETTING_ON      # le matériel détaillé porte l'ombre du modèle simple : 35 000 faces de moins à redessiner dans chacune des quatre passes
		if _fin and not o.has_meta("ombre"): var mo := MeshInstance3D.new(); mo.name = "Ombre"; mo.mesh = _maille(o.get_meta("piece"), false); mo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY; o.add_child(mo); o.set_meta("ombre", mo)
		if o.has_meta("ombre"): o.get_meta("ombre").visible = _fin
		for f in o.mesh.get_surface_count():
			var mt := o.mesh.surface_get_material(f) as StandardMaterial3D; var nm := mt.resource_name; var r: Material = null
			if _fin:
				var cle := nm + ("b" if o.get_meta("piece") == "Baton" else "")
				if not simple.has(cle): simple[cle] = _matiere(["mat_v", "metal_v", "ski_dessus"].find(nm), mt.albedo_texture if nm == "ski_dessus" else null)
				if cle.ends_with("b"): simple[cle].set_shader_parameter("colle", 0.35)
				r = simple[cle]
			elif nm == "mat_v" and String(o.get_meta("piece")).get_slice("_", 0) in ["Chaussure", "Tige"]:      # coque noire et satinée : au soleil, la chaussure paraissait grise sous le pantalon
				mt = mt.duplicate(); mt.albedo_color = Color(0.62, 0.62, 0.64); mt.roughness = 0.5; r = mt
			if compact and (nm in ["metal_v", "ski_dessus"] or nm == "mat_v" and String(o.get_meta("piece")).begins_with("Ski")):      # le reflet du ciel n'est pas calculé (main.gd, _quality) : une part de sa clarté est rendue ici, sinon l'acier et le dessus des skis noircissent
				mt = mt.duplicate(); r = mt
				if nm == "metal_v": mt.metallic = 0.35
				else: mt.emission_enabled = true; mt.emission = Color(0.165, 0.165, 0.17)
			o.set_surface_override_material(f, r); o.set_meta("mat%d" % f, r)

# ------------------------------------------------------------------ doigts : poing fermé
func _find_curls() -> void:
	for nm in bi:
		var s: String = nm
		var ok := false
		for f in ["index_0", "middle_0", "ring_0", "pinky_0", "thumb_0"]:
			if s.begins_with(f) and not s.contains("leaf"): ok = true
		if not ok: continue
		var i: int = bi[s]
		var child := -1
		for c in sk.get_bone_children(i): child = c
		if child < 0: continue
		var base := sk.get_bone_rest(i).basis.get_rotation_quaternion()
		var best_axis := Vector3.RIGHT
		var best_y := INF
		for ax in [Vector3.RIGHT, Vector3.LEFT, Vector3.BACK, Vector3.FORWARD]:
			sk.set_bone_pose_rotation(i, base * Quaternion(ax, 0.6))
			var y := sk.get_bone_global_pose(child).origin.y
			if y < best_y: best_y = y; best_axis = ax
		sk.set_bone_pose_rotation(i, base)
		var ang := 0.45 if s.begins_with("thumb") else (1.25 if s.contains("_01") else 1.35)
		_curl[i] = base * Quaternion(best_axis, ang)
	for i in _curl: sk.set_bone_pose_rotation(i, _curl[i])

# ------------------------------------------------------------------ pose
static func _frame(dir: Vector3, pole: Vector3) -> Basis:
	var a := dir.normalized()
	var b := pole - a * pole.dot(a)
	if b.length_squared() < 1e-8: b = Vector3(0, 0, 1) - a * a.z
	b = b.normalized()
	return Basis(a, b, a.cross(b))

func _gpose(n: String) -> Transform3D: return sk.get_bone_global_pose(bi[n])

func _set_q(n: String, qd: Basis) -> void:
	var i: int = bi[n]
	var par := sk.get_bone_parent(i)
	var pb := sk.get_bone_global_pose(par).basis if par >= 0 else Basis()
	sk.set_bone_pose_rotation(i, (pb.inverse() * qd).get_rotation_quaternion())

func _aim(n: String, child: String, target: Vector3, rest_pole: Vector3, pole: Vector3) -> void:
	var r: Transform3D = rest[n]
	var rc: Transform3D = rest[child]
	var fr := _frame(rc.origin - r.origin, rest_pole)
	var ft := _frame(target - _gpose(n).origin, pole)
	_set_q(n, ft * fr.inverse() * r.basis)

static func _rx(a: float) -> Basis: return Basis(Vector3.RIGHT, a)
static func _rz(a: float) -> Basis: return Basis(Vector3.BACK, a)

func _knee(hip: Vector3, st: Transform3D, ankle_y: float, lt: float, ls: float, side: float) -> Vector3:
	var dv := st * Vector3(0, ankle_y, -0.045) - hip
	var dist := minf(dv.length(), (lt + ls) * 0.999)
	dv = dv.normalized()
	var kp := st.basis * Vector3.BACK + Vector3(side, 0, 0)
	kp = (kp - dv * kp.dot(dv)).normalized()
	var along := lt * clampf((lt * lt + dist * dist - ls * ls) / (2.0 * lt * dist), -1.0, 1.0)
	return hip + dv * along + kp * sqrt(maxf(0.0, lt * lt - along * along))

func _splay(ski_t: Array, lean: float, ankle_y: float, lt: float, ls: float) -> float:
	var hr := _gpose("thigh_r").origin; var hl := _gpose("thigh_l").origin
	var w := 0.0
	for i in 7:
		if _knee(hl, ski_t[1], ankle_y, lt, ls, -lean * 0.5 + w).x - _knee(hr, ski_t[0], ankle_y, lt, ls, -lean * 0.5 - w).x > 0.19: break
		w += 0.09
	return minf(w, 0.3)

## crouch 0..1, lean (rad), tuck 0..1, t (s), push, brake, plant 0..1, plant_side -1/1, wobble 0..1 (bras écartés pour se rattraper)
## vue subjective : tête, casque et veste masqués (la caméra est dedans) ; on garde jambes, gants, bâtons et skis
var _fp := false
func set_first_person(on: bool) -> void:
	if on == _fp: return
	_fp = on; for p in poles: p.visible = not on
	_show()

## Très légère : à chaque mouvement, tous les points du corps sont déplacés un par un, même quand on n'en dessine qu'une version simple (20 000 triangles sur 200 000).
## Les mêmes versions simples, sans les points qui ne servent qu'à moins d'un mètre et demi de l'œil : même image, dix fois moins de points à déplacer.
static var compact := false
var _allege := false
static var _reduits := {}
func leger(on: bool) -> void:
	compact = on; _lens.set_shader_parameter("mat", 0.6 if on else 0.0)
	if on != _allege: _allege = on; _materiel()
	for mi in meshes:
		if not mi.has_meta("plein"): mi.set_meta("plein", mi.mesh)
		var m: Mesh = _reduit(mi.get_meta("plein")) if on else mi.get_meta("plein")
		if mi.mesh != m: mi.mesh = m
static func _reduit(m: ArrayMesh, finesse := 0.0165) -> ArrayMesh:
	if _reduits.has(m): return _reduits[m]
	var o := ArrayMesh.new(); var infos: Array = m.get("_surfaces"); _reduits[m] = o
	for s in m.get_surface_count():
		var arr := m.surface_get_arrays(s); var nv: int = arr[Mesh.ARRAY_VERTEX].size(); var l: Array = infos[s].get("lods", []); var base: PackedInt32Array = arr[Mesh.ARRAY_INDEX]; var suite := {}      # finesses : écart à la vraie forme (m), triangles
		for i in range(0, l.size(), 2):
			var b: PackedByteArray = l[i + 1]; var ix := PackedInt32Array()
			if nv <= 65535: ix.resize(b.size() / 2); for q in ix.size(): ix[q] = b.decode_u16(q * 2)
			else: ix = b.to_int32_array()
			if l[i] <= finesse: base = ix
			else: suite[l[i]] = ix
		var place := PackedInt32Array(); place.resize(nv); place.fill(-1); var garde := PackedInt32Array()
		for ix: PackedInt32Array in [base] + suite.values(): for v in ix: if place[v] < 0: place[v] = garde.size(); garde.append(v)
		for k in Mesh.ARRAY_INDEX:
			if arr[k] == null or arr[k].size() == 0: continue
			var pas: int = arr[k].size() / nv; var c = arr[k].duplicate(); c.resize(garde.size() * pas)
			for q in garde.size(): for u in pas: c[q * pas + u] = arr[k][garde[q] * pas + u]
			arr[k] = c
		for q in base.size(): base[q] = place[base[q]]
		for e in suite: var ix: PackedInt32Array = suite[e]; for q in ix.size(): ix[q] = place[ix[q]]; suite[e] = ix
		arr[Mesh.ARRAY_INDEX] = base; o.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr, [], suite); o.surface_set_material(s, m.surface_get_material(s)); o.surface_set_name(s, m.surface_get_name(s))
	return o

func _show() -> void:
	for mi in meshes:
		var nm := String(mi.name); mi.visible = nm.begins_with("Pantalon") or not _fp
		if nm == "Sac" or nm == "Capuchesac": mi.visible = mi.visible and bag
		if nm == "Capuche": mi.visible = mi.visible and not bag
		if nm == "Casque" or nm == "Masque": mi.visible = mi.visible and porte == 0 and not _detail
		if nm == "Casque" and _detail: mi.visible = not _fp; mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY      # le modèle simple ne sert plus qu'à l'ombre, le détaillé (34 000 triangles) n'est dessiné qu'une fois
		elif nm == "Casque": mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	if _tete != null: _tete.visible = not _fp

## position des yeux (repère monde)
func eye_position() -> Vector3:
	# articulation de la tête (espace squelette -> repère du skieur), puis yeux un peu au-dessus et devant
	var h := m2s.affine_inverse() * sk.get_bone_global_pose(bi["head"]).origin
	return global_transform * (h + Vector3(0, 0.08, 0.06))

## bouche et sens du visage, dans le monde : pour la buée
func bouche() -> Array:
	var h := _gpose("head"); var M := m2s.affine_inverse(); var r := (rest["head"] as Transform3D).basis; var q := global_transform * M * Transform3D(h.basis * r.inverse(), h.origin); var p := M.basis.inverse()
	return [q * (p * Vector3(0, 0.015, 0.125)), (q.basis * (p * Vector3(0, -0.25, 1.0))).normalized()]

# figures en l'air, réglées par main.gd avant pose()
var tr_spin := 0.0                  # rotation en cours, -1..1 (+ vers la gauche)
var tr_arch := 0.0                  # corps cambré, bras lancés vers le haut (départ d'un backflip)
var tr_tuck := 0.0                  # groupé
var tr_open := 0.0                  # ouvert, bras écartés : il voit la neige arriver
var tr_grab := 0.0
var tr_kind := 0
var tr_back := 0.0                  # en arrière : tête par-dessus l'épaule, buste ouvert (0..1)
var tr_side := 1.0                  # épaule par-dessus laquelle il regarde : +1 gauche, -1 droite
var tr_sit := 0.0                   # assis sur un télésiège (0..1) : skis à l'origine, posés sur le repose-pieds
const BASSIN := Vector3(0, 0.50, -0.47)      # bassin par rapport aux skis, une fois assis (station.gd : PIEDS)
var viv := Vivant.new()              # poids et retard du corps (vivant.gd) ; sans main.gd, tout y reste à zéro
var com := 0.95                     # hauteur du centre du corps dans la pose
# par grab : pli du buste, roulis, lacet ; puis par ski (droit, gauche) : décalage, tangage (+ spatule en bas), lacet, roulis ; main(s) et point tenu sur le ski
const GRAB := [
	{"fold": 0.45, "roll": 0.42, "yaw": -0.10, "ski": [[Vector3(0.03, 0.36, 0.02), -0.12, 0.22, -0.42], [Vector3(0.05, 0.27, 0.04), -0.02, 0.22, -0.30]], "hand": [[0, 0, Vector3(-0.075, 0.05, -0.02)]], "pointe": Vector3(0.42, 0.10, -0.90)},
	{"fold": 0.62, "roll": 0.10, "yaw": -0.60, "ski": [[Vector3(0.06, 0.40, 0.06), -0.34, 0.34, -0.20], [Vector3(-0.03, 0.27, 0.0), 0.04, -0.26, 0.10]], "hand": [[1, 0, Vector3(-0.02, 0.05, 0.30)]], "pointe": Vector3(0.62, 0.55, 0.65)},
	{"fold": -0.10, "roll": 0.18, "yaw": -0.62, "ski": [[Vector3(-0.02, 0.44, -0.20), 1.02, 0.0, -0.10], [Vector3(0.02, 0.06, 0.12), -0.16, 0.05, 0.0]], "bassin": 0.12, "hand": [[0, 0, Vector3(-0.02, 0.05, -0.56)]], "pointe": Vector3(0.80, -0.10, -0.60)},
	{"fold": 0.60, "roll": 0.0, "yaw": 0.0, "ski": [[Vector3(-0.02, 0.36, 0.40), -0.98, 0.0, 0.0], [Vector3(0.02, 0.36, 0.40), -0.98, 0.0, 0.0]], "hand": [[0, 0, Vector3(0, 0.05, 0.60)], [1, 1, Vector3(0, 0.05, 0.60)]], "pointe": Vector3(0.85, 0.15, 0.50)},
	{"fold": 0.10, "roll": 0.30, "yaw": -0.35, "ski": [[Vector3(0.02, 0.42, -0.16), 0.72, 0.10, -0.25], [Vector3(-0.02, 0.36, -0.14), 0.62, 0.02, -0.10]], "bassin": 0.06, "hand": [[0, 0, Vector3(-0.075, 0.05, -0.24)]], "pointe": Vector3(0.62, 0.05, -0.75)},
	{"fold": 0.66, "roll": 0.12, "yaw": 0.18, "ski": [[Vector3(0.0, 0.34, 0.34), -1.02, 0.0, 0.0], [Vector3(0.03, 0.12, -0.06), 0.18, 0.0, 0.0]], "hand": [[0, 0, Vector3(0, 0.05, 0.66)]], "pointe": Vector3(0.80, 0.15, 0.50)},
	{"fold": -0.06, "roll": -0.20, "yaw": 0.62, "ski": [[Vector3(-0.04, 0.10, 0.10), -0.14, -0.12, 0.0], [Vector3(-0.06, 0.45, -0.18), 0.98, 0.38, 0.12]], "bassin": 0.12, "hand": [[1, 1, Vector3(0.02, 0.05, -0.54)]], "pointe": Vector3(-0.80, -0.10, -0.60)},
	{"fold": 0.64, "roll": 0.0, "yaw": 0.0, "ski": [[Vector3(0.04, 0.38, 0.26), -0.78, 0.26, 0.0], [Vector3(-0.04, 0.33, 0.24), -0.70, -0.26, 0.0]], "hand": [[0, 1, Vector3(0, 0.05, 0.44)], [1, 0, Vector3(0, 0.05, 0.44)]], "pointe": Vector3(0.85, 0.15, 0.40)}]

## coude d'un bras plié entre l'épaule et le poignet
func _elbow(sh: Vector3, wr: Vector3, away: Vector3) -> Vector3:
	var a: float = dims.upper; var b: float = dims.fore; var d := wr - sh; var l := clampf(d.length(), 0.12, (a + b) * 0.995); d = d.normalized()
	var k := (a * a + l * l - b * b) / (2.0 * l); var o := (away - d * away.dot(d)).normalized()
	return sh + d * k + o * sqrt(maxf(0.0, a * a - k * k))

var ski_pitch := 0.0                # skis inclinés par rapport au corps (bosses)
# dans les bosses, d'après de vraies leçons filmées : le bassin file presque droit pendant que les pieds montent et descendent, le buste reste debout et tourné vers la vallée, les mains devant (main.gd les remplit)
var virage := 0.0                   # il enchaîne des virages (0..1) : d'après de vraies vidéos, il se redresse entre deux courbes, plie en les finissant, jambes couchées et buste droit, mains basses et calmes (main.gd)
var bosse := 0.0                    # 0 ailleurs .. 1 en plein champ de bosses
var releve := 0.0                   # hauteur de la neige sous les pieds par rapport à la moyenne du passage (m) : au sommet les genoux montent d'autant, dans le creux les jambes se tendent
var aplomb := 0.0                   # pente sous les skis (rad, + vers le bas) : le buste, lui, reste à la verticale
var vallee := 0.0                   # de combien le buste se détourne des skis pour regarder la descente (rad)
var devers := 0.0                   # dévers sous les skis (rad) : dans un creux, c'est la neige qui penche ; les jambes penchent d'après la vallée, le buste reste droit
func pose(crouch: float, lean: float, tuck: float, t: float, push: float, brake: float, plant: float, plant_side: int, wobble: float, air := 0.0) -> void:
	_tips_avant = _tips_on; _tips_on = false
	var gk: Dictionary = GRAB[tr_kind]; var gw := smoothstep(0.0, 1.0, tr_grab)
	var pousse := push * (1.0 - smoothstep(5.5, 9.0, vite)) * (1.0 - air) * (1.0 - tr_back)      # il pousse sur ses bâtons : debout, pas encore en schuss
	var V := viv; var vk := viv.k * (1.0 - tr_sit) * (1.0 - tr_back); var calme := 1.0 - clampf(absf(tr_spin) * 1.5, 0.0, 1.0)      # en rotation, bras et jambes restent à la figure
	tuck *= (1.0 - pousse) * (1.0 - 0.7 * air) * (1.0 - gw)                                      # en l'air on se regroupe à peine ; main sur le ski, le grab décide seul (sinon les deux flexions s'ajoutent et il s'écrase sur lui-même)
	var a := (0.42 + crouch * 0.6 + tuck * 0.45) * (1.0 - 0.38 * minf(1.0, absf(lean)))      # en virage, la jambe extérieure s'allonge
	a = lerpf(a, maxf(a, 1.22), maxf(0.0, amorti)) + 0.5 * minf(0.0, amorti)      # réception : il descend dans ses jambes
	a = clampf(a + (V.jambes * (1.0 - gw) * calme + 0.16 * V.charge * (1.0 - tuck) + 0.05 * absf(V.roule) + 0.012 * V.souffle + 0.14 * maxf(V.garde[0], V.garde[1])) * vk, 0.12, maxf(a, 1.30))
	var lt: float = dims.thigh
	var ls: float = dims.shin
	var bo := bosse * (1.0 - tuck) * (1.0 - air) * (1.0 - gw) * (1.0 - tr_sit) * (1.0 - tr_back) * (1.0 - clampf(absf(tr_spin) * 2.0, 0.0, 1.0))
	if bo > 0.0: a = lerpf(a, acos(clampf(cos(0.68 + 0.12 * brake) - releve / (lt + ls), 0.48, 0.985)) + 0.35 * V.jambes * vk + 0.35 * maxf(0.0, amorti), bo)
	var vi := virage * (1.0 - bo) * (1.0 - tuck) * (1.0 - air) * (1.0 - gw) * (1.0 - tr_sit) * (1.0 - tr_back) * (1.0 - brake) * (1.0 - maxf(0.0, amorti)) * (1.0 - minf(1.0, wobble)) * (1.0 - clampf(absf(tr_spin) * 2.0, 0.0, 1.0))
	if vi > 0.0: a = lerpf(a, 0.26 + 0.44 * smoothstep(0.10, 0.60, absf(lean)) + 0.16 * V.charge * smoothstep(0.1, 0.4, absf(lean)) + 0.6 * V.jambes * vk, vi)
	var ankle_y: float = dims.ankle + 0.075
	lean = clampf(lean, -0.78, 0.78) if bo <= 0.0 else clampf(lerpf(clampf(lean, -0.78, 0.78), clampf(lean, -0.70, 0.70) - devers * 0.85, bo), -0.85, 0.85)
	var lean_t := Transform3D(_rz(lean), Vector3.ZERO)
	var hips_pos := Vector3(-lean * (0.12 + 0.05 * vk + 0.13 * vi) + V.hanche * vk, ankle_y + (lt + ls) * cos(a) * 0.97, -sin(a) * 0.17 + clampf(ski_pitch, -0.35, 0.20) * 0.62 * bo)
	if bo > 0.0:      # genoux repliés vers la poitrine, pas à genoux : une chaussure de ski laisse le tibia avancer d'une trentaine de degrés, c'est donc le bassin qui recule
		var p := clampf(ski_pitch, -0.40, 0.25); var th := 0.52 - p; var gz := -0.045 - ankle_y * sin(p) + ls * sin(th); var gy := ankle_y * cos(p) + ls * cos(th)
		hips_pos.z = lerpf(hips_pos.z, maxf(minf(hips_pos.z, gz - sqrt(maxf(0.0, lt * lt - (hips_pos.y - gy) * (hips_pos.y - gy)))), -0.46), bo * smoothstep(0.52, 0.80, a))
	var hips_t := lean_t * Transform3D(_rx(a * 0.35), hips_pos)
	# la jambe extérieure ne peut pas s'allonger : le bassin descend jusqu'à ce qu'elle atteigne sa chaussure
	var reach := (lt + ls) * 0.985
	var outer := Vector3(0.13 * signf(lean), ankle_y, -0.045)
	var hip_o := hips_t * Vector3(0.115 * signf(lean), -0.01, 0)
	if absf(lean) > 0.02 and hip_o.distance_to(outer) > reach:
		hips_t.origin += (outer - hip_o) * (1.0 - reach / hip_o.distance_to(outer))
	hips_t.origin.y += float(gk.get("bassin", 0.0)) * gw
	var fold: float = 0.18 + a * 0.12 + tuck * 0.85 + tr_tuck * 0.62 - tr_arch * 0.62 - tr_open * 0.10 + maxf(0.0, amorti) * 0.42 * (1.0 - 0.7 * tuck)
	fold += (0.20 * smoothstep(0.10, 0.60, absf(lean)) - 0.06) * vi - 0.22 * tr_back
	if bo > 0.0: fold = lerpf(fold, clampf(0.13 + 0.48 * smoothstep(0.62, 1.1, a) + 0.25 * maxf(0.0, amorti) - 0.85 * aplomb - a * 0.35, -0.62, 0.6), bo)
	if tr_back > 0.001: hips_t.basis = hips_t.basis * Basis(Vector3.UP, tr_side * 0.22 * tr_back)
	var torso_t := hips_t * Transform3D(Basis(Vector3.UP, tr_side * 0.70 * tr_back + tr_spin * 0.55 * (1.0 - 0.6 * gw) + float(gk.yaw) * gw) * Basis(Vector3.UP, (-0.30 * lean * (1.0 - tuck) - 0.28 * V.ecarte + 0.35 * V.roule + V.tord) * vk * (1.0 - gw) + vallee * (bo + 0.85 * vi)) * _rx(lerpf(fold, minf(maxf(fold * 0.5, 0.0), 0.18) + float(gk.fold), gw) + (V.buste.x + 0.12 * maxf(V.garde[0], V.garde[1]) + 0.10 * V.charge * (1.0 - tuck) + 0.010 * V.souffle) * vk * (1.0 - 0.6 * gw)) * _rz(-lean * (0.55 + 0.27 * vk * (1.0 - tuck) + 0.14 * bo + 0.46 * vi) - devers * 0.85 * bo + float(gk.roll) * gw + (V.buste.y + 0.30 * V.roule + 0.16 * V.ecarte) * vk), Vector3.ZERO)      # en virage, les épaules restent presque à plat et regardent vers l'aval pendant que les jambes se couchent
	var sw := tr_sit; var look := 0.42 * sin(t * 0.37) + 0.18 * sin(t * 0.83 + 1.0)
	if sw > 0.0:                          # il s'assoit : le bassin part en arrière et descend, le buste se redresse contre le dossier
		hips_t = hips_t.interpolate_with(Transform3D(_rx(-0.12), BASSIN), sw)
		torso_t = Transform3D(Basis(torso_t.basis.get_rotation_quaternion().slerp(Quaternion(Vector3.RIGHT, 0.06 + 0.015 * sin(t * 1.4)), sw)), hips_t.origin)
	var hx := -(0.18 + a * 0.42 + tuck * 0.6) * 0.8 * (1.0 - 0.9 * sw); hx = lerpf(hx, -0.06 - 0.35 * smoothstep(0.55, 1.2, a), bo)
	var head_t := torso_t * Transform3D(Basis(Vector3.UP, tr_side * 1.35 * tr_back + tr_spin * 0.75 + look * sw + (V.regard + 0.24 * lean * (1.0 - tuck) - 0.18 * V.roule) * vk * (1.0 - gw)) * _rx(hx + (V.hoche - V.buste.x * 0.8 + 0.10 * maxf(V.garde[0], V.garde[1])) * vk * (1.0 - 0.75 * tr_back) - tr_tuck * 0.25 - tr_arch * 0.35) * _rz(lean * (0.3 - 0.22 * vk) - float(gk.roll) * gw * 0.7 - V.buste.y * 0.7 * vk), dims.head)
	var plough := brake * 0.28 * (1.0 - 2.0 * tr_back)            # en arrière, le chasse-neige s'ouvre devant, talons serrés
	var ski_t: Array[Transform3D] = []
	for s in 2:
		var sx := (0.13 + brake * 0.15) * (-1.0 if s == 0 else 1.0)
		var inner := maxf(0.0, lean if s == 0 else -lean)        # ski intérieur : un peu avancé, jambe plus repliée
		# chaque ski pivote sur sa propre carre, au niveau de la neige
		var tr := Transform3D(lean_t.basis * Basis(Vector3.UP, plough if s == 0 else -plough), Vector3(sx, absf(sin(lean)) * 0.035 + V.pied[s] * vk, inner * 0.16 + V.avance[s] * vk * (1.0 - gw) * (1.0 - tuck)))
		if absf(ski_pitch) > 0.002: tr.basis = tr.basis * _rx(-ski_pitch)
		if gw > 0.0:
			var q: Array = gk.ski[s]
			tr = Transform3D(tr.basis * Basis(Vector3.UP, float(q[2]) * gw) * _rx(float(q[1]) * gw) * _rz(float(q[3]) * gw), tr.origin + (q[0] as Vector3) * gw)
		if sw > 0.0:                      # skis qui pendent : spatules un peu tombantes, chacun vit sa vie
			var dn := (0.15 if s == 0 else 0.10) + 0.045 * sin(t * 1.1 + s * 1.9)
			tr = tr.interpolate_with(Transform3D(Basis(Vector3.UP, (0.05 if s == 0 else -0.07)) * _rx(dn), Vector3((-0.13 if s == 0 else 0.13), 0.0, 0.0)), sw)
		var loose := maxf(maxf(absf(tr_spin) * 0.8, tr_tuck), tr_open * 0.5) * (1.0 - gw)      # en l'air les skis ne restent jamais parfaitement parallèles
		if loose > 0.01: tr = Transform3D(tr.basis * Basis(Vector3.UP, (0.10 if s == 0 else -0.07) * loose) * _rx((-0.16 if s == 0 else 0.05) * loose - tr_tuck * 0.12), tr.origin + Vector3(0, (0.07 if s == 0 else 0.0) * loose, (0.05 if s == 0 else -0.04) * loose))
		ski_t.append(tr)
		skis[s].transform = tr
	# main sur le ski : le buste se penche vers elle, puis le corps s'approche ; jamais au point de replier un genou au-delà de 135°
	var held := {}; var court := sqrt(lt * lt + ls * ls - 2.0 * lt * ls * cos(PI - 2.36))
	for h in gk.hand: held[h[0]] = ski_t[h[1]] * (h[2] as Vector3)
	var tete := torso_t.affine_inverse() * head_t
	for i in (6 if gw > 0.0 else (1 if sw < 0.5 else 0)):
		if gw > 0.0:
			for h in held:
				var W: Vector3 = held[h]; var S: Vector3 = torso_t * Vector3((-1.0 if h == 0 else 1.0) * dims.shoulder.x, dims.shoulder.y, dims.shoulder.z); var far: float = S.distance_to(W) - (dims.upper + dims.fore) * 0.97
				if far <= 0.0: continue
				var ax := (S - torso_t.origin).cross(W - S)
				if ax.length() > 0.001: torso_t.basis = Basis(ax.normalized(), minf(far / S.distance_to(torso_t.origin), 0.10) * gw) * torso_t.basis
				var mv: Vector3 = (W - S).normalized() * far * 0.5 * gw; hips_t.origin += mv; torso_t.origin += mv
		for s in 2:
			var A: Vector3 = ski_t[s] * Vector3(0, ankle_y, -0.045); var v := hips_t * Vector3(-0.115 if s == 0 else 0.115, -0.01, 0) - A; var l := v.length()
			if l < court: var mv := (v / maxf(l, 0.05) + Vector3(0, 0.6, -0.25)).normalized() * (court - l); hips_t.origin += mv; torso_t.origin += mv
			elif bo > 0.0 and l > reach: var mv := v * (reach / l - 1.0); hips_t.origin += mv; torso_t.origin += mv      # jambes tendues dans le creux : jamais plus longues qu'elles ne sont
	head_t = torso_t * tete
	com = lerpf(hips_t.origin.y + 0.12, 0.95, sw)
	var elan := _cadence(pousse)                  # -1 bras derrière .. 1 bras devant
	var bend := [Vector3.ZERO, Vector3.ZERO]      # côté du coude, quand la main a une place précise
	var bws := [0.0, 0.0]
	var elbow := []
	var wrist := []
	var upper_b := []
	var lower_b := []
	var vise: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]      # vers où pointe chaque bâton
	var tw := smoothstep(0.1, 0.85, tuck) * (1.0 - air)
	for s in 2:
		var sg := -1.0 if s == 0 else 1.0
		var pl := sin(minf(1.0, plant) * PI) * (1.0 - tuck) if plant_side == int(sg) else 0.0
		var ux := -0.72 - tuck * 0.5 - elan * 0.62 * pousse - pl * 0.30 * (1.0 - 0.8 * vi)
		var uz := sg * (0.3 - tuck * 0.18) + sg * 0.44 * air + (sg * (0.75 + 0.45 * sin(t * 10.0 + s * 2.0)) * wobble * (1.0 - vk)) + sg * vk * wobble * (0.60 + 0.75 * maxf(0.0, V.roule * sg * 1.6))      # il rattrape avec le bras opposé, pas en battant des deux
		var el := -0.8 - tuck * 0.55 + pl * 0.40 * (1.0 - 0.3 * vi) + maxf(0.0, -elan) * 0.55 * pousse
		if vk > 0.0:                          # mains devant lui et bien ouvertes ; en virage, l'extérieure descend vers la neige et l'intérieure avance
			var l := vk * (1.0 - tuck) * (1.0 - pousse) * (1.0 - air) * smoothstep(0.5, 5.0, vite); var ext := lean * sg
			ux += (-0.24 + (0.22 * maxf(0.0, ext) - 0.10 * maxf(0.0, -ext)) * (1.0 - 0.5 * vi) + 0.10 * vi) * l; uz += sg * (0.16 + (0.30 * maxf(0.0, ext) + 0.10 * maxf(0.0, -ext)) * (1.0 - 0.75 * vi)) * l; el += (-0.30 - 0.35 * maxf(0.0, -ext) + 0.30 * maxf(0.0, ext)) * l
			ux -= wobble * vk * 0.7 * maxf(0.0, V.roule * sg)
		if bo > 0.0: ux = lerpf(ux, -0.74 - pl * 0.45, bo); uz += sg * 0.20 * bo; el = lerpf(el, -0.78 + pl * 0.45, bo)      # mains devant, à hauteur de poitrine ; celle qui plante se tend vers la bosse suivante
		if vi > 0.0: ux -= 0.20 * vi; uz += (sg * 0.12 - lean * 0.16) * vi      # le buste ne penche plus, les bras n'ont plus à compenser
		if V.vol * vk > 0.0: var l := V.vol * vk * calme * (1.0 - tuck); ux -= 0.30 * l; uz += sg * 0.34 * l; el -= 0.25 * l
		if amorti > 0.0: var k := amorti * (1.0 - tuck) * (1.0 - pousse); ux = lerpf(ux, -1.30, k); uz = lerpf(uz, sg * 0.75, k); el = lerpf(el, -0.65, k)      # les bras s'ouvrent devant lui pour l'équilibre
		var dir := Vector3(sg * 0.24, -0.62, -0.75)                                        # en glisse : pointes en arrière, juste au-dessus de la neige
		dir = dir.lerp(Vector3(sg * 0.42, -0.60, -0.70), brake); dir = dir.lerp(Vector3(sg * 0.50, -0.30, -0.80), tr_back); dir = dir.lerp(Vector3(sg * 0.55, -0.45, -0.70), minf(1.0, wobble))
		dir = dir.lerp(Vector3(sg * 0.38, -0.45, -0.80), air)
		if vi > 0.0 and neige != null:      # la pointe rase la neige sans jamais y entrer : bâton intérieur presque droit quand la main est haute, bâton extérieur vers l'arrière et le dehors, loin de la chaussure
			var ex := smoothstep(-0.25, 0.25, lean * sg); var plat := Vector3(sg * lerpf(0.30, 0.62, ex), 0.0, -0.80).normalized(); var F: Vector3 = _poing[s] if _poing[s] != Vector3.ZERO else Vector3(sg * 0.4, 1.0, 0.3); F += _dec[s]; var y := lerpf(0.80, 0.58, ex)
			for i in 2:
				var b := global_transform * (F + (plat * sqrt(1.0 - y * y) - Vector3(0, y, 0)) * LONG); y = clampf(y + (b.y - neige.height(b.x, b.z) - 0.07) / LONG * 0.8 * float(b.y - neige.height(b.x, b.z) < 0.07 or i > 0), 0.05, lerpf(0.86, 0.66, ex))
			dir = dir.lerp(plat * sqrt(1.0 - y * y) - Vector3(0, y, 0), vi)
		if air > 0.01:
			var lead := tr_spin * sg                    # > 0 : bras du côté où l'on tourne
			var sp := absf(tr_spin)
			ux = lerpf(ux, 0.55 if lead > 0.0 else -1.25, sp * 0.9); uz = lerpf(uz, sg * (0.85 if lead > 0.0 else -0.25), sp * 0.9); el = lerpf(el, -1.25, sp * 0.8)
			ux = lerpf(ux, -1.15, tr_tuck); uz = lerpf(uz, sg * 0.10, tr_tuck); el = lerpf(el, -1.0, tr_tuck)
			ux = lerpf(ux, -2.55, tr_arch); uz = lerpf(uz, sg * 0.45, tr_arch); el = lerpf(el, -0.25, tr_arch)
			ux = lerpf(ux, -0.45, tr_open); uz = lerpf(uz, sg * 1.25, tr_open); el = lerpf(el, -0.45, tr_open)
			if gw > 0.0 and not held.has(s): ux = lerpf(ux, 0.25, gw); uz = lerpf(uz, sg * 1.75, gw); el = lerpf(el, -0.5, gw)      # bras libre écarté, pour l'équilibre
		var sh: Vector3 = dims.shoulder
		var up_t := torso_t * Transform3D(_rx(ux) * _rz(uz), Vector3(sg * sh.x, sh.y, sh.z))
		var lo_t := up_t * Transform3D(_rx(el), Vector3(0, -dims.upper, 0))
		var wr_t := lo_t * Transform3D(Basis(), Vector3(0, -dims.fore, 0))
		elbow.append(lo_t.origin); wrist.append(wr_t.origin); upper_b.append(up_t.basis); lower_b.append(lo_t.basis)
		var S: Vector3 = up_t.origin
		if vk > 0.0:                          # les mains ont leur poids : elles suivent le corps avec un temps de retard
			var W: Vector3 = (wrist[s] as Vector3) + V.mains[s] * vk * (1.0 - gw) * (1.0 - 0.75 * tw) * (1.0 - 0.8 * tuck) * calme; W = S + (W - S).limit_length((dims.upper + dims.fore) * 0.985); elbow[s] = _elbow(S, W, (elbow[s] as Vector3) - (S + W) * 0.5); wrist[s] = W
		# main posée quelque part : [poids, où, côté du coude, bâton]
		var gd := smoothstep(0.0, 1.0, V.garde[s]) * vk * (1.0 - gw)
		for q in [[tw, torso_t * Vector3(sg * 0.10, sh.y + 0.30, 0.20), torso_t.basis * Vector3(sg * 0.55, -0.25, 0.8), Vector3(sg * 0.17, 0.05, -1.0)],      # schuss : poings devant le menton, bâtons coincés sous les bras
				[gw if held.has(s) else 0.0, held.get(s, Vector3.ZERO), torso_t.basis * Vector3(sg * 0.9, 0.2, -0.6), Vector3(sg, 1, 1) * (gk.pointe as Vector3)],
				[gd, head_t.origin + Vector3(sg * 0.05, 0.05 if V.garde[s] >= V.garde[1 - s] else -0.13, 0.25 + (0.05 if s == 0 else 0.0)), torso_t.basis * Vector3(sg * 0.9, -0.15, 0.55), Vector3(sg * 0.42, -0.55, -0.72)],      # branches : avant-bras en travers du visage
				[sw, Vector3(sg * 0.17, 0.80, -0.22), torso_t.basis * Vector3(sg * 0.35, -0.8, -0.5), Vector3(sg * (0.10 if s == 0 else 0.02), -0.50, 1.0)]]:      # mains sur le garde-corps, bâtons au-dessus des genoux
			var k: float = q[0]
			if k <= 0.0: continue
			var W: Vector3 = (wrist[s] as Vector3).lerp(q[1], k); W = S + (W - S).limit_length((dims.upper + dims.fore) * 0.99)
			elbow[s] = (elbow[s] as Vector3).lerp(_elbow(S, W, q[2]), k); wrist[s] = W; bend[s] = q[2]; bws[s] = maxf(bws[s], k); dir = dir.lerp((q[3] as Vector3).normalized(), k)
		if gw > 0.0 and not held.has(s): dir = dir.lerp(Vector3(sg * 0.62, -0.42, -0.66), gw)
		# pointe plantée dans la neige : la main suit le manche, la pointe ne bouge plus
		var e := _pointe(s, sg, pl, wrist[s], pousse, sw + air + tw + gw + gd < 0.5)
		if e.size() > 0:
			var W: Vector3 = (wrist[s] as Vector3).lerp(e[0], e[2]); W = S + (W - S).limit_length((dims.upper + dims.fore) * 0.985); var away := Vector3(sg * 0.55, -0.1, -0.8)
			elbow[s] = (elbow[s] as Vector3).lerp(_elbow(S, W, away), e[2]); wrist[s] = W; bend[s] = away; bws[s] = maxf(bws[s], e[2]); dir = e[1]
		# la main ne saute jamais : un bâton qui se lève, un virage qui change, tout passe par un geste
		var bout: Vector3 = _poing[s]
		if bout != Vector3.ZERO and pas < 0.5:
			var l: float = bout.distance_to(wrist[s]); var most := minf(7.5 if gw + absf(tr_spin) > 0.1 else 5.0, 1.4 + 14.0 * l) * pas
			if l > most:
				var W := bout.move_toward(wrist[s], most); W = S + (W - S).limit_length((dims.upper + dims.fore) * 0.99); var cote: Vector3 = (elbow[s] as Vector3) - (S + (wrist[s] as Vector3)) * 0.5
				elbow[s] = _elbow(S, W, cote if cote.length() > 0.02 else Vector3(sg * 0.55, -0.1, -0.8)); wrist[s] = W
		if vi > 0.0:      # penché sur la main qui touche, le menton arrive au-dessus du manche : la main s'écarte devant lui
			var o: Vector3 = (wrist[s] as Vector3) + Vector3(0, 0.09, 0) - head_t * Vector3(0, 0.08, 0); var trop := 0.33 - o.length()
			if trop > 0.0: var W: Vector3 = (wrist[s] as Vector3) + Vector3(sg * 0.8, -0.1, 0.6).normalized() * trop * 1.3 * vi; W = S + (W - S).limit_length((dims.upper + dims.fore) * 0.985); elbow[s] = _elbow(S, W, (elbow[s] as Vector3) - (S + (wrist[s] as Vector3)) * 0.5); wrist[s] = W
		_poing[s] = wrist[s]
		vise[s] = dir.normalized()
	# ---- recopie sur le squelette (pilote exprimé dans le repère du modèle -> espace squelette)
	hips_t = m2s * hips_t; torso_t = m2s * torso_t; head_t = m2s * head_t
	for s in 2:
		ski_t[s] = m2s * (ski_t[s] as Transform3D)
		elbow[s] = m2s * (elbow[s] as Vector3); wrist[s] = m2s * (wrist[s] as Vector3)
		upper_b[s] = m2s.basis * (upper_b[s] as Basis); lower_b[s] = m2s.basis * (lower_b[s] as Basis)
	var L := func(x: String) -> String: return x + "_l"
	var R := func(x: String) -> String: return x + "_r"
	var p_par := sk.get_bone_parent(bi["pelvis"])
	var pinv := sk.get_bone_global_pose(p_par).affine_inverse() if p_par >= 0 else Transform3D()
	sk.set_bone_pose_position(bi["pelvis"], pinv * hips_t.origin)
	_set_q("pelvis", hips_t.basis * (rest["pelvis"] as Transform3D).basis)
	var qh := hips_t.basis.get_rotation_quaternion()
	var qt := torso_t.basis.get_rotation_quaternion()
	var qhd := head_t.basis.get_rotation_quaternion()
	_set_q("spine_01", Basis(qh.slerp(qt, 0.4)) * (rest["spine_01"] as Transform3D).basis)
	_set_q("spine_02", Basis(qh.slerp(qt, 0.75)) * (rest["spine_02"] as Transform3D).basis)
	_set_q("spine_03", Basis(qt) * (rest["spine_03"] as Transform3D).basis)
	_set_q("neck_01", Basis(qt.slerp(qhd, 0.5)) * (rest["neck_01"] as Transform3D).basis)
	_set_q("head", Basis(qhd) * (rest["head"] as Transform3D).basis)
	for s in 2:
		var side: Callable = L if s == 1 else R          # bras 1 = gauche (+X)
		var pu := (upper_b[s] as Basis) * Vector3.FORWARD; var pl2 := (lower_b[s] as Basis) * Vector3.BACK
		if bend[s] != Vector3.ZERO: var bn: Vector3 = m2s.basis * (bend[s] as Vector3).normalized(); pu = pu.lerp(bn, bws[s]); pl2 = pl2.lerp(-bn, bws[s])
		_aim(side.call("upperarm"), side.call("lowerarm"), elbow[s], Vector3.FORWARD, pu)
		_aim(side.call("lowerarm"), side.call("hand"), wrist[s], Vector3.BACK, pl2)
		var hn: String = side.call("hand"); var fn: String = side.call("lowerarm")
		_set_q(hn, _gpose(fn).basis * (rest[fn] as Transform3D).basis.inverse() * (rest[hn] as Transform3D).basis)
	# jambes : IK à deux os vers la chaussure ; les genoux gardent 19 cm d'écart
	var splay := _splay(ski_t, lean, ankle_y, lt, ls)
	for s in 2:
		_leg(s, ski_t[s], (ski_t[s] as Transform3D).basis * Vector3.BACK + qh * Vector3.BACK * 1.2 * gw + Vector3(1, 0, 0) * (-lean * 0.5 + (splay if s == 1 else -splay)))
	_batons(vise, held, gw)
	_plis()
	_released(false, null)

# ------------------------------------------------------------------ bâtons
var neige: HeightField = null        # donnés par main.gd avant pose() : la neige, la vitesse, le temps écoulé ; sans eux (outils), les bâtons prennent leur place d'un coup
var vite := 0.0
var amorti := 0.0                    # réception d'un saut : 0 debout .. 1 au plus bas, un peu négatif quand il se redresse
var pas := 1.0
var au_sol := true
const LONG := 1.2                    # de la main à la pointe
var _poing: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]    # poignet à l'image d'avant (repère du skieur)
var _axe: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]      # sens main -> pointe (repère du skieur)
var _tourne: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]   # vitesse de rotation de chaque bâton (rad/s) : il a du poids, il part et s'arrête en douceur
var _fixe := [null, null]            # pointe plantée (monde)
var _tenu := [0.0, 0.0]              # la main suit le manche (0..1)
var _dec: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]      # creux du poing par rapport au poignet
var _cy := 0.0                       # poussée : 0..0.4 bras qui reviennent, puis appui
var _pl0 := [0.0, 0.0]
var _fait := [false, false]

## poussée des deux bâtons : retour rapide des bras, puis appui dont la durée suit la vitesse
func _cadence(k: float) -> float:
	if k < 0.05: _cy = 0.15; return 0.0
	_cy = fposmod(_cy + minf(pas, 0.05) * (0.4 / 0.42 if _cy < 0.4 else 0.6 / clampf(1.15 / maxf(vite, 1.0), 0.30, 0.65)), 1.0)
	return -cos(_cy / 0.4 * PI) if _cy < 0.4 else cos((_cy - 0.4) / 0.6 * PI)

## une pointe plantée : [place de la main, sens du bâton, poids] ; elle se plante devant, reste fixe pendant que le corps passe, puis se lève
func _pointe(s: int, sg: float, pl: float, W: Vector3, pousse: float, ok: bool) -> Array:
	var monte: bool = pl > _pl0[s]; _pl0[s] = pl
	if pl < 0.05: _fait[s] = false                   # une seule touche par virage
	if neige == null or pas > 0.5 or not ok or not au_sol: _fixe[s] = null; _tenu[s] = 0.0; return []
	var inv := global_transform.affine_inverse(); var F := W + _dec[s]
	if _fixe[s] != null:
		var d: Vector3 = inv * (_fixe[s] as Vector3) - F; var u := d.normalized()
		var fini: bool = vite > 8.0 or u.z < -0.72 or d.length() > LONG + 0.30 or d.length() < 0.75 or (pousse > 0.3 and _cy < 0.4)
		if not fini:
			_tenu[s] = move_toward(_tenu[s], 1.0, pas * 14.0); return [inv * (_fixe[s] as Vector3) - u * LONG - _dec[s], u, _tenu[s]]
		_fixe[s] = null
	_tenu[s] = 0.0
	var but := Vector3.ZERO; var planter := false
	if pousse > 0.3: but = Vector3(sg * 0.10, -0.96, 0.10 if _cy < 0.4 else -0.10) if _cy > 0.12 else Vector3(sg * 0.22, -0.45, -0.85); planter = _cy >= 0.4 and _cy < 0.6
	elif pl > 0.05 and not _fait[s] and (monte or pl > 0.6): 
		var o := global_transform * (F + Vector3(sg * 0.2, 0, 0.5)); var c := clampf((o.y - neige.height(o.x, o.z)) / LONG, 0.55, 0.94)      # plus la main est basse, plus la pointe part devant
		but = Vector3(sg * 0.24, -c, sqrt(maxf(0.01, 0.94 - c * c))).normalized(); planter = pl > 0.5 and vite < 7.0      # plus vite, la pointe ne fait qu'effleurer la neige : plantée, elle filerait derrière lui en un éclair
	if but == Vector3.ZERO: return []
	var k := 0.0
	if pousse <= 0.3:                                # la main descend jusqu'à ce que la pointe touche, même penché de l'autre côté
		var t := global_transform * (F + but * LONG); t.y -= clampf(t.y - neige.height(t.x, t.z), 0.0, 0.5); W = inv * t - but * LONG - _dec[s]; k = smoothstep(0.05, 0.7, pl)
	if planter:
		if _axe[s].angle_to(but) > 0.35 or _poing[s].distance_to(W) > 0.15: return [W, but, k]      # le bâton ou la main n'est pas encore devant
		var tip := global_transform * (_poing[s] + _dec[s] + _axe[s] * LONG); var g := neige.height(tip.x, tip.z)
		if tip.y < g + 0.22: tip.y = g - 0.03; _fixe[s] = tip; _tenu[s] = k; _fait[s] = true
	return [W, but, k]

## bout du bâton s, dans le monde
func pointe(s: int) -> Vector3: return global_transform * (poles[s].transform.origin + _axe[s] * LONG)

## place les bâtons : jamais dans la neige, à travers un ski ou le corps, et jamais d'un coup sec
func _batons(vise: Array[Vector3], held: Dictionary, gw: float) -> void:
	var inv := m2s.affine_inverse(); var B := inv * _gpose("pelvis").origin; var N := inv * _gpose("neck_01").origin; var seg := [[B.lerp(N, 0.15), B.lerp(N, 0.75), 0.165]]
	for e in ["_r", "_l"]: var K := inv * _gpose("calf" + e).origin; seg.append([inv * _gpose("thigh" + e).origin, K, 0.10]); seg.append([K, inv * _gpose("foot" + e).origin, 0.08])
	var H := inv * _gpose("head") * Vector3(0, 0.08, 0); var tete := [[H, H + Vector3(0, 0.02, 0), 0.16]]
	for s in 2:
		var e := "_l" if s == 1 else "_r"; var sg := -1.0 if s == 0 else 1.0; var W := inv * _gpose("hand" + e).origin; var F := W + _dec[s]; var d := vise[s]
		if _fixe[s] == null:
			for i in 10:
				var bad := _gene(F, d, seg)
				if bad == Vector3.ZERO: break
				d = (d + bad.normalized() * 0.10 + Vector3(sg * 0.05, 0, 0)).normalized()
			var par := Vector3(sg * 0.06, 0.07, 0.06) if vise[s].z > d.z + 0.1 else Vector3(0, 0.07, -0.02); d = _hors_neige(F, d, par)      # il passe devant en contournant par le côté
			if _axe[s] != Vector3.ZERO and pas < 0.5:
				var g := _axe[s].angle_to(d); if g > 0.25: d = _hors_neige(F, _axe[s].slerp(d, 0.25 / g).normalized(), par)      # le chemin aussi évite la neige, pas seulement l'arrivée
				d = _elan(s, d, 9.0 if vise[s].z > 0.2 else 13.0, _creux(F, _axe[s]), g)
				var r := d      # en chemin, il bute contre la jambe au lieu de la traverser
				for i in 6:
					var bad := _gene(F, r, seg + tete, false)
					if bad == Vector3.ZERO: break
					r = (r + bad.normalized() * 0.04).normalized()
				var h := d.angle_to(r)
				if h > 0.001: d = d.slerp(r, minf(1.0, CONTOUR * pas / h)).normalized(); var ax := _axe[s].cross(d); _tourne[s] = ax.normalized() * minf(13.0, _axe[s].angle_to(d) / maxf(pas, 0.001)) if ax.length() > 1e-5 else Vector3.ZERO
		var avant: Vector3 = _axe[s]; _axe[s] = d
		var y := -d; var x := Vector3.RIGHT - y * y.x; x = x.normalized(); poles[s].transform = Transform3D(Basis(x, y, x.cross(y)), W)
		_grip(s, 1.0 - 0.6 * gw if held.has(s) else 1.0); _dec[s] = poles[s].transform.origin - W
		if _fixe[s] != null:
			var q := (global_transform.affine_inverse() * (_fixe[s] as Vector3) - poles[s].transform.origin).normalized(); var g: float = avant.angle_to(q); var most := (13.0 + vite) * pas
			if g > most and avant != Vector3.ZERO and pas < 0.5: q = avant.slerp(q, most / g).normalized()
			if avant != Vector3.ZERO and pas < 0.5: var ax := avant.cross(q); _tourne[s] = ax.normalized() * avant.angle_to(q) / maxf(pas, 0.001) if ax.length() > 1e-5 else Vector3.ZERO
			_axe[s] = q; y = -q; x = (Vector3.RIGHT - y * y.x).normalized(); poles[s].transform.basis = Basis(x, y, x.cross(y))

## le bâton s va vers la direction d comme un objet qui a du poids : il accélère, tourne à vmax au plus (rad/s), et ralentit avant d'arriver, sans dépasser
const CONTOUR := 6.0                 # vitesse avec laquelle un bâton glisse hors de la jambe qu'il touche (rad/s)
const FOUET := 75.0                  # accélération angulaire la plus forte (rad/s²)
func _creux(F: Vector3, d: Vector3) -> float: var p := global_transform * (F + d * LONG); return neige.height(p.x, p.z) - p.y if neige != null else 0.0
func _elan(s: int, d: Vector3, vmax: float, sous: float, reste: float) -> Vector3:      # sous : de combien la pointe est entrée dans la neige, qui la repousse d'autant plus vite ; reste : l'angle qui sépare de l'arrivée
	var fort := FOUET * (1.0 + 4.0 * smoothstep(0.03, 0.22, sous)); vmax += 5.0 * smoothstep(0.03, 0.22, sous); var dt := minf(pas, 0.05); var a := _axe[s]; var g := maxf(a.angle_to(d), reste); var ax := a.cross(d); ax = ax.normalized() if ax.length() > 1e-5 else Vector3.ZERO
	var veut := ax * minf(vmax, minf(g * (16.0 + 14.0 * smoothstep(0.03, 0.22, sous)), sqrt(1.3 * fort * g))); var w := _tourne[s] - a * _tourne[s].dot(a)
	w = w.move_toward(veut, fort * dt); _tourne[s] = w; var l := w.length()
	return a.rotated(w / l, l * dt).normalized() if l > 1e-4 else a

## de quel côté écarter un bâton qui traverse le corps ou un ski (nul : tout va bien)
func _gene(F: Vector3, d: Vector3, seg: Array, aussi_skis := true) -> Vector3:
	var a := F + d * 0.10; var b := F + d * LONG
	for q in seg:
		var c := Geometry3D.get_closest_points_between_segments(a, b, q[0], q[1]); var o := c[0] - c[1]
		if o.length() < q[2]: return o if o.length() > 0.01 else Vector3(signf(F.x), 0, 0)
	if aussi_skis: for k in skis:
		var i := k.transform.affine_inverse(); var u := i * (F - d * 0.12); var v := i * b
		if minf(u.y, v.y) > 0.05 or maxf(u.y, v.y) < -0.05: continue
		for t in [0.0, 0.5, 1.0]:                    # passe-t-il dans la largeur du ski, près de sa hauteur ?
			var h: float = [0.05, 0.0, -0.05][int(t * 2.0)]
			if absf(u.y - v.y) < 0.001 or (u.y - h) * (v.y - h) > 0.0: continue
			var x := u.lerp(v, (u.y - h) / (u.y - v.y))
			if absf(x.x) < 0.085 and x.z > -0.80 and x.z < 0.92: return k.transform.basis.x * (signf(F.x) if absf(x.x) < 0.03 else signf(x.x)) + k.transform.basis.y * 0.5
	return Vector3.ZERO

func _hors_neige(F: Vector3, d: Vector3, par: Vector3) -> Vector3:
	if neige == null: return d
	for i in 14:
		var p := global_transform * (F + d * LONG)
		var creux := neige.height(p.x, p.z) + 0.06 - p.y
		if creux < 0.0: break
		d = (d + par * clampf(creux / 0.10, 0.12, 1.0)).normalized()
	return d

## jambe s (0 droite, 1 gauche) : de la hanche à la chaussure du ski st, genou vers kp
func _leg(s: int, st: Transform3D, kp: Vector3) -> void:
	var e := "_l" if s == 1 else "_r"
	var lt: float = dims.thigh
	var ls: float = dims.shin
	var fwd := st.basis * Vector3.BACK
	var upv := st.basis * Vector3.UP
	var ankle := st * Vector3(0, dims.ankle + 0.075, -0.045)
	var hip := _gpose("thigh" + e).origin
	var dv := ankle - hip
	var dist := minf(dv.length(), (lt + ls) * 0.999)
	dv = dv.normalized()
	kp = (kp - dv * kp.dot(dv)).normalized()
	var ca := (lt * lt + dist * dist - ls * ls) / (2.0 * lt * dist)
	var along := lt * clampf(ca, -1.0, 1.0)
	var hgt := sqrt(maxf(0.0, lt * lt - along * along))
	var knee := hip + dv * along + kp * hgt
	var ankle_t := hip + dv * dist
	_aim("thigh" + e, "calf" + e, knee, Vector3.BACK, kp)
	_aim("calf" + e, "foot" + e, ankle_t, Vector3.BACK, kp)
	# le collier de la chaussure suit le tibia (genou avancé, flexion de cheville)
	var kd := (st.affine_inverse() * knee - ANKLE).normalized()
	cuffs[s].basis = _frame(kd, Vector3.BACK) * _frame(Vector3.UP, Vector3.BACK).inverse()
	_aim("foot" + e, "ball" + e, ankle_t + fwd * dims.foot_len - upv * dims.foot_drop, Vector3.UP, upv)

# ------------------------------------------------------------------ chute
var _off := false
var _tdir: Array[Vector3] = [Vector3.DOWN, Vector3.DOWN]
var _tips: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]      # pointes des bâtons (monde) : ils traînent au bout des dragonnes
var _tips_on := false
var _tips_avant := false               # déjà en train de traîner à l'image d'avant : on repart de là, le corps peut tourner d'un coup en se relevant, pas les bâtons

func _released(on: bool, doll: Ragdoll) -> void:
	if on:
		for s in 2: if not doll.free[s].is_empty(): (skis[s].get_child(0) as Node3D).global_transform = doll.free_ski(s)
	elif _off:
		for s in 2: (skis[s].get_child(0) as Node3D).transform = Transform3D()
	_off = on

## où sont ses articulations dans le monde, dans l'ordre de Ragdoll : lu sur la pose affichée, pour un ami dont on ne reçoit que la pose
func points() -> Array[Vector3]:
	var l: Array[Vector3] = []; l.resize(Ragdoll.COUNT); var M := global_transform * m2s.affine_inverse(); l[Ragdoll.HEAD] = M * _gpose("head") * Vector3.ZERO + global_transform.basis * Vector3(0, 0.02, 0.03)
	for s in 2:
		var e := "_l" if s == 1 else "_r"; var k := global_transform * skis[s].transform
		for q in [[Ragdoll.HIP, "thigh"], [Ragdoll.SHO, "upperarm"], [Ragdoll.ELB, "lowerarm"], [Ragdoll.WRI, "hand"], [Ragdoll.KNE, "calf"]]: l[q[0] + s] = M * _gpose(q[1] + e).origin
		l[Ragdoll.ANK + s] = k * ANKLE; l[Ragdoll.TIP + s] = k * Vector3(0, 0.02, 0.9); l[Ragdoll.TAIL + s] = k * Vector3(0, 0.02, -0.75)
	return l

## corps désarticulé ; w = 1 : entièrement livré à la chute, 0 : pose normale (appeler pose() juste avant)
func pose_doll(doll: Ragdoll, u: float, w: float, skis_off: bool, dt: float) -> void:
	var inv := global_transform.affine_inverse(); var m := m2s.affine_inverse()
	var pts := doll.points(u); var st: Array[Transform3D] = [doll.ski(0, pts), doll.ski(1, pts)]
	var P: Array[Vector3] = []
	for q in pts: P.append(inv * q)
	for s in 2:
		st[s] = inv * st[s]
		var e := "_l" if s == 1 else "_r"
		for k in [[Ragdoll.HIP, "thigh"], [Ragdoll.SHO, "upperarm"], [Ragdoll.ELB, "lowerarm"], [Ragdoll.WRI, "hand"], [Ragdoll.KNE, "calf"]]:
			P[k[0] + s] = (m * _gpose(k[1] + e).origin).lerp(P[k[0] + s], w)
		st[s] = skis[s].transform.interpolate_with(st[s].orthonormalized(), w)
	P[Ragdoll.HEAD] = (m * _gpose("head").origin + Vector3(0, 0.02, 0.03)).lerp(P[Ragdoll.HEAD], w)
	for i in P.size(): P[i] = m2s * P[i]
	# bassin et buste : repères bâtis sur les hanches et les épaules
	var hm := (P[0] + P[1]) * 0.5; var sm := (P[2] + P[3]) * 0.5; var up := (sm - hm).normalized()
	var fr := func(left: Vector3) -> Basis: var z := left.cross(up).normalized(); return Basis(up.cross(z).normalized(), up, z)
	var bh: Basis = fr.call(P[1] - P[0]); var bt: Basis = fr.call(P[3] - P[2])
	var r0: Transform3D = rest["pelvis"]; var off := ((rest["thigh_l"] as Transform3D).origin + (rest["thigh_r"] as Transform3D).origin) * 0.5 - r0.origin
	var pp := sk.get_bone_parent(bi["pelvis"]); var pinv := sk.get_bone_global_pose(pp).affine_inverse() if pp >= 0 else Transform3D()
	sk.set_bone_pose_position(bi["pelvis"], pinv * (hm - bh * off))
	_set_q("pelvis", bh * r0.basis)
	var qh := bh.get_rotation_quaternion(); var qt := bt.get_rotation_quaternion()
	for k in [["spine_01", 0.4], ["spine_02", 0.75], ["spine_03", 1.0]]: _set_q(k[0], Basis(qh.slerp(qt, k[1])) * (rest[k[0]] as Transform3D).basis)
	var hu := (P[Ragdoll.HEAD] - sm).normalized(); var hz := (bt.z - hu * bt.z.dot(hu)).normalized()
	var qn := (Basis(hu.cross(hz), hu, hz) * _rx(-0.30)).get_rotation_quaternion()
	_set_q("neck_01", Basis(qt.slerp(qn, 0.5)) * (rest["neck_01"] as Transform3D).basis)
	_set_q("head", Basis(qn) * (rest["head"] as Transform3D).basis)
	for s in 2:
		var e := "_l" if s == 1 else "_r"
		var eb := P[Ragdoll.ELB + s] - (P[Ragdoll.SHO + s] + P[Ragdoll.WRI + s]) * 0.5
		if eb.length() < 0.01: eb = -bt.z
		_aim("upperarm" + e, "lowerarm" + e, P[Ragdoll.ELB + s], Vector3.FORWARD, eb)
		_aim("lowerarm" + e, "hand" + e, _gpose("lowerarm" + e).origin + P[Ragdoll.WRI + s] - P[Ragdoll.ELB + s], Vector3.BACK, -eb)
		skis[s].transform = st[s]
		var ks := P[Ragdoll.KNE + s] - (P[Ragdoll.HIP + s] + m2s * (st[s] * ANKLE)) * 0.5
		_leg(s, m2s * st[s], ks if ks.length() > 0.01 else bh.z)
		_set_q("hand" + e, _gpose("lowerarm" + e).basis * (rest["lowerarm" + e] as Transform3D).basis.inverse() * (rest["hand" + e] as Transform3D).basis)
		_drag_pole(s, m * _gpose("hand" + e).origin, w, doll, dt); _grip(s, 1.0)
	_tips_on = true
	_released(skis_off, doll)

## le poing s'aligne sur le bâton (le poignet plie, 65° au plus) et le bâton passe au creux des doigts, pas par le poignet
func _grip(s: int, k: float) -> void:
	var e := "_l" if s == 1 else "_r"; var h := _gpose("hand" + e)
	if not _fist.has(s):
		var a := _gpose("middle_01" + e).origin; var b := _gpose("middle_02" + e).origin; var c := _gpose("middle_03" + e).origin
		var q := (b - a).cross(c - b).normalized(); if q.dot(m2s.basis * poles[s].transform.basis.y) < 0.0: q = -q
		_fist[s] = [h.affine_inverse() * ((a + b + c) / 3.0), h.basis.inverse() * q]      # creux et axe du poing, dans le repère de la main
	var ax: Vector3 = (h.basis * (_fist[s][1] as Vector3)).normalized(); var up := (m2s.basis * poles[s].transform.basis.y).normalized()
	var n := ax.cross(up); var g := minf(ax.angle_to(up), 1.13) * k
	if n.length() > 0.001 and g > 0.001: _set_q("hand" + e, Basis(n.normalized(), g) * h.basis); h = _gpose("hand" + e)
	poles[s].transform.origin = m2s.affine_inverse() * (h * (_fist[s][0] as Vector3))

func _drag_pole(s: int, hand: Vector3, w: float, doll: Ragdoll, dt: float) -> void:
	var h := global_transform * hand; var held := poles[s].transform
	if not _tips_avant or _tips[s].distance_to(h) > 4.0: _tips[s] = global_transform * (held * Vector3(0, -1.2, 0)); _tdir[s] = (_tips[s] - h).normalized()
	var tip := _tips[s] + Vector3(0, -3.0 * dt, 0); tip = h + (tip - h).normalized() * 1.2
	var g := doll.hf.height(tip.x, tip.z) + 0.03
	for i in 3:
		if tip.y < g: tip.y = g; tip = h + (tip - h).normalized() * 1.2
	var dw := (tip - h).normalized(); var tour := _tdir[s].angle_to(dw)
	if tour > 10.0 * dt and dt < 0.5: dw = _tdir[s].slerp(dw, 10.0 * dt / tour).normalized(); tip = h + dw * 1.2
	_tdir[s] = dw; _tips[s] = tip
	var d := (global_transform.basis.inverse() * (tip - h)).normalized()
	var z := held.basis.z - d * held.basis.z.dot(d)
	if z.length() < 0.05: z = held.basis.x
	z = z.normalized(); var y := -d
	poles[s].transform = held.interpolate_with(Transform3D(Basis(y.cross(z), y, z).orthonormalized(), hand), w)
