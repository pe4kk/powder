class_name Decor extends Node3D
## Vie des villages, de près : entrées, vitrines, bancs, skis contre les murs, bûches, balcons habités, cheminées et sorties d'air, voitures sous la neige. Modèles : tools/make_decor.py ; places : tools/place_decor.gd -> data/decor.bin.
## Comme Reliefs : par cases autour de la caméra, chaque case fondue en un seul maillage sur un autre cœur ; decor.gdshader fait grandir chaque objet depuis son pied, rien n'apparaît d'un coup.
## Très légère : rien, ni dessin ni volume dur.
const NOMS := ["Souche", "Events", "Caisson", "Antenne", "SkisMur", "Banc", "Buches", "Bac", "Poubelles", "Luges", "Velo", "BacSel", "SkisBalcon", "Linge", "TableBalcon", "SapinPot", "Parabole", "Transat", "Ardoise", "Corbeille",
	"PlanPistes", "Perron", "Hall", "Boutique0", "Boutique1", "Boutique2", "Voiture0", "Voiture1", "Voiture2", "Fumee"]      # l'ordre est celui de data/decor.bin
const GRANDS := 20                # à partir d'ici, vus de plus loin
const FUMEE := 29
const ETALAGES := 30               # puis les articles des trois vitrines : de tout près seulement, sans ombre, ils s'aplatissent sur le fond
const CASE := [32.0, 64.0, 64.0]
const PORTEE := [[0.0, 0.0, 0.0], [22.0, 60.0, 14.0], [38.0, 105.0, 24.0], [56.0, 170.0, 38.0]]      # selon « Neige et matières » : petits, grands, articles des vitrines
## l'ombre vient d'un double du maillage, matière simple et sans agrandissement : celle de decor.gdshader, qui déplace les sommets, coûtait jusqu'à 20 % de l'image à elle seule
const OMBRE := [0.0, 0.0, 16.0, 32.0]      # grands ; moitié pour les petits
const TEINTES := [Color(0.40, 0.055, 0.05), Color(0.055, 0.11, 0.24), Color(0.50, 0.50, 0.48), Color(0.05, 0.055, 0.06), Color(0.22, 0.24, 0.26), Color(0.05, 0.19, 0.13), Color(0.55, 0.28, 0.04), Color(0.10, 0.12, 0.14)]
## enseignes inventées : des métiers, jamais une marque
const MOTS := [["BOULANGERIE", "ÉPICERIE", "FROMAGES", "CHOCOLATS", "CONFITURES", "GAUFRES", "CRÊPES"], ["SKIS & SURFS", "ATELIER SKI", "LAINES", "CHAUSSURES", "VÊTEMENTS"], ["LIBRAIRIE", "JOURNAUX", "SOUVENIRS", "SALON DE THÉ", "POTERIE"]]      # selon l'étalage du modèle
## pas de banc ni de bac au pied d'un mur vers lequel la neige descend : le skieur, poussé contre le mur, restait coincé entre eux
const PLATS := ["Banc", "Bac", "BacSel", "Corbeille", "Poubelles"]
const PENTE := 0.2
## volumes durs : [centre x, z, demi-tailles x, z, bas, haut, message, mou]
const DUR := {"SkisMur": [0.05, 0.12, 1.05, 0.30, -0.3, 1.5, "Skis !", true], "Banc": [0.0, 0.22, 0.9, 0.32, -0.3, 0.85, "Banc !", false], "Buches": [0.0, 0.17, 1.06, 0.33, -0.3, 1.45, "Bûches !", false], "Bac": [0.0, 0.18, 0.48, 0.34, -0.3, 1.1, "Bac !", false],
	"Poubelles": [0.0, 0.32, 0.78, 0.47, -0.3, 1.45, "Poubelles !", false], "Luges": [0.1, 0.12, 0.60, 0.30, -0.3, 1.0, "Luges !", true], "Velo": [0.0, 0.16, 0.86, 0.34, -0.3, 0.9, "Vélo !", true], "BacSel": [0.0, 0.26, 0.48, 0.42, -0.3, 0.9, "Bac à sel !", false],
	"Transat": [0.0, 0.0, 0.32, 0.75, -0.3, 0.75, "Chaise longue !", true], "Ardoise": [0.0, 0.0, 0.32, 0.26, -0.3, 1.05, "Ardoise !", true], "Corbeille": [0.0, 0.15, 0.22, 0.30, -0.3, 1.2, "Poubelle !", false], "PlanPistes": [0.0, 0.0, 1.42, 0.12, -0.3, 2.6, "Plan des pistes !", false],
	"Perron": [0.0, 0.62, 1.22, 0.88, -0.5, 2.6, "Perron !", false], "Hall": [0.0, 0.12, 1.85, 0.36, -0.5, 2.7, "Bâtiment !", false], "Boutique0": [0.0, 0.10, 2.47, 0.40, -0.5, 2.8, "Vitrine !", false], "Voiture0": [0.0, 0.0, 0.95, 2.14, -0.3, 1.55, "Voiture !", false],
	"Caisson": [0.1, 0.0, 0.9, 0.53, -0.6, 1.0, "Ventilation !", false], "Events": [0.0, 0.0, 0.42, 0.14, -0.6, 0.7, "Tuyau !", true], "Antenne": [0.0, 0.0, 0.06, 0.06, -0.6, 2.0, "Antenne !", true]}
var portee := [0.0, 0.0, 0.0]
var ombre := 0.0
var _simple := StandardMaterial3D.new()
var cadre: Callable:              # (nœud, ajouté) : masquage, le même que pour les façades
	get: return _st.reliefs.cadre
var n := 0
var _st: Station
var _mats := []
var _kit := []                    # sorte -> [points, normales, couleurs, uv, indices, points teintés]
var _cases := [{}, {}, {}]        # petits, grands, articles : case -> [[sorte, place, teinte]…]
var _la := [{}, {}, {}]
var _job := -1
var _q := 0
var _k := Vector2i.ZERO
var _res := []
var _fumees: Array[MultiMeshInstance3D] = []
var _mots: Array[Label3D] = []

func _init(st: Station) -> void:
	_st = st; name = "Decor"
	if not FileAccess.file_exists("res://data/decor.bin"): return
	for i in 3: var m := ShaderMaterial.new(); m.shader = load("res://shaders/decor.gdshader"); m.set_shader_parameter("planches", load("res://data/mur_planches.webp")); m.set_shader_parameter("crepi", load("res://data/mur_crepi.webp")); _mats.append(m)
	var g: Node3D = load("res://models/decor.glb").instantiate(); var par := {}
	for mi in g.find_children("*", "MeshInstance3D", true, false): par[String(mi.name)] = (mi.mesh as Mesh).surface_get_arrays(0)
	g.free()
	for nm in NOMS:
		if not par.has(nm): _kit.append([]); continue
		var a: Array = par[nm]; var t := PackedInt32Array(); var c: PackedColorArray = a[Mesh.ARRAY_COLOR]
		for i in c.size(): if c[i].r > 0.9 and c[i].b > 0.9 and c[i].g < 0.1: t.append(i)
		_kit.append([a[Mesh.ARRAY_VERTEX], a[Mesh.ARRAY_NORMAL], c, a[Mesh.ARRAY_TEX_UV], a[Mesh.ARRAY_INDEX], t])
	for i in 3:      # les articles (matière 13) quittent la boutique, sauf son fond
		var k: Array = _kit[NOMS.find("Boutique%d" % i)]; if k.is_empty(): _kit.append([]); continue
		var ga := PackedInt32Array(); var ar := PackedInt32Array(); var ix: PackedInt32Array = k[4]
		for t in range(0, ix.size(), 3): var z: float = maxf(k[0][ix[t]].z, maxf(k[0][ix[t + 1]].z, k[0][ix[t + 2]].z)); (ar if int(k[3][ix[t]].x * 16.0) == 13 and z > 0.2101 else ga).append_array(ix.slice(t, t + 3))
		_kit[NOMS.find("Boutique%d" % i)][4] = ga; var neuf := {}; var e := [PackedVector3Array(), PackedVector3Array(), PackedColorArray(), PackedVector2Array(), PackedInt32Array(), PackedInt32Array()]
		for v in ar:
			if not neuf.has(v): neuf[v] = e[0].size(); for q in 4: e[q].append(k[q][v])
			e[4].append(neuf[v])
		_kit.append(e)
	var f := FileAccess.get_file_as_bytes("res://data/decor.bin").to_float32_array(); var fu := {}
	for i in range(0, f.size() - 5, 6):      # sorte, x, y (au sol : NAN), z, cap, teinte
		var s := int(f[i]); var p := Vector3(f[i + 1], f[i + 2], f[i + 3]); var te := int(f[i + 5]); n += 1
		if s == FUMEE:
			var kf := Vector2i(floori(p.x / 256.0), floori(p.z / 256.0))
			if not fu.has(kf): fu[kf] = []
			fu[kf].append([p, te]); continue
		var tr := Transform3D(Basis(Vector3.UP, f[i + 4]), p); var q := int(s >= GRANDS); var k := Vector2i(floori(p.x / CASE[q]), floori(p.z / CASE[q])); var nm: String = NOMS[s]
		if nm in PLATS and st.solids.hf.height(p.x + tr.basis.z.x * 2.0, p.z + tr.basis.z.z * 2.0) - st.solids.hf.height(p.x, p.z) > PENTE * 2.0: continue
		if not _cases[q].has(k): _cases[q][k] = []
		_cases[q][k].append([s, tr, te])
		if nm.begins_with("Boutique"): if not _cases[2].has(k): _cases[2][k] = []
		if nm.begins_with("Boutique"): _cases[2][k].append([ETALAGES + int(nm.right(1)), tr, te])
		if nm.begins_with("Boutique"): var l: Array = MOTS[int(nm.right(1))]; _mot(l[te % l.size()], tr); nm = "Boutique0"
		elif nm.begins_with("Voiture"): nm = "Voiture0"
		if DUR.has(nm): var d: Array = DUR[nm]; st.solids.box(tr, Vector2(d[0], d[1]), Vector2(d[2], d[3]), d[4], d[5], d[6], d[7], self)
	_fume(fu); visible = false

## nom du métier sur le bandeau de bois
func _mot(t: String, tr: Transform3D) -> void:
	var l := Label3D.new(); l.text = t; l.font = _st.font; l.font_size = 64; l.pixel_size = minf(0.0046, 3.6 / maxf(1.0, _st.font.get_string_size(Langue.dit(t), HORIZONTAL_ALIGNMENT_LEFT, -1, 64).x)); l.outline_size = 0; l.modulate = Color(0.93, 0.86, 0.70); l.shaded = true; l.double_sided = false
	l.transform = tr * Transform3D(Basis(), Vector3(-0.3, 2.60, 0.262)); l.visibility_range_end = 110.0; add_child(l); _mots.append(l)

## fumée des cheminées : un ruban vertical par foyer, tourné vers l'œil (fumee.gdshader)
func _fume(fu: Dictionary) -> void:
	var v := PackedVector3Array(); var idx := PackedInt32Array(); const H := 10
	for i in H + 1: v.append(Vector3(-1, float(i) / H, 0)); v.append(Vector3(1, float(i) / H, 0))
	for i in H: idx.append_array([i * 2, i * 2 + 1, i * 2 + 2, i * 2 + 1, i * 2 + 3, i * 2 + 2])
	var a := []; a.resize(Mesh.ARRAY_MAX); a[Mesh.ARRAY_VERTEX] = v; a[Mesh.ARRAY_INDEX] = idx; var me := ArrayMesh.new(); me.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a); var mat := ShaderMaterial.new(); mat.shader = load("res://shaders/fumee.gdshader")
	for k in fu:
		var l: Array = fu[k]; var c := Vector3.ZERO; var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_custom_data = true; mm.mesh = me; mm.instance_count = l.size(); var bb := AABB(l[0][0], Vector3.ZERO)
		for e: Array in l: c += e[0] / l.size(); bb = bb.expand(e[0])
		for i in l.size(): mm.set_instance_transform(i, Transform3D(Basis(), l[i][0] - c)); mm.set_instance_custom_data(i, Color(fposmod(l[i][1] * 0.377, 1.0), 0, 0))
		var mi := MultiMeshInstance3D.new(); mi.multimesh = mm; mi.material_override = mat; mi.position = c; mi.custom_aabb = AABB(bb.position - c, bb.size).grow(9.0); mm.custom_aabb = mi.custom_aabb; mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; mi.visibility_range_end = 700.0; add_child(mi); _fumees.append(mi)

func regle(q: int) -> void:
	portee = PORTEE[q]; ombre = OMBRE[q]; visible = q > 0
	for i in _mats.size(): _mats[i].set_shader_parameter("loin_max", portee[i])
	for m in _fumees: m.visible = q > 1
	for l in _mots: l.visibility_range_end = minf(110.0, portee[1] * 0.7)
	if q == 0: vide()
func vide() -> void:
	for q in 3:
		for k in _la[q]: _jette(_la[q][k])
		_la[q].clear()
func _jette(m: MeshInstance3D) -> void:
	if m == null: return
	if cadre.is_valid(): cadre.call(m, false)
	m.queue_free()
func _loin(q: int, k: Vector2i, p: Vector2) -> float: var a: Vector2 = Vector2(k) * CASE[q]; return p.distance_to(p.clamp(a, a + Vector2.ONE * CASE[q]))

## une case à la fois, la plus proche d'abord ; les petits objets avant les grands s'ils sont aussi près
func suit(oeil: Vector3) -> void:
	if _job >= 0:
		if not WorkerThreadPool.is_task_completed(_job): return
		WorkerThreadPool.wait_for_task_completion(_job); _job = -1; _pose()
	if portee[1] <= 0.0 or _kit.is_empty(): return
	var p := Vector2(oeil.x, oeil.z); var best := 1.0; var bk := Vector2i.ZERO; var bq := 0
	for q in 3:
		for k in _la[q]:
			var m: MeshInstance3D = _la[q][k]; if m == null: continue
			if m.get_child_count() > 0: m.get_child(0).visible = _loin(q, k, p) < ombre * (0.5 if q == 0 else 1.0)
		var r: float = portee[q] + 14.0; var w := ceili(r / CASE[q]); var c := Vector2i(floori(p.x / CASE[q]), floori(p.y / CASE[q]))
		for i in range(-w, w + 1):
			for j in range(-w, w + 1):
				var k := c + Vector2i(i, j)
				if _cases[q].has(k) and not _la[q].has(k): var d := _loin(q, k, p) / r; if d < best: best = d; bk = k; bq = q
	if best < 1.0: _k = bk; _q = bq; _job = WorkerThreadPool.add_task(_fait, true); return
	for q in 3:
		for k in _la[q]: if _loin(q, k, p) > portee[q] + CASE[q] + 6.0: _jette(_la[q][k]); _la[q].erase(k); break
func _origine() -> Vector3: var l: Array = _cases[_q][_k]; return Vector3((_k.x + 0.5) * CASE[_q], (l[0][1] as Transform3D).origin.y, (_k.y + 0.5) * CASE[_q])
func _fait() -> void:
	var o := _origine(); var V := PackedVector3Array(); var N := PackedVector3Array(); var C := PackedColorArray(); var U := PackedVector2Array(); var A := PackedVector3Array(); var I := PackedInt32Array()
	for e: Array in _cases[_q][_k]:
		var s: Array = _kit[e[0]]; if s.is_empty(): continue
		var t: Transform3D = e[1]; var b := Transform3D(t.basis, Vector3.ZERO); var v0 := V.size(); var c: PackedColorArray = s[2].duplicate(); var te: Color = TEINTES[int(e[2]) % TEINTES.size()]; var id: PackedInt32Array = s[4].duplicate()
		for i in s[5]: c[i] = te
		for i in id.size(): id[i] += v0
		V.append_array(Transform3D(t.basis, t.origin - o) * (s[0] as PackedVector3Array)); N.append_array(b * (s[1] as PackedVector3Array)); A.append_array(b * (s[0] as PackedVector3Array) if _q < 2 else Transform3D(t.basis * Basis.from_scale(Vector3(0, 0, 1)), t.basis.z * -0.213) * (s[0] as PackedVector3Array)); C.append_array(c); U.append_array(s[3]); I.append_array(id)
	var a := []; a.resize(Mesh.ARRAY_MAX); a[Mesh.ARRAY_VERTEX] = V; a[Mesh.ARRAY_NORMAL] = N; a[Mesh.ARRAY_COLOR] = C; a[Mesh.ARRAY_TEX_UV] = U; a[Mesh.ARRAY_CUSTOM0] = A.to_byte_array().to_float32_array(); a[Mesh.ARRAY_INDEX] = I; _res = a
func _pose() -> void:
	if (_res[Mesh.ARRAY_INDEX] as PackedInt32Array).is_empty(): _la[_q][_k] = null; return
	var me := ArrayMesh.new(); me.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, _res, [], {}, Mesh.ARRAY_CUSTOM_RGB_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT); _res = []
	var m := MeshInstance3D.new(); m.mesh = me; m.material_override = _mats[_q]; m.position = _origine(); m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(m); _la[_q][_k] = m
	if _q < 2: var o := MeshInstance3D.new(); o.mesh = me; o.material_override = _simple; o.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY; o.visible = false; m.add_child(o)
	if cadre.is_valid(): cadre.call(m, true)
## tout de suite, pour les images et les essais
func maintenant(oeil: Vector3) -> int:
	for i in 900:
		suit(oeil)
		if _job < 0: break
		WorkerThreadPool.wait_for_task_completion(_job); _job = -1; _pose()
	var t := 0
	for q in 3: for k in _la[q]: if _la[q][k] != null: t += (_la[q][k].mesh as ArrayMesh).surface_get_array_index_len(0) / 3
	return t
func _exit_tree() -> void: if _job >= 0: WorkerThreadPool.wait_for_task_completion(_job); _job = -1
