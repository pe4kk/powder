## Rochers à facettes posés sur les vraies barres rocheuses (tools/place_rocks.py), avec collision.
class_name Rocks
extends Node3D

const GCELL := 16.0
var xs := PackedFloat32Array()
var zs := PackedFloat32Array()
var hs := PackedFloat32Array()      # hauteur au-dessus de la neige
var rs := PackedFloat32Array()      # rayon de collision
var _grid := {}
var _raw: PackedFloat32Array
var _hf: HeightField
var _near := {}                     # carrés de 8 m -> rochers qui les touchent
var _inv := {}                      # rocher -> [repère inverse, repère, centre], calculé à la première approche
var _vol: PackedFloat32Array
var _vol2: PackedFloat32Array         # les massifs, plus finement

var _job := -1

## Formes : 0 à 3 les blocs, 4 à 7 les massifs (grands rayons : une pierre de cette taille ferait un pavé lisse). Sortes, dans les groupes : 0 à 3 blocs, 4 à 7 petits blocs, 8 talus, 9 à 12 massifs.
const GRAND := 3.2
const SORTES := 13
var _simple := false      # Très légère : les grands rochers gardent les quatre blocs, à l'image comme au contact ; les massifs y coûtaient 6 % (mesuré le 2026-12-26)
func _forme(i: int) -> int: return int(_raw[i * 6 + 5]) + (4 if _raw[i * 6 + 2] > GRAND and not _simple else 0)
func _modele(sorte: int) -> int: return sorte if sorte < 4 else sorte - 4 if sorte < 8 else sorte - (9 if _simple else 5)

## Quatre finesses, choisies bloc par bloc dans rocher.gdshader (« plage ») : de près, les cases de 16 m des environs (reprises tous les 12 m) ; ensuite par carrés de 256 m ; au loin par carrés de 512 m.
## Un carré entier ne change plus de modèle, et ne disparaît plus, d'un seul coup.
const PRES := 60.0
const PRES_M := 36.0                # les massifs, bien plus fins : leur modèle de près s'arrête plus tôt, et porte l'ombre d'un modèle plus simple
const MOYEN := 200.0
const OMBRES := 340.0               # bout des ombres des blocs
const LOIN := 650.0
const RELAIS := 1.15               # deux finesses se recouvrent de 15 % de part et d'autre de la limite (rocher.gdshader)
const DEMI := 370.0                 # demi-diagonale d'un carré de 512 m, et un peu ; la moitié pour ceux de 256 m
enum {BLOC, TALUS, PAROI}
enum {M_PRES, M_MOYEN, M_LOIN, M_FOND, M_PETITS, M_TALUS_PRES, M_TALUS, M_OMBRE, M_PAROIS, M_CARREAUX, M_MASSIF = 12, M_OMBRE_PRES = 15}      # M_MASSIF : les massifs de près, à mi-distance, leurs ombres (_mat)
const PLAGES := [Vector2(0, PRES), Vector2(PRES, MOYEN), Vector2(MOYEN, LOIN), Vector2(LOIN, 1e6), Vector2(PRES, 1e6), Vector2(0, PRES), Vector2(PRES, 1e6), Vector2(PRES, OMBRES)]
var mats: Array[ShaderMaterial] = []
var _groupes := [[], [], [], [], [], [], [], []]      # par matière ; dans l'ordre : huit modèles de près, à mi-distance, au loin, au fond, petits, talus de près, talus, ombres à mi-distance
var _ombres_pres: Array[MultiMeshInstance3D] = []      # ombres des massifs de près
var _ou := Vector3(1e9, 0, 0)
## Les massifs à mi-distance (0) et au loin (1) : beaucoup de faces, et serrés dans les barres. Par carrés entiers, neuf sur dix étaient envoyés à la carte pour rien (trop près, trop loin, ou derrière) ; ils sont donc regroupés
## comme ceux de près, case par case, à mesure qu'on avance. Très légère garde les carrés (_mele) ; Légère aussi, au loin.
const ANNEAU := [32.0, 64.0]        # côté des cases
var _anneau := [{}, {}]             # case -> [places par modèle, boîte des places, plus grand rayon]
var _relais := [[], []]             # nœuds : part * 4 + modèle
var _vus := [Vector3(1e9, 0, 0), Vector3(1e9, 0, 0)]      # où chaque anneau a été rangé
const MARGE := 24.0                 # ce qu'on peut avancer avant qu'il manque un bloc ; il est rangé de nouveau aux trois quarts
var _bords := [Vector2.ZERO, Vector2.ZERO]      # distances montrées ; x < 0 : anneau éteint
const PARTS := 6                    # les massifs de près, par parts autour de l'œil : la caméra laisse de côté celles qu'elle ne regarde pas
func _mat(m: int, sorte: int) -> int: return m if sorte < 9 else M_MASSIF if m == M_PRES else M_MASSIF + 1 if m == M_MOYEN else M_MASSIF + 2 if m == M_OMBRE else m
var _cases := {}                    # case de 16 m -> places de ses blocs, par modèle (_places), et de ses talus

func ombres_courtes(on: bool) -> void:      # Très légère : les ombres s'arrêtent à 50 m
	for n in _groupes[M_OMBRE]: n.visible = not on and not (_meles and n.has_meta("mele") and int(n.get_meta("k")) > 8)

func suit(oeil: Vector3) -> void:
	if parois != null: parois.suit(oeil)
	if ultra and cailloux != null: cailloux.suit(oeil)
	RenderingServer.global_shader_parameter_set("g_eye", oeil)      # le sol affiché dépend de la caméra ; les rochers s'y posent (roche.gdshaderinc)
	var p := Vector2(oeil.x, oeil.z)
	if _job >= 0: return
	var a_ranger := oeil.distance_squared_to(_ou) >= 144.0; var fait := a_ranger
	for q in 2:      # un seul rangement par image, sauf après un grand saut (téléportation, caméra du rejeu)
		var d: float = oeil.distance_to(_vus[q]); if _bords[q].x >= 0.0 and (d > MARGE or d > MARGE * 0.75 and not fait): _tourne(q, oeil); fait = true
	if not a_ranger: return
	_ou = oeil
	if _cases.size() > 3000: _cases.clear()
	var l := []; for k in SORTES: l.append(PackedFloat32Array())
	var ms := []; var bs := []; for q in PARTS * 4: ms.append(PackedFloat32Array()); bs.append(AABB())
	var c := Vector2i(floori(p.x / GCELL), floori(p.y / GCELL)); var n := ceili((PRES * RELAIS + 12.0) / GCELL)
	for i in range(-n, n + 1): for j in range(-n, n + 1):
		var g := c + Vector2i(i, j); if not _grid.has(g) or p.distance_squared_to((Vector2(g) + Vector2(0.5, 0.5)) * GCELL) > (PRES * RELAIS + 24.0) * (PRES * RELAIS + 24.0): continue
		if not _cases.has(g): _cases[g] = _places(_grid[g], Vector3.ZERO)
		var loin := not _simple and p.distance_to((Vector2(g) + Vector2(0.5, 0.5)) * GCELL) > PRES_M * RELAIS + 24.0
		for e in _cases[g]:
			if e[0] < 9 or _simple: l[e[0] - 9 if e[0] > 8 else e[0]].append_array(e[1]); continue
			if loin: continue
			var b: PackedFloat32Array = e[1]
			for u in range(0, b.size(), 16):      # un massif : près de 4 000 faces, il vaut la peine d'en faire le tri un par un
				var o := Vector3(b[u + 3], b[u + 7], b[u + 11]); if oeil.distance_to(o) > PRES_M * RELAIS + 12.0: continue
				var w: int = clampi(int((atan2(o.x - oeil.x, o.z - oeil.z) + PI) / TAU * PARTS), 0, PARTS - 1) * 4 + e[0] - 9; var t := 1.8 * Vector3(b[u + 1], b[u + 5], b[u + 9]).length() + 2.0; var bo := AABB(o - Vector3.ONE * t, Vector3.ONE * t * 2.0)
				bs[w] = bo if ms[w].is_empty() else bs[w].merge(bo); ms[w].append_array(b.slice(u, u + 16))
	for k in 9:
		var mi: MultiMeshInstance3D = _groupes[M_TALUS_PRES][0] if k == 8 else _groupes[M_PRES][k]; _remplit(mi, l[k], AABB(Vector3(p.x - 110.0, oeil.y - 300.0, p.y - 110.0), Vector3(220.0, 600.0, 220.0)))
	for j in PARTS * 4: _remplit(_groupes[M_PRES][8 + j], ms[j], bs[j]); _remplit(_ombres_pres[j], ms[j], bs[j])

func _tourne(q: int, oeil: Vector3) -> void:
	_vus[q] = oeil; var s: float = ANNEAU[q]; var r0: float = _bords[q].x * 0.85 - MARGE; var r1: float = _bords[q].y * RELAIS + MARGE; var d: Dictionary = _anneau[q]
	var c := Vector2i(floori(oeil.x / s), floori(oeil.z / s)); var n := ceili(r1 / s); var l := []; var bo := []; for j in PARTS * 4: l.append(PackedFloat32Array()); bo.append(AABB())
	for x in range(-n, n + 1): for z in range(-n, n + 1):
		var e: Array = d.get(c + Vector2i(x, z), []); if e.is_empty(): continue
		var b: AABB = e[1]; if oeil.distance_squared_to(oeil.clamp(b.position, b.end)) > r1 * r1 or (oeil - b.position).abs().max((oeil - b.end).abs()).length_squared() < r0 * r0: continue
		var m := b.get_center() - oeil; var j: int = clampi(int((atan2(m.x, m.z) + PI) / TAU * PARTS), 0, PARTS - 1) * 4; b = b.grow(1.8 * e[2] + 15.0)      # 15 m : la neige affichée au loin, qui porte la roche
		for k in 4: if not e[0][k].is_empty(): bo[j + k] = b if l[j + k].is_empty() else bo[j + k].merge(b); l[j + k].append_array(e[0][k])
	for j in PARTS * 4: _remplit(_relais[q][j], l[j], bo[j])

func _range_anneaux(places: PackedFloat32Array, k: int, o: Vector3) -> void:
	for u in range(0, places.size(), 16):
		var v := places.slice(u, u + 16); v[3] += o.x; v[7] += o.y; v[11] += o.z; var p := Vector3(v[3], v[7], v[11]); var r := Vector3(v[1], v[5], v[9]).length()
		for q in 2:
			var g := Vector2i(floori(p.x / ANNEAU[q]), floori(p.z / ANNEAU[q])); if not _anneau[q].has(g): _anneau[q][g] = [[PackedFloat32Array(), PackedFloat32Array(), PackedFloat32Array(), PackedFloat32Array()], AABB(p, Vector3.ZERO), r]
			var e: Array = _anneau[q][g]; e[0][k].append_array(v); e[1] = e[1].expand(p); e[2] = maxf(e[2], r)

func _remplit(mi: MultiMeshInstance3D, l: PackedFloat32Array, boite: AABB) -> void:
	var mm := mi.multimesh; var nb := l.size() / 16; mi.visible = nb > 0; if nb == 0: return
	if mm.instance_count < nb: mm.instance_count = nb + (8 if mi.get_meta("k") > 8 else 32)
	var plein := l.duplicate(); plein.resize(mm.instance_count * 16); mm.buffer = plein; mm.visible_instance_count = nb; mm.custom_aabb = boite      # une copie : l'ombre relit la même liste

func _teinte(i: int) -> float: return 0.85 + fmod(i * 0.618, 1.0) * 0.35

func _matieres() -> void:
	for k in 16:      # 9 à 11 : les parois de près, par finesse (parois.gd)
		var m := ShaderMaterial.new(); mats.append(m); m.set_shader_parameter("core_h", _hf.texture); m.set_shader_parameter("sun_core", Annexe.tex("sun_core")); m.set_shader_parameter("fin", 1e5)
		if k < 8: m.set_shader_parameter("plage", PLAGES[k])
		if k in [M_OMBRE, M_MASSIF + 2, M_OMBRE_PRES]: m.set_shader_parameter("serre", 0.96 if k == M_OMBRE_PRES else 0.90 if k == M_MASSIF + 2 else 0.94)
		for n in ["bancs", "dalle"]: m.set_shader_parameter(n, load("res://data/roche_%s.webp" % n))
		for n in ["relief", "pente"]: m.set_shader_parameter("roche_" + n, load("res://data/roche_%s.png" % n))
		if k >= M_PAROIS and k < M_MASSIF: m.set_shader_parameter("paroi_bord", Annexe.tex("paroi_bord"))

## après chaque changement de qualité. n : finesse du sol (Terrain.N) ; neige : son niveau, 0 dessin allégé (LEGER), 3 complet (FIN) ; leger : modèles d'un cran plus simples. Un carré apparaît d'un bloc : ses rochers doivent tous être effacés avant.
var parois: Parois
var _dessin := "?"
var ultra := false      # Ultra : roche en feuillets (feuillets.gdshaderinc), cailloux et herbe givrée (cailloux.gd)
var _regle := []
var cailloux: Cailloux
var _fins := []      # modèles de près, découpés plus fin : les bancs y avancent pour de vrai (fe_avance)
## même forme, mailles plus petites : chaque arête plus longue que « pas » est coupée en deux, des deux côtés à la fois (pas de fente)
func _finement(a: Array, pas: float, pas_n: float) -> Array:
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]; var n: PackedVector3Array = a[Mesh.ARRAY_NORMAL]; var c: PackedColorArray = a[Mesh.ARRAY_COLOR]; var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX]
	for tour in 6:
		var mil := {}; var o := PackedInt32Array()
		for t in range(0, ix.size(), 3):
			var s := [ix[t], ix[t + 1], ix[t + 2]]; var h := [-1, -1, -1]; var nb := 0
			var p2 := pas * pas if c[s[0]].g < 0.5 else pas_n * pas_n
			for e in 3:
				var i: int = s[e]; var j: int = s[(e + 1) % 3]; if v[i].distance_squared_to(v[j]) <= p2: continue
				var cle := Vector2i(mini(i, j), maxi(i, j)); if not mil.has(cle): mil[cle] = v.size(); v.append((v[i] + v[j]) * 0.5); n.append((n[i] + n[j]).normalized()); c.append(c[i].lerp(c[j], 0.5))
				h[e] = mil[cle]; nb += 1
			if nb == 0: o.append_array([s[0], s[1], s[2]]); continue
			if nb == 3: o.append_array([s[0], h[0], h[2], h[0], s[1], h[1], h[2], h[1], s[2], h[0], h[1], h[2]]); continue
			while h[0] < 0 or (nb == 2 and h[1] < 0): s = [s[1], s[2], s[0]]; h = [h[1], h[2], h[0]]
			if nb == 1: o.append_array([s[0], h[0], s[2], h[0], s[1], s[2]])
			else: o.append_array([s[0], h[0], s[2], h[0], s[1], h[1], h[0], h[1], s[2]])
		if o.size() == ix.size(): break
		ix = o
	a[Mesh.ARRAY_TANGENT] = null; a[Mesh.ARRAY_VERTEX] = v; a[Mesh.ARRAY_NORMAL] = n; a[Mesh.ARRAY_COLOR] = c; a[Mesh.ARRAY_INDEX] = ix; return a
## Ultra : le manteau de neige des rochers, découpé fin, perd ses coins (chaque sommet va vers la moyenne de ses voisins) ; CUSTOM0 dit où est le dehors et la distance au bord, en rayons : rocher.gdshader y met l'épaisseur, le bourrelet et le bord irrégulier, en vrais mètres
const REBORD := 0.5
func _manteau(a: Array) -> Array:
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]; var n: PackedVector3Array = a[Mesh.ARRAY_NORMAL]; var c: PackedColorArray = a[Mesh.ARRAY_COLOR]; var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX]
	var cu := PackedFloat32Array(); cu.resize(v.size() * 4); var de := {}; var qui := PackedInt32Array(); qui.resize(v.size()); qui.fill(-1); var p := PackedVector3Array(); var tri := PackedInt32Array(); var arete := {}
	for t in range(0, ix.size(), 3):
		if c[ix[t]].g < 0.5: continue
		for e in 3:
			var i := ix[t + e]; var k := Vector3i((v[i] * 2000.0).round()); if not de.has(k): de[k] = p.size(); p.append(v[i])
			qui[i] = de[k]; tri.append(qui[i])
	var nb := p.size(); if nb == 0: a[Mesh.ARRAY_CUSTOM0] = cu; return a
	for t in range(0, tri.size(), 3): for e in 3:
		var i := tri[t + e]; var j := tri[t + (e + 1) % 3]; var k := Vector2i(mini(i, j), maxi(i, j)); arete[k] = [arete[k][0] + 1, tri[t + (e + 2) % 3]] if arete.has(k) else [1, tri[t + (e + 2) % 3]]
	var d := PackedFloat32Array(); d.resize(nb); d.fill(REBORD); var ou := PackedVector3Array(); ou.resize(nb); var libre := {}
	for k: Vector2i in arete: if arete[k][0] == 1: libre[k] = true; d[k.x] = 0.0; d[k.y] = 0.0
	for tour in 5:
		var so := PackedVector3Array(); so.resize(nb); var po := PackedFloat32Array(); po.resize(nb)
		for k: Vector2i in arete:
			if d[k.x] > 0.0 or libre.has(k): so[k.x] += p[k.y]; po[k.x] += 1.0      # au bord, seulement les voisins du bord : le contour s'arrondit sans rentrer
			if d[k.y] > 0.0 or libre.has(k): so[k.y] += p[k.x]; po[k.y] += 1.0
		for i in nb: if po[i] > 1.0: p[i] = p[i].lerp(so[i] / po[i], 0.55)
	for k: Vector2i in libre: var m := (p[k.x] + p[k.y]) * 0.5; var x := (p[k.y] - p[k.x]).normalized(); var h := m - p[arete[k][1]]; h = (h - x * h.dot(x)).normalized(); ou[k.x] += h; ou[k.y] += h
	for i in nb: ou[i] = ou[i].normalized()
	for tour in 24:
		var fini := true
		for k: Vector2i in arete:
			var l := p[k.x].distance_to(p[k.y])
			if d[k.x] + l < d[k.y] - 1e-5: d[k.y] = d[k.x] + l; ou[k.y] = ou[k.x]; fini = false
			elif d[k.y] + l < d[k.x] - 1e-5: d[k.x] = d[k.y] + l; ou[k.x] = ou[k.y]; fini = false
		if fini: break
	for tour in 3:
		var so := ou.duplicate(); for k: Vector2i in arete: so[k.x] += ou[k.y]; so[k.y] += ou[k.x]
		for i in nb: ou[i] = so[i].normalized()
	var no := PackedVector3Array(); no.resize(nb)
	for t in range(0, tri.size(), 3): var f := (p[tri[t + 2]] - p[tri[t]]).cross(p[tri[t + 1]] - p[tri[t]]); for e in 3: no[tri[t + e]] += f
	for i in v.size():
		var q := qui[i]; if q < 0: continue
		var m := no[q].normalized(); if m.dot(n[i]) < 0.0: m = -m
		v[i] = p[q]; n[i] = m; cu[i * 4] = ou[q].x; cu[i * 4 + 1] = ou[q].y; cu[i * 4 + 2] = ou[q].z; cu[i * 4 + 3] = d[q]
	a[Mesh.ARRAY_VERTEX] = v; a[Mesh.ARRAY_NORMAL] = n; a[Mesh.ARRAY_CUSTOM0] = cu; return a
## la pierre tout près du manteau de neige est notée (COLOR.a sous 1) : la neige y déborde d'un bord irrégulier (rocher.gdshader), au lieu de s'arrêter en triangles déchirés
func _poudre(a: Array) -> Array:
	const R := 0.17
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]; var c: PackedColorArray = a[Mesh.ARRAY_COLOR]; var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX]; var g := {}
	for t in range(0, ix.size(), 3):
		if c[ix[t]].g < 0.5: continue
		var p := v[ix[t]]; var q := v[ix[t + 1]]; var s := v[ix[t + 2]]
		for e: Vector3 in [p, q, s, (p + q) * 0.5, (q + s) * 0.5, (s + p) * 0.5, (p + q + s) / 3.0]: var k := Vector3i((e / R).floor()); if not g.has(k): g[k] = PackedVector3Array(); g[k].append(e)
	for i in v.size():
		if c[i].g > 0.5: continue
		var k := Vector3i((v[i] / R).floor()); var d := R
		for x in range(-1, 2): for y in range(-1, 2): for z in range(-1, 2): for e: Vector3 in g.get(k + Vector3i(x, y, z), PackedVector3Array()): d = minf(d, e.distance_to(v[i]))
		c[i].a = d / R
	a[Mesh.ARRAY_COLOR] = c; return a
func en_ultra(on: bool, semis := true) -> void:      # semis : cailloux et herbe, en Ultra seulement
	if cailloux != null: cailloux.regle(on and semis)
	if on and semis and cailloux == null: cailloux = Cailloux.new(self); add_child(cailloux); cailloux.regle(true)
	if on == ultra: return
	ultra = on; if on and _fins.is_empty() and OS.get_cmdline_user_args().has("--sans_scans"):
		var t := []; t.resize(16); var src := range(16).map(func(q): return (_modeles[q >> 3][q & 7] as ArrayMesh).surface_get_arrays(0))
		var g := WorkerThreadPool.add_group_task(func(q: int): t[q] = _manteau(_finement(_poudre(src[q]), 1e3 if q > 7 else 0.24 if q < 4 else 0.07, (0.12 if q & 7 < 4 else 0.045) * (2.0 if q > 7 else 1.0))), 16, -1, true); WorkerThreadPool.wait_for_group_task_completion(g)
		for a in t: var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT); _fins.append(m); if OS.get_cmdline_user_args().has("--compte"): print("ROCHER ", a[Mesh.ARRAY_VERTEX].size(), " ", a[Mesh.ARRAY_INDEX].size() / 3)
	if not _regle.is_empty(): accorde.callv(_regle)
## Ultra : huit rochers d'après de vraies pierres scannées (tools/make_scans.py, scan.gdshader) prennent la place des anciens, à l'image comme au contact. Mêmes places, mêmes relais d'une finesse à l'autre.
var scans := false
var _scan := [[], [], [], []]
var _scan_vol := [PackedFloat32Array(), PackedFloat32Array()]      # volumes : blocs, falaises
var _scan_mats := {}                # matière d'origine -> la sienne
func _lire_scans() -> void:
	var f := FileAccess.open("res://data/scans.bin", FileAccess.READ)
	for k in 8: for e in 4:
		var n := f.get_32(); var ni := f.get_32(); var a := []; a.resize(Mesh.ARRAY_MAX); a[Mesh.ARRAY_VERTEX] = f.get_buffer(n * 12).to_vector3_array(); a[Mesh.ARRAY_NORMAL] = f.get_buffer(n * 12).to_vector3_array(); a[Mesh.ARRAY_TANGENT] = f.get_buffer(n * 16).to_float32_array(); a[Mesh.ARRAY_TEX_UV] = f.get_buffer(n * 8).to_vector2_array(); a[Mesh.ARRAY_COLOR] = f.get_buffer(n * 16).to_color_array(); a[Mesh.ARRAY_INDEX] = f.get_buffer(ni * 4).to_int32_array()
		var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a); _scan[e].append(m)
	for g in 2: var im := Image.create_from_data([NX * NY, NX2 * NY2][g], [NX, NX2][g] * 4, false, Image.FORMAT_RH, FileAccess.get_file_as_bytes("res://data/%s.f16" % ["scans_sdf", "scans_grands"][g])); im.convert(Image.FORMAT_RF); _scan_vol[g] = im.get_data().to_float32_array()
	for k in [M_PRES, M_MOYEN, M_LOIN, M_FOND, M_PETITS, M_OMBRE, M_MASSIF, M_MASSIF + 1, M_MASSIF + 2, M_OMBRE_PRES]:
		var m := ShaderMaterial.new(); m.shader = load("res://shaders/scan.gdshader"); m.set_shader_parameter("couleur", load("res://data/scans_col.webp")); m.set_shader_parameter("pente", load("res://data/scans_nor.webp")); _scan_mats[k] = m; mats.append(m)
func relit_scans() -> void:
	_scan = [[], [], [], []]
	for m in _scan_mats.values(): mats.erase(m)
	_scan_mats.clear(); _habille(true)      # tests/atelier.gd
func _habille(on: bool) -> void:
	scans = on
	if on and _scan_mats.is_empty(): _lire_scans()
	for k: int in _scan_mats: for u in ["core_h", "sun_core", "fin", "plage", "serre", "maille", "snow_sun", "snow_cool", "ombre_claire", "t_grain", "penombre", "ombrage"]: var v: Variant = mats[k].get_shader_parameter(u); if v != null: _scan_mats[k].set_shader_parameter(u, v)
	for m in [M_PRES, M_MOYEN, M_LOIN, M_FOND, M_PETITS, M_OMBRE]: for g in _groupes[m]: _vet(g, _mat(m, int(g.get_meta("k"))), [0, 1, 2, 3, 3, 0, 0, 2][m])
	for g in _ombres_pres: _vet(g, M_OMBRE_PRES, 2)
	for q in 2: for g in _relais[q]: _vet(g, _mat(M_MOYEN + q, 9), 1 + q)
func relais() -> Array:
	var l: Array = _ombres_pres.duplicate()
	for m in [M_PRES, M_MOYEN, M_LOIN, M_FOND, M_PETITS, M_OMBRE]: l.append_array(_groupes[m])
	return l      # tests/ultra.gd
func _vet(g: MultiMeshInstance3D, m: int, finesse: int) -> void:
	g.material_override = _scan_mats[m] if scans else mats[m]
	if scans: var k: int = g.get_meta("k"); g.multimesh.mesh = _scan[finesse + (1 if finesse == 2 and m == M_OMBRE or m == M_MASSIF + 2 else 0)][_modele(k)]
	elif m == M_FOND or m == M_PETITS: g.multimesh.mesh = _modeles[3][_modele(g.get_meta("k"))]      # accorde ne les repose pas
func accorde(n: int, neige: int, leger: bool) -> void:
	_simple = neige == 0; _regle = [n, neige, leger]
	var dessin: String = ["\n#define LEGER", "", "", "\n#define FIN"][neige] + ("\n#define ULTRA" if ultra and neige > 0 else "")
	if dessin != _dessin:
		_dessin = dessin; var code: String = load("res://shaders/rocher.gdshader").code; var sh := []
		for t in ["", "\n#define TALUS", "\n#define PAROI", "\nrender_mode skip_vertex_transform;\n#define PAROI\n#define CARREAU"]: var s := Shader.new(); s.code = code.replace("shader_type spatial;", "shader_type spatial;" + t + dessin); sh.append(s)
		for k in [0, 1, 2, 3, 4, 5, 6, 7, 8, 12, 13, 14, 15]: mats[k].shader = sh[TALUS if k in [M_TALUS_PRES, M_TALUS] else PAROI if k == M_PAROIS else BLOC]
		if neige > 0: for k in range(M_CARREAUX, 12): mats[k].shader = sh[3]
	if parois != null: parois.regle([0.0, 0.33, 0.42, 1.0][neige]); mats[M_PAROIS].set_shader_parameter("nu", parois.portee[2])
	for m in mats: m.set_shader_parameter("maille", float(n))
	var pm := PRES if _simple else PRES_M; _ou = Vector3(1e9, 0, 0); _cases.clear()
	for k in 4: mats[M_MASSIF + k].set_shader_parameter("plage", [Vector2(0, pm), Vector2(pm, MOYEN), Vector2(pm, OMBRES), Vector2(0, pm)][k])
	for g in _groupes[M_PRES]: if int(g.get_meta("k")) > 8: g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if _simple else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var fond: float = _groupes[M_FOND][0].visibility_range_end; mats[M_FOND].set_shader_parameter("fin", fond - DEMI); mats[M_LOIN].set_shader_parameter("fin", fond - DEMI if leger else 1e5)
	for k in [M_PETITS, M_TALUS]: mats[k].set_shader_parameter("fin", _groupes[k][0].visibility_range_end - DEMI * 0.5)
	mats[M_TALUS_PRES].set_shader_parameter("fin", 1e5); mats[M_LOIN].set_shader_parameter("plage", Vector2(MOYEN, 1e6 if leger else LOIN))
	for e in _groupes[M_MOYEN]: e.visibility_range_end = MOYEN * RELAIS + DEMI * 0.5
	for e in _groupes[M_OMBRE]: e.visibility_range_end = OMBRES + DEMI * 0.5
	for e in _groupes[M_LOIN]: e.visibility_range_begin = 0.0; e.visibility_range_end = fond if leger else LOIN * RELAIS + DEMI
	_mele(_simple)
	for e in _groupes[M_FOND]: e.visible = not leger and not (_simple and e.has_meta("mele") and int(e.get_meta("k")) > 8); e.visibility_range_begin = LOIN * 0.85 - DEMI
	var d := 1 if leger else 0
	_vus = [Vector3(1e9, 0, 0), Vector3(1e9, 0, 0)]; _bords = [Vector2(-1, 0) if _simple else Vector2(pm, MOYEN), Vector2(-1, 0) if leger or _simple else Vector2(MOYEN, LOIN)]
	for q in 2:
		for e in _groupes[M_MOYEN + q]: if int(e.get_meta("k")) > 8: e.visible = _bords[q].x < 0.0 and not (_meles and e.has_meta("mele"))
		for j in PARTS * 4: var e: MultiMeshInstance3D = _relais[q][j]; e.multimesh.mesh = _modeles[1 + q + d][4 + j % 4]; e.visible = e.visible and _bords[q].x >= 0.0
	for g in _groupes[M_PRES]: var k: int = g.get_meta("k"); g.multimesh.mesh = _modeles[d + (0 if k < 4 or (k > 8 and _simple) else 1 if k < 8 else d)][_modele(k)]      # les massifs ont quatre fois plus de faces : un cran de moins sur les petites machines
	if ultra and not leger and not _simple and not _fins.is_empty():
		for g in _groupes[M_MOYEN]: var k: int = g.get_meta("k"); if k < 4: g.multimesh.mesh = _fins[8 + _modele(k)]
		for j in PARTS * 4: _relais[0][j].multimesh.mesh = _fins[12 + j % 4]
	if ultra and not leger and not _simple and not _fins.is_empty(): for g in _groupes[M_PRES]: var k: int = g.get_meta("k"); if k < 4 or k > 8: g.multimesh.mesh = _fins[_modele(k)]
	for e in [[M_MOYEN, 1 + d], [M_OMBRE, 2 + d], [M_LOIN, 2 + d]]: for g in _groupes[e[0]]: g.multimesh.mesh = _modeles[3 if e[0] == M_OMBRE and int(g.get_meta("k")) > 8 else e[1]][_modele(g.get_meta("k"))]      # l'ombre d'un massif au-delà de 36 m : le modèle le plus simple, elle est redessinée à chaque passe
	for j in PARTS * 4: _ombres_pres[j].multimesh.mesh = _modeles[1 + d][4 + j % 4]
	_groupes[M_TALUS_PRES][0].multimesh.mesh = _talus[d]
	var vrais := ultra and not leger and not _simple and not OS.get_cmdline_user_args().has("--sans_scans")
	if vrais or scans: _habille(vrais)

## Très légère : les massifs y ont les mêmes modèles et la même matière que les blocs ; chaque carré les peint donc ensemble, en un seul appel de dessin au lieu de deux
var _meles := false
func _mele(on: bool) -> void:
	if on == _meles: return
	_meles = on
	for m in [M_MOYEN, M_OMBRE, M_LOIN, M_FOND]:
		var blocs := {}
		for g in _groupes[m]: if int(g.get_meta("k")) < 4: blocs[[g.position, int(g.get_meta("k"))]] = g
		for g in _groupes[m]:
			var b: MultiMeshInstance3D = blocs.get([g.position, int(g.get_meta("k")) - 9]); if b == null: continue
			var l: PackedFloat32Array = b.get_meta("places"); g.visible = not on; b.set_meta("mele", true); g.set_meta("mele", true)
			if on: b.custom_aabb = Masquage.boite(b).merge(Masquage.boite(g)); l = l + g.get_meta("places")
			else: b.custom_aabb = AABB()
			b.multimesh.instance_count = l.size() / 16; b.multimesh.buffer = l

## modèles, par finesse : [0] le plus fin
var _modeles := [[], [], [], []]
var _talus: Array[ArrayMesh] = []
func _lire_modeles() -> void:
	var f := FileAccess.open("res://data/roches.bin", FileAccess.READ)
	for k in 8: for e in 4:
		var n := f.get_32(); var ni := f.get_32(); var a := []; a.resize(Mesh.ARRAY_MAX); a[Mesh.ARRAY_VERTEX] = f.get_buffer(n * 12).to_vector3_array(); a[Mesh.ARRAY_NORMAL] = f.get_buffer(n * 12).to_vector3_array(); a[Mesh.ARRAY_COLOR] = f.get_buffer(n * 16).to_color_array(); a[Mesh.ARRAY_INDEX] = f.get_buffer(ni * 4).to_int32_array()
		var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a); _modeles[e].append(m)
	_talus = [_congere(22, [0.0, 0.10, 0.22, 0.36, 0.52, 0.72, 1.0]), _congere(10, [0.0, 0.22, 0.5, 1.0])]

func _init(path: String, hf: HeightField) -> void:
	_hf = hf; _matieres(); _lire_modeles()
	var raw := Annexe.floats(path.get_file(), 6)
	var n := raw.size() / 6
	_raw = raw; var im := Image.create_from_data(NX * NY, NX * 4, false, Image.FORMAT_RH, FileAccess.get_file_as_bytes("res://data/roches_sdf.f16")); im.convert(Image.FORMAT_RF); _vol = im.get_data().to_float32_array()
	im = Image.create_from_data(NX2 * NY2, NX2 * 4, false, Image.FORMAT_RH, FileAccess.get_file_as_bytes("res://data/roches_grands.f16")); im.convert(Image.FORMAT_RF); _vol2 = im.get_data().to_float32_array()
	xs.resize(n); zs.resize(n); hs.resize(n); rs.resize(n)
	for i in n: var r := raw[i * 6 + 2]; xs[i] = raw[i * 6]; zs[i] = raw[i * 6 + 1]; hs[i] = r * 0.8; rs[i] = r * 0.62
	_job = WorkerThreadPool.add_task(_index, true)
	# par carrés de 256 m, chacun sur le premier cœur libre
	var cells := {}
	for i in n:
		var k := Vector2i(floori(xs[i] / 256.0), floori(zs[i] / 256.0))
		if not cells.has(k): cells[k] = PackedInt32Array()
		cells[k].append(i)
	var keys := cells.keys(); var out := []; out.resize(keys.size())
	var clef := "%d %d %d" % [PLACES, hash(raw), hf.empreinte()]; var lu: Variant = HeightField.relis("rochers.bin", clef)      # 1,6 s au premier lancement seulement
	if lu is Array and lu.size() == keys.size(): out = lu
	else:
		var g := WorkerThreadPool.add_group_task(func(q: int): out[q] = _places(cells[keys[q]], _centre(keys[q], 256.0)), keys.size(), -1, true); WorkerThreadPool.wait_for_group_task_completion(g); HeightField.garde("rochers.bin", clef, out)
	for k in 8: _groupe(M_PRES, k, PackedFloat32Array(), Vector3.ZERO, 0.0)
	for j in PARTS * 4: _groupe(M_PRES, 9 + j % 4, PackedFloat32Array(), Vector3.ZERO, 0.0)      # à la suite des petits et des blocs : 8 + part * 4 + modèle
	_groupe(M_TALUS_PRES, 8, PackedFloat32Array(), Vector3.ZERO, 0.0)
	for j in PARTS * 4:
		var k := j % 4; var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_custom_data = true; mm.mesh = _modeles[1][4 + k]; var mi := MultiMeshInstance3D.new(); mi.multimesh = mm; mi.material_override = mats[M_OMBRE_PRES]; mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY; mi.visible = false; mi.set_meta("k", 9 + k); add_child(mi); _ombres_pres.append(mi)
	for q in 2: for j in PARTS * 4:
		var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_custom_data = true; mm.mesh = _modeles[1 + q][4 + j % 4]; var mi := MultiMeshInstance3D.new(); mi.multimesh = mm; mi.material_override = mats[_mat(M_MOYEN + q, 9)]; mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; mi.visible = false; mi.set_meta("k", 9 + j % 4); mi.set_meta("bouge", true); add_child(mi); _relais[q].append(mi)
	var loins := {}                                  # carré de 512 m et modèle -> places
	for q in keys.size():
		var gros := Vector2i(keys[q].x >> 1, keys[q].y >> 1); var o := _centre(keys[q], 256.0); var d := o - _centre(gros, 512.0)
		for e in out[q]:
			var k: int = e[0]
			if k > 8: _range_anneaux(e[1], k - 9, o)
			if k >= 4 and k < 9: _groupe(M_PETITS if k < 8 else M_TALUS, k, e[1], o, 700.0); continue      # pas d'ombre : celle d'un caillou à plus de 60 m ne fait que deux ou trois points
			_groupe(M_MOYEN, k, e[1], o, 0.0); _groupe(M_OMBRE, k, e[1], o, 0.0).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY;      # l'ombre d'un modèle plus simple et un peu plus petit : trois fois moins de triangles, sans tache sur le bloc
			var cle := Vector3i(gros.x, gros.y, k); var b: PackedFloat32Array = e[1].duplicate()
			for u in range(0, b.size(), 16): b[u + 3] += d.x; b[u + 7] += d.y; b[u + 11] += d.z
			if loins.has(cle): loins[cle].append_array(b)
			else: loins[cle] = b
	for k: Vector3i in loins:
		var o := _centre(Vector2i(k.x, k.y), 512.0); _groupe(M_LOIN, k.z, loins[k], o, 0.0); _groupe(M_FOND, k.z, loins[k], o, 2900.0)

func _centre(c: Vector2i, cote: float) -> Vector3: var o := Vector3((c.x + 0.5) * cote, 0, (c.y + 0.5) * cote); o.y = _hf.height(o.x, o.z); return o

func _groupe(m: int, k: int, places: PackedFloat32Array, ou: Vector3, bout: float) -> MultiMeshInstance3D:
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_custom_data = true; mm.mesh = _talus[1] if k == 8 else _modeles[[0, 1, 2, 3, 3, 0, 0, 2][m]][_modele(k)]; mm.instance_count = places.size() / 16; if not places.is_empty(): mm.buffer = places
	var mi := MultiMeshInstance3D.new(); mi.multimesh = mm; mi.material_override = mats[_mat(m, k)]; mi.position = ou; mi.visibility_range_end = bout; mi.set_meta("k", k); add_child(mi); _groupes[m].append(mi); if k != 8: mi.set_meta("places", places)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if m == M_PRES else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; return mi

## cases de recherche (collisions)
const PLACES := 1                  # à augmenter si _places, _sink, _basis, _teinte ou _centre changent
func _index() -> void:
	for i in xs.size():
		var x := xs[i]; var z := zs[i]; var r := _raw[i * 6 + 2]; var g := Vector2i(floori(x / GCELL), floori(z / GCELL))
		if not _grid.has(g): _grid[g] = PackedInt32Array()
		_grid[g].append(i)
		if r > 0.3:
			for ci in range(floori((x - r * 1.6) / 8.0), floori((x + r * 1.6) / 8.0) + 1):
				for cj in range(floori((z - r * 1.6) / 8.0), floori((z + r * 1.6) / 8.0) + 1):
					var c8 := Vector2i(ci, cj)
					if not _near.has(c8): _near[c8] = PackedInt32Array()
					_near[c8].append(i)
func finish() -> void:
	if _job >= 0: WorkerThreadPool.wait_for_task_completion(_job); _job = -1

## places de ces blocs autour de c, par sorte : 0 à 3, + 4 pour les petits (ils disparaissent bien avant), 8 pour les talus de neige, 9 à 12 les massifs ; [numéro, transformation et teinte, talus, enfoncement]
func _places(all: PackedInt32Array, c: Vector3) -> Array:
	var sets := []; sets.resize(SORTES)
	for i in all:
		var r := _raw[i * 6 + 2]; var k := int(_raw[i * 6 + 5]) + (4 if r < 1.6 else 9 if r > GRAND else 0); var t := _a_talus(i); var pente := _hf.normal(xs[i], zs[i], 4.0); var s := _sink(i, pente); var h := _hf.height(xs[i], zs[i]) - c.y; var v := _teinte(i)
		for e in ([k, 8] if t else [k]):
			if sets[e] == null: sets[e] = PackedFloat32Array()
			var q := (VENT if e == 8 else _basis(i, pente)).scaled_local(Vector3.ONE * r); var f := 0.0 if e == 8 else s
			sets[e].append_array(PackedFloat32Array([q.x.x, q.y.x, q.z.x, xs[i] - c.x, q.x.y, q.y.y, q.z.y, h - f, q.x.z, q.y.z, q.z.z, zs[i] - c.z, v, 0.0, 1.0 if t else 0.0, f]))
	var out := []
	for k in SORTES: if sets[k] != null: out.append([k, sets[k]])
	return out

## neige soufflée au pied : gros blocs, terrain peu raide
func _a_talus(i: int) -> bool: return _raw[i * 6 + 2] > 1.2 and _hf.normal(xs[i], zs[i], 3.0).y > 0.89

## enfoncement : sur une pente raide, le bloc sort de la neige au lieu d'y être posé comme une barque
func _sink(i: int, pente: Vector3) -> float: return _raw[i * 6 + 2] * (0.12 + 0.42 * smoothstep(0.90, 0.62, pente.y))

## le bloc penche à moitié avec la pente, comme une dalle qui affleure
func _basis(i: int, pente: Vector3) -> Basis:
	var up := pente.lerp(Vector3.UP, 0.55).normalized()
	var ax := up.cross(Vector3(sin(_raw[i * 6 + 3]), 0, cos(_raw[i * 6 + 3]))).normalized()
	return Basis(ax, up, ax.cross(up)) * Basis(Vector3.RIGHT, _raw[i * 6 + 4])

## distance signée à la surface du modèle k (négative dedans), lue dans un volume calculé d'avance (tools/make_roches.py)
const STEP := 0.064
const LO := Vector3(-1.76, -1.04, -1.76)
const NX := 56
const NY := 47
const STEP2 := 0.044
const NX2 := 81
const NY2 := 67
func _sdf(k: int, q: Vector3) -> float:
	var grand := k > 3; var nx := NX2 if grand else NX; var ny := NY2 if grand else NY; var pas := STEP2 if grand else STEP; var vol: PackedFloat32Array = (_scan_vol[1 if grand else 0]) if scans else _vol2 if grand else _vol
	var g := (q - LO) / pas
	var lim := Vector3(nx, ny, nx) - Vector3.ONE * 1.001
	if g.x < 0.0 or g.y < 0.0 or g.z < 0.0 or g.x > lim.x or g.y > lim.y or g.z > lim.z:      # hors du volume : celle du bord, plus le chemin jusqu'à lui (une valeur fixe rendait les cailloux de 30 à 60 cm sensibles à toute hauteur : on montait au ciel en sautant par-dessus)
		var c := g.clamp(Vector3.ZERO, lim); return Vector2(_sdf(k, LO + c * pas), g.distance_to(c) * pas).length()
	var i := int(g.x); var j := int(g.y); var l := int(g.z); var u := g.x - i; var v := g.y - j; var w := g.z - l
	var o := (((k & 3) * nx + i) * ny + j) * nx + l; var X := ny * nx
	var a := lerpf(lerpf(vol[o], vol[o + 1], w), lerpf(vol[o + nx], vol[o + nx + 1], w), v)
	return lerpf(a, lerpf(lerpf(vol[o + X], vol[o + X + 1], w), lerpf(vol[o + X + nx], vol[o + X + nx + 1], w), v), u)

func _frame(i: int) -> Array:
	if not _inv.has(i): var n := _hf.normal(xs[i], zs[i], 4.0); var b := _basis(i, n); _inv[i] = [b.transposed(), b, Vector3(xs[i], _hf.height(xs[i], zs[i]) - _sink(i, n), zs[i])]
	return _inv[i]

## dessus de rocher à la verticale de (x, z), sous la hauteur y (-INF s'il n'y en a pas)
func top(x: float, z: float, y: float) -> float:
	var out := -INF
	for i in _near.get(Vector2i(floori(x / 8.0), floori(z / 8.0)), PackedInt32Array()):
		var r := _raw[i * 6 + 2]
		if Vector2(xs[i] - x, zs[i] - z).length_squared() > r * r * 2.56: continue
		var o := _frame(i); var k := _forme(i); var c: Vector3 = o[2]
		var h := minf(y, c.y + r * 1.6)
		for n in 24:
			var d := _sdf(k, (o[0] as Basis) * (Vector3(x, h, z) - c) / r) * r
			if d < 0.015:
				if n > 0 and h > out: out = h
				break
			h -= maxf(d, 0.02)
			if h < c.y - r or h < out: break
	return out

## Neige soufflée au pied d'un gros bloc : court côté vent, longue queue à l'abri, dans le même sens pour tous. Hauteurs au-dessus du sol, que le dessin épouse (rocher.gdshader) ; rayon du bloc 1.
const VENT := Basis(Vector3(0.86, 0, 0.50), Vector3.UP, Vector3(-0.50, 0, 0.86))      # x : sous le vent, comme les rides de la neige (cristal.gdshaderinc)
func _profil(a: float, t: float) -> Vector2:      # distance et hauteur, dans la direction a ; t : 0 sous la pierre, 1 au bord. Il redescend sous la pierre, sinon il dépasse en pointe à côté d'un bloc étroit. Même formule dans rocher.gdshader (ta_haut) : changer les deux
	var abri := 0.5 + 0.5 * cos(a); var loin := lerpf(1.45, 2.2, abri * abri) * (1.0 + 0.07 * sin(a * 3.0 + 1.0) + 0.05 * sin(a * 5.0))
	return Vector2(lerpf(0.42, loin, t), lerpf(0.24, 0.42, abri) * (0.9 + 0.16 * sin(a * 4.0 + 2.0)) * pow(1.0 - t, 1.6) * smoothstep(0.0, 0.22, t) - 0.03 * (1.0 - smoothstep(0.0, 0.1, t)) - 0.015 * t)
func _congere(tours: int, ts: Array) -> ArrayMesh:
	var h := func(a: float, t: float) -> Vector3: var q := _profil(a, t); return Vector3(cos(a) * q.x, q.y, sin(a) * q.x)
	var v := PackedVector3Array(); var g := PackedVector3Array(); var ix := PackedInt32Array()
	for j in ts.size():
		for i in tours:
			var a := TAU * i / tours; var t: float = ts[j]; v.append(h.call(a, t))
			var n: Vector3 = ((h.call(a + 0.02, t) as Vector3) - (h.call(a - 0.02, t) as Vector3)).cross((h.call(a, minf(1.0, t + 0.02)) as Vector3) - (h.call(a, maxf(0.0, t - 0.02)) as Vector3)).normalized(); g.append((n if n.y > 0.0 else -n) if t < 0.99 else Vector3.UP)
			if j > 0: var k := (i + 1) % tours; var b := j * tours; ix.append_array([b - tours + i, b + k, b + i, b - tours + i, b - tours + k, b + k])
	var arr := []; arr.resize(Mesh.ARRAY_MAX); arr[Mesh.ARRAY_VERTEX] = v; arr[Mesh.ARRAY_NORMAL] = g; arr[Mesh.ARRAY_INDEX] = ix; var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr); return m

## dessus de ce talus à la verticale de (x, z) (-INF s'il n'y en a pas) : pour l'affichage, le skieur passe dessus au lieu d'y disparaître jusqu'à la taille
func heap(x: float, z: float) -> float:
	var out := -INF
	for i in _near.get(Vector2i(floori(x / 8.0), floori(z / 8.0)), PackedInt32Array()):
		var r := _raw[i * 6 + 2]; if Vector2(xs[i] - x, zs[i] - z).length_squared() > r * r * 9.0 or not _a_talus(i): continue
		var p := VENT.transposed() * Vector3(x - xs[i], 0, z - zs[i]) / r; var a := atan2(p.z, p.x); var d := Vector2(p.x, p.z).length(); var t := (d - 0.42) / (_profil(a, 1.0).x - 0.42)
		if t >= 0.0 and t <= 1.0: out = maxf(out, _hf.height(x, z) + _profil(a, t).y * minf(r, 4.0))
	return out

## de combien, et vers où, repousser une boule de rayon rad placée en p pour qu'elle ne touche plus aucun rocher
func probe(p: Vector3, rad: float) -> Vector3:
	var best := Vector3.ZERO
	for i in _near.get(Vector2i(floori(p.x / 8.0), floori(p.z / 8.0)), PackedInt32Array()):
		var e := probe_one(i, p, rad)
		if e.length_squared() > best.length_squared(): best = e
	return best

func probe_one(i: int, p: Vector3, rad: float) -> Vector3:
	var r := _raw[i * 6 + 2]
	if Vector2(xs[i] - p.x, zs[i] - p.z).length_squared() > (r * 1.6 + rad) * (r * 1.6 + rad): return Vector3.ZERO
	var o := _frame(i); var k := _forme(i); var q: Vector3 = (o[0] as Basis) * (p - (o[2] as Vector3)) / r
	var d := _sdf(k, q) * r
	if d >= rad: return Vector3.ZERO
	var e := 0.06
	var g := Vector3(_sdf(k, q + Vector3(e, 0, 0)) - _sdf(k, q - Vector3(e, 0, 0)), _sdf(k, q + Vector3(0, e, 0)) - _sdf(k, q - Vector3(0, e, 0)), _sdf(k, q + Vector3(0, 0, e)) - _sdf(k, q - Vector3(0, 0, e)))
	if g.length_squared() < 1e-9: g = q
	return (o[1] as Basis) * g.normalized() * (rad - d)

func nearest(x: float, z: float, r: float) -> Dictionary:
	var best := -1
	var bd := r
	var brad := 0.0
	var bs := INF
	for i in range(floori((x - r - 8.0) / GCELL), floori((x + r + 8.0) / GCELL) + 1):
		for j in range(floori((z - r - 8.0) / GCELL), floori((z + r + 8.0) / GCELL) + 1):
			for id in _grid.get(Vector2i(i, j), PackedInt32Array()):
				var d := Vector2(xs[id] - x, zs[id] - z).length()
				if d - rs[id] < bs: bs = d - rs[id]; best = id; bd = d; brad = rs[id]
	return {"i": best, "d": bd, "rad": brad}

## distance au rocher le plus proche (négative : dedans) ; pour les essais
func _deep(p: Vector3) -> float:
	var out := 1.0
	for i in _near.get(Vector2i(floori(p.x / 8.0), floori(p.z / 8.0)), PackedInt32Array()):
		var o := _frame(i); var r := _raw[i * 6 + 2]
		out = minf(out, _sdf(_forme(i), (o[0] as Basis) * (p - (o[2] as Vector3)) / r) * r)
	return out
