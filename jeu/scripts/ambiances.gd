## La montagne qu'on entend selon l'endroit : murmure des terrasses et des villages, neige qui tombe d'une branche en forêt, galets sous une remontée,
## corneille ou cloches au loin, et très rarement un tir préventif d'avalanche. Un seul lieu à la fois : l'ancien s'éteint avant que le suivant entre.
## Créé et appelé par ski_audio.gd. Sons : tools/make_sounds.py lieux ; tous au même niveau dans leurs fichiers, dosés ici.
class_name Ambiances
extends Node

signal neige_tombe(i: int)       # sapin i, quand la neige quitte la branche

const FORCE := {"gens": 0.25, "galets": 0.32, "cable": 0.17, "paquet": 0.38, "mesange": 0.07, "corneille": 0.11, "cloches": 0.125, "tir": 0.40}      # jamais plus fort que la glisse
const ENTRE := 2.8               # secondes pour entrer, puis pour sortir
const SORT := 1.6
const AVANCE := 2.7              # le roulement est au plus fort 2,7 s après son début : il part avant que le siège n'arrive au pylône
var ici := ""                    # le lieu qu'on entend : gens, remontee, foret, ou rien
var part := 0.0                  # et de combien (0..1)
var _veut := ""
var _depuis := 0.0
var _scan := 0.0
var _gens := PackedVector3Array()      # x, z, poids
var _foule := 0.0                # densité de monde autour, et où
var _ou := Vector3.ZERO
var _voix: AudioStreamPlayer3D
var _cable: AudioStreamPlayer3D
var _galets: Array[AudioStreamPlayer3D] = []
var _g_k := 0
var _g_vol := [0.0, 0.0]
var _evt: AudioStreamPlayer3D    # un seul bruit rare à la fois
var _sons := {}
var _dernier := {}
var _pylone := {}                # {l, s, p} : remontée, abscisse du pylône sur le brin le plus proche, place
var _reste := -1.0
var _dans := {"paquet": 9.0, "mesange": 40.0, "loin": 20.0, "tir": 0.0}      # secondes avant le prochain
var _cam := Vector3.INF

func _ready() -> void:
	for e in [["paquet", 5], ["mesange", 4], ["galets", 6], ["tir", 2]]: _sons[e[0]] = range(e[1]).map(func(i): return load("res://sounds/%s_%d.ogg" % [e[0], i])); _dernier[e[0]] = -1
	_sons["corneille"] = range(4).map(func(i): return load("res://sounds/bird_%d.ogg" % i)); _dernier["corneille"] = -1; _sons["cloches"] = [load("res://sounds/bells_0.ogg")]; _dernier["cloches"] = -1
	_voix = _lecteur("terrasse", 0.55); _cable = _lecteur("remontee", 0.5); _evt = _lecteur("", 0.8)
	for i in 2: _galets.append(_lecteur("", 0.6))
	_dans.tir = randf_range(400.0, 1500.0); _dans.loin = randf_range(12.0, 50.0)
	var g := Passants.donnees()
	for q in g.assis: _gens.append(Vector3(q[0], q[1], 1.0))
	for q in g.groupes: for u in q: _gens.append(Vector3(u[0], u[1], 0.6))

func _lecteur(boucle: String, large: float) -> AudioStreamPlayer3D:
	var p := AudioStreamPlayer3D.new(); p.bus = "Montagne"; p.attenuation_model = AudioStreamPlayer3D.ATTENUATION_DISABLED; p.attenuation_filter_cutoff_hz = 20500.0; p.panning_strength = large; p.volume_db = -80.0; add_child(p)
	if boucle != "": p.stream = load("res://sounds/%s.ogg" % boucle); p.stream.loop = true; p.play(); p.stream_paused = true
	return p

func _regle(p: AudioStreamPlayer3D, g: float) -> void:
	var muet := g < 0.0015
	if muet and p.stream_paused: return
	p.volume_db = -80.0 if muet else linear_to_db(g)
	if p.stream_paused and not muet: p.seek(randf() * p.stream.get_length() * 0.9); p.pitch_scale = randf_range(0.95, 1.04)      # jamais repris au même endroit
	if p.stream_paused != muet: p.stream_paused = muet

func _tire(n: String) -> AudioStream:
	var i: int = randi() % _sons[n].size()
	if _sons[n].size() > 1 and i == _dernier[n]: i = (i + 1) % _sons[n].size()
	_dernier[n] = i; return _sons[n][i]

func _joue(n: String, ou: Vector3, vol: float, haut := 0.07) -> void:
	_evt.stream = _tire(n); _evt.global_position = ou; _evt.volume_db = linear_to_db(FORCE[n] * vol); _evt.pitch_scale = randf_range(1.0 - haut, 1.0 + haut); _evt.play()

func coupe() -> void: _evt.stop(); for p in _galets: p.stop()

## remontee : distance de la caméra au pylône le plus proche ; arbres : densité de sapins autour (0..1). Appelé à chaque image.
func update(dt: float, s: Skier, fige: bool, muet: bool, remontee: float, arbres: float, cam: Vector3) -> void:
	if cam.distance_to(_cam) > 60.0: part = 0.0; ici = ""; _veut = ""; _depuis = 9.0; _scan = 0.0; _reste = -1.0; coupe()      # téléporté : rien ne traîne de l'endroit d'avant
	_cam = cam; _scan -= dt; _depuis += dt
	if _scan <= 0.0:
		_scan = 0.3; _regarde(cam); _choisit(remontee, arbres)
		if remontee < 80.0: _cherche_pylone(s.station, cam)
		else: _pylone = {}; _reste = -1.0
	if ici != _veut:
		part = maxf(0.0, part - dt / SORT)
		if part <= 0.0 and not _evt.playing: ici = _veut; _depuis = 0.0      # et l'oiseau finit sa phrase
	else: part = minf(1.0, part + dt / ENTRE) if ici != "" else 0.0
	var doux := smoothstep(0.0, 1.0, part) * (0.0 if fige or muet else 1.0) * (1.0 - 0.6 * smoothstep(4.0, 16.0, s.speed()))      # la glisse passe toujours devant
	if ici == "gens": _voix.global_position = _ou
	_regle(_voix, FORCE.gens * doux * _foule if ici == "gens" else 0.0)
	var pres := pow(1.0 - smoothstep(8.0, 75.0, remontee), 1.4) * doux if ici == "remontee" and not _pylone.is_empty() else 0.0
	if ici == "remontee" and not _pylone.is_empty(): _cable.global_position = _pylone.p; _roule(s.station, pres)
	_regle(_cable, FORCE.cable * pres)
	for i in 2: if _galets[i].playing: _galets[i].volume_db = linear_to_db(maxf(0.0001, FORCE.galets * pres * _g_vol[i]))
	if not fige: _rares(dt, s, muet, cam)

func _regarde(cam: Vector3) -> void:
	var tot := 0.0; var c := Vector2.ZERO
	for q in _gens:
		var d := Vector2(q.x - cam.x, q.y - cam.z).length_squared()
		if d < 4900.0: var w := q.z * (1.0 - smoothstep(12.0, 70.0, sqrt(d))); tot += w; c += Vector2(q.x, q.y) * w
	_foule = lerpf(_foule, sqrt(clampf(tot / 5.0, 0.0, 1.0)), 0.25 if part > 0.0 and ici == "gens" else 1.0)
	if tot > 0.01: var v := Vector3(c.x / tot, cam.y, c.y / tot); _ou = _ou.lerp(v, 0.2) if part > 0.0 and ici == "gens" and _ou.distance_to(v) < 80.0 else v

## le lieu le plus présent ; il faut dépasser nettement celui qu'on entend pour prendre sa place
func _choisit(remontee: float, arbres: float) -> void:
	var a := {"gens": _foule * 1.2, "remontee": 1.0 - smoothstep(12.0, 65.0, remontee), "foret": arbres * 0.8}; var m: String = _veut; var n: float = maxf(0.10, a.get(m, 0.0) * 1.35) if _depuis > 4.0 or m == "" else INF
	if m != "" and a[m] < 0.06: m = ""; n = 0.10
	for k in a: if a[k] > n: n = a[k]; m = k
	_veut = m

## galets : un roulement par siège qui passe le pylône le plus proche, sur le brin de notre côté ; chaque siège a sa force, certains s'entendent à peine
func _roule(st: Station, pres: float) -> void:
	var l: Dictionary = _pylone.l; var pas: float = l.len / l.n; var r := fposmod(_pylone.s - (st._t + AVANCE) * l.speed, pas)
	if _reste >= 0.0 and r > _reste + pas * 0.5 and pres > 0.02:
		_g_k = 1 - _g_k; var p := _galets[_g_k]; p.stream = _tire("galets"); p.pitch_scale = randf_range(0.88, 1.06); p.global_position = _pylone.p; _g_vol[_g_k] = lerpf(0.30, 1.0, randf()); p.volume_db = -80.0; p.play()
	_reste = r

func _cherche_pylone(st: Station, cam: Vector3) -> void:
	var b := 80.0; var o := {}
	for l in st.lines:
		if l.tram or cam.clamp(l.box.position, l.box.end).distance_to(cam) > b: continue
		for i in l.knots.size():
			var d := cam.distance_to(l.knots[i])
			if d < b: b = d; o = {"l": l, "i": i}
	if o.is_empty(): _pylone = {}; _reste = -1.0; return
	var u: int = o.i * 8; var v: int = o.l.path.size() - 2 - o.i * 8      # sa place sur le brin montant, et sur l'autre (station.gd, _lift : huit points par portée)
	if o.l.speed > 4.0 and cam.distance_squared_to(o.l.path[v]) < cam.distance_squared_to(o.l.path[u]): u = v
	if _pylone.is_empty() or _pylone.p != o.l.knots[o.i]: _reste = -1.0
	_pylone = {"l": o.l, "s": o.l.cum[u], "p": o.l.knots[o.i]}

## bruits rares, chacun à sa place : jamais deux ensemble, jamais pendant qu'un lieu change
func _rares(dt: float, s: Skier, muet: bool, cam: Vector3) -> void:
	var foret := ici == "foret" and part > 0.8; var seul := ici == "" and _veut == ""
	if foret: _dans.paquet -= dt; _dans.mesange -= dt
	if seul: _dans.loin -= dt
	_dans.tir -= dt
	if muet or _evt.playing or not (foret or seul): return
	var doux := 1.0 - 0.6 * smoothstep(4.0, 16.0, s.speed()); var a := randf() * TAU; var autour := cam + Vector3(cos(a), 0.3, sin(a)) * 30.0
	if _dans.tir <= 0.0 and s.pos.y > 1900.0: _dans.tir = randf_range(900.0, 2700.0); _joue("tir", autour, randf_range(0.7, 1.0), 0.10)      # un matin de neige fraîche, tout au loin
	elif foret and _dans.paquet <= 0.0:
		_dans.paquet = randf_range(18.0, 65.0); var pris := -1; var p := Vector2(cam.x, cam.z)
		for i in s.forest.around(p, 24.0): if s.forest.hs[i] > 6.0 and p.distance_to(Vector2(s.forest.xs[i], s.forest.zs[i])) > 7.0 and (pris < 0 or randf() < 0.2): pris = i
		if pris >= 0:
			var q := Vector3(s.forest.xs[pris], 0, s.forest.zs[pris]); q.y = s.hf.height(q.x, q.z) + s.forest.hs[pris] * 0.4
			_joue("paquet", q, doux * randf_range(0.7, 1.0) * clampf(12.0 / cam.distance_to(q), 0.6, 1.0), 0.14); neige_tombe.emit(pris)
	elif foret and _dans.mesange <= 0.0: _dans.mesange = randf_range(80.0, 220.0); _joue("mesange", autour + Vector3(0, 12, 0), doux * randf_range(0.5, 1.0), 0.04)
	elif seul and _dans.loin <= 0.0:
		_dans.loin = randf_range(45.0, 140.0); var c := s.pos.y < 1850.0 and randf() < 0.3
		_joue("cloches" if c else "corneille", autour + Vector3(0, 6, 0), doux * randf_range(0.6, 1.3), 0.0 if c else 0.075)
