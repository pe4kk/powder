## Test de fluidité : le skieur descend seul à cinq endroits, synchro verticale coupée ; affiche les images par seconde, les à-coups et le temps de la carte graphique.
class_name Bench
extends Node

signal finished(text: String)
const PLACES := [["Sommet de la Cachette", 377.0, 807.0, -1.75], ["Poudreuse", 690.0, 390.0, -1.0], ["Forêt", -397.0, 440.0, 3.14], ["Forêt dense", 154.0, -1345.0, 0.0], ["Station", -560.0, -560.0, -2.6]]
static var BIAIS := [0.0, 0.6, 0.3, -0.3, 0.0]      # écart au cap de la plus grande pente : un côté sans barre rocheuse ni fourré (cherché par tests/test_fluidite.gd --biais)
const WARM := 1.5
const LAST := 6.0
var on := false
var core: HeightField
var skier: Skier
var depart: Callable
var place := 0
var _t := 0.0
var _prev := 0
var _begin := 0
var _frames := PackedFloat32Array()
var _qui := []                # par image : temps de la carte, temps du processeur, endroit ; pour dire d'où viennent les plus lentes
var _gpu := 0.0
var _cpu := 0.0              # nos scripts seuls, chronométrés du premier au dernier _process de l'image
var _draw := 0.0             # préparation du dessin par le processeur
var _top: Array[Node] = []

## Performance.TIME_PROCESS ne convient pas : c'est l'image la plus lente de la dernière seconde, pas une moyenne (vérifié avec une attente connue).
class Top extends Node:
	var at := 0
	func _process(_dt: float) -> void: at = Time.get_ticks_usec()
var _rows := []
var _vsync := DisplayServer.VSYNC_ENABLED
var _max := 0                 # limite d'images par seconde du joueur, rendue à la fin
var aisance: Aisance
var _label := ""
var loupe := Loupe.new()      # test détaillé : chaque partie de l'image coupée tour à tour (loupe.gd)

func _ready() -> void: add_child(loupe); loupe.finished.connect(func(t: String): stop(); finished.emit("%s · %d × %d\n%s\n%s" % [RenderingServer.get_video_adapter_name(), get_window().size.x, get_window().size.y, _label, t]))
func detail(main) -> void: _ouvre(); loupe.start(main)

func start() -> void:
	_ouvre(); _rows = []; place = -1; _next()

func _ouvre() -> void:
	_vsync = DisplayServer.window_get_vsync_mode(); DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	_max = Engine.max_fps; Engine.max_fps = 0
	aisance.mesure(true)
	for p in [-4096, 4096]: var n := Top.new(); n.process_priority = p; add_child(n); _top.append(n)
	on = true

func stop() -> void:
	if not on: return
	loupe.stop()
	for n in _top: n.queue_free()
	_top.clear(); on = false; _label = aisance.label() if aisance != null else ""; DisplayServer.window_set_vsync_mode(_vsync); Engine.max_fps = _max; aisance.mesure(false)

func _next() -> void:
	place += 1; _t = 0.0; _prev = 0; _frames = PackedFloat32Array(); _qui = []; _gpu = 0.0; _cpu = 0.0; _draw = 0.0
	if place < PLACES.size(): depart.call(Vector3(PLACES[place][1], 0, PLACES[place][2]), PLACES[place][3]); _lance(); return
	stop(); finished.emit(report())

func label() -> String: return loupe.label() if loupe.on else "Test de fluidité  %d / %d · %s        Échap : arrêter" % [place + 1, PLACES.size(), PLACES[place][0]] if on else ""

## pilote : suit la pente en virages réguliers
func input() -> Dictionary:
	if loupe.on: return loupe.input()
	skier.safe = maxf(skier.safe, 0.5)      # jamais de chute ici : elle fausserait la mesure (le corps au sol, la caméra arrêtée)
	var n := core.normal(skier.pos.x, skier.pos.z, 6.0); var pente := atan2(n.x, n.z); var err := wrapf(skier.yaw - pente, -PI, PI)
	if absf(_t - _vu) > 0.1: _vu = _t; _cap = _passage(pente + BIAIS[place] + 0.6 * signf(sin(_t * TAU / 2.8)))
	if _cap == INF and BIAIS[place] != 0.0: err -= BIAIS[place]
	if _cap != INF: return {"steer": clampf(wrapf(skier.yaw - _cap, -PI, PI) * 2.4, -1.0, 1.0), "tuck": 0.0, "push": 1.0 if skier.speed() < 6.0 else 0.0, "brake": 0.6 if skier.speed() > 12.5 else 0.0, "jump": false, "flip": 0.0}
	return {"steer": clampf((err - 0.6 * signf(sin(_t * TAU / 2.8))) * 1.6, -0.8, 0.8), "tuck": 0.0, "push": 1.0 if skier.speed() < 6.0 else 0.0, "brake": 0.0, "jump": false, "flip": 0.0}

## le skieur du test contourne les arbres et les rochers : le cap libre le plus proche de celui voulu, ou INF si celui-ci l'est déjà
var foret: Forest; var solides: Solids; var rochers: Node
var _vu := -9.0
var _cap := INF
func _passage(veut: float) -> float:
	if foret == null: return INF
	var de := Vector2(skier.pos.x, skier.pos.z); var mieux := INF; var loin := -1.0
	for k: int in [0, 1, -1, 2, -2, 3, -3, 4, -4, 5, -5, 6, -6, 7, -7]:
		var c := veut + k * 0.22; var d := Vector2(sin(c), cos(c)); var l := 0.0
		for i in 18:
			var p := de + d * (1.5 + i * 1.5); if _pris(p): break
			l += 1.5
		if l >= 26.9: return INF if k == 0 else c
		if l > loin: loin = l; mieux = c
	return mieux
## au départ : tourné tout de suite vers le bas de la pente et un passage libre, sinon le premier arbre est déjà trop près
func _lance() -> void:
	if skier == null: return
	var n := core.normal(skier.pos.x, skier.pos.z, 6.0); var c: float = atan2(n.x, n.z) + BIAIS[place]; var l := _passage(c); if l != INF: c = l
	skier.yaw = c; skier.vel = Vector3(sin(c), 0.0, cos(c)) * 5.0; _vu = -9.0; _cap = l
func _pris(p: Vector2) -> bool:
	var a: Dictionary = foret.nearest(p.x, p.y, 4.0); if a.i >= 0 and a.d < 1.5: return true
	var h := core.height(p.x, p.y); return solides.near(p.x, p.y) and (solides.cliff(p.x, p.y) > h - 0.3 or solides.wall(p, 0.8, h + 0.2, h + 1.6).size() > 0) or rochers.probe(Vector3(p.x, h + 0.5, p.y), 0.9).length() > 0.05

func _process(_dt: float) -> void:
	if not on or loupe.on: return
	var now := Time.get_ticks_usec(); var d := (now - _prev) / 1000.0; var first := _prev == 0; _prev = now; var code: float = (_top[1].at - _begin) / 1000.0; _begin = _top[0].at      # image d'avant : celle-ci n'est pas finie
	if first: return
	_t += d / 1000.0
	if _t < WARM: return
	var g := aisance.carte(); var pd := aisance.dessin() + RenderingServer.get_frame_setup_time_cpu(); _frames.append(d); _gpu += g; _cpu += code; _draw += pd; _qui.append([d, g, code + pd, Vector2i(int(skier.pos.x), int(skier.pos.z))])
	if _t >= WARM + LAST: _rows.append(measure(PLACES[place][0], _frames, _gpu / _frames.size(), _cpu / _frames.size())); _rows[-1]["draw"] = _draw / _frames.size(); _rows[-1]["px"] = roundi(aisance.echelle() * 100.0); _rows[-1]["lentes"] = lentes(_qui); _next()

## moyenne, et moyenne du centième le plus lent (« 1 % bas »)
static func measure(name: String, ms: PackedFloat32Array, gpu: float, cpu: float) -> Dictionary:
	var s := ms.duplicate(); s.sort(); var sum := 0.0
	for v in s: sum += v
	var n := maxi(1, s.size() / 100); var worst := 0.0
	for i in n: worst += s[s.size() - 1 - i]
	return {"name": name, "fps": 1000.0 * s.size() / sum, "low": 1000.0 * n / worst, "max": s[s.size() - 1], "gpu": gpu, "cpu": cpu}

## le centième d'images le plus lent : la carte et le processeur en moyenne, et l'endroit de la pire. Le temps de la carte arrive une à trois images après : on garde le plus grand.
static func lentes(q: Array) -> String:
	if q.is_empty(): return ""
	var s := range(q.size()); s.sort_custom(func(a, b): return q[a][0] > q[b][0]); var n := maxi(1, s.size() / 100); var g := 0.0; var c := 0.0
	for i in n: g += q.slice(s[i], s[i] + 4).map(func(x): return x[1]).max() / n; c += q[s[i]][2] / n
	return " (carte %.1f, processeur %.1f, en %d %d)" % [g, c, q[s[0]][3].x, q[s[0]][3].y]

func report() -> String:
	var w := get_window().size; var t := "%s · %d × %d\n" % [RenderingServer.get_video_adapter_name(), w.x, w.y]
	if _label != "": t += _label + "\n"
	for r in _rows: t += "\n%s : %d images/s, au pire %d%s\n   carte %.1f ms · jeu %.1f ms · préparation du dessin %.1f ms · pic %.0f ms · 3D à %d %%\n" % [r.name, r.fps, r.low, r.get("lentes", ""), r.gpu, r.cpu, r.get("draw", 0.0), r.max, r.get("px", 100)]
	return t
