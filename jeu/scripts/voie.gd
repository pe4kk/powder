## Le chemin des itinéraires (Forêt 1, Face est de l'Aiguille Rouge…) : un film translucide posé sur la neige, vert en forêt, orange en haute montagne.
## Bâti par morceaux de 30 m sur les mêmes mailles d'un mètre que le terrain affiché : il en suit chaque bosse sans flotter ni la traverser. Dessin : shaders/voie.gdshader.
class_name Voie
extends Node3D

const GENRES := ["Film", "Bords", "Vagues", "Non"]      # Réglages → « Chemin des itinéraires »
const DEPART := 1                       # choisi par l'utilisateur : deux bords, le milieu à peine éclairé
const PAS := 6.0                        # écart entre deux points d'un tracé (chrono.gd)
const BOUT := 5                         # segments par morceau
# par quoi la neige est multipliée à l'ombre, puis au soleil ; lumière ajoutée (rouge, vert, bleu) ; lumière entre les deux bords, à l'ombre
const VERT := [Vector3(0.40, 1.0, 0.44), Vector3(0.22, 1.0, 0.36), Vector3(0.02, 0.30, 0.02), Vector3(0.06, 0.20, 0.07)]
const ORANGE := [Vector3(1.0, 0.40, 0.04), Vector3(1.0, 0.28, 0.05), Vector3(0.66, 0.19, 0.0), Vector3(0.37, 0.25, 0.06)]
var hf: HeightField
var mask: Mask
var genre := DEPART
var _l: Array = []                      # {p, w : demi-largeur, m : matière, a, b, loin, pres : force affichée}
var _bouts: Array = []                  # {l, k, c : milieu, mi, tache}
var _cases := {}                        # carré de 128 m -> morceaux
var _pts := {}                          # carré de 32 m -> [ligne, point] : où deux itinéraires se touchent
var _mats: Array = []
var _pret := []                         # morceaux finis par l'autre cœur
var _verrou := Mutex.new()
var _vus := []
var _court := 1.0
var _t := 0.0
var _moi := Vector2.INF
var course := {}                        # chrono en cours sur un itinéraire (chrono.gd) : sa limite se voit quand on s'en approche
var _lim := {}                          # la limite affichée : {mi, at, force, tache}
const VU := 92.0                        # mètres de limite montrés autour du skieur

## la limite où le chrono s'arrête : une ligne rouge sur la neige, seulement quand on s'en approche (jamais de phrase : sa remarque du 2027-01-01)
func limite(r: Dictionary, p: Vector2, dt: float) -> void:
	course = r if not r.is_empty() and (r.line.has("free") or r.line.has("glade")) else {}
	var R := 0.0; var f := 0.0
	if not course.is_empty() and visible: R = Chrono.ecart_permis(course.line); f = smoothstep(R * 0.42, R * 0.68, course.bd)
	if _lim.is_empty():
		if f <= 0.0: return
		_lim = {"at": Vector2.INF, "force": 0.0, "nom": ""}
	_lim.force = move_toward(_lim.force, f, dt * 1.6)
	if _lim.has("pret"):
		WorkerThreadPool.wait_for_task_completion(_lim.tache); _lim.erase("tache"); var a: Array = _lim.pret; _lim.erase("pret")
		if _lim.has("mi"): _lim.mi.queue_free(); _lim.erase("mi")
		if not a.is_empty():
			var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a[0]); var mi := MeshInstance3D.new(); mi.mesh = m; mi.position = a[1]; mi.material_override = _matiere(); mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; mi.extra_cull_margin = 1.0; add_child(mi); _lim.mi = mi
	if _lim.force <= 0.0 and not _lim.has("tache"):
		if _lim.has("mi"): _lim.mi.queue_free()
		_lim = {}; return
	if _lim.has("mi"): _lim.mi.set_instance_shader_parameter("force", _lim.force); _dit(_lim.mi.material_override, "moi", Vector3(p.x, hf.height(p.x, p.y), p.y))
	if course.is_empty() or _lim.has("tache") or p.distance_to(_lim.at) < 14.0 and _lim.nom == course.line.name: return
	_lim.at = p; _lim.nom = course.line.name; var ici := _lim; var pts: PackedVector2Array = course.line.p; var k: int = course.k
	_lim.tache = WorkerThreadPool.add_task(func(): ici.pret = _contour(pts, k, R, p))
const ROUGE := [Vector3(1.0, 0.16, 0.14), Vector3(1.0, 0.20, 0.18), Vector3(0.62, 0.02, 0.03)]
const TRAIT := 9.0                      # plus large que les bords du chemin : on la croise de biais et vite
var _mat_lim: ShaderMaterial
func _matiere() -> ShaderMaterial:
	if _mat_lim == null:
		var s: ShaderMaterial = _mats[1].duplicate(); s.next_pass = s.next_pass.duplicate(); _mat_lim = s
		_dit(s, "genre", 1); _dit(s, "milieu", 0.0); _dit(s, "large", TRAIT); _dit(s, "loin", Vector2(VU * 0.5, VU)); _dit(s, "teinte", ROUGE[0]); _dit(s, "teinte_jour", ROUGE[1]); _dit(s, "lueur", ROUGE[2])
	return _mat_lim

## les mailles d'un mètre où l'écart à l'axe vaut R, autour de p (sur un autre cœur) ; d'abord par carrés de quatre mètres
func _contour(pts: PackedVector2Array, k: int, R: float, p: Vector2) -> Array:
	var a := maxi(0, k - 24); var b := mini(pts.size() - 1, k + 45); var i0 := Vector2i((p - Vector2(VU, VU)).floor()); var n := int(VU / 2.0)
	var V := PackedVector3Array(); var U := PackedVector2Array(); var C := PackedColorArray(); var I := PackedInt32Array(); var num := {}; var at := Vector3(p.x, hf.height(p.x, p.y), p.y).floor()
	for j in n:
		for i in n:
			var c := i0 + Vector2i(i, j) * 4
			if absf(absf(_sur(pts, a, b, Vector2(c) + Vector2(2, 2)).y) - R) > 7.0: continue
			for y in 4:
				for x in 4:
					var q := []; var bon := false
					for o in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1)]:
						var g: Vector2i = c + Vector2i(x, y) + o
						if not num.has(g):
							var z := Vector2(g); var e := absf(_sur(pts, a, b, z).y) - R; num[g] = V.size(); V.append(Vector3(z.x, hf.height(z.x, z.y), z.y) - at); U.append(Vector2(0.84 + e / TRAIT, 0.0)); C.append(Color(1.0 - smoothstep(0.02, 0.18, mask.piste(z.x, z.y)), 0, 0))
						q.append(num[g]); bon = bon or absf(U[num[g]].x - 0.84) < 0.45
					if bon: I.append_array(PackedInt32Array([q[0], q[1], q[2], q[1], q[3], q[2]]))
	if I.is_empty(): return []
	var arr := []; arr.resize(Mesh.ARRAY_MAX); arr[Mesh.ARRAY_VERTEX] = V; arr[Mesh.ARRAY_TEX_UV] = U; arr[Mesh.ARRAY_COLOR] = C; arr[Mesh.ARRAY_INDEX] = I
	return [arr, at]

func _init(h: HeightField, m: Mask, lignes: Array, soleil: Texture2D) -> void:
	hf = h; mask = m
	for c in [[VERT, 3.6], [ORANGE, 5.6], [VERT, 5.6]]:
		var s := ShaderMaterial.new(); s.shader = load("res://shaders/voie.gdshader"); s.next_pass = ShaderMaterial.new(); s.next_pass.shader = load("res://shaders/voie_lueur.gdshader"); _mats.append(s)
		for e: ShaderMaterial in [s, s.next_pass]: e.set_shader_parameter("teinte", c[0][0]); e.set_shader_parameter("teinte_jour", c[0][1]); e.set_shader_parameter("lueur", c[0][2]); e.set_shader_parameter("eclat", c[0][3]); e.set_shader_parameter("large", c[1]); e.set_shader_parameter("sun_core", soleil); e.render_priority = -2 if e == s else -1      # la teinte toujours avant la lueur, les deux avant les traces
	for l in lignes:
		if not l.has("glade") and not l.has("free"): continue
		var i := _l.size(); var g: bool = l.has("glade"); _l.append({"p": l.p, "w": 3.6 if g else 5.6, "m": 0 if g else 2 if bois(l.name) else 1, "a": l.s0, "b": l.s1, "force": 0.0, "nom": l.name})
		for k in l.p.size(): var q := Vector2i((l.p[k] / 32.0).floor()); _pts.get_or_add(q, []).append([i, k])
		for k in range(l.s0, l.s1, BOUT):
			var c: Vector2 = l.p[mini(k + 2, l.s1)]; _bouts.append({"l": i, "k": k, "c": c}); _cases.get_or_add(Vector2i((c / 128.0).floor()), []).append(_bouts.size() - 1)

static func bois(nom: String) -> bool: return nom.begins_with("Forêt") or nom.begins_with("Bois")

## g : quel dessin (GENRES) ; q : niveau de détail de la neige
func regle(g: int, q: int) -> void:
	genre = clampi(g, 0, GENRES.size() - 1); visible = genre < 3; _court = [0.6, 0.8, 1.0, 1.0][q]
	for i in 3: _dit(_mats[i], "genre", genre); _dit(_mats[i], "loin", (Vector2(80, 160) if i == 0 else Vector2(150, 300)) * _court)
static func _dit(m: ShaderMaterial, nom: String, v: Variant) -> void: m.set_shader_parameter(nom, v); m.next_pass.set_shader_parameter(nom, v)

func update(dt: float, p: Vector3) -> void:
	if not visible: return
	var at := Vector2(p.x, p.z); if at.distance_squared_to(_moi) > 0.01: _moi = at; for m in _mats: _dit(m, "moi", p)
	_t += dt; if _t < 0.1: return      # dix fois par seconde suffisent pour savoir ce qui est à portée
	dt = _t; _t = 0.0
	# à quelle distance de chaque tracé ? il s'allume quand on s'en approche, et s'éteint quand on le quitte
	var d := {}; var c0 := Vector2i((at / 32.0).floor())
	for j in range(-3, 4):
		for i in range(-3, 4):
			for e in _pts.get(c0 + Vector2i(i, j), []): d[e[0]] = minf(d.get(e[0], INF), at.distance_squared_to(_l[e[0]].p[e[1]]))
	for i in _l.size():
		var l: Dictionary = _l[i]; if l.force == 0.0 and not d.has(i): continue
		l.force = move_toward(l.force, 1.0 if not course.is_empty() and course.line.name == l.nom else 1.0 - smoothstep(45.0, 85.0, sqrt(d.get(i, INF))), dt * 1.2)      # chrono en cours : le chemin reste visible jusqu'à la limite
	var vus := []; c0 = Vector2i((at / 128.0).floor())
	for j in range(-3, 4):
		for i in range(-3, 4):
			for k in _cases.get(c0 + Vector2i(i, j), []):
				var b: Dictionary = _bouts[k]; var l: Dictionary = _l[b.l]
				if l.force > 0.0 and at.distance_to(b.c) < ((160.0 if l.m == 0 else 300.0) * _court) + 20.0: vus.append(k)
	for k in _vus:
		if not vus.has(k) and _bouts[k].has("mi"): _bouts[k].mi.queue_free(); _bouts[k].erase("mi")
	_vus = vus; _verrou.lock(); var pret := _pret; _pret = []; _verrou.unlock()
	for e in pret: _pose(e[0], e[1])
	for k in vus:
		var b: Dictionary = _bouts[k]
		if b.has("mi"): b.mi.set_instance_shader_parameter("force", _l[b.l].force)
		elif not b.has("tache"): b.tache = WorkerThreadPool.add_task(func(): var a := _taille(k); _verrou.lock(); _pret.append([k, a]); _verrou.unlock())

## tout ce qui est à portée, tout de suite (captures, essais)
func finir(p: Vector3) -> void:
	for l in _l: l.force = 0.0
	update(10.0, p); _attend(); update(10.0, p)
func _attend() -> void:
	if _lim.has("tache"): WorkerThreadPool.wait_for_task_completion(_lim.tache); _lim = {}
	for b in _bouts: if b.has("tache"): WorkerThreadPool.wait_for_task_completion(b.tache); b.erase("tache")
func _exit_tree() -> void: _attend()

func _pose(k: int, a: Array) -> void:
	var b: Dictionary = _bouts[k]
	if b.has("tache"): WorkerThreadPool.wait_for_task_completion(b.tache); b.erase("tache")
	if a.is_empty() or b.has("mi") or not _vus.has(k): return
	var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a[0]); var mi := MeshInstance3D.new(); mi.mesh = m; mi.position = a[1]; mi.material_override = _mats[_l[b.l].m]; mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; mi.extra_cull_margin = 1.0
	mi.set_instance_shader_parameter("force", _l[b.l].force); add_child(mi); b.mi = mi

## le plus près d'un point sur les segments a..b d'un tracé : [mètres depuis le début, écart signé]
static func _sur(p: PackedVector2Array, a: int, b: int, q: Vector2) -> Vector2:
	var o := Vector2(0, 1e6)
	for i in range(maxi(0, a), mini(p.size() - 1, b)):
		var e := p[i + 1] - p[i]; var u := clampf((q - p[i]).dot(e) / e.length_squared(), 0.0, 1.0); var n := q - p[i] - e * u; var d := n.length()
		if d < absf(o.y): o = Vector2((i + u) * PAS, d * (1.0 if e.cross(n) > 0.0 else -1.0))
	return o

## les mailles d'un mètre couvertes par le morceau k (calculé sur un autre cœur : ne lit que des données qui ne bougent pas)
func _taille(k: int) -> Array:
	var b: Dictionary = _bouts[k]; var l: Dictionary = _l[b.l]; var p: PackedVector2Array = l.p; var w: float = l.w; var k0: int = b.k; var k1 := mini(k0 + BOUT, l.b); var r := Rect2(p[k0], Vector2.ZERO)
	for i in range(maxi(0, k0 - 1), mini(p.size(), k1 + 2)): r = r.expand(p[i])
	r = r.grow(w + 1.0); var i0 := Vector2i(r.position.floor()); var n := Vector2i(r.end.ceil()) - i0 + Vector2i.ONE
	var pres := {}      # itinéraires déjà peints ici : là où ils se recouvrent, un seul film
	for j in range(floori(r.position.y / 32.0), floori(r.end.y / 32.0) + 1):
		for i in range(floori(r.position.x / 32.0), floori(r.end.x / 32.0) + 1):
			for e in _pts.get(Vector2i(i, j), []): if e[0] < b.l: var q: Vector2i = pres.get(e[0], Vector2i(e[1], e[1])); pres[e[0]] = Vector2i(mini(q.x, e[1]), maxi(q.y, e[1]))
	var s := PackedVector2Array(); s.resize(n.x * n.y)
	for j in n.y: for i in n.x: s[j * n.x + i] = _sur(p, k0 - 2, k1 + 2, Vector2(i0 + Vector2i(i, j)))
	var V := PackedVector3Array(); var U := PackedVector2Array(); var C := PackedColorArray(); var I := PackedInt32Array(); var num := {}; var at := Vector3(p[k0].x, hf.height(p[k0].x, p[k0].y), p[k0].y); at = at.floor()
	for j in n.y - 1:
		for i in n.x - 1:
			var o := j * n.x + i; var q := [o, o + 1, o + n.x, o + n.x + 1]; var m := 0.0; var x := INF
			for v in q: m += s[v].x * 0.25; x = minf(x, absf(s[v].y))
			if m < k0 * PAS or m >= k1 * PAS or x > w: continue
			for v in q:
				if num.has(v): continue
				num[v] = V.size(); var g := Vector2(i0 + Vector2i(v % n.x, v / n.x)); V.append(Vector3(g.x, hf.height(g.x, g.y), g.y) - at); U.append(Vector2(s[v].y / w, s[v].x - l.a * PAS))
				var a: float = smoothstep(0.0, 2.5, s[v].x - l.a * PAS) * smoothstep(0.0, 14.0, l.b * PAS - s[v].x); var pi := 0.0
				for z in [Vector2.ZERO, Vector2(3, 0), Vector2(-3, 0), Vector2(0, 3), Vector2(0, -3)]: pi = maxf(pi, mask.piste(g.x + z.x, g.y + z.y))
				a *= 1.0 - smoothstep(0.02, 0.18, pi)
				for e in pres: var t := 1.0 - smoothstep(0.5, 1.0, absf(_sur(_l[e].p, pres[e].x - 1, pres[e].y + 1, g).y) / _l[e].w); a *= 1.0 - t
				C.append(Color(a, 0, 0))
			I.append_array(PackedInt32Array([num[q[0]], num[q[1]], num[q[2]], num[q[1]], num[q[3]], num[q[2]]]))      # même diagonale que terrain.gd
	if I.is_empty(): return []
	var arr := []; arr.resize(Mesh.ARRAY_MAX); arr[Mesh.ARRAY_VERTEX] = V; arr[Mesh.ARRAY_TEX_UV] = U; arr[Mesh.ARRAY_COLOR] = C; arr[Mesh.ARRAY_INDEX] = I
	return [arr, at]
