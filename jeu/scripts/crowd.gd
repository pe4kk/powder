## Autres skieurs : descendent les vraies pistes autour du joueur en enchaînant des virages. Au bout d'une piste ils prennent la suivante, ou vont jusqu'à la file d'une remontée ou au pied des
## maisons (data/gens.json, tools/place_gens.gd) ; parfois ils soufflent au bord. Arrêtés, ils passent à passants.gd. Personne n'apparaît ni ne disparaît sous les yeux du joueur (vu) ; sinon, en fondu.
## Un sur cinq est un snowboardeur (SURF, data/surf.bin) : même place dans la foule, autre corps, virages plus ronds et plus larges, une seule trace, et il s'assoit dans la neige pour souffler.
class_name Crowd
extends Node3D

const COUNT := 24
# skieurs en même temps autour du joueur, au plus, par couleur de piste : du monde sur les vertes et bleues, peu sur les rouges, presque personne sur les noires
const MOST := {"novice": 24, "easy": 24, "intermediate": 8, "advanced": 2, "expert": 2, "freeride": 2}
const SURF := {2: 1, 7: 2, 11: 1, 15: 1, 22: 2}      # numéro du skieur -> 1 regular (pied gauche devant), 2 goofy
var nuit := false            # la nuit, presque personne : NUIT skieurs autour de nous, et un tiers des gens à pied (demandé le 2026-12-28)
const NUIT := 4
var few := 1.0              # part de ce monde-là (qualité)
var hf: HeightField
var paths: Array[Path] = []
var who: Array[One] = []
## une piste : axe, distances cumulées, et largeur libre tous les 4 m (INF : pas encore calculée)
class Path:
	var pts: PackedVector2Array
	var cum: PackedFloat32Array
	var len: float
	var box: Rect2
	var name: String
	var kind: String
	var lim: PackedVector2Array
	var narrow: PackedVector2Array
	var suite := []                  # [piste, distance] : ce qu'il y a au bout
	var but := "repos"               # sinon : file, pied (il déchausse), repos (il souffle au bord)
	var id = null
	var bout := false                # petit chemin après une piste : on n'y place personne
## un skieur
class One:
	var i := 0
	var surf := 0                    # snowboardeur : 1 regular, 2 goofy
	var cle := 0                     # change à chaque nouvelle personne
	var f := 1.0                     # part visible, et ce qu'elle doit devenir
	var but := 1.0
	var arret = null                 # passants.gd : il souffle au bord, sous une autre forme
	var halte := 40.0                # secondes avant d'avoir envie de souffler
	var frein := 0.0                 # 0 il skie .. 1 arrêté au bord
	var cote := 1.0
	var bord := 8.5                  # où il s'arrête : mètres du milieu
	var n: MeshInstance3D
	var size := 1.0
	var lean := 0.0
	var path := -1
	var fresh := false               # vient d'être placé : invisible tant que sa trace n'est pas prête
	var s := 0.0
	var v := 0.0
	var amp := 0.0
	var wl := 1.0
	var off := 0.0
	var pos := Vector3.ZERO
	var vel := Vector3.ZERO
	var fall := 0.0
	var yaw := 0.0
	var ft := 0.0
	var fv := Vector3.ZERO
	var calm := 0.0
	var side := 1.0
	var spin := 0.0
	var lean0 := 0.0
	var cool := 0.0
	var wait := 0.0
	var slow := 1.0
	var sway := 0.0
	var shift := Vector2.ZERO
	var acc := 0.0
	var glide := Vector3.ZERO
var quiet := false              # pendant le slalom : personne sur Cachette
var passants: Passants
var regard := []                # [œil, direction] : essais sans caméra
var _coupe := true              # le joueur vient de changer d'endroit : tout le monde se place d'un coup
var _cles := 0
var _pres := PackedInt32Array()  # pistes à moins de 450 m
var _mine := []                 # [tronçon, distance] du joueur
var _mine_t := 0.0
var _me := Vector3.ZERO
var _turn := 0
var _yeux := 0                     # regards encore permis dans cette image (vu)
var _shut := PackedByteArray()     # coupe en cours : places prises, tous les 50 cm de -12 à 12 m
var _budget := 0                   # coupes encore permises dans cette image
var station_: Station
var pistes: Mask
var _rng := RandomNumberGenerator.new()

func _init(features: Dictionary, h: HeightField, mask: Mask, station: Station) -> void:
	hf = h; _rng.seed = 5; station_ = station; pistes = mask
	for p in features["pistes"]:
		if p.get("area", false) or p["diff"] == "park": continue
		var pts := PackedVector2Array()
		for q in p["pts"]:
			if hf.inside(q[0], q[1], 80.0): pts.append(Vector2(q[0], q[1]))
		if pts.size() < 2: continue
		if hf.height(pts[0].x, pts[0].y) < hf.height(pts[-1].x, pts[-1].y): pts.reverse()
		var cum := PackedFloat32Array([0.0])
		for i in range(1, pts.size()): cum.append(cum[i - 1] + pts[i].distance_to(pts[i - 1]))
		var box := Rect2(pts[0], Vector2.ZERO)
		for q in pts: box = box.expand(q)
		if cum[-1] > 200.0:
			var t := Path.new(); t.box = box.grow(36.0); t.pts = pts; t.cum = cum; t.len = cum[-1]; t.name = String(p["name"]); t.kind = _kind(p["diff"]); paths.append(t)
			t.lim.resize(int(t.len / 4.0) + 3); t.lim.fill(Vector2.INF); t.narrow = t.lim.duplicate()
	_suites()
	for i in COUNT:
		var w := One.new(); w.i = i; w.surf = SURF.get(i, 0); w.cle = nouveau(); w.halte = _rng.randf_range(10.0, 90.0); w.size = 0.70 if i % 8 == 4 else 0.94 + 0.03 * (i * 7 % 5); w.n = figure(i, NEAR, MID, 900.0, [], w.surf); add_child(w.n); who.append(w)
	passants = Passants.new(self); add_child(passants)

func nouveau() -> int: _cles += 1; return _cles

## ce qu'il y a au bout de chaque piste ; les raccords un peu longs deviennent de petits chemins
func _suites() -> void:
	var l: Array = Passants.donnees().pistes; var n := paths.size()
	if l.size() != n: push_warning("data/gens.json ne correspond plus aux pistes : relancer tools/place_gens.gd"); return
	for i in n:
		var p := paths[i]; var e: Dictionary = l[i]; if e.nom != p.name or Vector2(e.bout[0], e.bout[1]).distance_to(p.pts[-1]) > 1.0: continue
		if e.pts.size() >= 4:
			var q := Path.new(); q.bout = true; q.name = p.name; q.kind = p.kind
			for k in range(0, e.pts.size(), 2): q.pts.append(Vector2(e.pts[k], e.pts[k + 1]))
			q.cum = Passants._cumul(q.pts, false); q.len = q.cum[-1]; q.lim.resize(int(q.len / 4.0) + 3); q.lim.fill(Vector2.INF); q.narrow = q.lim.duplicate(); paths.append(q); p.suite = [paths.size() - 1, 0.0]
			if e.but == "piste": q.suite = [int(e.vers[0]), float(e.vers[1])]
			else: q.but = e.but; q.id = e.id
		elif e.but == "piste": p.suite = [int(e.vers[0]), float(e.vers[1])]

const NEAR := 16.0          # maillage fin, puis moyen, puis silhouette
const MID := 60.0
# tenues choisies pour aller ensemble (veste, pantalon, liseré, casque) ; le rouge vif est réservé au joueur
const DRESS := ["c4531a 23262d e9e4d8 e9e4d8", "1f4a86 c9a24b e8b63a 1b1d22", "e0a11f 2c3a52 24272e e9e4d8", "17786b 1d2026 e98a3a 17786b", "7a2f63 d9d4c8 e8a9c0 2a2230", "2d7ea3 262a33 f0ede4 e0a11f",
	"e6dfcd 3b5a45 c4531a 3b5a45", "49505a 14161a 7fd0c8 7fd0c8", "8fb23c 2b3138 1d2026 e9e4d8", "24304f 7d2e2a dfb34a dfb34a", "d8765a 4a4f5a f3e9da 24304f"]
static var _corps := [[], [], []]      # skieur, snowboardeur regular, goofy : trois maillages chacun
static func corps_de(surf: int) -> Array:
	if _corps[surf].is_empty(): _corps[surf] = load_models([], surf)
	return _corps[surf]
## un snowboardeur sur cinq, un tiers en goofy : pour les gens de passants.gd, tiré de leur numéro
static func surfeur(n: int) -> int: var h := absi(hash(n * 7919 + 13)); return 0 if h % 5 != 0 else (2 if h / 5 % 3 == 0 else 1)
## un skieur habillé : maillage fin de près, moyen, puis silhouette au loin (enfants du premier)
static func figure(i: int, near := NEAR, mid := MID, far := 900.0, corps: Array = [], surf := 0) -> MeshInstance3D:
	if corps.is_empty(): corps = corps_de(surf)
	var col := Array(String(DRESS[(i * 5 + i / 11) % DRESS.size()]).split(" ")).map(func(h): return Color(h)); col[0].a = 1.0 if i % 4 == 1 or i % 7 == 3 else 0.0; col[1].a = 1.0 if i % 5 == 2 or i % 3 == 1 else 0.0
	if surf > 0 and i % 2 == 1: col[3].a = 0.0      # bonnet
	var out: MeshInstance3D = null
	for k in 3:
		var mi := MeshInstance3D.new(); mi.mesh = corps[k]
		for j in 4: mi.set_instance_shader_parameter(["jacket", "pants", "trim", "helmet"][j], col[j])
		mi.visibility_range_begin = [0.0, near, mid][k]; mi.visibility_range_end = [near, mid, far][k]
		if k == 0: out = mi
		else: out.add_child(mi)
	return out

## penche un skieur, à tous ses niveaux de détail : -1 à gauche, 1 à droite
static func bend(n: MeshInstance3D, k: float) -> void:
	n.set_instance_shader_parameter("lean", k)
	for c in n.get_children(): (c as MeshInstance3D).set_instance_shader_parameter("lean", k)

static func model() -> Mesh: return corps_de(0)[1]

## la même matière, à trame : seulement le temps d'apparaître ou de s'effacer
static var _fondus := [[], [], []]
static func fondus(surf := 0) -> Array:
	if _fondus[surf].is_empty(): _fondus[surf] = corps_de(surf).map(func(m): var d: ShaderMaterial = m.surface_get_material(0).duplicate(); d.shader = load("res://shaders/foule_fondu.gdshader"); return d)
	return _fondus[surf]
func _voile(w: One) -> void:
	var l: Array = [w.n] + w.n.get_children()
	for k in 3: var mi := l[k] as MeshInstance3D; mi.material_override = fondus(w.surf)[k] if w.f < 1.0 else null; if w.f < 1.0: mi.set_instance_shader_parameter("fondu", w.f)

## surf : 0 skieur, 1 snowboardeur, 2 le même dans un miroir (goofy). os : pour passants.gd, les os et les poids de chaque sommet à la place des poses penchées
static func load_models(os: Array = [], surf := 0) -> Array:
	var f := FileAccess.open("res://data/surf.bin" if surf > 0 else "res://data/foule.bin", FileAccess.READ); var out := []
	for q in f.get_32():
		var sm := ShaderMaterial.new(); sm.shader = load("res://shaders/foule.gdshader" if os.is_empty() else "res://shaders/passants.gdshader"); sm.set_shader_parameter("tissu", q < 2); if surf == 2: sm.set_shader_parameter("miroir", -1.0)
		for nm in ["veste", "pantalon"]:
			for k in ["relief", "matiere"]: sm.set_shader_parameter(k + "_" + nm, load("res://models/tenue_%s_%s.png" % [nm, k]))
		var n := f.get_32(); var m := f.get_32(); var a := []; a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = f.get_buffer(n * 12).to_vector3_array(); a[Mesh.ARRAY_NORMAL] = f.get_buffer(n * 12).to_vector3_array()
		for c in 3: a[[Mesh.ARRAY_CUSTOM0, Mesh.ARRAY_CUSTOM1, Mesh.ARRAY_CUSTOM2][c]] = f.get_buffer(n * 8)
		a[Mesh.ARRAY_TEX_UV] = f.get_buffer(n * 8).to_vector2_array(); a[Mesh.ARRAY_CUSTOM3] = f.get_buffer(n * 4); var ix := f.get_buffer(m * 4).to_int32_array(); if surf == 2: ix.reverse()
		a[Mesh.ARRAY_INDEX] = ix
		var h := Mesh.ARRAY_CUSTOM_RGBA_HALF; var am := ArrayMesh.new()
		if not os.is_empty(): a[Mesh.ARRAY_CUSTOM0] = os[q][0]; a[Mesh.ARRAY_CUSTOM1] = os[q][1]; a[Mesh.ARRAY_CUSTOM2] = null; h = Mesh.ARRAY_CUSTOM_RGBA8_UNORM
		am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, (h << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT) | (h << Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT) | ((h << Mesh.ARRAY_FORMAT_CUSTOM2_SHIFT) if os.is_empty() else 0) | (Mesh.ARRAY_CUSTOM_RGBA8_UNORM << Mesh.ARRAY_FORMAT_CUSTOM3_SHIFT))
		am.surface_set_material(0, sm); am.custom_aabb = AABB(Vector3(-1.2, -0.4, -1.1), Vector3(2.4, 2.5, 2.4)) if os.is_empty() else AABB(Vector3(-1.3, -0.4, -1.4), Vector3(2.6, 2.6, 2.8)); out.append(am)
	return out

## largeur libre à gauche et à droite de l'axe, tous les 4 m : les autres skieurs contournent sapins, rochers, murs et pylônes
var forest: Forest
var solids: Solids
func _free(path: Path, s: float) -> Vector2:
	var k := int(s / 4.0); var out := path.lim[k]
	if out.x != INF: return out
	var a := _at(path, k * 4.0); var c: Vector2 = a[0]; var f: Vector2 = a[1]; var side := Vector2(-f.y, f.x); out = Vector2.ZERO
	_shut.resize(49); _shut.fill(0)
	if forest != null:                         # chaque sapin et chaque pylône ferme d'un coup son morceau de la coupe
		for id in forest.around(c, 14.5): _close(Vector2(forest.xs[id] - c.x, forest.zs[id] - c.y), f, forest.rs[id] + 0.7)
		var g := Vector2i(floori(c.x / 16.0), floori(c.y / 16.0))
		for i in range(-2, 3):
			for j in range(-2, 3):
				for q: Vector2 in station_.pylons.get(g + Vector2i(i, j), []): _close(q - c, f, (0.78 if station_.pads.has(q) else 0.48) + 0.8)
	for sg in 2:
		var d := 0.0; var dir := -1.0 if sg == 0 else 1.0
		while d < 12.0 and _clear(c, side, dir * (d + 0.5)): d += 0.5
		out[sg] = maxf(0.0, d - 0.6) * dir
	if out == Vector2.ZERO:                    # l'axe lui-même est encombré : on passe du côté libre le plus proche
		for n in range(1, 24):
			var d := n * 0.5
			if _clear(c, side, d): out = Vector2(d + 0.4, d + 0.9); break
			if _clear(c, side, -d): out = Vector2(-d - 0.9, -d - 0.4); break
	path.lim[k] = out
	return out

## rond de rayon r posé en o (vu du milieu de la coupe) : les places qu'il couvre sont prises
func _close(o: Vector2, f: Vector2, r: float) -> void:
	var al := o.dot(f)
	if absf(al) >= r: return
	var la := f.cross(o); var hw := sqrt(r * r - al * al)
	for n in range(maxi(-24, floori((la - hw) * 2.0) + 1), mini(24, ceili((la + hw) * 2.0) - 1) + 1): _shut[n + 24] = 1

## passage commun aux points voisins
func _tight(p: Path, i: int) -> Vector2:
	var l := p.narrow[i]
	if l.x != INF: return l
	l = _free(p, clampf(i * 4.0, 0.0, p.len))
	for n in [-1, 1, 2]:
		var f := _free(p, clampf((i + n) * 4.0, 0.0, p.len))
		if f.x <= l.y and f.y >= l.x: l = Vector2(maxf(l.x, f.x), minf(l.y, f.y))
	p.narrow[i] = l
	return l

func _clear(c: Vector2, side: Vector2, d: float) -> bool:
	if forest == null: return true
	if _shut[roundi(d * 2.0) + 24] == 1: return false
	var q := c + side * d
	if not solids.near(q.x, q.y) and not solids.boxes.has(Solids._k(q.x, q.y)): return true      # ni roche, ni mur, ni cabane dans ce carré
	var y := hf.height(q.x, q.y)
	return solids.rocks.probe(Vector3(q.x, y + 0.7, q.y), 0.7) == Vector3.ZERO and solids.wall(q, 0.8, y + 0.2, y + 1.7).is_empty()

## les coupes dont un nouveau venu a besoin : quelques-unes par image, il apparaît quand elles sont là
func _prepared(w: One, all: bool) -> bool:
	var p := paths[w.path]; var k := int(w.s / 4.0)
	for j in range(maxi(0, k - 1), mini(int(p.len / 4.0), k + 4) + 1):
		if p.lim[j].x != INF: continue
		if _budget <= 0 and not all: return false
		_budget -= 1; _free(p, j * 4.0)
	return true

func _pt(path: Path, s: float) -> Vector2:
	var i := clampi(path.cum.bsearch(s) - 1, 0, path.pts.size() - 2)
	return path.pts[i].lerp(path.pts[i + 1], clampf((s - path.cum[i]) / maxf(0.01, path.cum[i + 1] - path.cum[i]), 0.0, 1.0))

func _at(path: Path, s: float) -> Array:
	var i := clampi(path.cum.bsearch(s) - 1, 0, path.pts.size() - 2)
	var a: Vector2 = path.pts[i]; var b: Vector2 = path.pts[i + 1]
	return [a.lerp(b, clampf((s - path.cum[i]) / maxf(0.01, path.cum[i + 1] - path.cum[i]), 0.0, 1.0)), (b - a).normalized()]

static func _kind(d: String) -> String: return {"novice": "easy", "expert": "advanced", "freeride": "advanced"}.get(d, d)

func _room(k: int) -> bool:
	var n := 0; var kind: String = paths[k].kind
	for w in who:
		if w.path >= 0 and paths[w.path].kind == kind: n += 1
	return n < maxi(1, int(MOST.get(kind, 2) * few))

## le joueur peut-il voir quelqu'un debout ici ? Dans l'image (un peu plus large), sans relief devant ; dans le doute, oui
func vu(p: Vector3, loin := 0.0) -> bool:
	var o: Vector3; var f: Vector3; var ty := 0.70; var tx := 1.245
	if regard.size() == 2: o = regard[0]; f = regard[1]
	else:
		var c := get_viewport().get_camera_3d() if is_inside_tree() else null
		if c == null: return false
		var t := c.global_transform; o = t.origin; f = -t.basis.z; ty = tan(deg_to_rad(c.fov) * 0.5); var v := get_viewport().get_visible_rect().size; tx = ty * maxf(1.2, v.x / maxf(1.0, v.y))
	var d := p + Vector3(0, 1.1, 0) - o; var z := d.dot(f); var l := d.length()
	if l > (loin if loin > 0.0 else 900.0 * passants._ech()): return false
	if l < 6.0: return true
	var r := f.cross(Vector3.UP).normalized(); var u := r.cross(f)
	if z < 0.0 or absf(d.dot(r)) > z * tx * 1.06 + 2.0 or absf(d.dot(u)) > z * ty * 1.06 + 2.0: return false
	var q := p + Vector3(0, 1.8, 0); var n := clampi(int(l / 8.0), 3, 36)
	for i in range(1, n): var a := o.lerp(q, float(i) / n); if hf.height(a.x, a.z) > a.y + 0.8: return false
	return true

func _parti(w: One) -> void: w.path = -1; w.fresh = false; w.wait = _rng.randf_range(0.6, 1.4); w.n.visible = false; w.vel = Vector3.ZERO; w.frein = 0.0; w.f = 1.0; w.but = 1.0; w.fall = 0.0

func _respawn(w: One, me: Vector3) -> void:
	_parti(w); var idx := w.i; var q0 := Vector2(me.x, me.z)
	if few < 1.0 or nuit:                                    # qualités légères et nuit : pas plus de monde en route qu'il n'en faut
		var n := 0
		for o in who: if o.path >= 0: n += 1
		if n >= (mini(NUIT, int(who.size() * few) + 3) if nuit else int(who.size() * few) + 3): return
	var bon := func(k: int, s: float) -> bool:      # ni trop près, ni sous ses yeux (très loin, un fondu suffit)
		var q := _pt(paths[k], s); var d := q.distance_to(q0)
		if d > 450.0 or d < (25.0 if _coupe else 60.0) or (quiet and paths[k].name == "Cachette"): return false
		if _coupe or d > 320.0: return true
		_yeux -= 1; return _yeux >= 0 and not vu(Vector3(q.x, hf.height(q.x, q.y), q.y))
	if idx % 3 != 0 and _rng.randf() < 0.8:      # petits groupes : deux amis suivent le premier
		var l := who[idx - idx % 3]
		if l.path >= 0 and l.arret == null and not paths[l.path].bout and _room(l.path):
			var gs: float = l.s + _rng.randf_range(5.0, 11.0) * (1.0 if idx % 3 == 1 else -1.0)
			if gs > 5.0 and gs < paths[l.path].len - 40.0 and bon.call(l.path, gs):
				w.path = l.path; w.s = gs; w.v = l.v; w.amp = l.amp * _rond(w).x / _rond(l).x; w.wl = l.wl * _rond(w).y / _rond(l).y; w.off = l.off + _rng.randf_range(-3.0, 3.0); w.halte = l.halte; _put(w); return
	for tries in 6:
		var k := _pres[_rng.randi() % _pres.size()] if not _pres.is_empty() else _rng.randi() % paths.size(); var s: float = _rng.randf() * (paths[k].len - 60.0)
		if tries < 3 and not _mine.is_empty() and not paths[_mine[0]].bout and _rng.randf() < 0.6:                  # sur la même piste, plus bas (on les rattrape) ou plus haut
			k = _mine[0]; s = _mine[1] + (_rng.randf_range(28.0 if _coupe else 70.0, 260.0) if _rng.randf() < 0.75 else -_rng.randf_range(60.0, 160.0))
			if s < 5.0 or s > paths[k].len - 40.0: continue
		if paths[k].bout or not _room(k) or not _coupe and _plein(k) or not bon.call(k, s): continue
		w.path = k; w.s = s; w.v = _rng.randf_range(6.5, 13.5); w.amp = _rng.randf_range(2.0, 6.0) * _rond(w).x; w.wl = _rng.randf_range(26.0, 46.0) * _rond(w).y; w.off = _rng.randf_range(-4.0, 4.0); w.halte = _rng.randf_range(12.0, 110.0)
		_put(w); return
	w.wait = _rng.randf_range(0.3, 0.6) if pas < 0.05 else _rng.randf_range(0.8, 1.6)      # aucune place cachée : il réessaiera

## virages d'un snowboardeur : plus larges, et surtout plus longs
static func _rond(w: One) -> Vector2: return Vector2(1.25, 1.4) if w.surf > 0 else Vector2.ONE

## déjà du monde au bout de cette piste : inutile d'y envoyer quelqu'un de plus
func _plein(k: int) -> bool:
	for i in 6: if not paths[k].suite.is_empty(): k = paths[k].suite[0]
	return passants.nombre(paths[k].pts[-1], 14.0) > 5

func _put(w: One) -> void:
	var q := _pt(paths[w.path], w.s); w.pos = Vector3(q.x, hf.height(q.x, q.y), q.y); w.fresh = true; w.n.visible = false; w.slow = 1.0; w.shift = Vector2.ZERO; w.cle = nouveau()

## tronçon de piste où se trouve le joueur (recalculé deux fois par seconde)
func _locate(me: Vector3) -> void:
	_mine = []; var bd := 35.0; var q := Vector2(me.x, me.z); _pres.clear()
	for k in paths.size():
		if paths[k].bout: continue
		if paths[k].box.grow(400.0).has_point(q): _pres.append(k)
		if not paths[k].box.has_point(q): continue
		var pts: PackedVector2Array = paths[k].pts
		for i in pts.size() - 1:
			var c := Geometry2D.get_closest_point_to_segment(q, pts[i], pts[i + 1])
			var d := c.distance_to(q)
			if d < bd: bd = d; _mine = [k, paths[k].cum[i] + c.distance_to(pts[i])]

var pas := 0.0334              # au-delà de 45 m, secondes entre deux calculs complets d'un skieur (qualité)
var _elan := Vector3.ZERO      # vitesse du joueur
func update(dt: float, me: Vector3) -> void:
	if dt > 0.0: _elan = (me - _me) / dt if me.distance_squared_to(_me) < 9.0 else Vector3.ZERO
	_coupe = _me == Vector3.ZERO or me.distance_squared_to(_me) > 2500.0 or dt == 0.0
	_me = me
	_mine_t -= dt
	if _mine_t <= 0.0 or _coupe: _mine_t = 0.5; _locate(me)
	# à plus de 45 m : calcul complet 30 fois par seconde (15 en Très légère) (chacun son tour), glissade entre deux ; l'écart est rattrapé en glissant, jamais d'un coup
	_turn += 1; _budget = 5; _yeux = 1 if pas > 0.05 else 3; var every := clampi(int(pas / dt + 0.1), 1, 16) if dt > 0.0 else 1
	for i in who.size():
		var w := who[i]; w.wait -= dt; w.acc += dt
		if w.path < 0 and w.wait > 0.0 and not _coupe and w.f == w.but: w.acc = 0.0; continue
		var off := w.path >= 0 and w.fall <= 0.0 and not w.fresh and every > 1 and w.pos.distance_squared_to(me) > 2025.0
		var e := every * 2 if off and w.pos.distance_squared_to(me) > 22500.0 else every      # à plus de 150 m, deux fois moins souvent
		if off and (_turn + i) % e != 0: w.n.position += w.glide * dt; continue
		var full := w.acc; var was := w.pos; var at := w.n.position + w.glide * dt; w.acc = 0.0
		_one(w, full, me)
		if off and full > 0.0 and w.path >= 0 and not w.fresh and w.pos.distance_squared_to(was) < 4.0 and w.n.position.distance_squared_to(at) < 1.0:
			w.glide = (w.n.position + w.pos - was - at) / full; w.n.position = at
		else: w.glide = Vector3.ZERO
	if nuit: _rentrent(dt)
	passants.few = few * (0.35 if nuit else 1.0); passants.update(dt, me, _coupe); _jette(me)

## la nuit vient de tomber : ceux qui sont en trop rentrent, un par un, quand personne ne les regarde
var _rentre := 0.0
func _rentrent(dt: float) -> void:
	_rentre -= dt
	if _rentre > 0.0 and not _coupe: return
	_rentre = 0.25; var la := who.filter(func(w): return w.path >= 0); var trop := la.size() - NUIT
	for w: One in la:
		if trop <= 0: return
		if _coupe or not vu(w.pos): _parti(w); trop -= 1

## petite gerbe sous la carre du snowboardeur le plus proche, à moins de 45 m : un seul lanceur pour tous, donné par main.gd ; aucun dans les qualités légères
var gerbe: GPUParticles3D
func regle_gerbe() -> void:
	gerbe.amount = 80; gerbe.lifetime = 0.55; var m := gerbe.process_material as ParticleProcessMaterial; m.emission_box_extents = Vector3(0.05, 0.02, 0.45); m.spread = 15.0; m.initial_velocity_min = 1.2; m.initial_velocity_max = 2.8; m.scale_min = 0.40; m.scale_max = 1.0; m.inherit_velocity_ratio = 0.25; m.direction = Vector3(0, 1, 0); add_child(gerbe)
func _jette(me: Vector3) -> void:
	if gerbe == null: return
	var b: One = null; var bd := 2025.0; var force := 0.0
	if few >= 1.0: for i in SURF:
		var w := who[i]; if w.path < 0 or w.fall > 0.0 or w.arret != null or not w.n.visible: continue
		var d := w.pos.distance_squared_to(me); var k := smoothstep(0.35, 0.9, absf(w.lean)) * smoothstep(3.0, 9.0, w.vel.length())
		if d < bd and k > 0.05: bd = d; b = w; force = k
	gerbe.emitting = b != null; if b == null: return
	var m := gerbe.process_material as ParticleProcessMaterial; var x := signf(b.lean); if m.direction.x * x <= 0.0: m.direction = Vector3(x, 0.38, 0.15)      # elle part vers l'extérieur du virage
	var o := b.n.global_basis.orthonormalized(); gerbe.global_transform = Transform3D(o, b.pos - o.x * 0.10 * b.lean * b.size + b.vel * 0.02); gerbe.amount_ratio = force

func _one(w: One, dt: float, me: Vector3) -> void:
	if w.arret != null: return                                   # il souffle au bord (passants.gd)
	if w.path < 0:
		if w.wait <= 0.0 or _coupe: _respawn(w, me)
	elif w.pos.distance_to(me) > 480.0 or quiet and paths[w.path].name == "Cachette":
		if w.fresh or _coupe: _respawn(w, me)
		elif w.wait <= 0.0:                                      # regarder coûte : deux ou trois fois par seconde suffisent
			w.wait = 0.4
			if not vu(w.pos): _respawn(w, me)
			else: w.but = 0.0
	if w.f != w.but: w.f = move_toward(w.f, w.but, dt / Passants.FONDU); _voile(w); if w.f <= 0.0 and w.but == 0.0: w.f = 1.0; w.but = 1.0; _voile(w); _respawn(w, me)
	if w.path < 0: return
	var new := w.fresh
	if new:
		if not _prepared(w, dt == 0.0): return
		w.fresh = false; w.n.visible = true; w.but = 1.0; w.f = 0.0 if not _coupe and vu(w.pos) else 1.0; _voile(w)
	w.cool = maxf(0.0, w.cool - dt)
	if w.fall > 0.0: _tumble(w, dt); return
	var p := paths[w.path]
	w.slow = minf(1.0, w.slow + dt / 2.5); w.sway = maxf(0.0, w.sway - dt); w.shift *= exp(-dt * 0.8)
	if dt > 0.0 and not new: _evite(w, dt, me)
	w.halte -= dt
	if w.halte < 0.0 and w.frein == 0.0: _souffler(w, p)
	var reste := p.len - w.s; var fini := p.suite.is_empty() and reste < (4.0 + (w.i % 3) * 1.7 if p.bout else 45.0 + (w.i % 4) * 3.0)
	if p.bout and p.suite.is_empty(): w.v = minf(w.v, maxf(1.1, 0.8 + (reste - 4.0) * 0.30)); w.amp = move_toward(w.amp, 0.25, dt * 4.0); w.off = move_toward(w.off, ((w.i % 5) - 2) * 0.4, dt * 1.5)
	if p.bout and p.suite.is_empty() and reste < 26.0:            # quelqu'un devant : il s'arrête derrière, ou le suit doucement
		var dv := w.pos + Vector3(sin(w.yaw), 0, cos(w.yaw)) * 1.9; if passants.occupe(dv, 1.6) or not solids.wall(Vector2(dv.x, dv.z), 0.4, w.pos.y + 0.35, w.pos.y + 1.6).is_empty(): fini = true
		for o in who: if o != w and o.path >= 0 and o.arret == null and o.pos.distance_squared_to(dv) < 3.2: w.v = minf(w.v, o.v * 0.75)
	if p.bout and fini: _pose_ailleurs(w, p); return
	if fini and w.frein == 0.0: var n := passants.nombre(p.pts[-1], 60.0); w.frein = 0.001; w.cote = 1.0 if n % 2 == 0 else -1.0; w.bord = 8.5 - 1.4 * (n / 2 % 4)
	if w.frein > 0.0:                                            # il vient au bord en ralentissant, puis se met en travers
		w.frein = minf(1.0, w.frein + dt / (3.4 if w.surf == 0 else 3.4 + 0.22 * maxf(0.0, w.bord - 6.0)))
		if w.frein >= 1.0:
			w.n.visible = false; w.vel = Vector3.ZERO
			if p.suite.is_empty() and reste < 60.0: passants.accueille(w, "repos", null); _parti(w)
			else: passants.souffle(w, _rng.randf_range(7.0, 22.0))
			return
	w.s += w.v * dt * maxf(0.12, w.slow) * (1.0 - smoothstep(0.35, 1.0, w.frein))
	if w.s > p.len - 5.0 and not p.suite.is_empty():
		var ici := Vector2(w.pos.x, w.pos.z); w.path = p.suite[0]; w.s = p.suite[1] + maxf(0.0, w.s - p.len + 5.0); p = paths[w.path]; w.shift = ici + Vector2(w.vel.x, w.vel.z) * dt - _line(p, w)[0]
	var a := _line(p, w); var q: Vector2 = a[0] + w.shift; var fwd: Vector2 = a[1]; var ph: float = a[2]
	var mv: Vector2 = q - Vector2(w.pos.x, w.pos.z); var most: float = 1.8 * w.v * dt + 0.01      # il s'écarte d'un obstacle en glissant, sans à-coup
	if dt > 0.0 and not new and mv.length() > most and mv.length() < 4.0: var cut := mv * (1.0 - most / mv.length()); q -= cut; w.shift -= cut
	w.vel = Vector3(fwd.x, 0, fwd.y) * w.v * w.slow * (1.0 - smoothstep(0.35, 1.0, w.frein)); w.pos = Vector3(q.x, hf.height(q.x, q.y), q.y)
	var up := hf.normal(q.x, q.y, 1.5)
	var f := Vector3(fwd.x, 0, fwd.y); f = (f - up * f.dot(up)).normalized()
	var talon := 0.0; var want := atan2(f.x, f.z) - w.cote * 1.25 * smoothstep(0.45, 0.95, w.frein)
	var sn := sin(ph)
	if w.surf > 0:      # il passe vite d'une carre à l'autre et y reste ; pour s'arrêter, planche en travers sur les talons, face à la vallée
		sn = signf(sn) * pow(absf(sn), 0.65) * 1.22; want = (atan2(f.x, f.z) if w.frein <= 0.0 or mv.length() < 0.5 * dt or dt == 0.0 else atan2(mv.x, mv.y)) + sn * 0.10 * (1.0 - w.frein)
		if w.frein > 0.3: var n4 := hf.normal(q.x, q.y, 4.0); var st := 1.0 if w.surf == 1 else -1.0; want = lerp_angle(want, atan2(n4.x, n4.z) + st * 1.5, smoothstep(0.50, 0.85, w.frein)); talon = st * 0.36 * smoothstep(0.52, 0.72, w.frein) * (1.0 - smoothstep(0.88, 0.99, w.frein))
	w.yaw = lerp_angle(w.yaw, want, minf(1.0, dt * 5.0)) if dt > 0.0 else want
	w.lean0 = talon + sn * (1.0 - w.frein) * 0.32 * clampf(w.v / 10.0, 0.4 if w.surf == 0 else 0.7, 1.0) * w.slow + sin(w.sway * 11.0) * 0.4 * w.sway
	_stand(w, up, w.lean0, 0.02)

## l'envie de souffler : seulement sur du doux, loin d'un croisement, et s'il y a de la place au bord
func _souffler(w: One, p: Path) -> void:
	w.halte = 6.0; if p.bout or w.s < 40.0 or p.len - w.s < 70.0 or hf.normal(w.pos.x, w.pos.z, 4.0).y < (0.968 if w.surf == 0 else 0.95): return      # assis, une pente un peu plus raide ne gêne pas
	var l := _tight(p, int((w.s + 20.0) / 4.0)); w.cote = 1.0 if l.y > -l.x else -1.0
	if maxf(l.y, -l.x) < 5.5: return
	w.frein = 0.001; w.halte = _rng.randf_range(50.0, 160.0); w.bord = 8.5 - (w.i % 3) * 1.1
	if w.surf > 0: w.bord = _lisiere(p, w.s + 26.0, w.cote, maxf(l.y, -l.x))

## où s'asseoir : tout au bord de la piste damée, un pas à l'intérieur
func _lisiere(p: Path, s: float, cote: float, libre: float) -> float:
	var a := _at(p, s); var g := Vector2(-a[1].y, a[1].x) * cote; var d := 5.0
	while d < 20.0 and pistes.piste(a[0].x + g.x * (d + 1.2), a[0].y + g.y * (d + 1.2)) > 0.6:
		var q: Vector2 = a[0] + g * (d + 0.5); if d + 0.5 > libre and (libre < 11.0 or forest != null and not forest.around(q, 2.5).is_empty() or solids.near(q.x, q.y) or solids.boxes.has(Solids._k(q.x, q.y))): break      # au-delà de 12 m, _free ne sait plus ce qu'il y a
		d += 0.5
	return d

## reposé, il repart (passants.gd)
func rends(u) -> void:
	var w: One = u.skieur; u.skieur = null; w.arret = null; w.frein = 0.0; w.slow = 0.0; w.n.visible = true; w.f = u.f; _voile(w); w.pos = u.pos; w.yaw = u.yaw; w.shift = Vector2(w.pos.x, w.pos.z) - _line(paths[w.path], w)[0]; passants._ote(u)

func _pose_ailleurs(w: One, p: Path) -> void: w.n.visible = false; w.vel = Vector3.ZERO; passants.accueille(w, p.but, p.id); _parti(w)

## tous les gens dessinés, pour tests/foule.gd : [clef, place, part visible]
func presents() -> Array:
	var o := []; var e := passants._ech()
	for w in who: if w.path >= 0 and w.n.visible and w.pos.distance_to(_me) < 900.0 * e: o.append([w.cle, w.n.position, w.f])
	for u in passants.actifs: o.append([u.id, u.pos, u.f])
	return o

## il voit le joueur devant lui, arrêté, tombé ou plus lent : il passe au large, du côté le plus libre, et ralentit s'il est déjà tout près
func _evite(w: One, dt: float, me: Vector3) -> void:
	var o := Vector2(me.x - w.pos.x, me.z - w.pos.z); if absf(me.y - w.pos.y) > 4.0 or o.length_squared() > 1600.0: return
	var f := Vector2(w.vel.x, w.vel.z); var sp := f.length(); if sp < 0.5: f = Vector2(sin(w.yaw), cos(w.yaw))
	else: f /= sp
	var devant := o.dot(f); var g := Vector2(-f.y, f.x); var cote := o.dot(g); var plus := w.v * w.slow - (_elan.x * f.x + _elan.z * f.y)
	if devant < -0.5 or absf(cote) > 2.4 or plus < 0.3 or devant > 5.0 + plus * 2.6: return
	var sens := -signf(cote) if absf(cote) > 0.3 else (1.0 if pistes.piste(me.x + g.x * 4.0, me.z + g.y * 4.0) >= pistes.piste(me.x - g.x * 4.0, me.z - g.y * 4.0) else -1.0)
	w.shift += g * sens * dt * (2.6 + 0.35 * plus + 1.6 / maxf(0.5, devant / maxf(plus, 1.0)))
	if devant < 3.0 + plus * 0.9 and absf(cote) < 1.3: w.slow = maxf(0.1, w.slow - dt * 1.7)

## chute sur le côté : il bascule autour de ses skis, glisse, s'arrête, puis se relève et rejoint sa trace
func _tumble(w: One, dt: float) -> void:
	w.ft += dt
	var v: Vector3 = w.fv; var sp := v.length()
	var up := hf.normal(w.pos.x, w.pos.z, 1.5)
	v += (Vector3(0, -9.81, 0) + up * (9.81 * up.y)) * dt; v -= up * v.dot(up)
	v *= maxf(0.0, 1.0 - (7.6 + 0.35 * sp) * dt / maxf(sp, 0.05))
	var o := Vector3(w.pos.x - _me.x, 0, w.pos.z - _me.z); var l := o.length()      # au sol aussi, deux corps ne se traversent pas
	if l < 1.0 and l > 0.01: v += o * (minf(6.0, (1.0 - l) * 14.0) * dt * 6.0 / l)
	w.fv = v; w.pos += v * dt; w.pos.y = hf.height(w.pos.x, w.pos.z); w.vel = v
	w.spin *= exp(-dt * 1.8); w.yaw += w.spin * dt
	if v.length() < 0.6 or w.ft > 6.0: w.calm += dt
	var k := minf(1.0, w.ft / 0.38); k = k * k * (1.0 + 0.12 * sin(k * PI))          # il part doucement et tape la neige
	var out := smoothstep(0.7, 1.7, w.calm); k *= 1.0 - out
	_stand(w, up, w.lean0 * (1.0 - k) + w.side * 1.38 * k, 0.02 + 0.17 * k)
	if out >= 1.0:
		w.fall = 0.0; var p := paths[w.path]; w.s = clampf(w.s + _along(p, w), 0.0, p.len)
		w.shift = Vector2(w.pos.x, w.pos.z) - _line(p, w)[0]; w.slow = 0.0

func _along(p: Path, w: One) -> float:
	var a := _at(p, w.s); return (Vector2(w.pos.x, w.pos.z) - (a[0] as Vector2)).dot(a[1])

## trace en virages : [point, direction, phase]
func _line(p: Path, w: One) -> Array:
	# direction prise sur 16 m : elle tourne sans à-coup aux angles du tracé
	var dir := (_pt(p, minf(w.s + 8.0, p.len)) - _pt(p, maxf(w.s - 8.0, 0.0))).normalized(); var side := Vector2(-dir.y, dir.x); var ph := w.s / w.wl * TAU
	var fade := clampf(minf(w.s, p.len - w.s) / 25.0, 0.0, 1.0)
	var u := (sin(ph) * w.amp + w.off) * fade; var ed := smoothstep(0.0, 0.8, w.frein); if ed > 0.0: u = lerpf(u, w.cote * w.bord, ed)
	var k := w.s / 4.0; var i := int(k)
	var l := _tight(p, i).lerp(_tight(p, i + 1.0), k - i)          # interpolé : la trace s'écarte en douceur
	if ed > 0.0 and w.surf > 0: l = Vector2(minf(l.x, -w.bord), maxf(l.y, w.bord))      # il va s'asseoir jusqu'au bord (_lisiere)
	return [_pt(p, w.s) + side * clampf(u, l.x, l.y), (dir + side * (cos(ph) * w.amp * TAU / w.wl)).normalized(), ph]

func _stand(w: One, up: Vector3, lean: float, lift: float) -> void:
	var f := Vector3(sin(w.yaw), 0, cos(w.yaw)); f = (f - up * f.dot(up)).normalized()
	# le virage est une vraie pose (genoux, buste, bras) ; ce qui dépasse, dans une chute, fait basculer tout le corps
	var k := clampf(-lean * 1.35 / 0.55, -1.0, 1.0); var rest := -lean - k * 0.55 if absf(lean) > 0.42 else 0.0
	if w.fall > 0.0: k = clampf(-w.lean0 / 0.55, -1.0, 1.0); rest = -lean - k * 0.55
	if absf(k - w.lean) > 0.01: w.lean = k; bend(w.n, k)
	w.n.transform = Transform3D(Basis(up.cross(f), up, f) * Basis(Vector3.BACK, rest) * Basis.from_scale(Vector3.ONE * w.size), w.pos + up * lift)

## choc avec le joueur. Deux corps de même poids : chacun reçoit la moitié de l'élan, le long de la ligne qui les relie.
## Renvoie la vitesse donnée au joueur (nulle s'il n'y a pas eu contact).
func bump(p: Vector3, v: Vector3) -> Vector3:
	_me = p
	if quiet: return Vector3.ZERO
	for w in who:
		if w.path < 0 or w.arret != null or w.cool > 0.0 or w.pos.distance_squared_to(p) > 9.0 or absf(w.pos.y - p.y) > 1.5: continue
		var o := Vector3(p.x - w.pos.x, 0, p.z - w.pos.z)
		if o.length() > 0.75: continue
		var n := o.normalized() if o.length() > 0.02 else -v.normalized()
		var c: float = -(v - w.vel).dot(n)                 # vitesse à laquelle ils se rapprochent
		if c < 0.3: continue
		w.cool = 1.2
		var dv := n * (c * 0.56)
		w.vel -= dv
		if w.fall > 0.0: w.fv -= dv
		elif c > 5.0:
			var f := Vector3(sin(w.yaw), 0, cos(w.yaw)); var left := Vector3(f.z, 0, -f.x)
			w.fall = 1.0; w.ft = 0.0; w.calm = 0.0; w.fv = w.vel
			w.side = -1.0 if -n.dot(left) > 0.0 else 1.0; w.spin = clampf(-n.dot(f) * w.side * c * 0.16, -2.2, 2.2)
		else: w.shift = Vector2(-n.x, -n.z) * 0.15; w.slow = 0.6; w.sway = 1.0
		return dv
	return passants.choc(p, v)
