## Ce que la montagne cache n'est pas dessiné : sapins, rochers, maisons et blocs de terrain derrière une crête.
## Dix fois par seconde, une tâche de fond lance des rayons rasants depuis l'œil, note jusqu'où monte le relief dans chaque direction, puis juge chaque objet immobile.
## Un objet caché change seulement de calque : la caméra ne le voit plus, mais son ombre reste. Toujours prudent : dans le doute, on dessine. Contrôle : tests/masquage.gd.
class_name Masquage
extends Node

const CACHE := 1 << 19           # calque que la caméra ne regarde pas
const RAYONS := 150              # un par degré, devant l'œil
const PAS := 84                  # points par rayon
const D0 := 14.0                 # premier point, puis 6,5 % plus loin à chaque fois : jusqu'à 2 700 m
const RAISON := 1.065
const HAUT := 4.0                # l'œil est supposé plus haut qu'il n'est : on voit venir ce qui va apparaître pendant le calcul
const MARGE := 3.0               # et l'objet plus haut et plus large
const PENTE := 0.012             # plus une part de la distance : le relief lointain est dessiné avec moins de points
var actif := true
var _hf: HeightField
var _cam: Camera3D
var _objets: Array = []          # GeometryInstance3D
var _boites := PackedFloat32Array()      # x, z, rayon, bas, haut, portée d'affichage
var _rang := {}                  # objet -> place
var _caches := PackedByteArray()
var _job := -1
var _res := PackedByteArray()
var _change := PackedInt32Array()      # seulement ce qui change : parcourir les milliers d'objets ici coûtait 5 à 8 ms d'un coup, une image sur sept
var _perime := false             # on s'est téléporté pendant le calcul : son résultat vaut pour l'ancien endroit
var _vus: Array = []             # objets au moment du calcul
var _t := 0.0
var _tri := 0                    # tous les 12 calculs, ou si la liste change : retrouver les objets assez proches pour être dessinés
var _proches := PackedInt32Array()
var _avant := Vector3.INF
var _neuf := false               # la liste a changé pendant le calcul
const TARD := 9.0                # mètres parcourus depuis le calcul en service : au-delà, on ne s'y fie plus, tout ce qui est à moins de PROCHE se montre
const PROCHE := 420.0
var _oeil := Vector3.INF         # d'où a été fait le calcul en service
var _oeil_job := Vector3.INF
var _secouru := false

func _init(hf: HeightField, cam: Camera3D) -> void: _hf = hf; _cam = cam; _cam.cull_mask &= ~CACHE

## tous les objets immobiles sous ces nœuds
func ajoute_tout(noeuds: Array) -> void:
	for n: Node in noeuds:
		if n is GeometryInstance3D: ajoute(n)
		for g: GeometryInstance3D in n.find_children("*", "GeometryInstance3D", true, false):
			if not g.has_meta("bouge"): ajoute(g)

func ajoute(g: GeometryInstance3D) -> bool:
	if _rang.has(g) or g is GPUParticles3D or g is Label3D: return false
	if g is MultiMeshInstance3D and (g.multimesh == null or g.multimesh.instance_count == 0): return false
	var b := g.global_transform * boite(g); var r := Vector2(b.size.x, b.size.z).length() * 0.5
	if r > 520.0 and not g.get_parent() is Terrain or r <= 0.0: return false      # trop grand pour être caché en entier
	_rang[g] = _objets.size(); _objets.append(g); _caches.append(0); var c := b.get_center(); _boites.append_array(PackedFloat32Array([c.x, c.z, r, b.position.y, b.end.y, 0.0])); _portee(g, _objets.size() - 1); _neuf = true; return true

func _portee(g: GeometryInstance3D, i: int) -> void: _boites[i * 6 + 5] = (g.visibility_range_end if g.visibility_range_end > 0.0 else 9000.0) + 120.0
## les distances d'affichage ont changé (qualité)
func portees() -> void:
	for i in _objets.size():
		if _objets[i].has_meta("mele"): _boite(_objets[i], i)      # rochers réunis ou séparés selon la qualité : leur boîte a changé
		_portee(_objets[i], i)

func retire(g: GeometryInstance3D) -> void:
	if not _rang.has(g): return
	var i: int = _rang[g]; var f := _objets.size() - 1; _rang.erase(g); g.layers = 1
	if i != f:
		_objets[i] = _objets[f]; _rang[_objets[i]] = i; _caches[i] = _caches[f]
		for q in 6: _boites[i * 6 + q] = _boites[f * 6 + q]
	_objets.pop_back(); _caches.resize(f); _boites.resize(f * 6); _neuf = true

func montre_tout() -> void:
	var i := _caches.find(1)
	while i >= 0: _caches[i] = 0; _objets[i].layers = 1; i = _caches.find(1, i + 1)
	_t = 0.0

## blocs du terrain : ils se recentrent sur la caméra ; un bloc caché qui bouge se montre aussitôt, jusqu'au calcul suivant.
## Fait par Terrain.update lui-même (bouge), dans la même image : une image plus tard, le sol avait un trou qui clignotait (contrôle : tests/trous.gd)
var _places := {}
func _terrain_suit(lire: bool) -> void:
	for b: MeshInstance3D in _places:
		if b.position != _places[b]:
			var i: int = _rang[b]; if _caches[i] != 0: _caches[i] = 0; b.layers = 1
			if lire: _places[b] = b.position; _boite(b, i)
func terrain(t: Terrain) -> void:
	for b in _places: retire(b)
	_places = {}; t.bouge = _terrain_suit.bind(false)
	for l in t.rings: for b in l: if ajoute(b[0]): _places[b[0]] = Vector3.INF
func _boite(g: GeometryInstance3D, i: int) -> void:
	var b := g.global_transform * boite(g); var c := b.get_center(); _boites[i * 6] = c.x; _boites[i * 6 + 1] = c.z; _boites[i * 6 + 2] = Vector2(b.size.x, b.size.z).length() * 0.5; _boites[i * 6 + 3] = b.position.y; _boites[i * 6 + 4] = b.end.y

## tout de suite, sans attendre la tâche de fond (mesures et contrôles)
func maintenant() -> void:
	_terrain_suit(true); if _job >= 0: WorkerThreadPool.wait_for_task_completion(_job); _job = -1
	_vus = _objets.duplicate(); _neuf = false; _perime = false; _calcule(_cam.global_position + Vector3(0.0, HAUT, 0.0), _cap(), _boites, true, _caches.duplicate()); _applique(); _avant = _cam.global_position; _oeil = _avant; _secouru = false
func _cap() -> float: var z := -_cam.global_basis.z; return atan2(z.x, z.z)

func suit(dt: float, vitesse: Vector3) -> void:
	_t -= dt; _terrain_suit(false)
	if _job >= 0 and WorkerThreadPool.is_task_completed(_job):
		WorkerThreadPool.wait_for_task_completion(_job); _job = -1
		if not _perime: _oeil = _oeil_job; _secouru = false
		_applique()
	var p := _cam.global_position
	if not actif or p.distance_to(_avant) > 40.0:      # téléportation : tout se montre, puis on recalcule
		if not actif and _avant == Vector3.INF: return
		montre_tout(); _perime = _job >= 0
		if not actif: _avant = Vector3.INF; return
	_avant = p
	if not _secouru and _oeil != Vector3.INF and p.distance_to(_oeil) > TARD + vitesse.length() * 0.22: _secours(p)      # le calcul tarde (PC chargé) : à 150 km/h, une seconde de retard cachait encore des sapins à 90 m, juste après une cassure
	if _job >= 0 or _t > 0.0: return
	_terrain_suit(true); _t = 0.1; _vus = _objets.duplicate() if _neuf or _vus.is_empty() else _vus; _tri = 0 if _neuf else (_tri + 1) % 12; _neuf = false
	var e := p + vitesse * 0.12 + Vector3(0.0, HAUT + maxf(0.0, vitesse.y) * 0.3, 0.0); _job = WorkerThreadPool.add_task(_calcule.bind(e, _cap(), _boites.duplicate(), _tri == 0, _caches.duplicate()), true); _oeil_job = p      # prioritaire : sinon il attend derrière les traces de neige (memoire_neige.gd), 0,6 à 2,6 s au lieu de 0,04

## montre ce qui est caché près de l'œil, en attendant le prochain calcul
func _secours(p: Vector3) -> void:
	_secouru = true
	var i := _caches.find(1)      # seulement ceux qui sont cachés : les 27 000 objets ne sont plus parcourus un à un
	while i >= 0:
		var l := PROCHE + _boites[i * 6 + 2]
		if absf(_boites[i * 6] - p.x) < l and absf(_boites[i * 6 + 1] - p.z) < l: _caches[i] = 0; _objets[i].layers = 1
		i = _caches.find(1, i + 1)

func _applique() -> void:
	if _perime: _perime = false; return
	for i in _change:
		var g: Variant = _vus[i]
		if not is_instance_valid(g) or not _rang.has(g): continue
		var k: int = _rang[g]; if _caches[k] != _res[i]: _caches[k] = _res[i]; g.layers = CACHE if _res[i] else 1
	_terrain_suit(false)      # jugés à leur ancienne place : ceux qui ont bougé pendant le calcul restent visibles

## boites est une copie : le jeu en ajoute et en retire pendant ce temps
func _calcule(e: Vector3, cap: float, boites: PackedFloat32Array, trier: bool, avant: PackedByteArray) -> void:
	if trier: _proches = proches(e, boites)
	var o := juge(_hf, e, cap, boites, _proches); var c := PackedInt32Array()
	for i in o.size(): if o[i] != avant[i]: c.append(i)
	_res = o; _change = c

static func proches(e: Vector3, boites: PackedFloat32Array) -> PackedInt32Array:
	var o := PackedInt32Array(); var x := e.x; var z := e.z
	for i in boites.size() / 6:
		var b := i * 6; var l := boites[b + 5] + boites[b + 2]
		if absf(boites[b] - x) < l and absf(boites[b + 1] - z) < l: o.append(i)
	return o

## boîte d'un objet ; sans écran (contrôles), Godot ne connaît pas celle d'un groupe : on la refait
static func boite(g: GeometryInstance3D) -> AABB:
	if g.custom_aabb.has_volume(): return g.custom_aabb
	var b := g.get_aabb(); if b.has_volume() or not g is MultiMeshInstance3D or DisplayServer.get_name() != "headless": return b
	var mm: MultiMesh = g.multimesh; var buf := mm.buffer; var pas := 12 + (4 if mm.use_custom_data else 0) + (4 if mm.use_colors else 0); var me := mm.mesh.get_aabb(); b = AABB()
	for i in range(0, buf.size(), pas):
		var c := Transform3D(Vector3(buf[i], buf[i + 4], buf[i + 8]), Vector3(buf[i + 1], buf[i + 5], buf[i + 9]), Vector3(buf[i + 2], buf[i + 6], buf[i + 10]), Vector3(buf[i + 3], buf[i + 7], buf[i + 11])) * me
		b = c if i == 0 else b.merge(c)
	return b

## 1 : caché. Lancé aussi tel quel par le contrôle.
static func juge(hf: HeightField, e: Vector3, cap: float, boites: PackedFloat32Array, liste: PackedInt32Array) -> PackedByteArray:
	var h := PackedFloat32Array(); h.resize(RAYONS * PAS); var data := hf.data; var n := hf.n; var inv := 1.0 / hf.cell; var ox := (e.x - hf.cx + hf.half) * inv; var oz := (e.z - hf.cz + hf.half) * inv
	var ds := PackedFloat32Array(); var d := D0
	for k in PAS: ds.append(d); d *= RAISON
	for a in RAYONS:
		var an := cap + deg_to_rad(a - RAYONS * 0.5); var sx := sin(an) * inv; var sz := cos(an) * inv; var m := -INF; var o := a * PAS
		for k in PAS:
			d = ds[k]; var i := int(ox + sx * d); var j := int(oz + sz * d)
			if i < 0 or j < 0 or i >= n or j >= n:
				for q in range(k, PAS): h[o + q] = m
				break
			var t := (data[j * n + i] - e.y) / d - PENTE; if t > m: m = t
			h[o + k] = m
	var out := PackedByteArray(); out.resize(boites.size() / 6); var ln := 1.0 / log(RAISON)
	for i in liste:
		var b := i * 6; var x := boites[b] - e.x; var z := boites[b + 1] - e.z; var r := boites[b + 2] + MARGE; var l := sqrt(x * x + z * z); var pres := l - r
		if pres < 40.0: continue
		var k := mini(int(log(pres / D0) * ln), PAS - 1); var haut := boites[b + 4] + MARGE - e.y; var t := haut / (pres if haut > 0.0 else l + r)
		var a := rad_to_deg(wrapf(atan2(x, z) - cap, -PI, PI)) + RAYONS * 0.5; var w := rad_to_deg(asin(r / l)); var a0 := floori(a - w); var a1 := ceili(a + w)
		if a0 < 0 or a1 >= RAYONS: continue
		var c := 1
		for q in range(a0, a1 + 1):
			if h[q * PAS + k] < t: c = 0; break
		out[i] = c
	return out

func _exit_tree() -> void:
	if _job >= 0: WorkerThreadPool.wait_for_task_completion(_job); _job = -1
