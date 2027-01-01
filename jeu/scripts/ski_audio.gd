## Son de la montagne, à partir de vraies prises (tools/sons_src, tools/make_sounds.py).
## Boucles dosées selon la neige, la vitesse, la carre et le lieu ; chocs en plusieurs versions, jamais deux fois la même de suite ;
## autres skieurs placés dans l'espace ; ce qu'on entend selon l'endroit : ambiances.gd. N : couper / remettre le son.
## Tous les fichiers sont au même niveau : le mélange se règle ici, dans GAINS (boucles) et DOSE (chocs).
class_name SkiAudio
extends Node

const GAINS := {"glisse": 0.55, "file": 0.80, "molle": 0.80, "carre": 1.45, "derape": 1.10, "dure": 0.55, "poudre": 1.25, "corps": 0.52, "pierre": 0.60, "rail": 0.42, "cable": 0.11, "vent": 0.62, "souffle": 0.34, "montagne": 0.17, "arbres": 0.13}
const LENTS := ["montagne", "arbres", "cable"]      # le fond : hors du groupe « Glisse », et tout en lenteur
const SHOTS := {"pose": 5, "land": 6, "lourd": 5, "flouf": 6, "roule": 6, "crash": 5, "tree": 4, "branch": 5, "rock": 4, "wood": 4, "metal": 4, "flex": 4, "net": 3, "pole": 8, "jump": 4, "whoosh": 4, "air": 4}      # nombre de versions
const DOSE := {"pose": -7.0, "land": -4.0, "lourd": -1.5, "flouf": -1.0, "roule": -4.0, "crash": -3.0, "tree": -3.0, "branch": -10.0, "rock": -4.0, "wood": -4.0, "metal": -8.0, "flex": -7.0, "net": -6.0, "pole": -7.0, "jump": -7.0, "whoosh": -8.0, "air": -8.0}      # dB
const PLAIN := ["beep", "go", "gate", "miss", "medal", "star", "find", "bravo_1", "bravo_2", "bravo_3", "bravo_4", "bravo_5", "bravo_6"]
var loops := {}
var gains := {}
var shots := {}
var muted := false
var slow := 1.0                  # vitesse du temps : au ralenti, tout descend et s'étouffe
var _sl := 1.0
var _last := {}
var _when := {}                   # dernier instant joué, pour ne pas doubler un même choc
var _pool: Array[AudioStreamPlayer] = []
var lieux: Ambiances                   # terrasses, forêt, remontées, oiseaux
var _other: AudioStreamPlayer3D        # skis du skieur le plus proche
var _t := 0.0
var _trees := 0.0
var _trees_goal := 0.0
var _scan := 0.0
var _low: AudioEffectLowPassFilter
var _open: AudioEffectLowPassFilter      # la glisse s'éclaircit avec la vitesse et l'appui
var _pan: AudioEffectPanner               # le ski extérieur porte : la neige s'entend un peu de son côté
var _echo: AudioEffectReverb              # sourd en forêt, long dans un vallon ouvert, court entre les maisons
var _s: Skier                             # le skieur entendu, tel qu'à la dernière image
var _vol := 9.0                           # depuis quand il touche la neige (s) ; négatif en l'air
var _vy := 0.0
var _presse := 0.0                        # la neige appuie sous les skis (+) ou se dérobe (-) : creux et bosses, lissé
var _creux := 0.0
var _edge := 0.0
var _dure := 0.0

func _ready() -> void:
	# chocs : un peu de l'espace autour ; tout passe par un filtre qui étouffe pendant la pause
	if AudioServer.get_bus_index("Montagne") < 0:
		AudioServer.add_bus(); var b := AudioServer.bus_count - 1; AudioServer.set_bus_name(b, "Montagne")
		var lp := AudioEffectLowPassFilter.new(); lp.cutoff_hz = 20000.0; AudioServer.add_bus_effect(b, lp)
		AudioServer.add_bus(); var c := AudioServer.bus_count - 1; AudioServer.set_bus_name(c, "Chocs"); AudioServer.set_bus_send(c, "Montagne")
		var rv := AudioEffectReverb.new(); rv.room_size = 0.75; rv.damping = 0.7; rv.spread = 1.0; rv.hipass = 0.25; rv.dry = 1.0; rv.wet = 0.07; rv.predelay_msec = 120.0; AudioServer.add_bus_effect(c, rv)
		AudioServer.add_bus(); var d := AudioServer.bus_count - 1; AudioServer.set_bus_name(d, "Glisse"); AudioServer.set_bus_send(d, "Montagne")
		var op := AudioEffectLowPassFilter.new(); op.cutoff_hz = 3000.0; op.resonance = 0.3; op.db = AudioEffectFilter.FILTER_12DB; AudioServer.add_bus_effect(d, op)
		AudioServer.add_bus_effect(d, AudioEffectPanner.new())
		var li := AudioEffectHardLimiter.new(); li.ceiling_db = -1.0; AudioServer.add_bus_effect(0, li)      # montagne et signaux ensemble : jamais de saturation
	_low = AudioServer.get_bus_effect(AudioServer.get_bus_index("Montagne"), 0)
	_echo = AudioServer.get_bus_effect(AudioServer.get_bus_index("Chocs"), 0)
	_open = AudioServer.get_bus_effect(AudioServer.get_bus_index("Glisse"), 0); _pan = AudioServer.get_bus_effect(AudioServer.get_bus_index("Glisse"), 1)
	for n in GAINS:
		var p := AudioStreamPlayer.new(); p.stream = _son(n, true); p.volume_db = -80.0; p.bus = "Montagne" if n in LENTS else "Glisse"; add_child(p)
		p.play(randf() * p.stream.get_length() * 0.9); p.stream_paused = true; loops[n] = p; gains[n] = 0.0
	for n in SHOTS:
		var v := []
		for i in SHOTS[n]: v.append(_son("%s_%d" % [n, i]))
		shots[n] = v; _last[n] = -1
	for n in PLAIN: shots[n] = [_son(n)]; _last[n] = -1
	for i in 12:
		var p := AudioStreamPlayer.new(); add_child(p); _pool.append(p)
	lieux = Ambiances.new(); add_child(lieux)
	_other = AudioStreamPlayer3D.new(); _other.bus = "Montagne"; _other.stream = _son("passe", true); _other.unit_size = 5.0; _other.max_distance = 45.0; _other.volume_db = -80.0; _other.doppler_tracking = AudioStreamPlayer3D.DOPPLER_TRACKING_PHYSICS_STEP; add_child(_other); _other.play()

func _son(n: String, boucle := false) -> AudioStream:
	var st: AudioStream = load("res://sounds/%s.%s" % [n, "wav" if n.begins_with("bravo") else "ogg"])
	if boucle: st.loop = true
	return st

## bruit ponctuel : vol = force du choc (0..1). Une réception, un corps qui roule, un salto lancé : le jeu dit le mot simple, la version juste est choisie ici
func play(n: String, vol := 1.0, pitch := 1.0) -> void:
	if muted or not shots.has(n): return
	if not n in PLAIN and _t - float(_when.get(n, -1.0)) < 0.12: return
	_when[n] = _t
	if n in PLAIN: _lance(n, linear_to_db(maxf(vol, 0.001)), pitch, "Master"); return
	if n == "land": _recoit(vol); return
	if n == "whoosh" and _s != null and not _s.grounded: n = "air"
	_choc(n, vol, pitch)

func _choc(n: String, vol: float, pitch := 1.0) -> void:
	_lance(n, linear_to_db(maxf(vol, 0.001)) + float(DOSE[n]) + randf_range(-1.2, 0.6), pitch * randf_range(0.93, 1.07) * lerpf(1.04, 0.97, clampf(vol, 0.0, 1.0)), "Chocs")      # un petit choc est aussi un peu plus clair

func _lance(n: String, db: float, pitch: float, bus: String) -> void:
	var v: Array = shots[n]; var i := randi() % v.size()
	if v.size() > 1 and i == _last[n]: i = (i + 1) % v.size()
	_last[n] = i
	var p: AudioStreamPlayer = _pool[0]
	for q in _pool:
		if not q.playing: p = q; break
		if q.get_playback_position() > p.get_playback_position(): p = q      # tout est pris : le plus ancien laisse sa place
	p.stream = v[i]; p.bus = bus; p.volume_db = db; p.pitch_scale = pitch * (1.0 if bus == "Master" else lerpf(0.75, 1.0, _sl)); p.play()

## skis (ou corps) qui rencontrent la neige : effleurée, franche ou lourde selon le choc encaissé, « flouf » sourd dans la poudreuse
func _recoit(vol: float) -> void:
	if _s == null: _choc("land", vol); return
	if _s.crash_t > 0.0: _choc("roule", vol); return
	var saut := _vol < 0.0 or _vol < 0.12; var f := clampf(maxf(-_s.compress, 0.0) if saut else vol * 0.7, 0.0, 1.0); var mou := clampf(1.0 - _s.on_piste, 0.0, 1.0) if _s.on_rock == 0 else 0.0
	var v := vol if not saut else lerpf(0.30, 1.0, smoothstep(0.05, 0.75, f)) * lerpf(0.55, 1.0, vol)      # d'abord la hauteur de chute, un peu la vitesse
	if mou > 0.5:
		_choc("flouf", v * lerpf(0.7, 1.0, f), lerpf(1.12, 0.92, f))
		if f > 0.7: _choc("lourd", v * 0.35)
	elif f < 0.30: _choc("pose", v)
	elif f < 0.72: _choc("land", v)
	else: _choc("lourd", v)

## bruit d'une chute, selon ce qu'on a heurté
func crash(what: String, force: float) -> void:
	var f := 0.35 + 0.6 * force; play("crash", f)
	if _s != null and _s.on_piste < 0.5: play("flouf", 0.4 + 0.5 * force)
	if what.begins_with("Sapin"): play("tree", 0.6 + 0.4 * force)
	elif what.begins_with("Rocher") or what.contains("roche"): play("rock", 0.5 + 0.5 * force)
	elif what.begins_with("Pylône") or what.begins_with("Barrière"): play("metal", 0.5 + 0.5 * force)
	elif what.begins_with("Bâtiment") or what.begins_with("Cabane") or what.begins_with("Gare") or what.begins_with("Arche"): play("wood", 0.5 + 0.5 * force)
	elif what.begins_with("Filet"): play("net", 0.9)

func toggle_mute() -> void:
	muted = not muted
	if muted:
		for p in _pool: p.stop()
		lieux.coupe()

## appelé à chaque image
func update(dt: float, s: Skier, frozen: bool, lift: float, crowd: Array, cam: Vector3) -> void:
	_t += dt; _s = s
	var speed := s.speed(); var chute := s.crash_t > 0.0; var g := s.grounded and not chute and not frozen; var on := s.on_piste; var rock := s.on_rock > 0; var neige := g and not rock
	_vol = maxf(0.0, _vol) + dt if s.grounded else minf(0.0, _vol) - dt
	var vn := clampf(speed / 31.0, 0.0, 1.0); var v8 := clampf(speed / 7.0, 0.0, 1.0); var fast := clampf(speed / 28.0, 0.0, 1.0)
	var cres := 0.10 + 0.90 * pow(vn, 1.2)      # crescendo : la glisse grandit régulièrement jusqu'à 110 km/h
	_scan -= dt
	if _scan <= 0.0:                      # épicéas autour : leur souffle, et un vent un peu coupé
		_scan = 0.4; var k := 0
		for a in 6: if s.forest.nearest(s.pos.x + cos(a * 1.05) * 9.0, s.pos.z + sin(a * 1.05) * 9.0, 7.0).i >= 0: k += 1
		_trees_goal = k / 6.0
	_trees = move_toward(_trees, _trees_goal, dt * 0.8)
	# creux et bosses : la neige crisse quand les skis s'écrasent, se tait quand ils s'allègent
	if dt > 0.0:
		var acc := clampf((s.vel.y - _vy) / maxf(dt, 0.004) / 14.0, -1.0, 1.0) if neige and _vol > 0.05 else 0.0; _vy = s.vel.y
		_presse += (acc - _presse) * minf(1.0, dt * (22.0 if acc > _presse else 9.0))
	var bump := clampf(_presse * (0.55 + 0.9 * s.mogul) + clampf(s.compress, 0.0, 1.0) * 0.25, -0.6, 1.3)
	_creux -= dt
	if neige and s.mogul > 0.3 and _presse > 0.40 and _creux <= 0.0 and not muted: _creux = 0.28; _choc("pose", clampf(_presse, 0.0, 1.0) * lerpf(0.15, 0.55, fast))      # dans les bosses, chaque creux se marque d'un petit coup sourd
	var appui := clampf(absf(s.lean) / 0.70, 0.0, 1.0); var edge := clampf(s.carve * 1.15, 0.0, 1.0) * (0.35 + 0.65 * appui); var skid := clampf(maxf(s.skid, s.brake), 0.0, 1.0)      # l'angle des skis et ce qu'ils portent
	_edge += (edge - _edge) * minf(1.0, dt * 9.0)
	var froid := smoothstep(1500.0, 2200.0, s.pos.y); var raide := clampf(-s.vel.y / maxf(speed, 3.0), 0.0, 1.0)      # en bas la neige est molle ; en haut, dans le raide, elle est dure par plaques
	_dure += ((froid * smoothstep(0.26, 0.60, raide + 0.20 * sin(s.pos.x * 0.031) * sin(s.pos.z * 0.043)) * on * (1.0 - s.mogul)) - _dure) * minf(1.0, dt * 3.0)
	var vite := smoothstep(7.0, 21.0, speed); var mol := (1.0 - froid) * 0.85; var plat := v8 * cres * on * (1.0 - 0.55 * maxf(_edge, skid)) * (1.0 + bump) if neige else 0.0
	_open.cutoff_hz = lerpf(_open.cutoff_hz, 2600.0 + 8500.0 * pow(vn, 1.1) + 2500.0 * maxf(_edge, skid) if s.grounded else 5200.0, minf(1.0, dt * 6.0))
	_pan.pan = lerpf(_pan.pan, clampf(s.lean, -1.0, 1.0) * 0.22 if g else 0.0, minf(1.0, dt * 5.0))
	lieux.update(dt, s, frozen, muted, lift, _trees, cam); var fond := 1.0 - (0.70 if lieux.ici == "foret" else 0.55) * lieux.part      # le vent de fond laisse la place au lieu
	var village: float = lieux.part if lieux.ici == "gens" else 0.0
	_echo.wet = lerpf(_echo.wet, lerpf(lerpf(0.075, 0.025, _trees), 0.10, village), minf(1.0, dt * 2.0)); _echo.damping = lerpf(0.65, 0.92, _trees)
	var assis := not s.assis.is_empty()
	var target := {
		"glisse": plat * sqrt((1.0 - vite) * (1.0 - mol)),
		"file": plat * sqrt(vite * (1.0 - mol)),
		"molle": plat * sqrt(mol),
		"carre": (_edge * v8 * (0.35 + 0.65 * on) * cres * (1.0 - 0.35 * skid) * (1.0 + bump)) if neige else 0.0,
		"derape": (skid * (0.30 + 0.70 * on) * pow(clampf(speed / 27.0, 0.0, 1.0), 1.05)) if neige else 0.0,      # le freinage s'éteint avec la vitesse
		"dure": (_dure * (0.25 + 0.75 * maxf(_edge, skid)) * v8 * cres) if neige else 0.0,
		"poudre": ((1.0 - on) * clampf(speed / 6.0, 0.0, 1.0) * (0.12 + 0.88 * cres) * (0.62 + 0.45 * maxf(_edge, skid) + bump)) if neige else 0.0,
		"corps": clampf(speed / 9.0, 0.0, 1.0) * float(s.pos.y - s.hf.height(s.pos.x, s.pos.z) < 0.9) if chute and not frozen else 0.0,
		"rail": (0.45 + 0.55 * fast) * v8 * (0.80 + 0.20 * absf(sin(s.rail_side))) if s.riding and not frozen else 0.0,
		"pierre": (0.4 + 0.6 * fast) * v8 if g and rock else 0.0,
		"cable": 1.0 if assis and not frozen else 0.0,
		"vent": 0.0 if frozen or assis else pow(vn, 1.7) * (0.62 if s.grounded else 0.85) * (1.0 - 0.25 * _trees) + 0.12 * smoothstep(2550.0, 3150.0, s.pos.y) * (0.75 + 0.25 * sin(_t * 0.7) * sin(_t * 0.31)),      # là-haut, il souffle même à l'arrêt
		"souffle": 0.0 if frozen or assis else pow(clampf((speed - 8.0) / 24.0, 0.0, 1.0), 1.6) * (0.75 if s.grounded else 1.0),
		"montagne": (1.0 - 0.5 * fast) * fond,
		"arbres": _trees * (1.0 - 0.4 * fast) * (lieux.part if lieux.ici == "foret" else 0.0),      # silence feutré, plus sourd que dehors
	}
	_sl = lerpf(_sl, slow, minf(1.0, dt / maxf(slow, 0.2) * 8.0)); var low := lerpf(0.62, 1.0, clampf((_sl - 0.36) / 0.64, 0.0, 1.0))
	var saut := not s.grounded and not chute
	for n in GAINS:
		var tg: float = target[n] * float(GAINS[n]); var k := 1.5 if n in LENTS else (9.0 if tg > gains[n] else (16.0 if saut and n != "vent" and n != "souffle" else 7.0))      # tout entre et sort en fondu ; au décollage, la neige se tait vite
		gains[n] += (tg - gains[n]) * minf(1.0, dt * k)
		var p: AudioStreamPlayer = loops[n]; var silent: bool = muted or gains[n] < 0.0015
		p.volume_db = -80.0 if silent else linear_to_db(gains[n])
		if p.stream_paused != silent:
			if not silent and _t > 0.5: p.seek(randf() * p.stream.get_length() * 0.95)      # jamais repris au même endroit
			p.stream_paused = silent
	loops["glisse"].pitch_scale = (0.88 + clampf(speed / 60.0, 0.0, 0.25)) * low
	loops["file"].pitch_scale = (0.84 + clampf(speed / 90.0, 0.0, 0.36)) * low
	loops["molle"].pitch_scale = (0.82 + clampf(speed / 80.0, 0.0, 0.38)) * low
	loops["carre"].pitch_scale = (0.80 + clampf(speed / 90.0, 0.0, 0.30) + 0.08 * _edge) * low
	loops["derape"].pitch_scale = (0.74 + clampf(speed / 60.0, 0.0, 0.38)) * low
	loops["dure"].pitch_scale = (0.85 + clampf(speed / 90.0, 0.0, 0.30)) * low
	loops["poudre"].pitch_scale = (0.82 + clampf(speed / 70.0, 0.0, 0.38)) * low
	loops["corps"].pitch_scale = (0.85 + clampf(speed / 60.0, 0.0, 0.30)) * low
	loops["rail"].pitch_scale = (0.82 + clampf(speed / 50.0, 0.0, 0.40)) * (1.0 if s.rail.is_empty() or not s.rail.box else 0.72) * low
	loops["vent"].pitch_scale = (0.80 + clampf(speed / 60.0, 0.0, 0.5)) * low
	loops["souffle"].pitch_scale = (0.85 + clampf(speed / 70.0, 0.0, 0.45)) * low
	_low.cutoff_hz = lerpf(_low.cutoff_hz, 1800.0 if frozen else (20000.0 if low > 0.97 else 5200.0 * low), minf(1.0, dt * 6.0))
	# le skieur le plus proche : on l'entend passer
	var best := 40.0; var w = null
	for q in crowd:
		var d: float = (q.pos as Vector3).distance_to(cam)
		if d < best and q.pos != Vector3.ZERO: best = d; w = q
	if w != null: _other.global_position = _other.global_position.lerp(w.pos, minf(1.0, dt * 12.0)) if _other.global_position.distance_to(w.pos) < 6.0 else w.pos
	var ov: float = 0.0 if w == null or frozen or muted else clampf((w.vel as Vector3).length() / 10.0, 0.0, 1.0) * 0.6
	_other.volume_db = linear_to_db(maxf(ov, 0.0001)); _other.stream_paused = ov < 0.01
