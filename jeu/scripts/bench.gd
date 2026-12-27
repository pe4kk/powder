## Test de fluidité : le skieur descend seul à cinq endroits, synchro verticale coupée ; affiche les images par seconde, les à-coups et le temps de la carte graphique.
class_name Bench
extends Node

signal finished(text: String)
const PLACES := [["Sommet de la Cachette", 377.0, 807.0, -1.75], ["Poudreuse", 690.0, 390.0, -1.0], ["Forêt", -397.0, 440.0, 3.14], ["Forêt dense", 154.0, -1345.0, 0.0], ["Station", -560.0, -560.0, -2.6]]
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
	if place < PLACES.size(): depart.call(Vector3(PLACES[place][1], 0, PLACES[place][2]), PLACES[place][3]); return
	stop(); finished.emit(report())

func label() -> String: return loupe.label() if loupe.on else "Test de fluidité  %d / %d · %s        Échap : arrêter" % [place + 1, PLACES.size(), PLACES[place][0]] if on else ""

## pilote : suit la pente en virages réguliers
func input() -> Dictionary:
	if loupe.on: return loupe.input()
	var n := core.normal(skier.pos.x, skier.pos.z, 6.0); var err := wrapf(skier.yaw - atan2(n.x, n.z), -PI, PI)
	return {"steer": clampf((err - 0.6 * signf(sin(_t * TAU / 2.8))) * 1.6, -0.8, 0.8), "tuck": 0.0, "push": 1.0 if skier.speed() < 6.0 else 0.0, "brake": 0.0, "jump": false, "flip": 0.0}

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
