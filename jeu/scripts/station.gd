## La station : remontées qui tournent, bâtiments (emprises OpenStreetMap), jalons, disques et flèches de pistes.
class_name Station
extends Node3D

const COLORS := {"novice": Color(0.02, 0.36, 0.10), "easy": Color(0.02, 0.17, 0.66), "intermediate": Color(0.66, 0.02, 0.03),
	"advanced": Color(0.02, 0.02, 0.025), "expert": Color(0.02, 0.02, 0.025), "freeride": Color(0.85, 0.3, 0.02)}
const SIX := ["Mont-Blanc", "Arpette", "Carreley", "Vagère", "Pré-Saint-Esprit"]
var hf: HeightField
var mid: HeightField
var mask: Mask
var kit := {}
var mat: ShaderMaterial
var mat_gare: ShaderMaterial     # gares vues de près
var font: Font
var lines: Array = []            # remontées : {path, cum, len, n, speed, mms, box}
var _polys := {}                 # case de 24 m -> emprises de bâtiments
var pylons := {}                 # case de 16 m -> [Vector2]
var futs := {}                   # pylône -> (pied, sommet) du fût, en altitude : au-dessus, rien n'arrête
var gares: Array[Vector2] = []
var pads := {}                   # pylônes entourés d'un matelas
var props: Props
var solids: Solids
var labels: Array[Label3D] = []
var edges: Array = []            # points au bord des pistes (jeunes sapins)
var lift_near := 1e9             # distance de la caméra au pylône ou à la gare la plus proche (bruit de poulies)
var close := 160.0               # sièges détaillés, avec leurs passagers, en deçà de cette distance
var sobre := 1e9                 # au-delà, tous les sièges prennent le modèle le plus simple, sans passagers
var portee := 1300.0             # au-delà, une remontée n'a plus de sièges
var marge := 35.0                # siège hors de l'écran de plus que ça : pas dessiné (son ombre, elle, peut encore entrer dans l'image)
var lazy := 1.0                  # sièges du loin déplacés moins souvent (qualité)
var _t := 0.0
var _job := -1
var _far := []
var _job2 := -1
const CABLES := 1                # à augmenter si le calcul des pylônes change (_lift)
var _cables := {}                # remontée -> points hauts du câble, gardés d'un lancement à l'autre
var _cables_neufs := false
var _near_shapes := []

func _init(features: Dictionary, h: HeightField, md: HeightField, m: Mask, f: Font, so: Solids) -> void:
	solids = so; solids.station = self; props = Props.new(); props.station = self
	hf = h; mid = md; mask = m; font = f
	mat = ShaderMaterial.new(); mat.shader = load("res://shaders/objet.gdshader")
	var g: Node3D = load("res://models/station.glb").instantiate()
	for mi in g.find_children("*", "MeshInstance3D", true, false): kit[String(mi.name)] = mi.mesh
	g.free(); g = load("res://models/gares.glb").instantiate()
	for mi in g.find_children("*", "MeshInstance3D", true, false): kit[String(mi.name)] = mi.mesh
	mat_gare = ShaderMaterial.new(); mat_gare.shader = load("res://shaders/gare.gdshader"); for q in ["planches", "crepi"]: mat_gare.set_shader_parameter(q, load("res://data/mur_%s.webp" % q))
	g.free(); g = load("res://models/monde.glb").instantiate()
	for mi in g.find_children("GareTram", "MeshInstance3D", true, false): kit["GareTram"] = mi.mesh
	g.free()
	var ch = JSON.parse_string(FileAccess.get_file_as_string("res://data/chronos.json")) if FileAccess.file_exists("res://data/chronos.json") else {}
	_pistes = features["pistes"].filter(func(p): return ch is Dictionary and ch.has(p["name"]))
	var clef := "%d %d %d" % [CABLES, hash(features["lifts"]), h.empreinte()]; var lu: Variant = HeightField.relis("cables.bin", clef); if lu is Dictionary: _cables = lu
	for l in features["lifts"]: _lift(l)
	if _cables_neufs: HeightField.garde("cables.bin", clef, _cables)
	for i in lines.size(): lines[i].no = i      # le même numéro chez tout le monde
	_batit(features["buildings"])      # pendant que les jalons se posent ; attendu par finish_near()
	_job = WorkerThreadPool.add_task(func(): _far = _shapes(features["farBuildings"], 2048.0, false), true)      # 0,6 s de calcul pur : sur un autre cœur, posé par finish()
	_marks(features["pistes"]); finish_near(); _life()

## lampadaires, râteliers, tables, bonshommes de neige (data/village.json, tools/make_village.py) ; les gens : passants.gd
func _life() -> void:
	var v: Dictionary = Annexe.json("village"); var i := 0
	for e in [["lampes", "Lampadaire", 700.0], ["rateliers", "Ratelier", 420.0], ["tables", "Table", 520.0], ["bonshommes", "Bonhomme", 300.0]]:
		var sets := {}
		for q in v[e[0]]:
			i += 1; var k := Vector2i(floori(q[0] / 256.0), floori(q[1] / 256.0))
			if not sets.has(k): sets[k] = []
			sets[k].append([Transform3D(Basis(Vector3.UP, q[2]), Vector3(q[0], _ground(q[0], q[1]) - 0.06, q[1])), [Color(0.50, 0.05, 0.05), Color(0.62, 0.32, 0.04), Color(0.04, 0.16, 0.36), Color(0.06, 0.28, 0.20)][i % 4]])
		for k in sets: _many(e[1], sets[k], e[2])

## creux du câble entre deux appuis ; très tendu sur les longues portées (Vanoise Express : 1 860 m d'un seul jet)
func _fleche(L: float) -> float: return L * L * 0.00022 if L < 500.0 else minf(L * L * 0.00022, 55.0 + (L - 500.0) * 0.01)

func _ground(x: float, z: float) -> float:
	return hf.height(x, z) if hf.inside(x, z, 10.0) else mid.height(x, z)

## groupe d'exemplaires d'un même modèle ; items : [[Transform3D, Color], …]
func _many(name_: String, items: Array, far: float, parent: Node3D = self, shadow := true) -> MultiMeshInstance3D:
	var c := Vector3.ZERO
	for it in items: c += (it[0] as Transform3D).origin / items.size()
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_custom_data = true
	mm.mesh = kit[name_]; mm.instance_count = items.size()
	for i in items.size():
		var t: Transform3D = items[i][0]; t.origin -= c
		mm.set_instance_transform(i, t); mm.set_instance_custom_data(i, items[i][1])
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm; mi.material_override = mat; mi.position = c; mi.visibility_range_end = far
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	for i in items.size(): props.add(name_, mm, i, items[i][0], mi); _hard(name_, items[i][0], mi)
	if shadow and (name_ == "Ratelier" or name_ == "Lampadaire" or name_ == "Tete" or name_ == "TetePerche"): _double(mi, silhouette(name_, kit[name_]))
	return mi

## petit objet répété dans tout un quartier : la carte redessine le groupe entier à chaque étage d'ombre. Son ombre vient d'un double de quelques triangles, posé au même endroit ; à l'écran, la même
func _double(mi: MultiMeshInstance3D, forme: Mesh) -> MultiMeshInstance3D:
	var o := MultiMeshInstance3D.new(); o.multimesh = MultiMesh.new(); o.multimesh.transform_format = MultiMesh.TRANSFORM_3D; o.multimesh.use_custom_data = true; o.multimesh.mesh = forme; o.multimesh.instance_count = mi.multimesh.instance_count
	for i in mi.multimesh.instance_count: o.multimesh.set_instance_transform(i, mi.multimesh.get_instance_transform(i))
	if _noir == null: _noir = StandardMaterial3D.new(); _noir.cull_mode = BaseMaterial3D.CULL_DISABLED
	o.material_override = _noir; o.position = mi.position; o.visibility_range_end = mi.visibility_range_end; o.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY; mi.get_parent().add_child(o)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; mi.multimesh.set_meta("ombre", o.multimesh); return o
static var _noir: StandardMaterial3D
static var _formes := {}
## porte-skis : une planche par paire de skis, là où le modèle en a une (3 236 triangles -> 52) ; lampadaire : mât, bras et lanterne (240 -> 36)
static func silhouette(nm: String, modele: Mesh) -> Mesh:
	if _formes.has(nm): return _formes[nm]
	var v := PackedVector3Array(); var boite := func(a: Vector3, b: Vector3):
		var c := BoxMesh.new(); c.size = (b - a).abs(); var w := c.get_mesh_arrays(); for i in w[Mesh.ARRAY_INDEX]: v.append(w[Mesh.ARRAY_VERTEX][i] + (a + b) * 0.5)
	if nm == "Lampadaire": boite.call(Vector3(-0.05, 0, -0.05), Vector3(0.05, 3.75, 0.05)); boite.call(Vector3(-0.03, 3.62, 0), Vector3(0.03, 3.80, 0.62)); boite.call(Vector3(-0.17, 3.43, 0.45), Vector3(0.17, 3.92, 0.79))
	elif nm.begins_with("Tete"):      # tête de pylône : traverse, balanciers, galets réunis, passerelle (528 triangles -> 112) ; redessinée pour toute la ligne à chaque étage d'ombre
		var l := 3.35 if nm == "Tete" else 1.55; var e := 1.35 if nm == "Tete" else 0.58; boite.call(Vector3(-l, -0.05, -0.21), Vector3(l, 0.42, 0.21)); boite.call(Vector3(e - l + 0.41, 1.0, 0.26), Vector3(l - 0.41 - e, 1.1, 0.35)); boite.call(Vector3(-0.2, -2.5, -0.52), Vector3(0.2, 0.1, -0.47))
		for c: float in [-1.0, 1.0]:
			var x := c * (l - 0.45); boite.call(Vector3(x - 0.08, -0.31, -1.3), Vector3(x + 0.08, -0.09, 1.3)); boite.call(Vector3(x - 0.06, -0.49, -1.21), Vector3(x + 0.06, -0.15, 1.21))
			var b := Vector3(c * (l - 0.47), 0.31, 0.305); var h := Vector3(c * (l - 0.41 - e), 1.05, 0.305)
			for u: Vector3 in [Vector3(0, 0, 0.045), Vector3(c * 0.025, 0.04, 0)]: v.append_array([b - u, b + u, h - u, b + u, h + u, h - u])
	else:
		var p: PackedVector3Array = modele.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		for i in 9:
			var x := -1.21 + i * 0.302; var lo := Vector3(INF, INF, INF); var hi := -lo
			for q in p: if absf(q.x - x) < 0.12 and q.y > 1.27: lo = lo.min(q); hi = hi.max(q)
			if hi.y < 1.3: continue
			var z := (lo.z + hi.z) * 0.5; var m := (lo.x + hi.x) * 0.5; var a := Vector3(m - 0.06, hi.y, z); var b := Vector3(m + 0.06, hi.y, z); var c := Vector3(m - 0.06, 0.0, 0.215); var d := Vector3(m + 0.06, 0.0, 0.215)
			v.append_array([a, b, c, b, d, c]); var g := Vector3(m, hi.y, z); var h := Vector3(m, 0.0, 0.215); var u := Vector3(0, 0, 0.05); v.append_array([g - u, g + u, h - u, g + u, h + u, h - u])
		boite.call(Vector3(-1.53, 0.95, -0.16), Vector3(1.53, 1.13, -0.04))
		for x in [-1.48, 1.48]: for e in [[0.40, -0.06], [-0.52, -0.14]]: var a := Vector3(x, 0.0, e[0]); var b := Vector3(x, 1.1, e[1]); var w := Vector3(0.045, 0, 0); var u := Vector3(0, 0, 0.045); v.append_array([a - w, a + w, b, a - u, a + u, b])
	var arr := []; arr.resize(Mesh.ARRAY_MAX); arr[Mesh.ARRAY_VERTEX] = v; var o := ArrayMesh.new(); o.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr); _formes[nm] = o; return o

func _text(t: String, pos: Vector3, yaw: float, px: float, far: float, col := Color(0.08, 0.09, 0.12)) -> void:
	var l := Label3D.new()
	l.text = t; l.font = font; l.font_size = 64; l.pixel_size = px; l.outline_size = 0
	l.modulate = col; l.position = pos; l.rotation.y = yaw; l.visibility_range_end = far
	l.shaded = false; l.double_sided = false
	add_child(l); labels.append(l)

## parties dures des grands objets (mesures : tools/make_station.py)
func _hard(nm: String, t: Transform3D, mi: Node3D) -> void:
	match nm:
		"Gare":
			for z in [3.5, -5.5]: solids.box(t, Vector2(0, z), Vector2(0.58, 0.68), -0.3, 4.2, "Gare !")
			solids.box(t, Vector2(0, -2.2), Vector2(1.27, 1.52), -0.3, 3.0, "Gare !")
			solids.box(t, Vector2(0, -1.0), Vector2(4.2, 7.8), 4.5, 5.5, "Gare !", true)      # la coque ; au-dessus, le toit porte ; dessous, on passe debout sur le quai
			solids.toit(t, [[-4.68, 5.0], [-4.18, 6.25], [-2.45, 7.28], [2.45, 7.28], [4.18, 6.25], [4.68, 5.0]], -9.15, 7.15, "Gare")
		"GareTram": solids.box(t, Vector2(0, 1.5), Vector2(8.7, 8.0), -7.0, 11.0, "Gare !"); solids.toit(t, [[-9.75, 12.0], [9.75, 14.0]], -7.55, 12.35, "Gare"); solids.box(t, Vector2(11.8, 6.5), Vector2(3.3, 1.2), 2.0, 3.4, "Passerelle !")
		"Cabane": solids.box(t, Vector2.ZERO, Vector2(1.55, 1.75), -0.5, 3.1, "Cabane !"); solids.toit(t, [[-1.95, 3.51], [1.95, 3.51]], -2.05, 2.45)
		"Depart", "Arrivee":
			var w := 3.6 if nm == "Depart" else 7.1
			for x in [-w, w]: solids.box(t, Vector2(x, 0), Vector2(0.45, 0.47), -0.3, 3.4, "Arche !", true, mi)
			solids.box(t, Vector2.ZERO, Vector2(w - 0.4, 0.47), 3.45, 4.35, "Arche !", true, mi)
		"Lampadaire": solids.box(t, Vector2.ZERO, Vector2(0.10, 0.10), -0.3, 3.9, "Lampadaire !")
		"Ratelier": solids.box(t, Vector2.ZERO, Vector2(1.5, 0.35), -0.3, 1.1, "Râtelier !")
		"Table": solids.box(t, Vector2.ZERO, Vector2(0.9, 0.85), -0.3, 0.8, "Table !")
		"Matelas": pads[Vector2(t.origin.x, t.origin.z)] = true

# ------------------------------------------------------------------ remontées
## gare : de près, le modèle détaillé (en un ou deux morceaux) ; au-delà de Aisance.GARE, et partout en Très légère, le modèle simple. Même boîte pour tous : ils se relaient exactement à la même distance
const FIXES := ["Comborcière", "Clocheret", "Saint-Jacques", "Combettes", "Droset", "Lanchettes", "Parchey", "2300", "Jardin Alpin", "Plagnettes", "Grand Col", "Charmettoger"]      # pinces fixes : la grande roue sous un auvent de bois ; les autres ont un capot
const TEINTES := [Color(0.56, 0.58, 0.60), Color(0.105, 0.125, 0.145), Color(0.30, 0.33, 0.35), Color(0.065, 0.100, 0.145), Color(0.52, 0.50, 0.46), Color(0.07, 0.135, 0.105), Color(0.24, 0.035, 0.03)]      # tôles des capots
func _gare(pres: Array, loin: String, t: Transform3D, tint: Color, far: float, root: Node3D) -> void:
	var b: AABB = kit[loin].get_aabb()
	for nm in pres: b = b.merge(kit[nm].get_aabb())
	for nm in pres + [loin]:
		var mi := _many(nm, [[t, tint]], far, root); mi.custom_aabb = Transform3D(t.basis, Vector3.ZERO) * b; mi.multimesh.custom_aabb = mi.custom_aabb; mi.set_meta("gare", nm != loin)
		if nm != loin: mi.material_override = mat_gare
		if kit.has(nm + "_o"): mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; _ombre(nm + "_o", t, mi)      # 17 000 triangles redessinés à chaque étage d'ombre : des enveloppes de 500 en tout suffisent
func _ombre(nm: String, t: Transform3D, modele: MultiMeshInstance3D) -> void:
	var o := _many(nm, [[t, Color.BLACK]], modele.visibility_range_end, modele.get_parent()); o.custom_aabb = modele.custom_aabb; o.multimesh.custom_aabb = o.custom_aabb; o.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY; o.set_meta("gare", true)
func _cabane(t: Transform3D, tirage: int, root: Node3D) -> void:
	var k := 0 if tirage % 3 < 2 else 1; _hard("Cabane", t, null); _socle(t, Vector2.ZERO, Vector2(1.54, 1.74), "Cabane !", root); _gare(["Cabane%d" % k], "Cabane%d_l" % k, t, TEINTES[tirage % TEINTES.size()], 1500.0, root)
func _lift(l: Dictionary) -> void:
	var raw: Array = l["pts"]
	var pts: Array[Vector2] = []
	for q in raw:
		if hf.inside(q[0], q[1], 30.0) or String(l["name"]).begins_with("Vanoise Express"): pts.append(Vector2(q[0], q[1]))      # le Vanoise Express traverse la vallée jusqu'à La Plagne, hors du domaine
	if pts.size() < 2 or pts[0].distance_to(pts[-1]) < 60.0: return
	if _ground(pts[0].x, pts[0].y) > _ground(pts[-1].x, pts[-1].y): pts.reverse()
	if l["type"] in ["drag_lift", "t-bar", "platter"]:                      # un bout de téléski tombé dans un bâtiment (Premiers Virages) : ramené devant la façade
		for e in [0, -1]:
			var d := (pts[1] - pts[0]).normalized() if e == 0 else (pts[-2] - pts[-1]).normalized(); var k := 0
			while k < 20 and [-4.0, -2.0, 0.0, 1.5].any(func(u): var q: Vector2 = pts[e] + d * u; return mask.building(q.x, q.y) > 0.1): pts[e] += d; k += 1
	var a := pts[0]
	var b := pts[-1]
	var type: String = l["type"]
	var drag := type in ["drag_lift", "t-bar", "platter"]
	var cabin := type in ["gondola", "cable_car"]
	var tram := type == "cable_car" and pts[0].distance_to(pts[-1]) > 500.0      # téléphérique : deux grandes bennes qui font la navette
	var gap := 1.1 if drag else (5.0 if tram else 2.9)
	var towers: Array[Vector2] = []
	for i in range(1, pts.size() - 1):
		if pts[i].distance_to(a) > 20.0 and pts[i].distance_to(b) > 20.0 and not _in_park(pts[i]): towers.append(pts[i])
	var knots: Array[Vector3] = [Vector3(a.x, _ground(a.x, a.y) + (3.6 if drag else 8.0 if tram else 5.0), a.y)]
	for q in towers: knots.append(Vector3(q.x, _ground(q.x, q.y) + (6.0 if drag else (18.0 if tram else (13.0 if cabin else 10.0))), q.y))
	knots.append(Vector3(b.x, _ground(b.x, b.y) + (3.6 if drag else 8.0 if tram else 5.0), b.y))
	# un siège descend à 2,9 m sous le câble (une perche à 2,5 m) : on rehausse ou on ajoute des pylônes jusqu'à ce que tout passe au-dessus de la neige
	var need := 3.6 if drag else ((8.6 if tram else 6.6) if cabin else 5.7)
	var cl := "%s %s %s" % [l.get("name", ""), a, b]; var lus: bool = _cables.has(cl); if lus: knots.assign(_cables[cl])
	for pass_ in 0 if lus else 40:
		var worst := 0.05; var wi := -1; var wp := Vector2.ZERO; var wu := 0.0
		for i in knots.size() - 1:
			var kd := knots[i + 1] - knots[i]; kd.y = 0; var L := kd.length(); kd /= maxf(L, 0.01)
			for s in range(1, ceili(L / 4.0)):
				var u := s * 4.0 / L; var c := knots[i].lerp(knots[i + 1], u); c.y -= 4.0 * u * (1.0 - u) * _fleche(L)
				var ends := minf(Vector2(c.x, c.z).distance_to(a), Vector2(c.x, c.z).distance_to(b)); var want := lerpf(minf(need, 3.3 if drag else 4.9), need, smoothstep(4.0, 24.0, ends))
				var g := maxf(_ground(c.x - kd.z * gap, c.z + kd.x * gap), _ground(c.x + kd.z * gap, c.z - kd.x * gap))
				if drag and _in_park(Vector2(c.x, c.z)): want = 5.6                       # le téléski passe au-dessus de l'entrée du snowpark
				if g + want - c.y > worst: worst = g + want - c.y; wi = i; wp = Vector2(c.x, c.z); wu = u
		if wi < 0: break
		var ni := wi if wu < 0.5 else wi + 1; var w := (1.0 - wu) if ni == wi else wu
		var tall := knots[ni].y - _ground(knots[ni].x, knots[ni].z)
		var bord := wp                                                          # jamais de pylône dans le parc : on le pose juste avant ou juste après
		if _in_park(wp):
			var along := Vector2(knots[wi + 1].x - knots[wi].x, knots[wi + 1].z - knots[wi].z).normalized() * (-1.0 if wu < 0.5 else 1.0)
			while _in_park(bord): bord += along * 2.0
			bord += along * 4.0
			if minf(bord.distance_to(Vector2(knots[wi].x, knots[wi].z)), bord.distance_to(Vector2(knots[wi + 1].x, knots[wi + 1].z))) < 12.0 and ni > 0 and ni < knots.size() - 1: knots[ni].y += worst / w + 0.05; continue
			wp = bord
		if ni > 0 and ni < knots.size() - 1 and tall + worst / w < (9.0 if drag else 17.0): knots[ni].y += worst / w + 0.05
		else: knots.insert(wi + 1, Vector3(wp.x, _ground(wp.x, wp.y) + need + 1.5, wp.y))
	if not lus: _cables[cl] = PackedVector3Array(knots); _cables_neufs = true
	var root := Node3D.new(); add_child(root)
	var mats := []; var heads := []; var pads := []
	var grey := Color(0.30, 0.33, 0.36)
	# boucle du câble : montée à droite, descente à gauche, flèche entre pylônes
	var up: Array[Vector3] = []
	var down: Array[Vector3] = []
	for i in knots.size() - 1:
		var p := knots[i]
		var q := knots[i + 1]
		var d := (q - p); d.y = 0; var L := d.length(); d = d / L
		var side := Vector3(-d.z, 0, d.x) * gap
		for s in 8:
			var u := s / 8.0
			var c := p.lerp(q, u) - Vector3(0, 4.0 * u * (1.0 - u) * _fleche(L), 0)
			down.append(c - side)
			if QUAIS and not drag and not cabin and L > 16.0 and knots.size() > 2 and (i == 0 or i == knots.size() - 2):      # brin montant : à plat sous la gare, puis il rejoint sa pente ; les passagers ne traversent plus la coque
				var J := clampf(L * 0.7, 12.0, 30.0); var e: float = [0.0, 7.5, lerpf(7.5, J, 0.25), lerpf(7.5, J, 0.5), lerpf(7.5, J, 0.75), J, lerpf(J, L, 0.33), lerpf(J, L, 0.67), L][s if i == 0 else 8 - s]      # distance à la gare
				u = e / L if i == 0 else 1.0 - e / L; c = p.lerp(q, u) - Vector3(0, 4.0 * u * (1.0 - u) * _fleche(L), 0); var y := lerpf(p.y if i == 0 else q.y, c.y, smoothstep(7.5, J, e))
				c.y = maxf(y, minf(c.y, _ground(c.x + side.x, c.z + side.z) + 3.6))
			up.append(c + side)
	var ld := (knots[-1] - knots[-2]); ld.y = 0; ld = ld.normalized()
	up.append(knots[-1] + Vector3(-ld.z, 0, ld.x) * gap); down.append(knots[-1] - Vector3(-ld.z, 0, ld.x) * gap)
	if QUAIS and not drag and not cabin:                    # un pylône tout contre la gare tient le câble trop haut : sous la coque, le brin montant reste à 5 m
		for k in [knots[0], knots[-1]]:
			for q in up.size():
				var c: Vector3 = up[q]; var e := Vector2(c.x - k.x, c.z - k.z).length(); if e > 25.0: continue
				up[q].y = minf(c.y, maxf(k.y + maxf(0.0, e - 8.0) * 0.75, _ground(c.x, c.z) + 3.6))
	if not drag and not tram:                               # même chose pour ce qui descend (et pour les télécabines) : sinon un pylône se dressait en pleine gare, son câble à travers le toit
		for li in ([up, down] if cabin else [down]):
			for k in [knots[0], knots[-1]]:
				for q in li.size():
					var c: Vector3 = li[q]; var e := Vector2(c.x - k.x, c.z - k.z).length(); if e > 25.0: continue
					li[q].y = minf(c.y, maxf(k.y + maxf(0.0, e - 8.0) * 0.75, _ground(c.x, c.z) + (4.9 if cabin else 3.6)))
	for i in range(1, knots.size() - 1):
		var k := knots[i]
		if not drag and not tram and minf(Vector2(k.x - a.x, k.z - a.y).length(), Vector2(k.x - b.x, k.z - b.y).length()) < 10.0: continue      # la gare tient déjà le câble
		var roll := (down[i * 8].y - up[i * 8].y) / (2.0 * gap); k.y = (down[i * 8].y + up[i * 8].y) * 0.5      # la tête suit ses deux câbles
		var d := (knots[i + 1] - knots[i - 1]); d.y = 0; d = d.normalized()
		var gy := _ground(k.x, k.z)
		mats.append([Transform3D(Basis().scaled(Vector3(1, k.y - gy + 1.0, 1)), Vector3(k.x, gy - 1.0, k.z)), grey]); futs[Vector2(k.x, k.z)] = Vector2(gy, k.y)
		heads.append([Transform3D(Basis(Vector3.UP, atan2(d.x, d.z)) * Basis(Vector3.BACK, roll), k + Vector3(0, 0.45, 0)), grey])
		var key := Vector2i(floori(k.x / 16.0), floori(k.z / 16.0))
		if not pylons.has(key): pylons[key] = []
		pylons[key].append(Vector2(k.x, k.z))
		if maxf(maxf(mask.piste(k.x - 4.0, k.z), mask.piste(k.x + 4.0, k.z)), maxf(mask.piste(k.x, k.z - 4.0), mask.piste(k.x, k.z + 4.0))) > 0.15: pads.append([Transform3D(Basis(), Vector3(k.x, gy, k.z)), Color(0.46, 0.035, 0.035)])
	if drag:                                                 # aux deux bouts, un mât porte la poulie de retour ; il est derrière elle, hors du passage des perches
		for e in 2:
			var k := knots[0] if e == 0 else knots[-1]; var o := knots[1] if e == 0 else knots[-2]; var d := (o - k); d.y = 0; d = d.normalized(); var q := k - d * MAT; var gy := _ground(q.x, q.z)
			mats.append([Transform3D(Basis().scaled(Vector3(1, k.y + 0.75 - gy + 1.0, 1)), Vector3(q.x, gy - 1.0, q.z)), grey]); futs[Vector2(q.x, q.z)] = Vector2(gy, k.y + 0.75)
			_gare(["TKBas" if e == 0 else "TKHaut"], "TKBas_l" if e == 0 else "TKHaut_l", Transform3D(Basis(Vector3.UP, atan2(d.x, d.z)), k), Color(0.30, 0.035, 0.03) if l["name"].length() % 2 == 0 else TEINTES[5], 1800.0, root)
			var key := Vector2i(floori(q.x / 16.0), floori(q.z / 16.0))
			if not pylons.has(key): pylons[key] = []
			pylons[key].append(Vector2(q.x, q.z)); if hf.parc != null: hf.parc.poses[Vector2(q.x, q.z)] = true
			if maxf(maxf(mask.piste(q.x - 4.0, q.z), mask.piste(q.x + 4.0, q.z)), maxf(mask.piste(q.x, q.z - 4.0), mask.piste(q.x, q.z + 4.0))) > 0.15: pads.append([Transform3D(Basis(), Vector3(q.x, gy, q.z)), Color(0.46, 0.035, 0.035)])
	if mats.size() > 0:
		_many("Fut", mats, 3000.0, root); _many("TetePerche" if drag else "Tete", heads, 2200.0, root, true).set_meta("sobre", 800.0)
	if pads.size() > 0: _many("Matelas", pads, 900.0, root)
	var path := PackedVector3Array(up); down.reverse()
	if drag: path.append_array(_tour_poulie(up[-1], down[0], ld))
	var n1 := path.size(); path.append_array(PackedVector3Array(down))
	if drag: var fd := (knots[0] - knots[1]); fd.y = 0; path.append_array(_tour_poulie(down[-1], up[0], fd.normalized()))
	path.append(path[0])
	var cum := PackedFloat32Array(); cum.resize(path.size())
	for i in range(1, path.size()): cum[i] = cum[i - 1] + path[i].distance_to(path[i - 1])
	var rb := PackedVector3Array(); var rt := PackedVector3Array(); var ru := PackedVector2Array()      # ruban tourné vers l'œil, jamais plus fin qu'un pixel (shaders/cable.gdshader)
	for i in path.size():
		var tg := (path[mini(i + 1, path.size() - 1)] - path[maxi(i - 1, 0)]).normalized(); rb.append(path[i]); rb.append(path[i]); rt.append(tg); rt.append(tg); ru.append(Vector2(-1, 0)); ru.append(Vector2(1, 0))
	var arr := []; arr.resize(Mesh.ARRAY_MAX); arr[Mesh.ARRAY_VERTEX] = rb; arr[Mesh.ARRAY_NORMAL] = rt; arr[Mesh.ARRAY_TEX_UV] = ru
	var cm := ArrayMesh.new(); cm.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLE_STRIP, arr)
	var ci := MeshInstance3D.new(); ci.mesh = cm
	var cmat := ShaderMaterial.new(); cmat.shader = load("res://shaders/cable.gdshader")
	ci.material_override = cmat; ci.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; ci.visibility_range_end = 1800.0; root.add_child(ci)
	# gares
	var tirage := absi(String(l["name"]).hash()); var tint: Color = TEINTES[tirage % TEINTES.size()]; var fixe: bool = l["name"] in FIXES
	if not drag: gares.append(a); gares.append(b)
	for e in 2:
		var k := knots[0] if e == 0 else knots[-1]
		var o := knots[1] if e == 0 else knots[-2]
		var d := o - k; d.y = 0; d = d.normalized()
		var yaw := atan2(d.x, d.z)
		var gy := _ground(k.x, k.z)
		if drag:
			var sd := 4.0 if mask.piste(k.x + d.z * 4.0, k.z - d.x * 4.0) <= mask.piste(k.x - d.z * 4.0, k.z + d.x * 4.0) else -4.0      # du côté où l'on ne skie pas
			var at := Vector3(d.z, 0, -d.x) * sd; var ok := mask.piste(k.x + at.x, k.z + at.z) < 0.6
			for ec in [6.5, 9.0]:                                  # au départ il en faut une : plus loin sur le côté, sinon juste derrière le mât, où elle ne gêne pas plus que lui
				for sg in [1.0, -1.0]: if e == 0 and not ok: at = Vector3(d.z, 0, -d.x) * ec * sg; ok = mask.piste(k.x + at.x, k.z + at.z) < 0.6
			if e == 0 and not ok: at = -d * (MAT + 3.6); ok = true
			if drag and _axe(Vector2(k.x + at.x, k.z + at.z)) < 6.0: ok = false      # sur le passage d'une piste (Arpette) : pas de cabane, le mât et son moteur suffisent
			if ok: _cabane(Transform3D(Basis(Vector3.UP, yaw), Vector3(k.x + at.x, minf(gy, _ground(k.x + at.x, k.z + at.z)) - 0.2, k.z + at.z)), tirage, root)
		elif tram:
			_many("GareTram", [[Transform3D(Basis(Vector3.UP, yaw), Vector3(k.x, gy, k.z)), Color(0.45, 0.035, 0.03)]], 4000.0, root)
			_text(String(l["name"]).to_upper(), Vector3(k.x, gy + 1.9, k.z) + d * 9.88, yaw, 0.012, 350.0, Color(1, 1, 1))
		else:
			var tr := Transform3D(Basis(Vector3.UP, yaw), Vector3(k.x, gy - 0.25, k.z)); _hard("Gare", tr, null)
			_gare(["Auvent" if fixe else "Capot", "SolBas" if e == 0 else "SolHaut"], "Gare%d%d_l" % [int(fixe), int(e == 0)], tr, tint, 3000.0, root); _cotes(tr, e == 0, tint, root)
			for q in [[Vector2(0, 3.5), Vector2(0.58, 0.68)], [Vector2(0, -5.5), Vector2(0.58, 0.68)], [Vector2(0, -2.2), Vector2(1.26, 1.51)]]: _socle(tr, q[0], q[1], "Gare !", root)
			_cabane(Transform3D(Basis(Vector3.UP, yaw), Vector3(k.x, _ground(k.x + d.z * 8.5, k.z - d.x * 8.5) - 0.3, k.z) + Vector3(d.z, 0, -d.x) * 8.5), tirage + e, root)
			for f in [1.0, -1.0]:
				_text(String(l["name"]).to_upper(), Vector3(k.x, gy + (6.09 if fixe else 6.05), k.z) + d * ((7.07 if f > 0 else -9.07) if fixe else (7.20 if f > 0 else -9.20)), yaw + (0.0 if f > 0 else PI), 0.0074, 350.0, Color(0.95, 0.96, 0.97))
	# véhicules
	# [au loin (simplifié, sans ombre) vide, au loin occupé, de près vide, de près occupé 1 et 2]
	var six: bool = l["name"] in SIX
	var names := ["Perche"] if drag else ((["Benne"] if tram else ["Cabine_l0", "Cabine"]) if cabin else (["Siege6_l0", "Siege6_l1", "Siege6_0", "Siege6_1", "Siege6_2"] if six else ["Siege4_l0", "Siege4_l1", "Siege4_0", "Siege4_1", "Siege4_2"]))
	var total := cum[-1]
	var n := 2 if tram else int(total / (12.0 if drag else (55.0 if cabin else 24.0)))
	var mms: Array[MultiMesh] = []; var mis: Array[MultiMeshInstance3D] = []
	var hue := fmod(absf(String(l["name"]).hash()) * 0.0000731, 1.0)
	for nm in names:
		var items := []
		for i in n: items.append([Transform3D(Basis(), path[0]), Color(0.62, 0.03, 0.03) if tram else Color.from_hsv(hue, 0.75, 0.38)])
		var mi := _many(nm, items, 900.0, root, not nm.contains("_l") and not drag)
		mi.position = Vector3.ZERO; mi.set_meta("bouge", true)
		mms.append(mi.multimesh); mis.append(mi)
		var bb := AABB(path[0], Vector3.ZERO)
		for q in path: bb = bb.expand(q)
		mi.custom_aabb = bb.grow(5.0); mi.multimesh.custom_aabb = mi.custom_aabb
		mi.visibility_range_end = 0.0
	var oms := []      # l'ombre des sièges et cabines proches vient de leur modèle simple : 3 000 à 9 000 triangles chacun étaient redessinés dans chaque passe. [vide, occupé], ou la cabine
	for e in ([] if names.size() < 2 else [[1, 0]] if cabin else [[2, 0], [3, 1]]):
		var o := _double(mis[e[0]], mms[e[1]].mesh); o.set_meta("bouge", true); o.custom_aabb = mis[0].custom_aabb; o.multimesh.custom_aabb = o.custom_aabb; o.visible = false; mms[e[0]].remove_meta("ombre"); oms.append(o)
	if names.size() == 5: mis[4].cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var box := AABB(path[0], Vector3.ZERO)
	for q in path: box = box.expand(q)
	var turn: Array[Basis] = []      # orientation des sièges sur chaque tronçon
	for i in path.size() - 1: var d := path[i + 1] - path[i]; turn.append(Basis(Vector3.UP, atan2(d.x, d.z)))
	lines.append({"path": path, "turn": turn, "cum": cum, "len": total, "n": n, "speed": 3.0 if drag else 5.0, "mms": mms, "mis": mis, "oms": oms, "knots": knots, "box": box, "far_box": box.grow(14.0), "half": cum[up.size() - 1], "t": -1.0, "tram": tram, "places": 6 if six else 4})
	if not drag and not cabin: _montee(lines[-1], up.size()); _quai(knots[0], knots[1], false, root); _quai(knots[-1], knots[-1] * 2.0 - knots[-2], true, root)
	_brins(lines[-1], up.size(), 1.0 if drag else (12.5 if tram else 7.3), "" if drag or tram else ("Cabine" if cabin else "Siège"), 1.7 if six else 1.2, n1)

## bout d'un téléski : le câble fait le tour d'une poulie couchée, tenue par une potence (tools/make_gares.py, teleski)
var _pistes := []
func _axe(p: Vector2) -> float:      # distance au milieu de la piste chronométrée la plus proche
	var out := INF
	for r in _pistes:
		if r.get("area", false): continue
		for i in r["pts"].size() - 1:
			var a := Vector2(r["pts"][i][0], r["pts"][i][1]); var b := Vector2(r["pts"][i + 1][0], r["pts"][i + 1][1])
			if absf(a.x - p.x) < 200.0 and absf(a.y - p.y) < 200.0: out = minf(out, Geometry2D.get_closest_point_to_segment(p, a, b).distance_to(p))
	return out
const MAT := 2.1                 # du centre de la poulie au mât
func _tour_poulie(a: Vector3, b: Vector3, dehors: Vector3) -> PackedVector3Array:
	var c := (a + b) * 0.5; var out := PackedVector3Array(); for i in range(1, 6): out.append(c + (a - c) * cos(i * PI / 6.0) + dehors * (a.distance_to(b) * 0.5) * sin(i * PI / 6.0))
	return out

## chaque câble, entre deux pylônes, devient un rail comme ceux du snowpark (mêmes champs que Parc.rails), dans le sens de la descente ;
## côté descente, un second rail plus bas suit les sièges (vides) ou le toit des cabines, qui avancent. bout = longueur couverte par la gare.
var cables := {}                 # case de 8 m -> brins
const ASSISE := {"Siège": -2.32, "Cabine": -1.33}      # hauteur où l'on se tient, sous le câble
func _brins(l: Dictionary, nu: int, bout: float, porte: String, large: float, n1: int) -> void:      # n1 : premier point du brin descendant
	var path: PackedVector3Array = l.path; var spans := (nu - 1) / 8
	for side in 2:                                       # 0 brin montant, 1 brin descendant
		var after := {}; var after2 := {}
		for i in spans:                                  # depuis le bas : chaque brin connaît le suivant
			var p := []
			for s in 9: p.append(path[(i * 8 + 8 - s) if side == 0 else (n1 + (nu - 1) - (i * 8 + 8 - s))])
			var o := Vector2(p[0].x, p[0].z); var e := Vector2(p[8].x, p[8].z); var L := o.distance_to(e); var f := (e - o) / L; var pts := PackedVector2Array(); var seat := PackedVector2Array(); var arc := PackedFloat32Array(); var k0 := n1 + (nu - 1) - (i * 8 + 8)
			for s in 9: var u := (Vector2(p[s].x, p[s].z) - o).dot(f); pts.append(Vector2(u, p[s].y)); seat.append(Vector2(u, p[s].y + ASSISE.get(porte, 0.0))); arc.append(l.cum[k0 + s] if side == 1 else 0.0)
			var a := bout if i == spans - 1 else 0.0; var b := L - (bout + 0.5 if i == 0 else 0.0)
			if b - a < 6.0: after = {}; after2 = {}; continue
			var r := {"o": o, "f": f, "w": Vector2(-f.y, f.x), "a": a, "b": b, "pts": pts, "hw": 0.03, "box": false, "yaw": atan2(f.x, f.y), "nom": "Câble", "len": L, "next": after, "line": l, "end": i == 0}
			after = r; _ranger(r)
			if side == 1 and porte != "":
				r = r.duplicate(); r.pts = seat; r.nom = porte; r.next = after2; r.arc = arc; r.hw = large; r.box = true; after2 = r; _ranger(r)

func _ranger(r: Dictionary) -> void:
	var u: float = r.a - 2.0; var seen := {}
	while u < r.b + 2.0:
		for v in [-2.0, 2.0]:
			var q: Vector2 = r.o + r.f * u + r.w * v; var k := Vector2i(floori(q.x / 8.0), floori(q.y / 8.0))
			if seen.has(k): continue
			seen[k] = true
			if not cables.has(k): cables[k] = []
			cables[k].append(r)
		u += 3.0

## écart (m, le long du câble) entre l'avancée u sur un brin et le siège le plus proche ; > 0 : le siège est derrière
func ecart(r: Dictionary, u: float) -> float:
	var i := 0
	while i < 7 and r.pts[i + 1].x < u: i += 1
	var s := lerpf(r.arc[i], r.arc[i + 1], (u - r.pts[i].x) / maxf(0.01, r.pts[i + 1].x - r.pts[i].x)); var step: float = r.line.len / r.line.n
	return fposmod(s - _tm() * r.line.speed + step * 0.5, step) - step * 0.5

# ------------------------------------------------------------------ s'asseoir sur un siège qui monte (skier.gd : _assoir, _telesiege)
var montants := {}               # case de 8 m -> portées montantes des télésièges
var nacelle := {}                # le siège qui porte (ou vient de porter) le joueur : {l, i, x, s, a, v, yaw, T, libre}
var avance := 0.0                # temps déjà écoulé dans l'image pour la physique, réglé par main.gd (les sièges, eux, bougent une fois par image)
const PIEDS := Vector3(0, -2.70, 0.53)       # sous les skis d'un passager, dans le repère du siège (pieds sur le repose-pieds)
const LIBRES := {4: [[0, 1, 2, 3], [2], [0, 3]], 6: [[0, 1, 2, 3, 4, 5], [3], [0, 4, 5]]}      # places libres : siège vide, occupé 1, occupé 2 (tools/make_station.py)

func _montee(l: Dictionary, nu: int) -> void:
	for i in (nu - 1) / 8:
		var a: Vector3 = l.path[i * 8]; var b: Vector3 = l.path[i * 8 + 8] if i * 8 + 8 < nu - 1 else l.path[nu - 1]; var o := Vector2(a.x, a.z); var L := o.distance_to(Vector2(b.x, b.z)); var f := (Vector2(b.x, b.z) - o) / L
		var r := {"l": l, "k": i * 8, "o": o, "f": f, "w": Vector2(f.y, -f.x), "len": L, "us": range(9).map(func(j): var q: Vector3 = l.path[i * 8 + j]; return (Vector2(q.x, q.z) - o).dot(f))}; var seen := {}; var u := -2.0
		while u < L + 2.0:
			for v in [-3.0, 0.0, 3.0]:
				var q: Vector2 = o + f * u + r.w * v; var k := Vector2i(floori(q.x / 8.0), floori(q.y / 8.0))
				if seen.has(k): continue
				seen[k] = true
				if not montants.has(k): montants[k] = []
				montants[k].append(r)
			u += 3.0

## point du câble et tronçon à l'abscisse s
func _sur(l: Dictionary, s: float) -> int: return clampi((l.cum as PackedFloat32Array).bsearch(s) - 1, 0, l.turn.size() - 1)
func cable(l: Dictionary, s: float) -> Vector3: var k := _sur(l, s); return (l.path[k] as Vector3).lerp(l.path[k + 1], (s - l.cum[k]) / maxf(0.001, l.cum[k + 1] - l.cum[k]))
## le même, arrondi sur 2,4 m : le siège passe un pylône sans cassure
func _doux(l: Dictionary, s: float) -> Vector3:
	var h := minf(1.2, minf(s, l.half - s)); if h <= 0.01: return cable(l, s)      # fenêtre symétrique, qui se referme en douceur aux deux bouts
	var p := Vector3.ZERO
	for i in 7: p += cable(l, s + (i - 3) * h / 3.0)
	return p / 7.0
## repère d'un siège : a = balancement d'avant en arrière
func suspendu(l: Dictionary, s: float, yaw: float, a: float) -> Transform3D: return Transform3D(Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, a), _doux(l, s))
func place_x(l: Dictionary, n: int) -> float: return (n - (l.places - 1) * 0.5) * 0.52
## passagers du siège i (à l'abscisse s de sa ligne) ; à plusieurs, un siège sur deux part vide, pour qu'un ami trouve une place à côté. Ceux qui étaient déjà en route gardent leur monde
func occupe(i: int, l := {}, s := 0.0) -> int:
	var p := plusieurs if l.is_empty() or s <= 0.0 or _t - _depuis >= s / float(l.speed) else not plusieurs
	var n := 0 if i % 5 == 4 or (p and i % 2 == 0) else 1 + i % 2
	if n > 0 and not l.is_empty(): for c in portes: if c.vide and c.i == i and is_same(c.l, l): return 0
	return n
var plusieurs := false
var _depuis := -INF              # heure du dernier changement
func ensemble(on: bool) -> void: if on != plusieurs: plusieurs = on; _depuis = _t

## amis assis (reseau.gd) : chacun sur le siège de même numéro que chez lui, à sa place. Un siège qui en porte un se dessine suspendu, comme le nôtre
var voisins: Array = []          # {id, c : siège, x : place, part : il s'est levé, la place est rendue}
var portes: Array = []           # sièges qui portent des amis : {l, i, s, a, v, yaw, T}
func voisin(id: int, l: Dictionary, i: int, n: int) -> Dictionary:
	voisin_part(id); var c := {}
	for q in portes: if q.i == i and is_same(q.l, l): c = q
	if c.is_empty(): c = {"l": l, "i": i, "s": 0.0, "a": 0.0, "v": 0.0, "yaw": INF, "T": Transform3D(), "vide": false}; portes.append(c); _tient(c, 0.0)
	if not n in LIBRES[l.places][occupe(i, l, c.s)]: c.vide = true      # il est parti avec un siège encore vide chez lui, pas chez nous : personne sur ses genoux
	var v := {"id": id, "c": c, "x": place_x(l, n), "part": false}; voisins.append(v); return v
func voisin_part(id: int) -> void:
	voisins = voisins.filter(func(v): return v.id != id); portes = portes.filter(func(c): return voisins.any(func(v): return is_same(v.c, c)))
## la place x du siège i est-elle prise par un ami ? (sans x : y a-t-il un ami sur ce siège ?)
func prise(l: Dictionary, i: int, x := INF, sauf := 0) -> bool:
	for v in voisins: if v.c.i == i and not v.part and v.id != sauf and is_same(v.c.l, l) and (x == INF or absf(v.x - x) < 0.3): return true
	return false
func _tient(c: Dictionary, dt: float) -> void:
	c.s = fposmod(_t * c.l.speed + c.i * c.l.len / c.l.n, c.l.len)
	if not nacelle.is_empty() and nacelle.i == c.i and is_same(nacelle.l, c.l): c.a = nacelle.a; c.v = nacelle.v; c.yaw = nacelle.yaw; c.T = nacelle.T; return      # le même que le nôtre : côte à côte, au millimètre
	if c.yaw == INF: c.yaw = (c.l.turn[_sur(c.l, c.s)] as Basis).get_euler().y
	for i in 4: balance(c, dt * 0.25)
	c.T = suspendu(c.l, c.s, c.yaw, c.a)
## abscisse du siège i au plus près de s
func abscisse(l: Dictionary, i: int, s: float) -> float: var e: float = _tm() * l.speed + i * l.len / l.n - s; return s + fposmod(e + l.len * 0.5, l.len) - l.len * 0.5
func _tm() -> float: return _t + avance

## siège montant le plus proche de p, avec sa place libre la plus proche : écarts dans le repère du siège (x de côté, z devant, y au-dessus des pieds d'un passager) ; {} si rien à moins de 4 m
func siege_pres(p: Vector3) -> Dictionary:
	var out := {}; var top := INF                              # deux lignes peuvent se croiser ou partir côte à côte : le siège le plus proche des deux
	for r in montants.get(Vector2i(floori(p.x / 8.0), floori(p.z / 8.0)), []):
		var q := Vector2(p.x, p.z) - (r.o as Vector2); var u := q.dot(r.f); var x := q.dot(r.w)
		if u < -0.5 or u > r.len + 0.5 or absf(x) > 3.0: continue
		var l: Dictionary = r.l; var j := 0
		while j < 7 and u > r.us[j + 1]: j += 1
		var k: int = r.k + j; var s: float = l.cum[k] + maxf(0.0, u - r.us[j]) / (r.us[j + 1] - r.us[j]) * (l.cum[k + 1] - l.cum[k]); var step: float = l.len / l.n
		var i := roundi((s - _tm() * l.speed) / step); var at: float = i * step + _tm() * l.speed; i = posmod(i, l.n)
		if absf(at - s) > 4.0 or at < 0.0 or at > l.half - 14.0: continue
		var best := INF; var px := 0.0
		var deja: float = l.get("pris", {}).get(i, INF)      # quelqu'un de la file s'y est assis (passants.gd)
		for n in LIBRES[l.places][occupe(i, l, at)]: var e := place_x(l, n); if absf(e - x) < absf(best) and absf(e - deja) > 0.3 and (voisins.is_empty() or not prise(l, i, e)): best = x - e; px = e
		var y := p.y - cable(l, at).y - PIEDS.y
		if absf(best) + absf(y) >= top: continue
		top = absf(best) + absf(y); out = {"l": l, "i": i, "s": at, "px": px, "x": best, "z": s - at - PIEDS.z, "y": y, "f": r.f, "w": r.w}
	return out

## quai de neige sous le câble, à l'embarquement (le siège arrive à hauteur de jambes) et au débarquement (il se lève, la rampe le rend à la piste)
const QUAIS := true
var quais := []                  # [centre, axe, demi-longueur] (contrôles)
func quai_pres(p: Vector2) -> float: return quais.reduce(func(d, q): return d if q[3] else minf(d, p.distance_to(q[0])), INF)      # quai d'embarquement le plus proche (m)
## barrières et portillons : posés sur la neige et inclinés avec elle, dessin et volume dur ensemble (à la hauteur de la gare, une barrière sur deux avait les pieds en l'air, jusqu'à 6 m au Cabriolet). Terrain trop raide ou trop bossu : pas de barrière.
const COTES := [["Barriere", Vector2(-7.0, 5.75)], ["Barriere", Vector2(7.0, 5.75)], ["Seuil", Vector2(-5.75, 5.6)]]
func _cotes(t: Transform3D, bas: bool, tint: Color, root: Node3D) -> void:
	for c in COTES:
		var large: bool = c[0] == "Seuil"; var dir := t.basis.x if large else t.basis.z; var L := 1.25 if large else 2.8; var o := t * Vector3(c[1].x, 0, c[1].y); var h := []; var pente := 0.0; var moy := 0.0; var creux := 0.0
		for i in 7: var u := L * (i / 3.0 - 1.0); h.append(_ground(o.x + dir.x * u, o.z + dir.z * u)); moy += h[i] / 7.0; pente += h[i] * u
		pente /= L * L * 28.0 / 9.0
		for i in 7: creux = maxf(creux, absf(h[i] - moy - pente * L * (i / 3.0 - 1.0)))
		if absf(pente) > 0.6 or creux > 0.45: continue
		var b := t.basis; if large: b.x += Vector3.UP * pente
		else: b.z += Vector3.UP * pente
		var nm: String = c[0] + ("" if not large else "Bas" if bas else "Haut"); _gare([nm], nm + "_l", Transform3D(b, Vector3(o.x, moy - 0.25, o.z)), tint, 450.0, root)
		var n := 2 if large else 4      # volume dur en morceaux, chacun à la hauteur de la neige
		for i in n:
			var u := L * ((2 * i + 1.0) / n - 1.0); var q := Transform3D(t.basis, Vector3(o.x, moy - 0.25 + pente * u, o.z)); var d := absf(pente) * L / n
			solids.box(q, Vector2(u, 0) if large else Vector2(0, u), Vector2(L / n, 0.08) if large else Vector2(0.06, L / n), -0.3 - d, (1.15 if large else 1.0) + d * 0.5, "Portillon !" if large else "Barrière !", large)
## sous un pied, un poste ou une cabane dont la neige s'éloigne : un socle de béton jusqu'au sol (dessin et volume)
func _socle(t: Transform3D, c: Vector2, h: Vector2, msg: String, root: Node3D) -> void:
	var g := INF
	for i in 5: for j in 5: var q := t * Vector3(c.x + h.x * (i * 0.5 - 1.0), 0, c.y + h.y * (j * 0.5 - 1.0)); g = minf(g, _ground(q.x, q.z))
	var y1 := t.origin.y - 0.3; if g > y1 - 0.05: return
	solids.box(t, c, h, g - 0.4 - t.origin.y, -0.25, msg); var bm := BoxMesh.new(); bm.size = Vector3(h.x * 2.0 - 0.02, y1 + 0.12 - g + 0.4, h.y * 2.0 - 0.02)
	var mi := MeshInstance3D.new(); mi.mesh = bm; mi.material_override = _beton(); mi.transform = t * Transform3D(Basis(), Vector3(c.x, (y1 + 0.12 + g - 0.4) * 0.5 - t.origin.y, c.y)); mi.visibility_range_end = 1500.0; root.add_child(mi)
var _mat_beton: StandardMaterial3D
func _beton() -> StandardMaterial3D:
	if _mat_beton == null: _mat_beton = StandardMaterial3D.new(); _mat_beton.albedo_color = Color(0.40, 0.395, 0.38).linear_to_srgb(); _mat_beton.roughness = 0.95
	return _mat_beton
func _quai(k: Vector3, vers: Vector3, haut: bool, root: Node3D) -> void:
	if not QUAIS or hf.reach(k.x, k.z) > hf.half - Skier.EDGE - 12.0: return                    # au bord du domaine, on ne peut pas s'y rendre
	var f := Vector2(vers.x - k.x, vers.z - k.z).normalized(); var w := Vector2(f.y, -f.x); var o := Vector2(k.x, k.z) - w * 2.9; var H := k.y - 5.0 + (1.72 if haut else 1.70)
	var side := func(t: float) -> float: var q := o + f * t; return minf(minf(_ground(q.x + w.x * 1.3, q.y + w.y * 1.3), _ground(q.x - w.x * 1.3, q.y - w.y * 1.3)), _ground(q.x, q.y))
	var pts := [Vector2(-3.0 if haut else -1.8, H), Vector2(1.2 if haut else 3.6, H)]
	for e in [[-1.0, 0.9 if haut else 0.25], [1.0, 0.24 if haut else 0.42]]:            # pentes de l'arrière puis de l'avant, jusqu'à la neige
		var t: float = pts[0].x if e[0] < 0.0 else pts[-1].x; var y := H; var sl: float = e[1]
		for n in 40:
			t += e[0] * 0.5; if n > 24: sl = minf(sl + 0.03, 0.6)
			if e[0] < 0.0 and not haut and (n > 22 or n > 14 and mask.building(o.x + f.x * (t - 1.0), o.y + f.y * (t - 1.0)) > 0.2): sl = 1.2
			y -= sl * 0.5; var q := Vector2(t, y)
			if e[0] < 0.0: pts.push_front(q)
			else: pts.append(q)
			if y < side.call(t) - 0.05: break
	var m: float = (pts[0].x + pts[-1].x) * 0.5; var c: Vector2 = o + f * m; var tr := Transform3D(Basis(Vector3(f.x, 0, f.y), Vector3.UP, Vector3(-f.y, 0, f.x)), Vector3(c.x, 0, c.y))
	solids.toit(tr, pts.map(func(q): return [q.x - m, q.y]), -1.3, 1.3, "Quai"); quais.append([c, f, (pts[-1].x - pts[0].x) * 0.5, haut])
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); var W := Vector3(w.x, 0, w.y); var P := func(q: Vector2, v: float) -> Vector3: var a := o + f * q.x + w * v; return Vector3(a.x, q.y, a.y)
	for i in pts.size() - 1:
		var a: Vector2 = pts[i]; var b: Vector2 = pts[i + 1]; var n := Vector3(f.x, 0, f.y) * (a.y - b.y) + Vector3.UP * (b.x - a.x); var lo := Vector2(a.x, side.call(a.x) - 0.6); var hi := Vector2(b.x, side.call(b.x) - 0.6)
		_quad(st, [P.call(a, -1.3), P.call(a, 1.3), P.call(b, 1.3), P.call(b, -1.3)], n.normalized(), [], Color(0.80, 0.84, 0.90))
		var d := Vector2(0, -0.22)
		for v in [-1.3, 1.3]:
			if a.y > lo.y and b.y > hi.y: _quad(st, [P.call(a + d, v), P.call(b + d, v), P.call(hi, v), P.call(lo, v)], W * signf(v), [], Color(0.10, 0.075, 0.055))
			_quad(st, [P.call(a, v), P.call(b, v), P.call(b + d, v), P.call(a + d, v)], W * signf(v), [], Color(0.80, 0.84, 0.90))
		var top := minf(a.y, b.y) - 0.05
		if i % 2 == 0: top = minf(top, (pts[mini(i + 2, pts.size() - 1)] as Vector2).y - 0.05); var e: Vector2 = pts[mini(i + 2, pts.size() - 1)]; solids.box(tr, Vector2((a.x + e.x) * 0.5 - m, 0), Vector2((e.x - a.x) * 0.5, 1.28), lo.y, top, "Quai !", true)
	if not haut: _quad(st, [P.call(Vector2(1.4, H + 0.02), -1.2), P.call(Vector2(1.4, H + 0.02), 1.2), P.call(Vector2(1.55, H + 0.02), 1.2), P.call(Vector2(1.55, H + 0.02), -1.2)], Vector3.UP, [], Color(0.62, 0.03, 0.04))      # ligne d'attente
	var mi := MeshInstance3D.new(); mi.mesh = st.commit(); mi.material_override = mat; mi.visibility_range_end = 900.0; root.add_child(mi)
	_habille(pts, m, H, haut, side, tr, root)
## de près : tapis d'embarquement entre ses deux profilés, bords coffrés de planches et de piquets. Rien ne dépasse de plus de 5 cm du volume dur
func _habille(pts: Array, m: float, H: float, haut: bool, side: Callable, tr: Transform3D, root: Node3D) -> void:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var boite := func(c: Vector3, h: Vector3, col: Color, ma: int, jour: float) -> void:
		var u := Vector2((ma + 0.5) / 16.0, jour)
		for ax in 3:
			for sg in [-1.0, 1.0]:
				var n := Vector3.ZERO; n[ax] = sg; var a := Vector3.ZERO; a[(ax + 1) % 3] = h[(ax + 1) % 3] * 0.5; var b := Vector3.ZERO; b[(ax + 2) % 3] = h[(ax + 2) % 3] * 0.5; var o := c + n * h[ax] * 0.5
				_quad(st, [o - a - b, o + a - b, o + a + b, o - a + b], n, [u, u, u, u], col)
	if not haut:
		boite.call(Vector3(0.9 - m, 0.004, 0), Vector3(5.3, 0.03, 2.02), Color(0.030, 0.032, 0.036), 3, 0.9)
		for k in 17: boite.call(Vector3(-1.55 + k * 0.306 - m, 0.021, 0), Vector3(0.03, 0.012, 1.96), Color(0.06, 0.062, 0.068), 3, 0.9)      # tasseaux du tapis
		for v in [-1.0, 1.0]: boite.call(Vector3(0.9 - m, 0.010, v * 1.05), Vector3(5.3, 0.05, 0.09), Color(0.47, 0.49, 0.51), 2, 0.9)
		boite.call(Vector3(-1.72 - m, 0.012, 0), Vector3(0.12, 0.05, 2.2), Color(0.47, 0.49, 0.51), 2, 0.9); boite.call(Vector3(1.47 - m, 0.026, 0), Vector3(0.12, 0.012, 1.96), Color(0.42, 0.035, 0.03), 1, 0.9)
	for v in [-1.0, 1.0]:
		for i in pts.size() - 1:      # planches couchées, parallèles à la pente
			var a: Vector2 = pts[i]; var b: Vector2 = pts[i + 1]; var n := maxi(1, roundi((b.x - a.x) / 0.95))
			for e in n:
				var p := a.lerp(b, float(e) / n); var q := a.lerp(b, float(e + 1) / n); var la: float = side.call(p.x) - 0.3; var lb: float = side.call(q.x) - 0.3; var k := 0.20
				while p.y - k > la or q.y - k > lb:
					var c := Color(0.36, 0.205, 0.115) * (0.82 + 0.36 * fposmod(k * 3.7 + floorf((p.x - pts[0].x) / 2.0) * 0.37, 1.0)); var h := 0.19; var w: float = v * 1.325; var j := clampf(1.0 - k * 0.12, 0.6, 0.85)
					_quad(st, [Vector3(p.x - m, p.y - k - H, w), Vector3(q.x - m, q.y - k - H, w), Vector3(q.x - m, q.y - k - h - H, w), Vector3(p.x - m, p.y - k - h - H, w)], Vector3(0, 0, v), [Vector2(6.5 / 16.0, j), Vector2(6.5 / 16.0, j), Vector2(6.5 / 16.0, j - 0.22), Vector2(6.5 / 16.0, j - 0.22)], c); k += 0.205
		var t: float = pts[0].x + 0.4
		while t < pts[-1].x - 0.3:
			var i := 0
			while i < pts.size() - 2 and pts[i + 1].x < t: i += 1
			var y := lerpf(pts[i].y, pts[i + 1].y, (t - pts[i].x) / maxf(0.01, pts[i + 1].x - pts[i].x)) - 0.19; var lo: float = side.call(t) - 0.25; t += 1.4
			if y - lo > 0.15: boite.call(Vector3(t - 1.4 - m, (y + lo) * 0.5 - H, v * 1.345), Vector3(0.10, y - lo, 0.06), Color(0.24, 0.135, 0.075), 6, 0.75)
	var mi := MeshInstance3D.new(); mi.mesh = st.commit(); mi.material_override = mat_gare; mi.transform = tr.translated(Vector3(0, H, 0)); mi.visibility_range_end = 900.0; mi.set_meta("gare", true); root.add_child(mi)

func _outside(b: AABB, planes: Array[Plane]) -> bool:
	for p in planes:
		if p.distance_to(b.get_support(-p.normal)) > 0.0: return true
	return false

## à plusieurs, tous les sièges marchent à l'heure de celui qui invite. Un petit écart se rattrape en douceur : les sièges vont un peu plus ou un peu moins vite, 10 % au plus, sans jamais sauter.
## Un grand (on vient d'arriver dans la partie) se règle d'un coup, mais caché derrière le menu ou le plan ; au pire après 20 s, et jamais quand on est assis.
var _ecart := 0.0                # ce qui reste à rattraper (s)
var _attente := 0.0
var cache: Callable              # () -> l'écran cache-t-il les sièges ?
func regler(h: float) -> void: _ecart = h - _t
func _accorde(dt: float) -> void:
	if absf(_ecart) < 0.002: _ecart = 0.0; return
	if absf(_ecart) > 4.0:
		_attente += dt
		if not nacelle.is_empty() or _attente < 20.0 and not (cache.is_valid() and cache.call()): return
		_t += _ecart; _ecart = 0.0; _attente = 0.0; _depuis = -INF
		for l in lines: l.t = -1.0
		return
	var k := clampf(_ecart * dt * 0.7, -0.1 * dt, 0.1 * dt); _t += k; _ecart -= k

func update(dt: float, cam: Vector3) -> void:
	_t += dt; _accorde(dt); for c in portes: _tient(c, dt)
	var eye := get_viewport().get_camera_3d() if is_inside_tree() else null; var planes: Array[Plane] = eye.get_frustum() if eye != null else [] as Array[Plane]
	lift_near = 1e9; avance = 0.0; reliefs.suit(cam); decor.suit(cam)
	if nacelle.get("libre", false): _calme(dt)
	for l in lines:
		var near: Vector3 = cam.clamp(l.box.position, l.box.end)
		var dc := near.distance_to(cam)
		var vis := dc < portee
		if dc < 90.0:
			for q in l.knots: lift_near = minf(lift_near, cam.distance_to(q))
		if not vis:
			for q in l.mms.size(): _montre(l, q, 0)
			for o in l.oms: o.visible = false
			l.t = -1.0
		# câble entier hors champ, et assez loin pour que ses sièges ne projettent pas d'ombre : rien à déplacer (remis en place dès qu'il revient)
		if vis and dc > 165.0 and l.mms.size() > 1 and _outside(l.far_box, planes): l.t = -1.0; continue
		# au loin, on ne déplace les sièges que lorsqu'ils ont avancé de près d'un pixel
		if not vis or (dc > 260.0 and l.t >= 0.0 and _t - l.t < dc * 0.00013 * lazy): continue
		l.t = _t
		var path: PackedVector3Array = l.path
		var cum: PackedFloat32Array = l.cum; var turn: Array[Basis] = l.turn
		var step: float = l.len / l.n
		if l.tram:                           # l'une monte pendant que l'autre descend, 12 s d'arrêt en gare
			var trip: float = l.half / 9.0; var q := fmod(_t + 30.0, 2.0 * (trip + 12.0)); var u := smoothstep(0.0, 1.0, clampf((q if q < trip + 12.0 else q - trip - 12.0) / trip, 0.0, 1.0))
			if q >= trip + 12.0: u = 1.0 - u
			for i in 2:
				var a: float = lerpf(6.0, l.half - 6.0, u) + (l.half if i == 1 else 0.0); var b := clampi(cum.bsearch(a) - 1, 0, turn.size() - 1)
				l.mms[0].set_instance_transform(i, Transform3D(turn[b], path[b].lerp(path[b + 1], (a - cum[b]) / maxf(0.001, cum[b + 1] - cum[b]))))
			_montre(l, 0, 2); continue
		var s := fmod(_t * l.speed, l.len)
		var k := cum.bsearch(s) - 1
		var multi: bool = l.mms.size() > 1; var trie := dc < 260.0 and planes.size() == 6      # déplacée à chaque image : seuls les sièges à l'écran, ou assez près pour y jeter leur ombre, sont dessinés
		var used := PackedInt32Array(); used.resize(l.mms.size()); var oms: Array = l.oms; var ombres := PackedInt32Array([0, 0]); var mine: int = nacelle.i if not nacelle.is_empty() and is_same(nacelle.l, l) else -1
		var amis := {}; for c in portes: if is_same(c.l, l): amis[c.i] = c.T
		var change := plusieurs or _t - _depuis < 1200.0
		for i in l.n:
			while cum[k + 1] < s:
				k += 1
				if k >= cum.size() - 1: k = 0
			var p := path[k].lerp(path[k + 1], (s - cum[k]) / maxf(0.001, cum[k + 1] - cum[k]))
			var tr := Transform3D(turn[k], p)
			if i == mine: tr = nacelle.T                # le siège du joueur : exactement là où il est assis, balancement compris
			elif not amis.is_empty() and amis.has(i): tr = amis[i]
			var v := 0; var d2 := p.distance_squared_to(cam)
			if trie and d2 > 14400.0 and (planes[2].distance_to(p) > marge or planes[4].distance_to(p) > marge or planes[0].distance_to(p) > marge):
				s += step
				if s >= l.len: s -= l.len; k = 0
				continue
			if multi:
				# à la montée : sièges occupés ; à la descente : sièges vides
				var full: bool = s < l.half and i % 5 != 4 and not (change and occupe(i, l, s) == 0)
				if l.mms.size() == 2: v = int(d2 < close * close * 1.7)      # cabines : simplifiée au loin, détaillée de près
				elif d2 < close * close: v = (3 + i % 2) if full else 2
				else: v = 1 if full and d2 < sobre * sobre else 0
			l.mms[v].set_instance_transform(used[v], tr); used[v] += 1
			if v > 0 and not oms.is_empty() and (v > 1 or l.mms.size() == 2): var o := 1 if v > 2 else 0; oms[o].multimesh.set_instance_transform(ombres[o], tr); ombres[o] += 1
			s += step
			if s >= l.len: s -= l.len; k = 0
		for q in used.size(): _montre(l, q, used[q])
		for q in oms.size():
			if oms[q].multimesh.visible_instance_count != ombres[q]: oms[q].multimesh.visible_instance_count = ombres[q]
			oms[q].visible = ombres[q] > 0

## n sièges de cette sorte ; aucun : l'objet se cache, sinon Godot l'envoie quand même à la carte (un appel de dessin sur quatre en forêt, tous vides)
func _montre(l: Dictionary, q: int, n: int) -> void:
	var m: MultiMesh = l.mms[q]
	if m.visible_instance_count != n: m.visible_instance_count = n
	var mi: MultiMeshInstance3D = l.mis[q]
	if mi.visible != (n > 0): mi.visible = n > 0

## balancement du siège, un pas : pendule amorti ; le cap rattrape celui du tronçon (aux pylônes, il ne saute pas)
func balance(n: Dictionary, dt: float) -> void:
	n.v += (-4.0 * n.a - 0.55 * n.v) * dt; n.a += n.v * dt; n.yaw += wrapf((n.l.turn[_sur(n.l, n.s)] as Basis).get_euler().y - n.yaw, -PI, PI) * minf(1.0, dt * 2.5)

## le joueur vient de le quitter : il se balance encore un peu, puis redevient un siège comme les autres
func _calme(dt: float) -> void:
	var n := nacelle; n.s = fposmod(abscisse(n.l, n.i, n.s), n.l.len)
	for i in 4: balance(n, dt * 0.25)
	n.T = suspendu(n.l, n.s, n.yaw, n.a); n.t += dt
	if n.t > 2.0 and (n.t > 12.0 or absf(n.a) + absf(n.v) < 0.004): nacelle = {}

# ------------------------------------------------------------------ bâtiments
func finish_near() -> void:
	WorkerThreadPool.wait_for_group_task_completion(_job2); _assemble(); _place(_near_shapes, 512.0, true); _near_shapes = []; reliefs = Reliefs.new(self, _morceaux, _murs[0]); reliefs.mats.assign(_murs); _morceaux = []; add_child(reliefs); decor = Decor.new(self); add_child(decor)
	for i in _stacks.size(): solids.box(Transform3D(Basis(Vector3.UP, _caps[i]), _stacks[i]), Vector2.ZERO, Vector2(0.55, 0.55), -0.6, 1.95, "Cheminée !", true)
var reliefs: Reliefs                    # épaisseur des façades proches
var decor: Decor                        # entrées, vitrines, bancs, balcons habités, cheminées, voitures
var _morceaux := []                    # façades, bords de toit et balcons à mettre en relief
var _murs: Array[ShaderMaterial] = []
var _caps := PackedFloat32Array()        # leur cap, celui du faîte
var _stacks := PackedVector3Array()      # cheminées des toits où l'on peut se poser

## attend les bâtiments lointains et les pose (à la fin du chargement)
func finish() -> void:
	if _job < 0: return
	WorkerThreadPool.wait_for_task_completion(_job); _job = -1; _place(_far, 2048.0, false); _far = []

const VILLAGE := Vector2(2440, 1880)      # Arc 1950, bâti comme un village savoyard ; 1600, 1800 et 2000 : longs immeubles de bois sombre et de béton
## couleurs de façade par genre ; l'alpha dit le genre à building.gdshader (0 moderne, 0,4 village, 0,7 chalet, 1 boiserie en relief)
const GENRES := [[Color(0.122, 0.066, 0.037, 0.0), Color(0.152, 0.083, 0.045, 0.0), Color(0.102, 0.060, 0.037, 0.0), Color(0.170, 0.097, 0.054, 0.0)],
	[Color(0.52, 0.40, 0.27, 0.4), Color(0.56, 0.49, 0.39, 0.4), Color(0.43, 0.27, 0.18, 0.4), Color(0.50, 0.45, 0.38, 0.4)],
	[Color(0.235, 0.125, 0.066, 0.7), Color(0.170, 0.092, 0.051, 0.7), Color(0.265, 0.150, 0.082, 0.7), Color(0.200, 0.128, 0.080, 0.7)]]
const NEIGE_TOIT := Color(0.90, 0.93, 0.98)

## bâtiments proches : trois cœurs, chacun ses carrés (3 s sur un seul : c'était le plus long du chargement). Les résultats sont remis dans l'ordre de la liste : même monde, au nœud près
const LOTS := 3
var _lots := {}                        # carré -> lot
var _sorties := [[], [], []]           # par lot : [numéro, morceaux, cheminées, leurs caps, cases, maison] de chaque bâtiment
func _batit(l: Array) -> void:
	var poids := {}; var charge := [0, 0, 0]
	for b in l: var q: Array = b["pts"][0]; var k := Vector2i(floori(q[0] / 512.0), floori(q[1] / 512.0)); poids[k] = poids.get(k, 0) + b["pts"].size()
	var ks := poids.keys(); ks.sort_custom(func(a, b): return poids[a] > poids[b] if poids[a] != poids[b] else a < b)
	for k in ks: var j := charge.find(charge.min()); _lots[k] = j; charge[j] += poids[k]
	_near_shapes = [[], [], []]; _job2 = WorkerThreadPool.add_group_task(func(j: int): _near_shapes[j] = _shapes(l, 512.0, true, j), LOTS, -1, true)
func _assemble() -> void:
	var t: Array = _sorties[0] + _sorties[1] + _sorties[2]; t.sort_custom(func(a, b): return a[0] < b[0]); _sorties = []
	for e in t:
		_morceaux.append_array(e[1]); _stacks.append_array(e[2]); _caps.append_array(e[3])
		for ck in e[4]:
			if not _polys.has(ck): _polys[ck] = []
			_polys[ck].append(e[5])
	_near_shapes = _near_shapes[0] + _near_shapes[1] + _near_shapes[2]; _near_shapes.sort_custom(func(a, b): return a[4] < b[4])

## formes seulement (ni nœud ni carte graphique : peut tourner sur un autre cœur) : [case, façades, toits]
func _shapes(list: Array, chunk: float, solid: bool, lot := -1) -> Array:
	var rang := {}
	var walls := {}
	var roofs := {}
	var decks := {}
	var idx := 0
	for b in list:
		idx += 1
		var poly := PackedVector2Array()
		for q in b["pts"]: poly.append(Vector2(q[0], q[1]))
		if poly.size() > 1 and poly[0].distance_to(poly[-1]) < 0.05: poly.remove_at(poly.size() - 1)
		if poly.size() < 3: continue
		if _area(poly) < 0.0: poly.reverse()
		var area := _area(poly)
		var c := Vector2.ZERO
		var lo := INF; var hi := -INF
		for i in poly.size():
			var q := poly[i]
			c += q / poly.size()
			var gy := _ground(q.x, q.y); lo = minf(lo, gy); hi = maxf(hi, gy)
		if absf(area) < 14.0: continue
		if not solid and hf.inside(c.x, c.y, 0.0): continue
		var on_gare := false             # bâtiment relevé par OSM à l'emplacement d'une gare : la gare modélisée le remplace
		for q in gares:
			if q.distance_to(c) > 60.0: continue
			var dq := 0.0 if Geometry2D.is_point_in_polygon(q, poly) else INF
			for i in poly.size(): dq = minf(dq, Geometry2D.get_closest_point_to_segment(q, poly[i], poly[(i + 1) % poly.size()]).distance_to(q))
			if dq < (12.0 if absf(area) < 900.0 else 3.0): on_gare = true
		if on_gare: continue
		var fond := not solid and not hf.inside(c.x, c.y, -500.0)      # vallée à plus de 500 m de la zone skiable : ni cheminées, ni bord de toit arrondi, ni décrochements de façade de moins de 1,5 m : un pixel ou deux au plus
		if fond: poly = _sans_redans(poly, 1.5)
		var h: float = clampf(float(b.get("h", 7.0)), 3.0, 45.0)
		var top := maxf(lo + h, hi + 2.4)
		var key := Vector2i(floori(c.x / chunk), floori(c.y / chunk))
		if lot >= 0 and _lots.get(key, 0) != lot: continue
		var mo := []; var st := PackedVector3Array(); var cap := PackedFloat32Array(); var cases := []
		if not walls.has(key):
			rang[key] = idx
			walls[key] = SurfaceTool.new(); walls[key].begin(Mesh.PRIMITIVE_TRIANGLES); walls[key].set_custom_format(0, SurfaceTool.CUSTOM_RGBA_FLOAT)
			roofs[key] = SurfaceTool.new(); roofs[key].begin(Mesh.PRIMITIVE_TRIANGLES)
			decks[key] = SurfaceTool.new(); decks[key].begin(Mesh.PRIMITIVE_TRIANGLES)
		var o := Vector3((key.x + 0.5) * chunk, 0, (key.y + 0.5) * chunk)
		# toit à une pente, dans le sens de la montagne (comme les immeubles d'Arc 1600) ; petits chalets : deux pans
		var nrm := (hf if hf.inside(c.x, c.y, 10.0) else mid).normal(c.x, c.y, 12.0)
		var fall := Vector2(nrm.x, nrm.z).normalized() if Vector2(nrm.x, nrm.z).length() > 0.02 else Vector2(0, 1)
		var axis := fall
		var best := INF
		for i in poly.size():                       # aligné sur une façade
			var e := (poly[(i + 1) % poly.size()] - poly[i]).normalized()
			if poly[(i + 1) % poly.size()].distance_to(poly[i]) < 4.0: continue
			for w in [e, Vector2(-e.y, e.x), -e, Vector2(e.y, -e.x)]:
				if -w.dot(fall) < best: best = -w.dot(fall); axis = w
		var ext := 0.0
		for q in poly: ext = maxf(ext, absf((q - c).dot(axis)))
		var gable := absf(area) < 320.0
		var k := minf(0.42 if gable else 0.20, (4.0 if gable else 5.5) / maxf(ext, 1.0))
		var rz := func(q: Vector2) -> float:
			var u := (q - c).dot(axis)
			return top + (ext - absf(u)) * k if gable else top - u * k
		var genre := 2 if gable else (1 if c.distance_to(VILLAGE) < 480.0 else 0); var col: Color = GENRES[genre][idx % 4]
		var W: SurfaceTool = walls[key]; var house := {"poly": poly, "c": c, "axis": axis, "ext": ext, "k": k, "gable": gable, "top": top}; var coins := _coins(poly)
		# façades (coupées au faîte pour les pignons)
		for i in poly.size():
			var q := poly[i]
			var r := poly[(i + 1) % poly.size()]; var L := q.distance_to(r); if L < 0.01: continue
			var d := (r - q) / L; var n2 := Vector2(d.y, -d.x)
			var cuts := [q]
			var uq := (q - c).dot(axis); var ur := (r - c).dot(axis); var xr := (0.0 if absf(uq) < absf(ur) else L) if gable else (0.0 if uq < ur else L)      # abscisse du faîte, ou du bout le plus haut
			if gable and uq * ur < 0.0: xr = L * uq / (uq - ur); cuts.append(q.lerp(r, uq / (uq - ur)))
			cuts.append(r)
			var f := Reliefs.facade(idx * 32 + i % 32, L, genre, xr, rz.call(q + d * xr) - lo, k * absf(axis.dot(d))); var cu := Color(f.L, f.xr, f.yr, f.s); var run := 0.0
			for j in cuts.size() - 1:
				var A: Vector2 = cuts[j]; var B: Vector2 = cuts[j + 1]; var l := A.distance_to(B)
				var ya: float = rz.call(A); var yb: float = rz.call(B)
				var v := [Vector3(A.x, lo - 1.0, A.y) - o, Vector3(B.x, lo - 1.0, B.y) - o, Vector3(B.x, yb, B.y) - o, Vector3(A.x, ya, A.y) - o]
				W.set_custom(0, cu); _quad(W, v, Vector3(n2.x, 0, n2.y), [Vector2(run, -1.0), Vector2(run + l, -1.0), Vector2(run + l, yb - lo), Vector2(run, ya - lo)], col, Vector2(f.fac, f.n)); run += l
			if not solid: continue
			f.merge({"h": house, "o": Vector3(q.x, lo, q.y), "x": Vector3(d.x, 0, d.y), "z": Vector3(n2.x, 0, n2.y), "t0": coins[i], "t1": coins[(i + 1) % poly.size()], "col": col})
			if L > 5.0: _balconies(decks[key], f, q, d, o, mo)
			var par := maxi(1, floori(14.0 / f.larg)); var ia := 0
			while true: var ib := mini(ia + par, f.n); mo.append(["mur", q + d * clampf(f.deb + (ia + ib) * 0.5 * f.larg, 0.0, L), f, ia, ib]); ia = ib; if ia >= f.n: break
		# toit : dalle de neige débordante
		var ov := Geometry2D.offset_polygon(poly, 0.9, Geometry2D.JOIN_MITER)
		var rp: PackedVector2Array = ov[0] if ov.size() > 0 else poly
		if _area(rp) < 0.0: rp.reverse()
		var R: SurfaceTool = roofs[key]
		var rin := PackedVector2Array()                     # le manteau s'arrondit au bord : son dessus commence 45 cm en dedans
		for i in rp.size():
			var e0 := (rp[i] - rp[i - 1]).normalized(); var e1 := (rp[(i + 1) % rp.size()] - rp[i]).normalized(); var m0 := Vector2(-e0.y, e0.x) + Vector2(-e1.y, e1.x)
			rin.append(rp[i] + m0 * (0.45 / maxf(0.35, m0.length_squared() * 0.5)) if m0.length_squared() > 0.01 else rp[i])
		if fond or _area(rin) < _area(rp) * 0.5 or Geometry2D.triangulate_polygon(rin).is_empty(): rin = rp
		var parts := [rin, rp]; var haut_n := 1             # d'abord les dessus, puis les sous-faces
		for ci in 0 if fond else clampi(int(absf(area) / 260.0), 1, 3):        # cheminées coiffées de neige
			var cp := c + Vector2(-axis.y, axis.x) * (ci - 0.5) * minf(9.0, ext * 0.5) + axis * minf(1.6, ext * 0.25)
			if not Geometry2D.is_point_in_polygon(cp, poly): continue
			var cy: float = rz.call(cp) + 0.4; var hw := 0.55
			if solid: st.append(Vector3(cp.x, cy, cp.y)); cap.append(atan2(axis.x, axis.y))
			var ax := axis * hw; var ay := Vector2(-axis.y, axis.x) * hw; var cc := [-ax - ay, ax - ay, ax + ay, ay - ax]
			for q4 in 4:
				var ca: Vector2 = cp + cc[q4]; var cb: Vector2 = cp + cc[(q4 + 1) % 4]; var nn: Vector2 = (cc[q4] + cc[(q4 + 1) % 4]).normalized()
				_quad(R, [Vector3(ca.x, cy, ca.y) - o, Vector3(cb.x, cy, cb.y) - o, Vector3(cb.x, cy + 1.7, cb.y) - o, Vector3(ca.x, cy + 1.7, ca.y) - o], Vector3(nn.x, 0, nn.y), [], Color(0.20, 0.15, 0.13))
			_quad(R, cc.map(func(q5): return Vector3(cp.x + q5.x * 1.25, cy + 1.80, cp.y + q5.y * 1.25) - o), Vector3.UP, [], Color(0.90, 0.93, 0.98))
		if gable:
			var far := 400.0; var t2 := Vector2(-axis.y, axis.x)
			var h1 := PackedVector2Array([c - t2 * far, c + t2 * far, c + t2 * far + axis * far, c - t2 * far + axis * far])
			var h2 := PackedVector2Array([c - t2 * far, c + t2 * far, c + t2 * far - axis * far, c - t2 * far - axis * far])
			parts = Geometry2D.intersect_polygons(rin, h1) + Geometry2D.intersect_polygons(rin, h2); haut_n = parts.size(); parts += Geometry2D.intersect_polygons(rp, h1) + Geometry2D.intersect_polygons(rp, h2)
		var snow := NEIGE_TOIT; var lame := Color(0.150, 0.090, 0.055)      # planche de rive, sous-face
		for pi in parts.size():
			var part: PackedVector2Array = parts[pi]; var tri := Geometry2D.triangulate_polygon(part); var dy := 0.65 if pi < haut_n else 0.02
			for i in range(0, tri.size(), 3): _tri(R, [0, 1, 2].map(func(j: int) -> Vector3: var q := part[tri[i + j]]; return Vector3(q.x, rz.call(q) + dy, q.y) - o), Vector3.UP if pi < haut_n else Vector3.DOWN, snow if pi < haut_n else lame * 0.8)
		var cr := _coins(rp)
		for i in 0 if fond else rp.size():
			var q := rp[i]
			var r := rp[(i + 1) % rp.size()]
			var n3 := Vector3((r - q).y, 0, -(r - q).x).normalized()
			if solid and q.distance_to(r) > 0.3:
				var L := q.distance_to(r); var d := (r - q) / L; var nd := Vector2(n3.x, n3.z).dot(axis); var x := 0.0
				var f := {"h": house, "o": Vector3(q.x, 0, q.y), "x": Vector3(d.x, 0, d.y), "z": n3, "L": L, "t0": cr[i], "t1": cr[(i + 1) % rp.size()], "fac": idx * 32 + i % 32, "egout": absf(nd) > 0.8 if gable else nd > 0.8}
				while x < L - 0.01: var xb := x + 14.0 if L - x > 17.0 else L; mo.append(["bord", q + d * (x + xb) * 0.5, f, x, xb]); x = xb
			var cuts := [q]
			var uq := (q - c).dot(axis); var ur := (r - c).dot(axis)
			if gable and uq * ur < 0.0: cuts.append(q.lerp(r, uq / (uq - ur)))
			cuts.append(r)
			for j in cuts.size() - 1:
				var A: Vector2 = cuts[j]; var B: Vector2 = cuts[j + 1]
				var ya: float = rz.call(A); var yb: float = rz.call(B)
				var lv := func(d0: float, d1: float) -> Array: return [Vector3(A.x, ya + d0, A.y) - o, Vector3(B.x, yb + d0, B.y) - o, Vector3(B.x, yb + d1, B.y) - o, Vector3(A.x, ya + d1, A.y) - o]
				_quad(R, lv.call(0.02, 0.26), n3, [], lame); _quad(R, lv.call(0.26, 0.47), n3, [], snow)
				var ia := rin[i]; var ib := rin[(i + 1) % rp.size()]; var ua := (ia - c).dot(axis); var ub := (ib - c).dot(axis); var im := ia.lerp(ib, clampf(ua / (ua - ub), 0.0, 1.0)) if cuts.size() > 2 and ua != ub else ia      # biseau : du bord vers le dessus
				var AI := ia if j == 0 else im; var BI := ib if j == cuts.size() - 2 else im
				_quad(R, [Vector3(A.x, ya + 0.47, A.y) - o, Vector3(B.x, yb + 0.47, B.y) - o, Vector3(BI.x, rz.call(BI) + 0.65, BI.y) - o, Vector3(AI.x, rz.call(AI) + 0.65, AI.y) - o], (n3 + Vector3.UP).normalized(), [], snow)
		if solid:
			house.rp = rp
			var bb := Rect2(rp[0], Vector2.ZERO)
			for q in rp: bb = bb.expand(q)
			for i in range(floori(bb.position.x / 24.0), floori(bb.end.x / 24.0) + 1):
				for j in range(floori(bb.position.y / 24.0), floori(bb.end.y / 24.0) + 1):
					cases.append(Vector2i(i, j))
			_sorties[lot].append([idx, mo, st, cap, cases, house])
	for l in [walls, roofs, decks]: for key in l: if l != decks or l[key].has_meta("plein"): l[key].index()      # sommets partagés : un tiers de calcul et de mémoire en moins
	return walls.keys().map(func(key): return [key, walls[key].commit_to_arrays(), roofs[key].commit_to_arrays(), decks[key].commit_to_arrays(), rang[key]])

## allongement, par mètre d'épaisseur, pour que les murs épaissis se rejoignent à chaque coin (négatif dans un angle rentrant)
static func _coins(p: PackedVector2Array) -> PackedFloat32Array:
	var out := PackedFloat32Array(); for i in p.size(): out.append(clampf(tan((p[i] - p[i - 1]).angle_to(p[(i + 1) % p.size()] - p[i]) * 0.5), -1.5, 1.5))
	return out

## balcons de bois en relief, calés sur les travées et les étages (Reliefs.facade) : dalle, garde-corps coiffé de neige, joues ; à barreaux dans les villages (balcon.gdshader)
func _balconies(D: SurfaceTool, f: Dictionary, A: Vector2, d: Vector2, o: Vector3, mo: Array) -> void:
	var n3: Vector3 = f.z; var t3: Vector3 = f.x; var style: float = f.style; var lo: float = f.o.y; var bar := Vector2(float(f.genre > 0), 0.0)
	var wood := (Color(0.225, 0.130, 0.076) if f.genre > 0 else Color(0.260, 0.158, 0.096)) * lerpf(0.75, 1.25, fposmod(style * 13.0, 1.0)); wood.a = 1.0; var snow := NEIGE_TOIT; var dep := 1.05; var sombre := wood * 0.55; sombre.a = 1.0
	for fl in range(1, 16):
		var y := lo + fl * 2.9; var dec := Reliefs.decale(f, fl)
		if fl * 2.9 + 2.7 > f.yr: break
		for gx in range(0, (f.n + dec) / f.lg + 1):
			var s: int = maxi(gx * f.lg - dec, 0); var e: int = mini(gx * f.lg - dec + f.lg, f.n)
			if e - s < 1 or not Reliefs.balcon(f, gx, fl): continue
			var run: float = f.deb + s * f.larg + 0.10; var fin: float = f.deb + e * f.larg - 0.10; var a := A + d * run; var b := A + d * fin
			if minf(Reliefs.toit(f, run), Reliefs.toit(f, fin)) < fl * 2.9 + 2.7 or maxf(_ground(a.x, a.y), _ground(b.x, b.y)) > y - 1.6: continue
			D.set_meta("plein", true); mo.append(["balcon", (a + b) * 0.5, {"o": Vector3(a.x, y, a.y), "x": t3, "z": n3, "L": fin - run, "genre": f.genre, "bois": wood}])
			var p := Vector3(a.x, y, a.y) - o; var q := Vector3(b.x, y, b.y) - o; var u := n3 * dep
			var up := func(k: float) -> Vector3: return Vector3(0, k, 0)
			var lg := a.distance_to(b); var pl := func(v: float) -> Array: return [Vector2(run, 0), Vector2(run + lg, 0), Vector2(run + lg, v), Vector2(run, v)]
			_quad(D, [p + u + up.call(-0.10), q + u + up.call(-0.10), q + u + up.call(0.98), p + u + up.call(0.98)], n3, pl.call(1.08), wood, bar)      # garde-corps
			_quad(D, [p + u * 0.95 + up.call(0.1), q + u * 0.95 + up.call(0.1), q + u * 0.95 + up.call(0.98), p + u * 0.95 + up.call(0.98)], -n3, pl.call(1.08), sombre, bar)
			_quad(D, [p + up.call(-0.10), q + up.call(-0.10), q + u + up.call(-0.10), p + u + up.call(-0.10)], Vector3.DOWN, pl.call(dep), sombre)
			_quad(D, [p + up.call(0.10), q + up.call(0.10), q + u + up.call(0.10), p + u + up.call(0.10)], Vector3.UP, [], snow)
			_quad(D, [p + u * 0.86 + up.call(1.12), q + u * 0.86 + up.call(1.12), q + u * 1.06 + up.call(1.12), p + u * 1.06 + up.call(1.12)], Vector3.UP, [], snow)
			_quad(D, [p + u * 1.06 + up.call(0.96), q + u * 1.06 + up.call(0.96), q + u * 1.06 + up.call(1.12), p + u * 1.06 + up.call(1.12)], n3, [], snow)
			for z: Array in [[p, -t3], [q, t3]]:                  # joues : pleine hauteur un étage sur deux (façades d'Arc 1600)
				var h := 2.72 if style < 0.55 and f.genre == 0 else 0.98; var c: Vector3 = z[0]
				for w: float in [1.0, -1.0]: _quad(D, [c + up.call(-0.10), c + u + up.call(-0.10), c + u + up.call(h), c + up.call(h)], (z[1] as Vector3) * w, [Vector2(0, 0), Vector2(dep, 0), Vector2(dep, h), Vector2(0, h)], wood if w > 0.0 else sombre, bar)

func _place(shapes: Array, chunk: float, solid: bool) -> void:
	var wm := ShaderMaterial.new(); wm.shader = load("res://shaders/building.gdshader"); wm.set_shader_parameter("flat_deck", 0.0 if solid else 1.0)
	for n in ["bardage", "planches", "pierre", "crepi"]: wm.set_shader_parameter(n, load("res://data/mur_%s.webp" % n))
	var bw: ShaderMaterial = wm.duplicate(); bw.shader = load("res://shaders/balcon.gdshader"); if solid: _murs = [wm, bw]
	for s in shapes:
		var o := Vector3((s[0].x + 0.5) * chunk, 0, (s[0].y + 0.5) * chunk)
		if not solid: s[2] = _tops(s[2])
		for e in [[s[1], wm, Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT], [s[2], mat, 0]]:
			var mi := MeshInstance3D.new(); mi.mesh = ArrayMesh.new(); mi.mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, e[0], [], {}, e[2]); mi.material_override = e[1]; mi.position = o
			mi.visibility_range_end = 4000.0 if solid else 0.0
			if not solid: mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(mi)
		if s[3].is_empty() or s[3][Mesh.ARRAY_VERTEX] == null or s[3][Mesh.ARRAY_VERTEX].is_empty(): continue
		var bm := MeshInstance3D.new(); bm.mesh = ArrayMesh.new(); bm.mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, s[3]); bm.material_override = bw; bm.position = o; bm.visibility_range_end = 1500.0; add_child(bm)

## villages de la vallée, toujours vus d'en haut et de loin : seules les faces tournées vers le ciel sont gardées
static func _tops(a: Array) -> Array:
	if a.is_empty() or a[Mesh.ARRAY_VERTEX] == null: return a
	var n: PackedVector3Array = a[Mesh.ARRAY_NORMAL]; var old := PackedInt32Array(); var keep := PackedInt32Array(); if a[Mesh.ARRAY_INDEX] != null: old = a[Mesh.ARRAY_INDEX]
	for i in range(0, old.size() if not old.is_empty() else n.size(), 3):
		var j := i if old.is_empty() else old[i]
		if n[j].y > 0.15: for k in 3: keep.append(i + k if old.is_empty() else old[i + k])
	if not keep.is_empty(): a[Mesh.ARRAY_INDEX] = keep
	return a

## contour sans ses décrochements de moins de tol mètres
static func _sans_redans(p: PackedVector2Array, tol: float) -> PackedVector2Array:
	var o := p.duplicate()
	while o.size() > 4:
		var k := -1; var pire := tol
		for i in o.size():
			var a := o[i - 1]; var b := o[(i + 1) % o.size()]; var d := o[i].distance_to(Geometry2D.get_closest_point_to_segment(o[i], a, b)); if d < pire: pire = d; k = i
		if k < 0: break
		o.remove_at(k)
	return o

static func _area(p: PackedVector2Array) -> float:
	var a := 0.0
	for i in p.size(): a += p[i].cross(p[(i + 1) % p.size()]) * 0.5
	return a

func _tri(st: SurfaceTool, v: Array, up: Vector3, col: Color, uv := [], uv2 := Vector2.ZERO) -> void:
	var cr: Vector3 = (v[1] - v[0]).cross(v[2] - v[0])
	var order := [0, 1, 2] if cr.dot(up) < 0.0 else [0, 2, 1]           # face avant de Godot : sens horaire
	var n := cr.normalized() * (1.0 if cr.dot(up) > 0.0 else -1.0)
	for i in order:
		st.set_color(col); st.set_normal(n); st.set_uv(uv[i] if uv.size() > 0 else Vector2.ZERO); st.set_uv2(uv2); st.add_vertex(v[i])

func _quad(st: SurfaceTool, v: Array, n: Vector3, uv: Array, col: Color, uv2 := Vector2.ZERO) -> void:
	_tri(st, [v[0], v[1], v[2]], n, col, [uv[0], uv[1], uv[2]] if uv.size() > 0 else [], uv2)
	_tri(st, [v[0], v[2], v[3]], n, col, [uv[0], uv[2], uv[3]] if uv.size() > 0 else [], uv2)

## collision : renvoie [point corrigé, normale sortante, message] ou []
func hit(p: Vector2, r: float, y := -INF) -> Array:
	var list: Array = _polys.get(Vector2i(floori(p.x / 24.0), floori(p.y / 24.0)), [])
	for house in list:
		var poly: PackedVector2Array = house.poly
		if y > _roof(house, p) - 0.02: continue      # y : 30 cm au-dessus des skis ; au-delà de 32 cm sous le bord, le toit ne le rattrape plus : le mur doit prendre le relais, sinon il tombait à travers
		if not Geometry2D.is_point_in_polygon(p, poly):      # dehors, mais à moins de r d'une façade : on la touche déjà (sinon le corps y entre à moitié avant d'être repoussé d'un coup)
			if r < 0.9 and not Geometry2D.is_point_in_polygon(p, house.rp): continue
			var near := INF; var w := Vector2.ZERO
			for i in poly.size(): var e := Geometry2D.get_closest_point_to_segment(p, poly[i], poly[(i + 1) % poly.size()]); var de := e.distance_squared_to(p); if de < near: near = de; w = e
			near = sqrt(near); if near >= r or near < 0.0001: continue
			var nw := (p - w) / near; var to := w + nw * r
			if list.any(func(h2): return h2 != house and _sous_toit(h2, to, y)): continue
			return [to, nw, "Bâtiment !"]
		var best := []; var bd := INF; var any := []; var ad := INF
		for i in poly.size():
			var a := poly[i]; var b := poly[(i + 1) % poly.size()]; var q := Geometry2D.get_closest_point_to_segment(p, a, b); var d := q.distance_to(p)
			var n := Vector2((b - a).y, -(b - a).x).normalized()
			if d < ad: ad = d; any = [q + n * r, n, "Bâtiment !"]
			if d >= bd: continue
			var out := q + n * r                  # façade commune à deux immeubles : on ne sort pas par là
			if list.any(func(h2): return h2 != house and _sous_toit(h2, out, y)): continue
			bd = d; best = [out, n, "Bâtiment !"]
		return best if not best.is_empty() else any
	return pylon(p, r, y)

## un point est-il dans les murs de cet immeuble ? Pas si l'on est sur son toit : un immeuble plus haut qui en sort garde sa façade (sinon on entrait dedans)
func _sous_toit(h: Dictionary, q: Vector2, y: float) -> bool: return Geometry2D.is_point_in_polygon(q, h.poly) and y <= _roof(h, q) - 0.02

func _in_park(q: Vector2) -> bool: return hf.parc != null and hf.parc.where(q).x > 0.0

## fût rond, plus mince en haut (48 cm, puis 34 : tools/make_station.py) ; son matelas s'arrête à 2,2 m. y : bas de ce qui touche ; sans hauteur, on est au pied
const MATELAS := 2.2
func pylon(p: Vector2, r: float, y := -INF) -> Array:
	var c := Vector2i(floori(p.x / 16.0), floori(p.y / 16.0))
	for i in range(-1, 2):
		for j in range(-1, 2):
			for q in pylons.get(c + Vector2i(i, j), []):
				var d: float = q.distance_to(p)
				if d >= 0.78 + r or d <= 0.001: continue
				var f: Vector2 = futs[q]; if y > f.y: continue
				var mou: bool = pads.has(q) and y < f.x + MATELAS; var rad := 0.78 if mou else lerpf(0.48, 0.34, clampf((y - f.x + 1.0) / (f.y - f.x + 1.0), 0.0, 1.0))
				if d < rad + r: return [q + (p - q).normalized() * (rad + r), (p - q).normalized(), "Pylône !", mou]
	return []

func _roof(h: Dictionary, p: Vector2) -> float:
	var u: float = (p - h.c).dot(h.axis)
	return 0.65 + (h.top + (h.ext - absf(u)) * h.k if h.gable else h.top - u * h.k)

var toit_c := Vector2.ZERO        # centre du dernier toit trouvé par roof()
## toit enneigé sous la hauteur y (-INF s'il n'y en a pas)
func roof(p: Vector2, y: float) -> float:
	var out := -INF
	for house in _polys.get(Vector2i(floori(p.x / 24.0), floori(p.y / 24.0)), []):
		var h := _roof(house, p)
		if h < y and h > out and Geometry2D.is_point_in_polygon(p, house.rp): out = h; toit_c = house.c
	return out

# ------------------------------------------------------------------ balisage
## bord de piste et place prise, pour chacun des 15 700 emplacements de jalon : un octet chacun (mètres jusqu'au bord, puis 128 si rien ne s'y pose), gardé d'un lancement à l'autre
const JALONS := 1                # à augmenter si ce calcul change
func _marks(pistes: Array) -> void:
	var clef := "%d %d %d" % [JALONS, hash(pistes), hash(mask.px)]; var lus := HeightField.relis_brut("jalons.bin", clef); var neufs := PackedByteArray(); var rang := 0; var connu := not lus.is_empty()
	var used := {}
	var sets := {}
	var segs := {}                    # axes de toutes les pistes : aucun jalon au milieu d'un croisement
	for w in 0 if connu else pistes.size():
		if pistes[w].get("area", false): continue
		var a: Array = pistes[w]["pts"]
		for i in a.size() - 1:
			var s0 := Vector2(a[i][0], a[i][1]); var s1 := Vector2(a[i + 1][0], a[i + 1][1])
			for u in ceili(s0.distance_to(s1) / 16.0) + 1:
				var c0 := s0.move_toward(s1, u * 16.0)
				var kk := Vector2i(floori(c0.x / 32.0), floori(c0.y / 32.0))
				if not segs.has(kk): segs[kk] = []
				segs[kk].append([s0, s1])
	var crossing := func(q: Vector2) -> bool:
		for i in range(-1, 2):
			for j in range(-1, 2):
				for e in segs.get(Vector2i(floori(q.x / 32.0) + i, floori(q.y / 32.0) + j), []):
					if Geometry2D.get_closest_point_to_segment(q, e[0], e[1]).distance_to(q) < 14.0: return true
		return false
	var put := func(nm: String, t: Transform3D, col: Color) -> void:
		var k := [nm, Vector2i(floori(t.origin.x / 384.0), floori(t.origin.z / 384.0))]
		if not sets.has(k): sets[k] = []
		sets[k].append([t, col])
	var signed := {}
	var col0 := Color(1.0, 0.42, 0.02)
	for p in pistes:
		if p.get("area", false) or p["diff"] == "park": continue
		var pts: Array[Vector2] = []
		for q in p["pts"]:
			if hf.inside(q[0], q[1], 60.0): pts.append(Vector2(q[0], q[1]))
		if pts.size() < 2: continue
		if _ground(pts[0].x, pts[0].y) < _ground(pts[-1].x, pts[-1].y): pts.reverse()
		var col: Color = COLORS.get(p["diff"], Color(0.02, 0.17, 0.66))
		var total := 0.0
		for i in pts.size() - 1: total += pts[i].distance_to(pts[i + 1])
		var s := 0.0
		var next := 12.0
		var disque := 36.0                 # prochaine pancarte : une tous les 84 m ; sa place prise, elle passe au jalon suivant
		for i in pts.size() - 1:
			var L := pts[i].distance_to(pts[i + 1])
			if L < 0.01: continue
			var d := (pts[i + 1] - pts[i]) / L
			while next < s + L:
				var c := pts[i] + d * (next - s)
				for side in [-1.0, 1.0]:
					var w: Vector2 = Vector2(-d.y, d.x) * side            # +1 : droite en descendant
					var e := 3.0
					if connu: e = lus[rang] & 127
					else:
						while e < 22.0 and mask.piste(c.x + w.x * e, c.y + w.y * e) > 0.45: e += 1.0
					var q: Vector2 = c + w * (e + 0.6)
					edges.append([q, w])
					var g := Vector2i(floori(q.x / 11.0), floori(q.y / 11.0))
					var pris: bool = lus[rang] > 127 if connu else used.has(g) or mask.building(q.x, q.y) > 0.2 or crossing.call(q); rang += 1
					if not connu: neufs.append(int(e) | (128 if pris else 0))
					if pris: continue
					used[g] = true
					var pos := Vector3(q.x, _ground(q.x, q.y) - hf.bump(q.x, q.y) * 0.5, q.y)      # planté dans le rebord : de loin, où le terrain ne le montre plus, il ne flotte pas
					if side > 0.0 and next >= disque and String(p["name"]) != "":
						disque = maxf(disque, next - 42.0) + 84.0
						var yaw := atan2(-d.x, -d.y)                       # face au skieur qui descend
						put.call("Disque", Transform3D(Basis(Vector3.UP, yaw), pos), col)
						var f := Vector3(sin(yaw), 0, cos(yaw))
						_text(str(1 + int((total - next) / 84.0)), pos + Vector3(0, 2.2, 0) + f * 0.06, yaw, 0.0068, 110.0, Color.WHITE)
						_text(String(p["name"]), pos + Vector3(0, 1.93, 0) + f * 0.06, yaw, 0.0021, 45.0, Color.WHITE)
					else: put.call("JalonD" if side > 0.0 else "JalonG", Transform3D(Basis(Vector3.UP, randf() * TAU), pos), col)
				next += 24.0
			s += L
		# flèche de direction au départ de chaque piste nommée
		if String(p["name"]) != "" and total > 120.0 and not signed.has(p["name"]):
			signed[p["name"]] = true
			var j := 1
			while j < pts.size() - 1 and pts[j].distance_to(pts[0]) < 14.0: j += 1
			var d := (pts[j] - pts[0]).normalized()
			var w := Vector2(-d.y, d.x)
			var q := pts[0] + d * 9.0 + w * 7.0
			var pos := Vector3(q.x, _ground(q.x, q.y), q.y)
			var face := atan2(-d.x, -d.y)
			put.call("Poteau", Transform3D(Basis(), pos), col)
			put.call("Fleche", Transform3D(Basis(Vector3.UP, face).scaled_local(Vector3(1.25, 1.35, 1)), pos + Vector3(0, 2.35, 0) + Vector3(sin(face), 0, cos(face)) * 0.11), col)
			_text(String(p["name"]), pos + Vector3(0, 2.35, 0) + Vector3(sin(face), 0, cos(face)) * 0.17, face, 0.0036, 130.0, Color.WHITE)
	if not connu: HeightField.garde_brut("jalons.bin", clef, neufs)
	# tremplins : deux petits fanions à la lèvre, sans plus
	var jumps: Array = Annexe.json("sauts")
	var built: Array = Annexe.json("kickers") + jumps.filter(func(k): return k.lieu == "piste")
	for k in built:
		var f := Vector2(sin(k.yaw), cos(k.yaw)); var w := Vector2(-f.y, f.x)
		for e in [[-0.3, 1.0], [-0.3, -1.0]]:
			var q: Vector2 = Vector2(k.x, k.z) + f * e[0] + w * e[1] * (float(k.get("l", 4.2)) + 0.7)
			put.call("Fanion", Transform3D(Basis(Vector3.UP, atan2(-f.x, -f.y) + (PI if e[1] < 0.0 else 0.0)).scaled(Vector3.ONE * 1.3), Vector3(q.x, _ground(q.x, q.y), q.y)), col0)
	# sauts naturels hors-piste (tools/make_jumps.py) : juste deux petits fanions orange à la lèvre, rien de peint
	for k in jumps:
		if k.lieu == "piste" or k.lieu == "vagues": continue
		var f := Vector2(sin(k.yaw), cos(k.yaw)); var w := Vector2(-f.y, f.x)
		for side in [-1.0, 1.0]:
			var q: Vector2 = Vector2(k.x, k.z) - f * 0.6 + w * side * (float(k.l) + 0.5)
			put.call("Fanion", Transform3D(Basis(Vector3.UP, atan2(-f.x, -f.y) + (PI if side < 0.0 else 0.0)).scaled(Vector3.ONE * 1.25), Vector3(q.x, _ground(q.x, q.y), q.y)), Color(1.0, 0.42, 0.06))
	_paint(built)
	for k in sets: _many(k[0], sets[k], 850.0 if k[0] != "JalonG" and k[0] != "JalonD" else 650.0, self, false)

## peinture sur la neige, discrète : un fin trait orange sur la lèvre des tremplins, un chevron bleu pâle sur l'élan
func _paint(built: Array) -> void:
	var cells := {}      # par carrés de 512 m : un seul maillage pour tout le domaine était dessiné en entier à chaque image
	for k in built:
		var cell := Vector2i(floori(k.x / 512.0), floori(k.z / 512.0))
		if not cells.has(cell): cells[cell] = SurfaceTool.new(); cells[cell].begin(Mesh.PRIMITIVE_TRIANGLES)
		var st: SurfaceTool = cells[cell]
		var f := Vector2(sin(k.yaw), cos(k.yaw)); var w := Vector2(-f.y, f.x); var o := Vector2(k.x, k.z); var hw := float(k.get("l", 3.4)) + 0.4
		var strip := func(a: Vector2, b: Vector2, th: float, col: Color, rise := 0.0) -> void:       # bande de a à b (latéral, avance), épaisseur th le long de la piste
			for i in 14:
				var v := []
				for e in [[i, 0.0], [i + 1, 0.0], [i + 1, th], [i, th]]:
					var c: Vector2 = a.lerp(b, e[0] / 14.0); var q: Vector2 = o + w * c.x + f * (c.y + e[1])
					v.append(Vector3(q.x, _ground(q.x, q.y) + 0.09 + (rise if e[1] > 0.0 else 0.0), q.y))
				_quad(st, v, Vector3.UP, [], col)
		strip.call(Vector2(-hw, -1.3), Vector2(hw, -1.3), 0.60, Color(1.0, 0.44, 0.14), 0.12)      # inclinée vers l'arrivant : elle se voit de loin
		for s in [-4.4]:
			strip.call(Vector2(-1.7, s - 2.1), Vector2(0.0, s), 0.34, Color(0.42, 0.56, 0.80)); strip.call(Vector2(0.0, s), Vector2(1.7, s - 2.1), 0.34, Color(0.42, 0.56, 0.80))
	for c in cells: var mi := MeshInstance3D.new(); mi.mesh = cells[c].commit(); mi.material_override = mat; mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; mi.visibility_range_end = 1600.0; add_child(mi)

## jeunes sapins le long des pistes : le bord défile, on sent la vitesse (trop petits pour gêner, pas de collision)
var _young := []
## formes : silhouettes qui portent leur ombre (sapins à facettes) ; vide : chaque arbre porte la sienne
func restyle(meshes: Array, m: Material, formes := []) -> void:
	for e in _young:
		e[0].mesh = meshes[e[1]]; e[2].material_override = m
		if formes.is_empty():
			if e[0].has_meta("ombre"): e[3].visible = false; e[2].cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
			continue
		if e.size() < 4: e.append(_double(e[2], formes[e[1]]))
		e[0].get_meta("ombre").mesh = formes[e[1]]; e[3].visible = true; e[2].cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func saplings(meshes: Array, m: Material) -> void:
	var rng := RandomNumberGenerator.new(); rng.seed = 11
	for i in 3: kit["Jeune%d" % i] = meshes[i]
	var sets := {}
	for e in edges:
		var n := rng.randi_range(0, 3)
		for j in n:
			var w: Vector2 = e[1]
			var q: Vector2 = e[0] + w * rng.randf_range(1.2, 6.0) + Vector2(-w.y, w.x) * rng.randf_range(-10.0, 10.0)
			if mask.piste(q.x, q.y) > 0.05 or mask.building(q.x, q.y) > 0.1: continue
			var y := _ground(q.x, q.y)
			if y > 2330.0 or rng.randf() < (y - 1950.0) / 480.0 or hf.normal(q.x, q.y).y < 0.8: continue
			var h := rng.randf_range(0.7, 2.3)
			var k := ["Jeune%d" % rng.randi_range(0, 2), Vector2i(floori(q.x / 256.0), floori(q.y / 256.0))]
			if not sets.has(k): sets[k] = []
			var v := rng.randf_range(0.9, 1.2)
			sets[k].append([Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(h * 0.62, h, h * 0.62)), Vector3(q.x, y - 0.15, q.y)), Color(v, v, v)])
	for k in sets:
		var mi := _many(k[0], sets[k], 260.0, self, true); mi.material_override = m; _young.append([mi.multimesh, int(String(k[0]).right(1)), mi])
