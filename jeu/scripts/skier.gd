## Physique de glisse (portée du jeu web) : carving limité par l'adhérence, dérapage, frottements,
## schuss, chasse-neige, sauts, chocs dosés (glisser, vaciller, tomber), chutes confiées à Ragdoll. Pas fixe de 1/120 s.
## Repère : X = est, Z = sud, Y = haut ; cap (yaw) = atan2(x, z).
class_name Skier
extends RefCounted

const G := 9.81
const GV := G * 1.05            # pesanteur en l'air, un peu plus forte : il s'envolait trop (demandé le 2026-12-24)
const DETENTE := 0.975         # jambes : 5 % de hauteur en moins
const SLOPE_BOOST := 1.45     # réglage de jeu : la pente « tire » plus que dans la réalité
const BOOST_LENT := 1.18      # la même chose à petite vitesse : l'élan se construit
const DERAPE := 0.85          # flèche et frein ensemble, skis en travers et vite : part du freinage des spatules perdue, car les carres freinent déjà (sinon il s'arrêtait en 16 m depuis 70 km/h)
const VIF := 1.15              # carres : ce qu'elles tiennent en plus à grande vitesse, pour que le virage reste aussi vif (« les virages devraient être toujours vifs », 2027-01-01). Contrôle : tests/virages.gd
const ARRET := 0.77           # plus raide que 40° : pas d'arrêt possible

var hf: HeightField
var mask: Mask
var forest: Forest
var rocks: Rocks
var station: Station
var solids: Solids
var parc: Parc
var rail := {}                   # rail ou box sous les skis (snowpark)
var riding := false
var rail_u := 0.0                # avancée le long du rail (m)
var rail_v := 0.0                # vitesse le long du rail
var rail_side := 0.0             # angle des skis avec le rail : 0 droit, ±PI/2 en travers
var equi := 0.0                  # équilibre sur un rail ou un câble : -1 il tombe à gauche .. 1 à droite
var _equi_v := 0.0
var rail_info := {}              # dernier rail : nom, points, longueur
var _rail := {}
var _rail_no := 0.0
var _toit := {}                  # passage sur un ou plusieurs toits, compté une fois revenu sur la neige : nom, temps, longueur, nombre
var _mou := 0.0                  # tombé d'un toit ou d'un câble : la neige pardonne une chute plus haute (m/s)
var pivot := false               # posé à l'envers à bonne allure : les skis pivotent à plat, l'élan est gardé
var mogul := 0.0              # champ de bosses sous les skis (0..1)
var on_rock := 0               # matière sous les skis : 0 neige, 1 roche, 2 toit enneigé, 3 dessus d'un objet
var pos := Vector3.ZERO
var vel := Vector3.ZERO
var yaw := 0.0
var grounded := true
var air_time := 0.0
var crash_t := 0.0
var crash_msg := ""
var lean := 0.0
var skid := 0.0
var carve := 0.0
var on_piste := 1.0
var compress := 0.0
var normal := Vector3.UP
var tuck := 0.0
var brake := 0.0
var push := 0.0
var t := 0.0
var plant := 1.0
var plant_side := 0
var events: Array[String] = []
var _jump_held := false
var _turn_sign := 0
var _edge_loss := 0.0
var _warned := false
const RISE := 1.0              # durée du relevé
var doll: Ragdoll = null       # le corps, pendant une chute
var rising := false
var heurt := Vector3.ZERO     # choc de côté encaissé debout (m/s, vers où il est repoussé) : lu puis remis à zéro par Vivant
var choc_vu := 0.0             # force du dernier choc à la réception (m/s) : lue puis remise à zéro par l'image, pour l'amorti
var wobble := 0.0              # déséquilibre 0..1
var safe := 0.0                # un instant sans nouvelle chute après s'être relevé
var force := 1.0               # violence de la dernière chute 0..1
var thud := 0.0
var _thud_ref := 0.0            # après un choc, le suivant doit être franc : un corps coincé ne tambourine pas
var _skip := false
const EDGE := 60.0              # bande interdite au bord du terrain détaillé (m)
var _branch := 0.0
var feuilles := 0.0              # part du feuillage traversée en ce moment (0 à 1)
const CORPS := 0.24               # demi-largeur du corps contre un tronc
var near_i := -1                 # sapin en train d'être frôlé
var near_d := 0.0
var jolt_free := 1.2            # petits gradins amortis par les genoux (m/s)
var jolt_max := 7.0
var _jolt := 0.0                # chocs récents contre une face de rocher
var shaken := -1                # dernier sapin secoué
var over := 0.0               # braquage forcé trop longtemps à haute vitesse : la carre dérape
var takeoff := Vector3.ZERO
var spin := 0.0
# --- poudreuse
var floaty := 0.0              # 0 enfoncé .. 1 les skis déjaugent
var deep := 0.0                # hors-piste sous les skis (0..1), lissé
var sink := 0.0                # enfoncement affiché (m)
var rhythm := 0                # virages enchaînés en cadence
var _since := 9.0              # temps depuis le dernier changement de côté
# --- figures : rotation (←→), salto (↑ avant, ↓ arrière, appuyés une fois en l'air), grab (Espace en l'air)
var flip := 0.0                # angle du salto (rad), + vers l'avant ; 0 debout
var flip_way := 0
var eta := 0.0                 # temps restant avant le sol
var big := false               # saut assez long pour une figure
var meant := false             # rotation voulue
var spin_v := 0.0              # vitesse de rotation (rad/s)
var grab := 0.0                # 0..1, main sur le ski
var grab_kind := 0             # numéro dans GRABS
var grabs := {}                # grabs tenus pendant ce saut : numéro -> secondes
var _flips := 0.0              # total de salto du saut (rad)
var _hold_flip := 0.0
var flip_v := 0.0              # vitesse du salto (rad/s, positive dans son sens)
var reste := false             # à partir du deuxième salto (ou d'un cork de plus d'un tour), l'élan ne s'arrête pas tout seul : un reste de rotation le fait passer la verticale, la touche inverse le redresse
var amorce := 0.0              # salto demandé sans assez d'air : il se lance (groupé vers l'avant, cambré vers l'arrière), puis y renonce -1..1
var assiette := 0.0            # hors salto, ↑ ou ↓ penchent les spatules en l'air (rad, positif = spatules vers le bas)
var sol := Vector3.UP          # pente de l'endroit où il va se poser
var _fresh := {}               # touches relâchées depuis le décollage
var _tenu := 0.0               # depuis quand ↑ ou ↓ est tenu dans le même sens
var _tenu_s := 0.0
var _tape := 0.0               # appui bref sur ↑ ou ↓ : ce qu'il en reste à faire durer
var _tape_s := 0.0
var _grab_n := 0
var _grab_app := false
var _grab_nou := false
var _grab_v := 0               # le même compte, pour V
var _hang := 0.0               # secoué par les bosses
var _shakes := 0
var _cap_vir := 0.0             # direction au début du virage en cours
var _bos_h := -9.0              # neige sous les skis au pas précédent (bosse seule), sa vitesse de montée, et le plus bas de celle-ci
var _bos_v := 0.0
var _bos_bas := 0.0
var _sauts := 0                # sauts enchaînés d'une bosse à l'autre
var jump_info := {}           # dernier saut : durée, longueur, rotation
var _stuck := 0.0
var _popped := false
var _appui := 9.0              # depuis quand Espace est tenu dans ce saut (s) ; 9 : depuis avant le décollage
var _need_release := false     # Espace encore tenu après le décollage : pas de second saut à la réception
var switch := false            # en arrière : les skis glissent talons devant ; on y entre et on en sort par un demi-tour en l'air
var _sw0 := false              # parti en arrière pour ce saut
var _stand := false            # demi-tour sur place, presque à l'arrêt
var _stand_to := 0.0
var _push_free := true         # ↑ relâchée depuis la réception
var _pop_v := 0.0              # impulsion des jambes pour ce saut (m/s)
var _elan := 1.0               # vitesse disponible au décollage pour tourner 0..1
var _prise := 1.0              # vraie prise d'air 0..1 : ce que le terrain ou la pente ajoute aux jambes
var mogul_turns := 0           # virages enchaînés en cadence dans les bosses
var mogul_run := 0             # nombre de virages de la dernière série terminée (événement « moguls »)
var _work := 0.0               # les jambes travaillent : virages récents 0..1
var _out := 0.0                # temps passé hors des bosses
var boule := 0.0               # ramassé sur le grab après un tour et demi, ou un premier salto : il tourne de plus en plus vite 0..1
var _demi := -1                 # demi-tours comptés à la réception (-1 : en l'air) : le nom dit toujours comme on est vraiment posé
var _travers := false           # quitté un rail ou un box skis en travers
var assis := {}                 # assis sur un télésiège : le siège (station.nacelle) ; {} sinon
var assise := 0.0               # 0 debout .. 1 assis (pose)
var _hisse := false            # en train de se hisser sur un bord de toit
var _free := 0.0              # quelques instants sans obstacles pour sortir d'un blocage

func _init(h: HeightField, m: Mask, f: Forest) -> void:
	hf = h; mask = m; forest = f

## sol sous (x, z) : la neige, ou ce qui dépasse d'elle (dalle, paroi, toit) sans être plus haut qu'une marche
func _h(x: float, z: float) -> float:
	var g := hf.height(x, z)
	if solids == null or not solids.near(x, z): return g
	return maxf(g, solids.ground(x, z, pos.y + 0.35)[0])

func _n() -> Vector3:
	on_rock = 0
	if solids != null and solids.near(pos.x, pos.z):
		var g: Array = solids.ground(pos.x, pos.z, pos.y + 0.35)
		if g[0] > hf.height(pos.x, pos.z) + 0.01:
			on_rock = g[1]; mogul = 0.0; var e := 0.35; var lim := 0.6
			var vide := on_rock >= 2 and solids.nom == "Quai"                     # quai : le vide d'à côté n'incline pas du tout (il faisait dévier)
			for pas in 2:
				var f := func(x: float, z: float) -> float: var q := _h(x, z); return g[0] if vide and q < g[0] - 0.3 else clampf(q, g[0] - lim, g[0] + lim)       # au bord d'une dalle, la chute n'incline pas le skieur
				var n := Vector3(f.call(pos.x - e, pos.z) - f.call(pos.x + e, pos.z), 2.0 * e, f.call(pos.x, pos.z - e) - f.call(pos.x, pos.z + e)).normalized()
				if vide or on_rock < 2 or vel.dot(n) >= 0.0: return n
				vide = true                                                          # arête abordée de face (toit, table) : à plat, sinon elle sert de tremplin
	mogul = hf.bumpy(pos.x, pos.z)
	if mogul <= 0.02: return hf.normal(pos.x, pos.z)
	return hf.base_normal(pos.x, pos.z).lerp(hf.normal(pos.x, pos.z, 0.9), 1.0 - 0.6 * mogul).normalized()      # les jambes avalent une partie de la bosse

## rotation du salto : autour d'un axe horizontal en travers du vol
func _flip_basis(a := flip) -> Basis:
	if absf(a) < 0.001: return Basis()
	var h := Vector3(vel.x, 0, vel.z)
	if h.length() < 0.5: h = Vector3(sin(yaw), 0, cos(yaw))
	return Basis(Vector3.UP.cross(h.normalized()), -a if _sw0 else a)      # avant et arrière se comptent depuis le corps

## cap de la course (les spatules, ou les talons en arrière)
func heading() -> float: return wrapf(yaw + PI, -PI, PI) if switch else yaw

## le corps tourne-t-il le dos à la pente en ce moment ? (pose et regard)
func facing_back() -> bool:
	if grounded or riding: return switch
	if absf(spin) < 0.6: return _sw0
	return eta < 0.5 and sin(yaw) * vel.x + cos(yaw) * vel.z < -0.3 * Vector2(vel.x, vel.z).length()

func speed() -> float:
	return vel.length()

func place(x: float, z: float, y_aw: float) -> void:
	_jolt = 0.0
	hf.sous = false; pos = Vector3(x, hf.height(x, z), z)
	vel = Vector3.ZERO
	yaw = y_aw
	grounded = true
	crash_t = 0.0; elans.clear(); elan_k = 1.0; _faites.clear()
	doll = null; rising = false; wobble = 0.0; safe = 0.0
	lean = 0.0; skid = 0.0; compress = 0.0
	_edge_loss = 0.0; _jump_held = false; over = 0.0; _stuck = 0.0; _free = 0.0; _hisse = false; spin = 0.0; _need_release = false
	assiette = 0.0; flip = 0.0; flip_way = 0; grab = 0.0; spin_v = 0.0; _hang = 0.0; _shakes = 0; _bos_h = -9.0; _bos_v = 0.0; _bos_bas = 0.0; riding = false; pivot = false; _stand = false; switch = false; _sw0 = false; mogul_turns = 0; _work = 0.0; _piv = 0.0; _toit = {}; _mou = 0.0
	_popped = false; meant = false; floaty = 0.0; sink = 0.0; deep = 0.0; rhythm = 0; _since = 9.0; _lache(); assise = 0.0; equi = 0.0

## chute : le corps part avec l'élan qu'il avait (v), plus une poussée en haut (buste) ou en bas (skis arrêtés net)
func _crash(msg: String, v := Vector3.INF, high := Vector3.ZERO, low := Vector3.ZERO) -> void:
	riding = false; _toit = {}; _lache(); _popped = false      # sinon la première bosse après une chute en l'air compterait comme un saut préparé
	_jolt = 0.0
	if crash_t > 0.0: return
	elans.clear(); elan_k = 1.0                    # une chute efface l'élan des figures
	if v == Vector3.INF: v = vel
	crash_t = RISE; crash_msg = msg; wobble = 0.0; rising = false; _skip = false
	var f := Vector3(sin(yaw), 0, cos(yaw)); f = (f - normal * f.dot(normal)).normalized()
	var turn := _flip_basis(); var c := normal * 0.95
	force = clampf((v.length() + high.length() + low.length()) / 22.0, 0.25, 1.0)
	doll = Ragdoll.new(hf, pos + c - turn * c, (Basis(Vector3(v.x, 0, v.z).normalized(), equi * 0.62) if absf(equi) > 0.3 and v.length() > 1.0 else Basis()) * turn * Basis(normal.cross(f), normal, f) * Basis(Vector3.BACK, -lean * (0.8 if not switch else -0.8)), v, clampf(0.8 * tuck + 0.7 * minf(1.0, absf(flip)), 0.0, 0.9)); doll.renverse = absf(flip) > 0.5; flip = 0.0; flip_way = 0; grab = 0.0; switch = false; _sw0 = false; pivot = false; _stand = false; mogul_turns = 0; _hang = 0.0; _shakes = 0
	doll.push(high, low)
	if v.length() > 24.0: doll.release()              # au-dessus de 85 km/h, plus rien ne tient ; en dessous, chaque fixation lâche quand son ski force (Ragdoll._fixations)
	events.append("crash")

## déséquilibre : on perd de la vitesse et de la précision un instant, puis on se rattrape
func _stagger(k: float) -> void:
	if wobble < 0.35: events.append("stagger")
	wobble = maxf(wobble, clampf(k, 0.3, 1.0))

func _fall(dt: float, inp: Dictionary) -> void:
	grounded = true; skid = minf(1.0, speed() / 8.0); carve = 0.0; tuck = 0.0; brake = 0.0; push = 0.0; compress = 0.0; over = 0.0
	if not rising:
		var y0 := pos.y; doll.step(dt, self)
		vel = doll.vel; pos = Vector3(doll.com.x, 0, doll.com.z)
		pos.y = doll.com.y - 0.3; var g := _h(pos.x, pos.z)
		_bas = lerpf(_bas, clampf(doll.com.y - g, 0.1, 0.95), 1.0 - exp(-12.0 * dt)) if doll.t > 0.02 else doll.com.y - y0; pos.y = doll.com.y - _bas; normal = hf.normal(pos.x, pos.z)
		if station != null: station.props.touch(self, dt)
		_thud_ref = maxf(0.0, _thud_ref - 8.0 * dt)
		if doll.thud > 3.0 + _thud_ref and doll.t > 0.15: thud = doll.thud; events.append("thud"); _thud_ref = _thud_ref * 0.5 + thud * 1.2
		doll.thud = 0.0
		# une nouvelle pression sur Espace ou schuss, une fois ralenti, abrège l'attente
		var key: bool = inp.jump or inp.push > 0.5
		if not key: _skip = true
		var hurry: bool = _skip and key and doll.t > 0.9 and vel.length() < 9.0
		var pose: bool = doll.down > 1 or doll.t > 15.0             # on ne se relève pas en plein vol
		if pose and (doll.calm > 0.3 or hurry or (doll.t > 4.5 and vel.length() < 4.0) or (doll.t > 7.0 and vel.length() < 9.0) or doll.t > 10.0):
			rising = true; pos.y = g; _debout = _place_libre(); vel = Vector3.ZERO; lean = 0.0; yaw = _way_out(); safe = 1.2; events.append("rise")
		return
	if _debout != Vector3.INF: pos = pos.move_toward(_debout, dt * maxf(2.0, 2.5 * pos.distance_to(_debout)))
	crash_t -= dt * (1.5 if inp.push > 0.5 or inp.jump else 1.0)
	if crash_t <= 0.0:
		crash_t = 0.0; _releve = t; doll = null; rising = false; _jump_held = false; _need_release = inp.jump; _stuck = 0.0; _edge_loss = 0.0
		if _debout == Vector3.INF: _free = 2.5                     # aucune place autour : quelques instants sans obstacle pour en sortir
		else: pos = _debout

## où se remettre debout : ici, sinon la place libre la plus proche (ni dans un rocher, un mur ou un tronc, ni sous un toit bas) ; INF : aucune
var _ancre := Vector3.ZERO
var _ancre_t := 0.0
var _aide_p := Vector3.INF      # dernier endroit où un blocage a été défait
var _aide_t := -99.0
var _releve := -9.0            # instant où il s'est remis debout : pendant 6 s, un blocage se défait bien plus vite
var _debout := Vector3.INF
var _bas := 0.95               # hauteur du corps au-dessus de ses pieds pendant la chute, lissée : la caméra ne saute pas quand il passe sur un rocher
func _place_libre() -> Vector3:
	for r: float in [0.0, 0.4, 0.8, 1.2, 1.7, 2.3, 3.0, 4.0, 5.5]:
		for k in (1 if r == 0.0 else 12):
			var o := Vector2.from_angle(atan2(normal.z, normal.x) + (k + 1) / 2 * (1 if k % 2 == 0 else -1) * TAU / 12.0) * r; var x := pos.x + o.x; var z := pos.z + o.y      # vers l'aval d'abord
			var y := _h(x, z)
			if absf(y - pos.y) > 0.6 + r or not _tient(x, y, z): continue
			var ok := true                                     # jamais de l'autre côté d'un mur
			if solids != null:
				for u in ceili(r / 0.5): var q := Vector2(pos.x, pos.z) + o * ((u + 0.5) / ceilf(r / 0.5)); ok = ok and (u == 0 or solids.wall(q, 0.05, maxf(y, pos.y) + 0.5, maxf(y, pos.y) + 1.1).is_empty())      # à hauteur de hanches : tombé entre une machine et la coque d'une gare, il en ressort courbé
			if ok: return Vector3(x, y, z)
	return Vector3.INF

func _tient(x: float, y: float, z: float) -> bool:
	var tr := forest.nearest(x, z, 3.0)
	if tr.i >= 0 and tr.d < tr.rad + 0.25: return false
	if rocks != null:
		for up in [0.68, 1.25]: if rocks.probe(Vector3(x, y + up, z), 0.34).length() > 0.02: return false
	return solids == null or solids.wall(Vector2(x, z), 0.45, y + 0.3, y + 1.8).is_empty() and solids.plafond(x, z, y + 0.5) > y + 1.9 and solids.cliff(x, z) < y + 0.4

## on ne se relève jamais dans un mur : juste à côté
func _sors() -> void:
	if solids == null: return
	for i in 8:
		var h := solids.wall(Vector2(pos.x, pos.z), 0.35, pos.y + 0.3, pos.y + 1.7)
		if h.is_empty(): return
		pos.x = h[0].x; pos.z = h[0].y; pos.y = _h(pos.x, pos.z)

## se relève tourné vers la pente, ou vers le passage libre le plus proche
func _way_out() -> float:
	var base := atan2(normal.x, normal.z) if normal.y < 0.998 else yaw
	var best := base; var loin := 0.0
	for o in [0.0, 0.6, -0.6, 1.2, -1.2, 1.8, -1.8, 2.5, -2.5, PI]:
		var ok := true
		for d in [0.8, 1.5, 3.0, 5.0, 7.5]:
			var x: float = pos.x + sin(base + o) * d; var z: float = pos.z + cos(base + o) * d
			if forest.nearest(x, z, 3.0).d < 1.5 or (rocks != null and rocks.probe(Vector3(x, hf.height(x, z) + 0.6, z), 0.7) != Vector3.ZERO) or (solids != null and solids.wall(Vector2(x, z), 0.8, pos.y - 1.0, pos.y + 1.5).size() > 0): ok = false; break
			if d > loin: loin = d; best = base + o                          # rien d'entièrement libre : le côté le plus dégagé
		if ok: return base + o
	return best

## inp : steer (-1 gauche … 1 droite), tuck, brake, push (0..1), jump (bool)
func step(dt: float, inp: Dictionary) -> void:
	if hf.tunnel != null: hf.tunnel.suit(self)
	t += dt; var fs: float = inp.get("flip", 0.0); fs = signf(fs) if absf(fs) > 0.5 else 0.0
	_tenu = _tenu + dt if fs != 0.0 and fs == _tenu_s else 0.0; _tenu_s = fs
	plant = minf(1.0, plant + dt / 0.45)
	var tourne := smoothstep(0.15, 0.6, absf(inp.steer)) * smoothstep(6.0, 12.0, speed()) * (1.0 if grounded and not riding else 0.0)      # en schuss, il se relève de lui-même pour tourner (↑ peut rester tenu) : le virage est vif, et c'est l'air sur le corps redressé qui freine
	tuck += (inp.tuck * (0.3 if switch else 1.0) * (1.0 - 0.6 * tourne) - tuck) * minf(1.0, dt * 6.0)
	brake += (inp.brake - brake) * minf(1.0, dt * 8.0)
	push += ((1.0 if inp.push > 0.0 and speed() < 13.0 else 0.0) - push) * minf(1.0, dt * 5.0)

	wobble = maxf(0.0, wobble - dt / 0.9)
	safe = maxf(0.0, safe - dt)
	if crash_t > 0.0: _fall(dt, inp); return
	_rail_no = maxf(0.0, _rail_no - dt)
	if riding: _slide(dt, inp, inp.steer); return
	equi *= exp(-dt * 6.0)
	assise = move_toward(assise, 0.0 if assis.is_empty() or assis.s > assis.l.half - 2.2 else 1.0, dt / 0.40)
	if not assis.is_empty(): _telesiege(dt, inp); return
	if station != null and _rail_no <= 0.0 and _assoir(dt, inp): return

	var on_p := mask.piste(pos.x, pos.z)
	on_piste = on_p
	var steer: float = inp.steer * (1.0 - 0.35 * wobble)

	if grounded:
		var n := _n()
		normal = n; _sur_toit(dt)
		flip = 0.0; flip_way = 0; spin_v = 0.0; grab = maxf(0.0, grab - dt * 6.0)
		var d := Vector3(sin(yaw), 0, cos(yaw)) * (-1.0 if switch else 1.0)      # sens de la course
		d = (d - n * d.dot(n)).normalized()
		var l := n.cross(d)                                # gauche
		var sp := vel.length()
		var vf := vel.dot(d)
		var vl := vel.dot(l)
		var abs_s := absf(steer)
		var R := 30.5 - 22.0 * abs_s - 4.5 * brake
		var N := G * n.y + maxf(0.0, compress) * 2.0
		var powder := 1.0 - on_p
		var boost := lerpf(lerpf(BOOST_LENT, SLOPE_BOOST, 0.8 * powder), SLOPE_BOOST, smoothstep(5.0, 24.0, sp)) * (1.0 - 0.18 * mogul)      # la vitesse vient en douceur, surtout dans les bosses ; la vitesse de pointe ne change pas
		var grip := (1.25 + 0.35 * abs_s) * (1.0 - 0.06 * powder) * (1.0 - 0.65 * brake * (1.0 - 0.75 * abs_s)) * N * (1.0 + VIF * smoothstep(9.0, 30.0, sp))
		# poudreuse : lent, on s'enfonce et ça freine ; avec de l'élan les skis remontent et ça file
		var fl := smoothstep(3.5, 10.0, sp) * (1.0 - 0.7 * brake)
		floaty += (fl - floaty) * minf(1.0, dt * (2.2 if fl > floaty else 3.5))
		deep += ((powder if on_rock == 0 else 0.0) * (1.0 - mogul) - deep) * minf(1.0, dt * 6.0)
		var rise := smoothstep(0.0, 0.25, _since) * (1.0 - smoothstep(0.25, 0.75, _since))      # allègement entre deux virages
		sink += (deep * (lerpf(0.24, 0.13, floaty) + 0.09 * carve - 0.05 * rise * floaty) - sink) * minf(1.0, dt * 9.0)
		_since += dt
		if _since > 2.6: rhythm = 0
		var yaw_rate := -steer * (absf(vf) / R)
		# virage limité par l'adhérence : à grande vitesse le rayon s'élargit, pas de chute pour un coup de direction
		if absf(vf) > 1.0:
			# les carres doivent fournir le virage ET retenir la gravité de côté : |a_virage - g_côté| <= adhérence
			var lim := grip * (0.95 + 0.6 * brake) * (1.0 + 0.12 * over)
			var g_side := -G * boost * l.y
			yaw_rate = clampf(yaw_rate * vf, minf(g_side - lim, 0.0), maxf(g_side + lim, 0.0)) / vf
		yaw_rate += -steer * 1.9 * maxf(0.0, 1.0 - sp / 9.0)     # pivot à basse vitesse
		yaw_rate += -steer * brake * 1.2                          # dérapage piloté
		if mogul > 0.05: yaw_rate += _pivote_bosse(dt, steer, sp)
		if brake > 0.05 and abs_s > 0.05: yaw_rate *= 1.0 - brake * smoothstep(0.30, 0.60, signf(steer) * vl / maxf(sp, 1.0)) * smoothstep(4.0, 8.0, sp)      # vite, les skis ne passent pas en travers d'un coup : la trajectoire suit, et on contourne au lieu de filer droit
		yaw += yaw_rate * dt
		# doser : un appui à fond et prolongé à plus de 55 km/h fait déraper (vitesse perdue, jamais de chute)
		over = move_toward(over, smoothstep(0.72, 1.0, abs_s) * smoothstep(14.0, 21.0, sp), dt / (0.8 if abs_s > 0.7 else 0.3))
		var a := (Vector3(0, -G, 0) + n * (G * n.y)) * boost; var pente := a.length(); var long := absf(a.dot(d))
		var a_lat := -vl * ((12.0 + 10.0 * smoothstep(9.0, 30.0, sp)) if not pivot else 0.25)      # plus les carres tiennent, moins les skis glissent de côté : un virage vif ne mange pas plus de vitesse qu'un virage mou
		var sk := 0.0
		if absf(a_lat) > grip:
			sk = minf(1.0, (absf(a_lat) - grip) / (grip + 1.0))
			a_lat = signf(a_lat) * grip
		sk = maxf(sk, 0.5 * over)
		a += l * a_lat
		if mogul > 0.05 and brake < 0.5: a += d * (absf(a_lat * vl) / maxf(sp, 2.0) * RENDU * mogul * (1.0 - 2.0 * brake))
		var flat := 1.0 - smoothstep(0.004, 0.012, 1.0 - n.y)        # replat : la glisse se maintient mieux
		var mu := 0.022 * (1.0 - lerpf(0.45, 0.68, on_p) * flat) + 0.03 * powder * (1.0 - 0.7 * floaty) + 0.15 * brake + 0.12 * sk + (0.28 if on_rock == 1 or on_rock == 3 else 0.0)      # les semelles raclent sur la roche
		var mg := mogul * smoothstep(0.03, 0.3, hf.bump(pos.x, pos.z))
		var cda := 0.55 - 0.3 * tuck + 0.25 * brake
		var va := sp / (elan_k * (ARRIERE if switch else 1.0))        # en arrière, l'air et la neige freinent comme s'il allait plus vite : son allure plafonne 15 % plus bas ; avec l'élan d'une figure, l'inverse
		var drag := (mu * N + (0.5 * 1.2 * cda / 42.0) * va * va + powder * ((1.0 - floaty) * (0.2 + 0.22 * va) + floaty * 0.0078 * (1.0 - 0.25 * tuck) * va * va) * (1.0 - mogul) + mg * 0.030 * (1.0 - 0.65 * minf(1.0, mogul_turns / 4.0)) * va * va + mogul * 2.2 * minf(_hang, 2.5) * smoothstep(6.0, 11.0, sp) + 0.012 * pow(maxf(0.0, va - 28.0), 2.0)) * elan_k * elan_k      # chaque bosse avalée coûte de l'élan
		if elan_k > 1.0: a += d * a.dot(d) * (elan_k * elan_k - 1.0)      # même descente, jouée elan_k fois plus vite
		if sp > 0.01:
			a -= vel * (minf(drag, sp / dt) / sp)
		if inp.push > 0.0 and sp < 13.0 and not pivot:
			# presque à l'arrêt : montée en canard, pour toujours pouvoir ressortir d'un creux
			a += d * ((4.0 * (1.0 - sp / 13.0) + 5.0 * maxf(0.0, 1.0 - sp / 3.0)) * inp.push)
		if over > 0.02: a -= vel * (over * 2.6 / maxf(sp, 1.0))
		if brake > 0.05 and sp > 0.01:
			a -= vel * (minf(brake * maxf(5.5 * (1.0 - DERAPE * minf(1.0, abs_s * 1.5) * smoothstep(0.10, 0.45, absf(vl) / maxf(sp, 1.0)) * smoothstep(4.0, 10.0, sp)), (pente + 1.5) * (1.0 - smoothstep(3.0, 8.0, sp)) * float(n.y > ARRET)), sp / dt) / sp)      # lent, freiner arrête pour de bon, sauf dans un vrai mur
		# à l'arrêt complet : en freinant, skis en travers de la pente, ou à plat ; sinon la pente l'emporte
		if sp < 0.9 and inp.push <= 0.0 and inp.tuck < 0.3 and not pivot and on_rock == 0 and n.y > ARRET and (brake > 0.3 or long < 0.6): a = -vel * minf(1.0 / dt, 5.0 / maxf(sp, 0.05))
		vel += a * dt; _elan_step(dt)
		# rampe de roche : l'élan qui bute contre la face se paie, même si les skis montent dessus
		_jolt *= exp(-dt / 0.05)
		if on_rock == 1 or on_rock == 2 and solids.nom == "Quai": _jolt += maxf(0.0, -vel.dot(n) - jolt_free)
		vel -= n * vel.dot(n)
		if _jolt > jolt_max and safe <= 0.0 and on_rock == 2: _crash("Quai !", Vector3(vel.x, minf(vel.y, 1.5), vel.z) * 0.7); return      # talus d'un quai pris trop vite : une chute, pas une catapulte
		if _jolt > jolt_max and safe <= 0.0: _crash("Rocher !", vel * 0.8 + n * 0.8, Vector3.ZERO, -vel * 0.25); return
		if _jolt > 2.4 and wobble < 0.2: vel *= 1.0 - 0.05 * _jolt; _stagger(_jolt / 6.0); events.append("bump")
		if on_rock == 1 or on_rock == 3: sk = maxf(sk, 0.7)
		skid += (maxf(sk, brake * minf(1.0, sp / 6.0)) - skid) * minf(1.0, dt * 10.0)
		carve += (minf(1.0, abs_s * sp / 14.0) * (1.0 - sk) - carve) * minf(1.0, dt * 6.0)
		var sgn := 1 if steer > 0.3 else (-1 if steer < -0.3 else 0)
		if sgn != 0 and sgn != _turn_sign and sp > 2.5:
			if not switch and plant > 0.85: plant = 0.0; plant_side = -1 if sgn > 0 else 1
			if mogul > 0.3: _mogul_turn(d, sp)
			# en cadence dans la poudre, la neige tassée renvoie de l'élan à chaque changement de virage ; un vrai virage charge la neige, un simple frétillement ne rend presque rien
			if deep > 0.5 and _since > 0.55 and _since < 2.4:
				rhythm += 1; vel += d * 1.3 * smoothstep(0.50, 0.95, _since) * floaty * (1.0 - brake) * (1.0 - smoothstep(20.0, 26.0, sp)); events.append("bounce")
			_since = 0.0
		if sgn != 0: _turn_sign = sgn
		if sk > 0.85 and sp > 20.0 and brake < 0.3: _edge_loss += dt
		else: _edge_loss = maxf(0.0, _edge_loss - dt * 3.0)
		if _edge_loss > 0.5 and not _warned:
			_warned = true; events.append("edgewarn")
		if _edge_loss > 0.08: lean += (randf() - 0.5) * 0.12
		if _edge_loss == 0.0: _warned = false
		if _edge_loss > 1.6 and n.y < 0.975:
			_edge_loss = 0.0; _warned = false; _crash("Perte de carre !", vel, vel * 0.10 - n.cross(d) * signf(lean) * 1.8, vel * -0.22)      # les skis mordent, le corps passe par-dessus
		var lat_acc := vf * yaw_rate
		var target_lean := clampf(atan2(lat_acc, G), -0.95, 0.95)
		lean += (target_lean - lean) * minf(1.0, dt * 8.0)
		pos += vel * dt
		var ty := _h(pos.x, pos.z)
		if ty < pos.y - 0.22 - 2.5 * sp * dt: _take_off()                    # bord de dalle ou de toit : on tombe, on ne se téléporte pas
		elif sp > 8.0 and _lifts_off(sp):
			if _jump_held: _pop(n); _need_release = true        # Espace tenu sur la lèvre : l'impulsion part au bon moment
			_take_off()
		elif parc != null and sp > 2.5 and _on_ramp():
			vel.y = maxf(vel.y, 0.0); _take_off()                                   # bout de l'élan d'un rail : même doucement, on passe dessus
		else:
			pos.y = ty if ty - pos.y < 0.04 + 1.1 * sp * dt else pos.y + 0.03 + 0.8 * sp * dt      # une marche se monte en douceur
		if not inp.jump: _need_release = false
		var hold: bool = inp.jump and not _need_release
		if hold and grounded: _jump_held = true
		if hold and grounded: compress = minf(1.0, compress + dt * 3.0)
		if not inp.jump and _jump_held:
			_pop(n); _take_off()
		if not inp.jump: compress *= exp(-dt * 6.0)
	else:
		var sp := vel.length()
		vel.y -= GV * dt
		var cda := 0.5 - 0.25 * tuck
		vel *= 1.0 - (0.5 * 1.2 * cda / 80.0) * sp * dt
		_appui = _appui + dt if inp.jump else 0.0
		_tricks(dt, inp, steer)
		var tw := _spin(dt, steer)
		if inp.jump and not _popped and not _need_release and air_time < 0.15: _pop(normal); _need_release = true; eta = _air_left(); big = big or eta > 0.85; _measure()
		yaw += tw; spin += tw; _suivre_figure()
		air_time += dt
		pos += vel * dt
		lean *= exp(-dt * 3.0)
		if _rail_no <= 0.0 and (parc != null and _catch(dt, parc.rails_at(pos.x, pos.z)) or station != null and _cable(dt)): return
		var ty := _h(pos.x, pos.z)
		if pos.y <= ty:
			var y0 := pos.y; pos.y = maxf(pos.y, ty - 0.3); var n := _n(); var hard := on_rock == 1 or on_rock == 3
			if on_rock == 0 and mogul < 0.05 and (hf.parc == null or not hf.parc_box.has_point(Vector2(pos.x, pos.z))): n = hf.base_normal(pos.x, pos.z)      # bord de piste, aspérité : la neige s'écrase sous lui, un petit talus ne le jette pas de côté (les champs de bosses, si)
			normal = n
			var av := Vector3(vel.x, 0, vel.z)                          # où il allait avant de toucher
			var vn := vel.dot(n)
			var impact := maxf(0.0, -vn)
			vel -= n * vn
			pos.y = minf(ty, minf(pos.y + 0.12, y0 + 0.3))              # arrivé loin sous le bord d'une paroi : le reste se monte en douceur
			grounded = true; _popped = false; _jump_held = false
			compress = -minf(1.0, impact / 9.0); choc_vu = impact
			var d := Vector3(sin(yaw), 0, cos(yaw))
			var hv := Vector3(vel.x, 0, vel.z)
			var hs := hv.length()
			var align := absf(d.dot(hv) / hs) if hs > 1.0 else 1.0
			var turned := (d.dot(hv) < 0.0) if hs > 1.0 else (_sw0 != (roundi(absf(spin) / PI) % 2 == 1))
			switch = turned and (meant or _sw0)                         # demi-tour voulu : il reste en arrière jusqu'au prochain
			_push_free = inp.push < 0.5
			pivot = not switch and hs > 5.0 and air_time > 0.25 and d.dot(hv) < -0.4 * hs      # demi-tour subi : seulement ici, un virage très freiné ne doit pas perdre ses carres
			_demi = roundi(absf(spin) / PI)
			if pivot: _demi -= _demi % 2                                 # demi-tour subi : les skis pivotent, il n'est pas compté
			elif hs > 1.0 and (_demi % 2 == 1) != (switch != _sw0): _demi = maxi(0, _demi + (1 if absf(spin) > _demi * PI and _demi > 0 else -1))
			var up_err := absf(wrapf(flip, -PI, PI))                    # salto : à quel point il lui manque du tour
			if inp.jump: _need_release = _appui > 0.45 or grab > 0.1      # grab encore tenu : pas de saut préparé en se posant ; Espace appuyé juste avant le sol : le saut suivant se prépare
			if up_err > 0.98: _crash("Salto trop court !" if not reste else "Salto trop long !", vel, normal * 0.5); return
			if absf(flip) > PI: _flips += TAU * signf(flip)
			if up_err > 0.45: vel *= 0.82; _stagger(0.8)
			# sur la neige, aucune hauteur n'est perdue d'avance : plus le choc est fort, plus il faut être droit (salto fini) et dans l'axe (skis dans le sens où l'on va)
			var choc := impact - _mou; var vise := maxf(align, absf(d.dot(av)) / av.length()) if av.length() > 3.0 else align      # de très haut, une neige à peine penchée dévie la trajectoire : droit par rapport à celle qu'il avait suffit
			var de_cote := acos(minf(vise, 1.0)) / lerpf(1.6, 1.0, smoothstep(3.0, 9.0, hs))      # presque à la verticale, le sens des skis compte moins
			var ecart := maxf(up_err / _marge(choc, DROIT), de_cote / _marge(choc, AXE)) if choc > 15.0 else 0.0
			if (impact > 10.0 if hard else ecart > 1.0) or (align < 0.64 and hs > 4.5 and air_time > 0.6 if meant and absf(spin) > 2.0 else hs > 8.0 and align < 0.42 and air_time > 0.8):
				var f := vel
				if on_rock >= 2: f.y = minf(f.y, 5.0)                                  # tombé sur le talus d'un quai : il n'est pas relancé vers le ciel
				var penche := up_err / _marge(choc, DROIT) > de_cote / _marge(choc, AXE)
				_crash(("Atterri sur la roche" if on_rock == 1 else "Réception trop violente") if hard and impact > 10.0 else "Réception de travers" if ecart <= 1.0 or not penche else "Salto trop long !" if flip * flip_way > 0.0 and absf(flip) < PI else "Salto trop court !", f + n * minf(2.5, impact * 0.15), f * 0.05, -f * 0.25)
			else:
				var clean := align > 0.94
				vel *= 1.0 - minf(0.25, impact * 0.015) * (0.3 if clean else 1.0)
				if clean and impact < 20.0: vel = vel.normalized() * maxf(vel.length(), hs * 0.985)      # réception dans l'axe : l'élan est gardé
				if impact > 20.0 and not hard: vel *= lerpf(0.72, 0.45, smoothstep(20.0, 34.0, impact)); skid = 1.0; _stagger(1.0)      # parti bien trop fort, mais posé droit : il s'écrase sur ses jambes et sauve le saut de justesse
				elif ecart > 0.55: vel *= 0.82; skid = 1.0; _stagger(0.9)      # posé tout juste : il vacille
				if air_time > 0.7:
					var ecarte := maxf(up_err, acos(minf(align, 1.0)))
					jump_info = {"net": 0.0 if ecart > 0.55 else 1.0 - smoothstep(0.07, 0.38, ecarte), "t": air_time, "d": Vector2(pos.x - takeoff.x, pos.z - takeoff.z).length(), "spin": absf(spin), "clean": clean and up_err < 0.55, "trick": trick()}
					if clean: vel *= 1.03                   # petite récompense pour une réception dans l'axe
					_bonus(jump_info); events.append("jumped")
				if align < 0.74 and hs > 6.0: vel *= 0.72; over = 1.0; skid = 1.0; _stagger(0.7)        # presque de travers : gros dérapage, pas une chute
				if mogul > 0.3 and on_rock == 0 and air_time > 0.22: _pose_bosse(hv, hs, turned)
				if impact > 3.0: events.append("land")
				if impact > (5.5 if hard else 13.5 if clean and up_err < 0.3 else 10.5): _stagger((impact - (4.0 if hard else 8.0)) / 7.0)
				if hs > 2.0 and align > 0.4:
					var target := atan2(hv.x, hv.z)
					var fwd := target if d.dot(hv) >= 0.0 else target + PI
					var err := wrapf(fwd - yaw, -PI, PI)
					if absf(inp.steer) > 0.05 or absf(spin) > 0.05 or absf(err) > 0.35: yaw += err * 0.5      # rien touché : le cap ne bouge pas, ce sont les carres qui ramènent la trajectoire
	# quasi à l'arrêt en arrière, une nouvelle pression sur ↑ : il se retourne pour pousser
	if inp.push < 0.5: _push_free = true
	if switch and grounded and not riding and _push_free and inp.push > 0.5 and speed() < 1.2: switch = false; pivot = true; _stand = true; _stand_to = yaw + PI * (0.98 if _turn_sign <= 0 else -0.98)
	# hors du mode arrière, les skis pivotent dans le sens de la pente ; en arrière, les talons y restent de la même façon
	var hd := heading(); var dd := Vector3(sin(hd), 0, cos(hd))
	var back := grounded and crash_t <= 0.0 and vel.dot(dd) < -1.0
	if not grounded or crash_t > 0.0: _stand = false
	if not grounded or crash_t > 0.0 or (speed() < 3.0 and not _stand): pivot = false
	if back or pivot:
		var tg := atan2(vel.x, vel.z) if not _stand else _stand_to
		var dy := wrapf(tg - hd, -PI, PI)
		yaw += signf(dy) * minf(absf(dy), dt * (6.0 if pivot else 4.0))
		if absf(dy) < 0.25: pivot = false; _stand = false
	# bloqué contre un sapin ou un rocher : après 1,5 s de poussée, on glisse vers l'aval en traversant l'obstacle (jamais un mur : voir _collide)
	_free = maxf(0.0, _free - dt)
	if inp.push > 0.0 and grounded and speed() < 0.8: _stuck += dt
	else: _stuck = maxf(0.0, _stuck - dt * 0.5)
	if inp.push < 0.5 or inp.brake > 0.3 or pos.distance_to(_ancre) > 1.5: _ancre = pos; _ancre_t = 0.0      # il pousse, rebondit, saute, et ne quitte pas ce mètre carré : coincé aussi
	else: _ancre_t += dt
	var neuf := t - _releve < 6.0 and t >= _releve
	if _stuck > (0.5 if neuf else 1.5) or _ancre_t > (1.0 if neuf else 2.5):
		_stuck = 0.0; _ancre_t = 0.0; _free = 2.5; switch = false; yaw = _way_out(); var elan := 3.0
		if t - _aide_t < 10.0 and t >= _aide_t and pos.distance_to(_aide_p) < 5.0:      # encore bloqué au même endroit : la meilleure sortie change de côté à chaque essai, il ferait l'aller-retour entre deux blocs ; droit vers le bas de la pente
			var bas := hf.normal(pos.x, pos.z, 4.0); if bas.y < 0.995: yaw = atan2(bas.x, bas.z); elan = 5.0
		else: _aide_p = pos
		_aide_t = t
		var o := Vector3(sin(yaw), 0, cos(yaw)) * elan; vel = o if solids != null and solids.wall(Vector2(pos.x, pos.z), 0.8, pos.y + 0.3, pos.y + 1.7).size() > 0 else vel + o      # un mur ne se traverse pas : on repart le long
	_branch = maxf(0.0, _branch - dt)
	_collide(dt)
	if parc != null and grounded and crash_t <= 0.0: _graze()
	compress += (0.0 - compress) * minf(1.0, dt * 4.0)
	_moguls(dt, inp)

## bosses : ce sont les vrais chocs qui secouent, du creux à la face de la suivante. Les jambes en avalent une part ; au-delà, chacun déséquilibre un peu plus, et c'est sur un choc de trop qu'on tombe.
## Aucune touche ne fait tomber : le schuss raidit seulement les jambes. De vrais virages (le skieur change de direction, pas seulement de touche) les assouplissent et remettent d'aplomb.
## virage de bosses, d'après de vraies descentes filmées : un virage par bosse, moins d'une seconde, skis en travers à 45° puis de l'autre côté. Au sommet les skis ne touchent qu'au milieu, ils pivotent tout seuls ;
## au fond du creux ils sont tenus par les deux bords et tournent moins : c'est là qu'il faut choisir son moment.
const PIVOT := 1.6                                                  # rad/s de plus au sommet, touche à fond
const RENDU := 0.8                                                  # part du dérapage que les skis rendent en avant dans les bosses : sans elle, slalomer à fond était plus lent que ↑ tenu
var _piv := 0.0
var _bos_m := 0.35                                                  # hauteur moyenne de la neige sur le passage
func _pivote_bosse(dt: float, steer: float, sp: float) -> float:
	var b := hf.bump(pos.x, pos.z); _bos_m += (b - _bos_m) * minf(1.0, dt * 1.2)
	var nb := hf.base_normal(pos.x, pos.z); var tr := wrapf(heading() - atan2(nb.x, nb.z), -PI, PI) * -signf(steer) if nb.y < 0.998 else 0.0      # déjà bien en travers de ce côté : les skis ne pivotent plus tout seuls, il n'y a plus que la carre
	_piv += (-steer * mogul * PIVOT * (1.0 - smoothstep(0.65, 1.15, tr)) * lerpf(0.40, 1.0, smoothstep(-0.18, 0.18, b - _bos_m)) * (1.0 - smoothstep(10.0, 19.0, sp)) * smoothstep(1.5, 4.0, sp) * (1.0 - brake) - _piv) * minf(1.0, dt * 14.0)      # les jambes ont leur poids : le pivot part vite, jamais d'un coup
	return _piv

const AVALE := 2.25                                                 # choc (m/s) que les jambes avalent, droites sur les skis
const SOUPLE := 3.6                                                 # et de plus en virage
func _moguls(dt: float, inp: Dictionary) -> void:
	var sh := speed(); var hv := Vector3(vel.x, 0, vel.z); var cap := atan2(vel.x, vel.z)
	if _since <= dt * 1.5 or sh < 2.0: _cap_vir = cap                  # nouveau virage : on repart de sa direction
	var vrai := smoothstep(0.14, 0.34, absf(wrapf(cap - _cap_vir, -PI, PI))) * (1.0 - smoothstep(1.7, 2.6, _since)) * float(grounded)      # de 8 à 20° ; une flèche tenue sans fin n'est plus un virage de bosses
	_work += (vrai - _work) * minf(1.0, dt * (5.0 if vrai > _work else 0.9))
	_hang = maxf(0.0, _hang - dt * (0.24 + 0.6 * _work + 0.6 * brake + (1.0 if mogul < 0.3 else 0.0)))
	if grounded and mogul > 0.3 and sh > 3.0 and on_rock == 0:
		var u := hv / sh * 0.6; var b := (hf.bump(pos.x + u.x, pos.z + u.z) + hf.bump(pos.x - u.x, pos.z - u.z)) * 0.5
		var mont := (b - _bos_h) / dt if _bos_h > -1.0 else 0.0; _bos_h = b
		if mont < _bos_v:                                               # fin de la montée : tout le choc, du creux à la face, est passé dans les jambes
			var g := _bos_v - _bos_bas - (AVALE + SOUPLE * _work + 1.0 * brake - 0.5 * tuck - 0.7 * float(switch)); _bos_bas = mont
			if g > 0.0: vel *= 1.0 - minf(0.10, 0.03 * g); heurt -= hv / sh * g; _secoue(0.62 * g)
		_bos_v = mont
	else: _bos_h = -9.0; _bos_v = 0.0; _bos_bas = 0.0
	if _hang <= 0.0: _shakes = 0; _sauts = 0
	_out = _out + dt if mogul < 0.3 else 0.0
	if mogul_turns > 0 and (_since > 2.4 or _out > 0.8):               # la série s'arrête : rythme rompu, ou sortie du champ
		if mogul_turns >= 3: mogul_run = mogul_turns; events.append("moguls")
		mogul_turns = 0
	if crash_t <= 0.0 and _hang > 0.45: wobble = maxf(wobble, 0.75 * smoothstep(0.35, 2.4, _hang))          # le déséquilibre se voit venir

## un choc encaissé dans les bosses ; on ne tombe que là, au moment où l'on tape
func _secoue(x: float) -> void:
	_hang = minf(3.7, _hang + x)
	if _hang > 0.8 + 0.7 * _shakes: _shakes += 1; events.append("stagger")
	if _hang > 3.0 and speed() > 7.0 and safe <= 0.0 and crash_t <= 0.0: _crash("Secoué par les bosses !", vel, normal * 0.6 + vel * 0.06)

## se poser dans les bosses : au dos d'une bosse, ça passe ; dans la face de la suivante, ça tape ; en arrière et sauts enchaînés, de plus en plus dur
func _pose_bosse(hv: Vector3, hs: float, turned: bool) -> void:
	var u := hv / maxf(hs, 0.1) * 0.7; var face := (hf.bump(pos.x + u.x, pos.z + u.z) - hf.bump(pos.x - u.x, pos.z - u.z)) / 1.4      # pente de la bosse sous les skis : positive = face, négative = dos
	_sauts += 1
	var choc := clampf(0.42 + 1.6 * face, 0.0, 1.0) * smoothstep(3.0, 8.5, hs) * (1.25 if turned else 1.0) * (1.0 + 0.3 * minf(_sauts - 1, 3.0))
	if choc < 0.2: _hang *= 0.35; _sauts = maxi(0, _sauts - 2); return      # bien posé : on repart d'aplomb
	vel *= 1.0 - minf(0.3, 0.20 * choc)
	if choc > 0.5: _stagger(minf(0.9, choc * 0.7))
	_secoue(1.7 * choc)

## changement de virage dans les bosses : en cadence, la bosse renvoie de l'élan et l'équilibre revient
func _mogul_turn(d: Vector3, sp: float) -> void:
	if _since < 0.45 or absf(wrapf(atan2(vel.x, vel.z) - _cap_vir, -PI, PI)) < 0.20: return      # un frétillement n'est pas un virage
	if _since > 2.2: mogul_turns = 1; return
	mogul_turns += 1; _hang *= 0.4
	vel += d * lerpf(0.8, 2.7, smoothstep(-0.15, 0.20, hf.bump(pos.x, pos.z) - _bos_m)) * (1.0 - brake) * (1.0 - smoothstep(12.5, 17.0, sp)); events.append("bounce")

# ---------------------------------------------------------------- rails et box
func _on_ramp() -> bool:
	for r in parc.rails_at(pos.x, pos.z):
		var q := Vector2(pos.x, pos.z) - (r.o as Vector2); var u := q.dot(r.f)
		if u > -0.25 and u < 0.3 and absf(q.dot(r.w)) < r.hw + 0.5 and Vector2(vel.x, vel.z).dot(r.f) > 2.2: return true
	return false

## en l'air près d'un rail : on y est guidé, puis on s'y pose
func _catch(dt: float, list: Array) -> bool:
	for r in list:
		var q := Vector2(pos.x, pos.z) - (r.o as Vector2); var u := q.dot(r.f); var v := q.dot(r.w); var hv := Vector2(vel.x, vel.z); var vf := hv.dot(r.f); var vw := hv.dot(r.w)
		if vf < 2.0 or absf(vw) > vf * 0.7 or u > r.b - 0.4: continue
		var top := Parc.rail_y(r, maxf(u, r.a)); var rel := pos.y - top
		if rel < -0.4 or absf(v) > 1.6: continue
		var side: float = (clampf(-v * 6.0, -3.0, 3.0) - vw) * minf(1.0, dt * 9.0); vel += Vector3(r.w.x, 0, r.w.y) * side      # un peu d'aide pour viser
		if absf(v) > r.hw + 0.5: continue
		if _popped and flip_way == 0 and flip == 0.0 and rel > 0.05 and u > -2.0:                  # sauté trop fort pour la longueur : on retombe un peu plus vite, pour se poser dessus
			var T := (vel.y + sqrt(maxf(0.0, vel.y * vel.y + 2.0 * GV * rel))) / GV
			if u + vf * T > lerpf(r.a, r.b, 0.55): vel.y -= 13.0 * dt
		if u < r.a - 0.15: continue
		var slope := (Parc.rail_y(r, u + 0.3) - Parc.rail_y(r, u)) / 0.3
		if not (rel <= 0.05 and vel.y - slope * vf <= 0.5) and not (not _popped and air_time < 0.4 and rel < 0.5): continue
		if absf(wrapf(flip, -PI, PI)) > 1.15: _crash("Salto trop court !", vel * 0.8, normal * 0.5); return true
		_grimpe(r, maxf(u, r.a), v, rel, vf * sqrt(1.0 + slope * slope), _figure_sur(r))
		return true
	return false

## figure finie sur un câble, un rail ou un siège : comptée dès qu'on y est, et un peu mieux payée que sur la neige. Rend les degrés à dire dans le nom du passage (« 270 in ») quand il n'y a pas de salto
const SUR := {"câble": 1.3, "siège": 1.3, "rail": 1.2, "box": 1.15}
func _figure_sur(r: Dictionary) -> int:
	var ecart := absf(wrapf(flip, -PI, PI))
	if absf(flip) > PI: _flips += TAU * signf(flip)
	var ou := "box" if r.get("box", false) else "siège" if r.has("arc") else "câble" if r.has("line") else "rail"
	var q := roundi(absf(spin) / (PI / 2.0)); var tr := trick()
	if tr.flips == 0 and not tr.rewind and q % 2 == 1:                 # posé en travers : on compte les quarts de tour
		var plein := int(q / 2.0) * 180; var g := " + ".join(PackedStringArray(tr.grabs)); var trop: int = tr.deg - plein
		if trop > 0: tr.pts = maxi(0, tr.pts - trop); tr.deg = plein
		tr.name = ("%d" % (q * 90) if q > 1 else "") + (" " if q > 1 and g != "" else "") + g
	if tr.pts > 0 and tr.name != "":
		tr.pts = roundi(tr.pts * SUR[ou]); tr.name += " sur " + ou; tr["sur"] = ou
		jump_info = {"net": 1.0 - smoothstep(0.07, 0.38, ecart), "t": air_time, "d": Vector2(pos.x - takeoff.x, pos.z - takeoff.z).length(), "spin": absf(spin), "clean": ecart < 0.55, "trick": tr}
		_bonus(jump_info); events.append("jumped")
	return q * 90 if tr.flips == 0 else 0

func _grimpe(r: Dictionary, u: float, v: float, rel: float, sp: float, deg := 0) -> void:
	rail = r; riding = true; rail_u = u; rail_v = sp; rail_side = wrapf(yaw - r.yaw, -PI, PI)
	_rail = {"sw": switch, "v": v, "y": rel, "base": 0.0 if absf(rail_side) < PI / 2.0 else PI * signf(rail_side), "deg": deg, "t": 0.0, "slide": 0.0, "swap": 0, "way": 0.0, "u0": rail_u, "tenu": 1.0, "libre": 0.0, "cote": 0.0, "x": 0.0, "p": randf() * TAU, "q": randf() * TAU}
	if not r.box: _rail.way = -signf(spin) if absf(spin) > 0.5 else (float(_turn_sign) if _turn_sign != 0 else 1.0)      # rail fin : on glisse en travers, du côté où l'on tournait
	equi = 0.0; _equi_v = 0.9 * (1.0 if randf() < 0.5 else -1.0) * _tangue(r)
	flip = 0.0; flip_way = 0; big = false; eta = 1.0; compress = -0.35; _popped = false; _jump_held = false; _need_release = true; events.append("railon")

## câbles et sièges des remontées : le câble se prend comme un rail ; un siège ou une cabine ne se prend que s'il y en a un sous les pieds
func _cable(dt: float) -> bool:
	var best := {}; var bv := 1.6                           # les deux câbles d'un téléski sont proches : on n'est guidé que vers le plus près
	for r in station.cables.get(Vector2i(floori(pos.x / 8.0), floori(pos.z / 8.0)), []):
		var q := Vector2(pos.x, pos.z) - (r.o as Vector2); var u := q.dot(r.f)
		if u < r.a or u > r.b: continue
		var rel := pos.y - Parc.rail_y(r, u)
		if rel < -0.4 or rel > 2.5: continue
		if not r.has("arc"):
			if absf(q.dot(r.w)) < bv and Vector2(vel.x, vel.z).dot(r.f) > 0.0: bv = absf(q.dot(r.w)); best = r
			continue
		var hv := Vector2(vel.x, vel.z); var x := station.ecart(r, u)
		if absf(q.dot(r.w)) > r.hw or absf(x) > 1.4 or rel > 0.35 or vel.y > 0.5 or absf(hv.dot(r.w)) > 7.0 or absf(hv.dot(r.f) - r.line.speed) > 14.0 or absf(wrapf(flip, -PI, PI)) > 1.15: continue
		_figure_sur(r); _grimpe(r, u - x, q.dot(r.w), rel, r.line.speed); _rail.x = x; return true
	return not best.is_empty() and _catch(dt, [best])

const BOX := {"bleue": 1.0, "rouge": 1.15, "noire": 1.15}
## (box : rien touché, on tient presque toujours les plus courts ; plus lent ou plus long, il faut un ou deux appuis)
## à quel point on y tangue : un box large un peu, un rail fin nettement ; un câble doucement d'abord, puis de plus en plus avec la distance ; un siège, jamais
func _tangue(r: Dictionary) -> float: return 0.0 if r.has("arc") else BOX[r.ligne] if r.box else 0.35 if r.has("line") else 1.0

## équilibre : le corps part peu à peu d'un côté, ← → le redressent (petits appuis) ; laissé trop loin, on tombe. Vrai : il vient de tomber.
func _equilibre(dt: float, steer: float) -> bool:
	var k := _tangue(rail)
	if k == 0.0: equi *= exp(-dt * 6.0); return false
	var fil: bool = rail.has("line"); var D := k * (0.55 + 0.45 * minf(rail_v / 12.5, 1.5)) * (1.0 + (1.8 * minf((rail_u - _rail.u0) / 600.0, 1.0) if fil else 0.0))
	_equi_v += (9.0 * D * equi + 2.5 * D * (0.6 * sin(2.1 * _rail.t + _rail.p) + 0.4 * sin(3.7 * _rail.t + _rail.q)) + (20.0 if equi * steer < 0.0 else 1.0) * (0.35 if rail.box else 1.0) * steer) * dt      # se redresser est franc, se pencher tout seul est lent
	_equi_v *= exp(-dt * 5.0); equi += _equi_v * dt
	if absf(equi) < 1.0: return false
	var out := Vector3(rail.w.x, 0, rail.w.y) * signf(equi); riding = false; rail = {}; _rail_no = 0.8; switch = cos(rail_side) < 0.0; equi = signf(equi)
	vel = vel * 0.92 + out * (3.0 if fil else 1.8) + Vector3.UP * 0.5; _jump_held = false; _need_release = true; _take_off(); _stagger(0.9)      # on glisse à côté et l'on retombe sur ses skis, sans chute ; la figure est perdue
	if fil: _mou = 8.0; _rail_no = 1.5                                 # d'un câble, on tombe de haut : la neige pardonne, comme quand on en saute
	return true

## ce que ferait un joueur attentif pour rester dessus, avec la flèche qu'il veut tenir par ailleurs (robots d'essai)
func redresse(voulu := 0.0) -> float: return clampf(-(equi + _equi_v * 0.22) * 4.0, -1.0, 1.0) if riding and absf(equi) > (0.12 if voulu == 0.0 else 0.35) else voulu

## sur le rail : petits appuis ← → = garder l'équilibre, flèche tenue = skis en travers de ce côté, Espace = sauter, le bout du rail = envol
func _slide(dt: float, inp: Dictionary, steer: float) -> void:
	var r := rail; var slope := (Parc.rail_y(r, minf(rail_u + 0.3, r.b)) - Parc.rail_y(r, rail_u - 0.3)) / (minf(rail_u + 0.3, r.b) - rail_u + 0.3); var c := 1.0 / sqrt(1.0 + slope * slope)
	if absf(cos(rail_side)) > 0.5: switch = cos(rail_side) < 0.0
	var across := absf(sin(rail_side)); rail_v += (-G * SLOPE_BOOST * slope * c - signf(rail_v) * G * (0.03 + 0.05 * across)) * dt
	if r.has("line"):                                        # câble : l'air freine, et la vitesse tombe à l'approche de la gare du bas ; siège : il avance tout seul
		if r.has("arc"): rail_v = r.line.speed; rail_u -= station.ecart(r, rail_u) * minf(1.0, dt * 8.0); steer = 0.0
		else:
			rail_v -= 0.0075 * rail_v * rail_v * dt
			if r.end: rail_v = minf(rail_v, sqrt(16.0 + 12.0 * maxf(0.0, r.b - rail_u)))
	if _equilibre(dt, steer): return
	rail_u += rail_v * c * dt; _rail.t += dt; _rail.tenu = _rail.tenu + dt if absf(steer) > 0.3 and (signf(steer) == _rail.cote or _rail.cote == 0.0) else 0.0; _rail.cote = signf(steer); grab = maxf(0.0, grab - dt * 6.0)
	var left: float = (r.b - rail_u) / maxf(1.0, rail_v)
	_rail.libre = 0.0 if absf(steer) > 0.3 else _rail.libre + dt
	if absf(steer) > 0.3 and _rail.tenu > (0.20 if r.box and _rail.way == 0.0 else 0.28):      # un petit appui ne fait que redresser le corps, les skis ne changent de côté que si la flèche est tenue
		if signf(steer) != _rail.way:
			if _rail.way != 0.0 and _rail.slide > 0.1: _rail.swap += 1; events.append("trick")
			_rail.way = signf(steer)
	elif r.box and _rail.libre > 0.15: _rail.way = 0.0      # flèche lâchée pour de bon ; d'un côté à l'autre, c'est un swap (au clavier, il n'était pas compté)
	var goal: float = _rail.base - _rail.way * 1.48
	if left < 0.16 and not inp.jump: goal = roundf(rail_side / PI) * PI                      # au bout, on se remet dans l'axe
	var before := rail_side; rail_side = lerpf(rail_side, goal, 1.0 - exp(-dt * 13.0)); spin_v = (rail_side - before) / dt
	if across > 0.7: _rail.slide += dt
	_rail.v *= exp(-dt / 0.07); _rail.y *= exp(-dt / 0.05)
	var p := Parc.rail_at(r, rail_u); pos = p + Vector3(r.w.x, 0, r.w.y) * _rail.v + Vector3.UP * _rail.y
	if absf(_rail.x) > 0.001: pos += Vector3(r.f.x, slope, r.f.y) * _rail.x; _rail.x *= exp(-dt / 0.10)      # posé un peu devant ou derrière le siège : on y glisse au lieu d'y être mis d'un coup
	if r.has("line") and not r.has("arc"):                    # petit saut par-dessus la tête du pylône
		var near := minf(rail_u if r.a == 0.0 else 9.0, r.b - rail_u if not r.next.is_empty() else 9.0); pos.y += 0.5 * smoothstep(3.0, 0.4, near)
	var f3 := Vector3(r.f.x, slope, r.f.y).normalized(); vel = f3 * rail_v; yaw = r.yaw + rail_side; normal = Vector3(-slope * r.f.x, 1.0, -slope * r.f.y).normalized()
	on_piste = 1.0; mogul = 0.0; on_rock = 0; lean *= exp(-dt * 10.0); skid = 0.0; carve = 0.0; air_time = 0.0
	if not inp.jump: _need_release = false
	if inp.jump and not _need_release: _jump_held = true; compress = minf(1.0, compress + dt * 3.5)
	elif not _jump_held: compress *= exp(-dt * 6.0)
	if rail_u >= r.b and r.has("next") and not r.next.is_empty() and not _jump_held: _pylone(r)
	elif rail_u >= r.b or rail_v < 0.8 or r.has("line") and hf.reach(pos.x, pos.z) > hf.half - EDGE - 3.0: _leave(_jump_held)      # bout du câble, arrêt, ou bord du domaine
	elif _jump_held and not inp.jump: _leave(true)

## d'un pylône au brin suivant, sans s'arrêter ; Espace tenu : on saute au pylône
func _pylone(r: Dictionary) -> void:
	var n: Dictionary = r.next; var q := Vector2(pos.x, pos.z) - (n.o as Vector2)
	_rail.u0 -= r.b - n.a; _rail.v = q.dot(n.w); rail_u = n.a + rail_u - r.b; rail_side = wrapf(rail_side + r.yaw - n.yaw, -PI, PI); rail = n
	_rail.y = Parc.rail_y(r, r.b) - Parc.rail_y(n, n.a); compress = maxf(compress, 0.25); _equi_v += 1.2 if randf() < 0.5 else -1.2; events.append("metal")

func _leave(pop: bool) -> void:
	var L: float = rail_u - _rail.u0; var sl: bool = _rail.slide > 0.25; var name := ("Slide" if sl else "50-50") + (" sur box" if rail.box else " sur rail")
	if _rail.swap > 0: name += " + swap" if _rail.swap == 1 else " + %d swaps" % _rail.swap
	if _rail.deg >= 180: name = "%d in, " % _rail.deg + name
	if rail.has("line"): name = rail.nom
	rail_info = {"name": name, "lieu": str(rail.get("nom", "")), "len": L, "t": _rail.t, "pts": 60 + int(L * 12.0) + (100 + int(minf(_rail.slide, 1.5) * 100.0) if sl else 0) + 150 * int(_rail.swap) + (int(_rail.deg) if _rail.deg >= 180 else 0)}
	if rail.has("line"): rail_info.pts = 200 + int(minf(L, 200.0) * 2.0)
	elif _rail.sw: rail_info.name = "Switch " + rail_info.name; rail_info.pts += 50
	if not rail.box: rail_info.pts += int(clampf((_rail.t - 0.8) * 60.0, 0.0, 600.0))      # équilibre tenu longtemps
	switch = cos(rail_side) < 0.0; riding = false; _rail_no = 0.35; var tv := absf(sin(rail_side)) > 0.7 and not rail.has("line")
	if pop: _pop(normal); _need_release = true
	var haut := rail.has("line")
	if rail.has("arc"): _rail_no = 1.5; vel += Vector3(rail.f.x, 0, rail.f.y) * 3.5      # d'un siège, on s'élance vers l'avant, sans retomber dessus
	rail = {}
	var kept := _popped; _take_off(); _popped = kept; _travers = tv; _du_rail = not haut
	if haut: _mou = 8.0
	if L > 2.5: events.append("railed")

## un siège qui monte passe sous lui (ou le cueille par-derrière, comme sur un quai) : s'il y est à peu près, il s'assoit à la place libre la plus proche.
## Rien n'attire de loin : dans les derniers centimètres seulement, un petit coup de pouce de côté.
const PRISE := {"x": 0.62, "z0": -0.75, "z1": 0.65, "bas": -0.60, "sol": -1.0, "haut": 0.45}      # écarts permis (m) : de côté, en retrait, devant, dessous (en l'air, puis skis au sol), dessus
func _assoir(dt: float, inp: Dictionary) -> bool:
	var c := station.siege_pres(pos)
	if c.is_empty() or absf(c.x) > 1.3 or c.y > 1.6 or c.y < -1.2: return false
	var hv := Vector2(vel.x, vel.z); var vf: float = hv.dot(c.f) - c.l.speed; var vw := hv.dot(c.w)
	if absf(vf) > 9.0 or absf(vw) > 5.0 or vel.y < -11.0 or absf(wrapf(flip, -PI, PI)) > 1.0 or flip_way != 0: return false
	var cy := atan2(c.f.x, c.f.y)
	if absf(wrapf(yaw - cy, -PI, PI)) > 1.9: return false                                       # il lui tourne le dos : on ne s'assoit pas à l'envers
	if not grounded and absf(c.z) < 2.0: vel += Vector3(c.w.x, 0, c.w.y) * (clampf(-c.x * 4.0, -1.5, 1.5) - vw) * minf(1.0, dt * 4.0)
	if absf(c.x) > PRISE.x or c.z < PRISE.z0 or c.z > PRISE.z1 or c.y > PRISE.haut or c.y < PRISE["sol" if grounded else "bas"] or vel.y > 3.0: return false
	if vf > 4.0 and c.y < 0.1: return false                                                    # trop vite par-derrière : on ne traverse pas le dossier
	var at := station.suspendu(c.l, c.s, cy, 0.0) * (Station.PIEDS + Vector3(c.px, 0, 0))
	var tan3 := (station.cable(c.l, c.s + 1.0) - station.cable(c.l, c.s)).normalized() * float(c.l.speed)
	assis = {"l": c.l, "i": c.i, "x": c.px, "s": c.s, "s0": c.s, "a": 0.0, "a0": 0.0, "v": clampf(-vf * 0.035, -0.22, 0.22), "yaw": cy, "yaw0": cy, "k": -1, "t": 0.0, "de": c.s, "libre": false,
		"d": pos - at, "d0": pos - at, "dv": (vel - tan3).limit_length(3.5), "dy": wrapf(yaw - cy, -PI, PI), "dy0": wrapf(yaw - cy, -PI, PI)}
	assis.T = station.suspendu(c.l, c.s, cy, 0.0); station.nacelle = assis
	grounded = false; flip = 0.0; spin = 0.0; spin_v = 0.0; grab = 0.0; big = false; eta = 9.0; meant = false; switch = false; _sw0 = false; pivot = false; _stand = false; _popped = false; _jump_held = false; _need_release = inp.jump
	compress = 0.0; skid = 0.0; carve = 0.0; over = 0.0; mogul = 0.0; on_rock = 0; _hang = 0.0; _toit = {}; near_i = -1; events.append("assis")
	return true

## porté par le siège : position tirée de l'horloge des remontées ; Espace (appuyer, relâcher) : sauter ; en haut, il se lève et repart
func _telesiege(dt: float, inp: Dictionary) -> void:
	var n := assis; n.s0 = n.s; n.a0 = n.a; n.yaw0 = n.yaw; n.d0 = n.d; n.dy0 = n.dy
	n.s += n.l.speed * dt; n.s += (station.abscisse(n.l, n.i, n.s) - n.s) * minf(1.0, dt * 4.0); n.t += dt
	var k: int = station._sur(n.l, n.s) / 8
	if n.k >= 0 and k != n.k: n.v += 0.06; events.append("metal")                                # galets d'un pylône
	n.k = k; station.balance(n, dt)
	n.dv += (-81.0 * n.d - 18.0 * n.dv) * dt; n.d += n.dv * dt; n.dy *= exp(-dt / 0.11)          # de sa place à lui à celle du siège, sans à-coup
	if n.s > n.l.half - 6.0 and not n.has("sortie"): n.sortie = _sortie(pos, n.yaw)
	pos = pose_assise(1.0)[1]; yaw = n.yaw + n.dy + n.get("sortie", 0.0) * smoothstep(n.l.half - 4.5, n.l.half - 1.2, n.s); vel = (station.cable(n.l, n.s + 0.5) - station.cable(n.l, n.s)).normalized() * float(n.l.speed)
	normal = Vector3.UP; lean *= exp(-dt * 8.0); air_time = 0.0; tuck = 0.0; brake = 0.0; push = 0.0; mogul = 0.0; deep *= exp(-dt * 3.0)
	if not inp.jump: _need_release = false
	if inp.jump and not _need_release: _jump_held = true; compress = minf(1.0, compress + dt * 2.5)
	elif not _jump_held: compress *= exp(-dt * 6.0)
	if n.s >= n.l.half - 1.0: _descend(false)
	elif _jump_held and not inp.jump: _descend(true)

## deux joueurs ont pris la même place au même instant : l'un des deux glisse à côté ; plus de place, il redescend
func pousse_toi() -> void:
	var n := assis; var x := INF
	for p in Station.LIBRES[n.l.places][station.occupe(n.i, n.l, n.s)]: var e := station.place_x(n.l, p); if absf(e - n.x) < absf(x - n.x) and not station.prise(n.l, n.i, e): x = e
	if x == INF: _descend(false); return
	var o: Vector3 = (n.T as Transform3D).basis.x * (n.x - x); n.d += o; n.d0 += o; n.x = x

## repère du corps et position des skis sur le siège ; u : entre deux pas de physique
func pose_assise(u: float) -> Array:
	var n := assis; var T := station.suspendu(n.l, lerpf(n.s0, n.s, u), lerp_angle(n.yaw0, n.yaw, u), lerpf(n.a0, n.a, u))
	return [T, T * (Station.PIEDS + Vector3(n.x, 0, 0)) + (n.d0 as Vector3).lerp(n.d, u), T.basis * Basis(Vector3.UP, lerpf(n.dy0, n.dy, u) + n.get("sortie", 0.0) * smoothstep(n.l.half - 4.5, n.l.half - 1.2, lerpf(n.s0, n.s, u)))]

## en haut : écart de cap (0 si le passage est libre tout droit) pour quitter le siège vers un passage dégagé sur 55 m
func _sortie(p: Vector3, cap: float) -> float:
	var best := 0.0; var far := 0.0
	for o: float in [0.0, 0.12, -0.12, 0.24, -0.24, 0.36, -0.36, 0.48, -0.48]:
		var d := 6.0
		while d < 62.0:
			var x := p.x + sin(cap + o) * d; var z := p.z + cos(cap + o) * d; var y := hf.height(x, z); var large := 0.9 + 0.02 * d; var g := solids.ground(x, z, y + 2.2) if solids != null else [0.0, 0]
			if g[1] == 2: y = g[0]                          # encore sur la rampe du quai
			if solids != null and solids.wall(Vector2(x, z), large, y + 0.35, y + 1.6).size() > 0 or forest.nearest(x, z, 4.0).d < large + 0.5 or rocks != null and rocks.probe(Vector3(x, y + 0.7, z), 0.8) != Vector3.ZERO: break
			d += 1.0
		if d > far + 4.0: far = d; best = o
		if d >= 62.0: break
	return best

func _descend(saut: bool) -> void:
	var n := assis; var L: float = n.s - n.de; var cap: float = n.yaw + (0.0 if saut else n.get("sortie", 0.0)); var f := Vector3(sin(cap), 0, cos(cap)); var c := compress
	rail_info = {"name": "Télésiège", "len": L, "t": n.t, "pts": 250}
	_lache(); n.v -= 0.30 if saut else 0.12; _jump_held = false; _need_release = true; compress = 0.0
	vel = (Vector3(vel.x, 0, vel.z) if saut else f * Vector2(vel.x, vel.z).length()) + f * (1.5 if saut else 0.6) + Vector3.UP * ((2.4 + 1.8 * c) if saut else 0.0)
	_take_off(); _popped = saut; _pop_v = 0.0; _mou = 1.0; _rail_no = 1.5; yaw = cap
	if saut: events.append("jump")
	if L > 60.0: events.append("railed")

func _lache() -> void:
	if not assis.is_empty(): assis.libre = true; assis.t = 0.0; assis = {}

## skis contre le flanc d'un rail : petit choc, on est repoussé, jamais de chute
func _graze() -> void:
	for r in parc.rails_at(pos.x, pos.z):
		var q := Vector2(pos.x, pos.z) - (r.o as Vector2); var u := q.dot(r.f); var v := q.dot(r.w); var lim: float = r.hw + 0.26
		if u < r.a or u > r.b or absf(v) > lim: continue
		var up := Parc.rail_y(r, u) - pos.y
		if up < 0.12 or up > 1.4: continue
		var sg := 1.0 if v >= 0.0 else -1.0; var w3 := Vector3(r.w.x, 0, r.w.y); var vw := vel.dot(w3) * sg; pos += w3 * sg * minf(lim - absf(v), 0.05)      # écarté peu à peu, pas d'un coup
		if vw < 0.0:
			vel -= w3 * sg * vw * 1.15
			if vw < -1.8: vel *= 0.92; _stagger(minf(0.8, -vw / 9.0)); events.append("metal")
		return

## une grosse figure est en cours : salto, plus d'un tour, ou un tour avec grab, sur un vrai saut
func epic() -> bool:
	return not grounded and not riding and crash_t <= 0.0 and big and air_time + eta > 1.15 and (absf(_flips) + absf(flip) > 0.6 or absf(spin) > TAU * 1.12 or (absf(spin) > PI * 1.4 and grab > 0.3))

## le sol fuit-il plus vite que la chute libre ? (bosse, rupture de pente, tremplin)
func _lifts_off(sp: float) -> bool:
	# dans les bosses, les jambes gardent les skis au sol ; au-delà de 54 km/h elles ne suffisent plus et on décolle des crêtes
	if mogul > 0.2 and on_rock == 0:
		if sp < 15.0 or hf.bump(pos.x, pos.z) < 0.5: return false
		var nx := 1.6 / sp
		if hf.bump(pos.x + vel.x * nx, pos.z + vel.z * nx) > hf.bump(pos.x, pos.z) - 0.2: return false
		vel.y += minf(1.6, (sp - 15.0) * 0.25); return true
	var h0 := _h(pos.x, pos.z)
	if h0 > pos.y + 0.1: return false                   # une marche ou le dos d'une lèvre : on la monte, elle ne lance pas en l'air
	var b := 1.2 / sp
	var vy := maxf(vel.y, (hf.height(pos.x, pos.z) - hf.height(pos.x - vel.x * b, pos.z - vel.z * b)) / b) if on_rock == 0 else vel.y      # pente de la neige seule : le bord d'une dalle sous les skis n'est pas une rampe
	for u in [0.05, 0.11, 0.2]:
		if h0 + vy * u - 0.5 * GV * u * u < _h(pos.x + vel.x * u, pos.z + vel.z * u) + 0.8 * u: return false
	vel.y = vy; vel = vel.limit_length(sp)               # la pente redresse l'élan, elle n'en donne pas : sans ça, un talus raide pris vite catapultait (60 -> 73 km/h en montant)
	return true

func _ground_soon(u: float) -> bool:
	return pos.y + vel.y * u - 0.5 * GV * u * u < _h(pos.x + vel.x * u, pos.z + vel.z * u)

func _pop(n: Vector3) -> void:
	_pop_v = (3.0 + 3.4 * clampf(compress, 0.0, 1.0)) * DETENTE * (1.0 + (elan_k - 1.0) / FORCE * 2.0 / 3.0); vel += n * _pop_v;      # l'élan des figures sert aussi aux jambes, pour les deux tiers : + 30 % d'élan, 20 % d'impulsion en plus
	pos.y += 0.05; compress = 0.0; _calme()
	_jump_held = false; _popped = true; events.append("jump")

## la face d'un rocher redresse l'élan : en le quittant, on ne monte jamais plus fort qu'un saut ordinaire (ou que la pente de neige)
func _calme() -> void:
	if on_rock != 1: return
	var n := hf.normal(pos.x, pos.z); vel.y = minf(vel.y, maxf(6.4, -(n.x * vel.x + n.z * vel.z) / n.y))

## glissade sur un toit : « Toit » (ou « Gare »), « Toit à toit » si l'on saute de l'un à l'autre ; comptée une fois reposé sur la neige
func _sur_toit(dt: float) -> void:
	if on_rock == 2 and solids.nom != "Quai":
		if _toit.is_empty(): _toit = {"nom": solids.nom, "t": 0.0, "d": 0.0, "n": 1, "c": solids.lieu}
		if _toit.c.distance_squared_to(solids.lieu) > 1.0 and air_time > 0.25: _toit.n += 1      # un autre toit, atteint en sautant
		_toit.c = solids.lieu
		_toit.t += dt; _toit.d += speed() * dt
	elif not _toit.is_empty():
		if _toit.t > 0.25 and _toit.d > 2.5:
			rail_info = {"name": "Toit à toit" if _toit.n > 1 else _toit.nom, "len": _toit.d, "t": _toit.t, "pts": 150 * int(_toit.n) + int(minf(_toit.d, 40.0) * 5.0)}; events.append("railed")
		_toit = {}

## ↓ appuyé juste avant le décollage d'un saut préparé compte comme un appui en l'air (demandé le 2026-12-31 : « le backflip ne se lance pas ») ; moins longtemps pour ↑ (le schuss) et sans Espace (un simple freinage). Contrôle : tests/salto_touche.gd
const AVANT := 0.30
const AVANT_COURT := 0.10
const TAPE := 0.18                    # un appui plus bref dure autant, si le saut laisse le temps de finir le tour
func _take_off() -> void:
	_mou = 6.0 if on_rock == 2 else 0.0; _calme()
	grounded = false; air_time = 0.0; takeoff = pos; spin = 0.0; over = 0.0
	assiette = 0.0; reste = false; amorce = 0.0; flip_v = 0.0; flip = 0.0; flip_way = 0; _flips = 0.0; _hold_flip = 0.0; _tape = 0.0; _fresh = {}; grabs = {}; _grab_n = 0; _grab_v = 0; spin_v = 0.0; meant = false; _demi = -1; _travers = false; _du_rail = false; _sp_max = 0.0; _sp_min = 0.0; _sp_sens = 0.0; _t_rot = -1.0; _salto_dabord = false; boule = 0.0; _appui = 9.0; eta = _air_left(); big = eta > 0.85; _sw0 = switch; _measure()
	if _tenu_s != 0.0 and _tenu < (AVANT if _tenu_s < 0.0 and _popped else AVANT_COURT): _fresh.f = true

## ce qu'on peut faire de ce saut : la rotation vient de la vitesse (ou d'un vrai vide), le salto d'une vraie prise d'air
func _measure() -> void:
	var pop := _pop_v if _popped else 0.0
	var real := eta - 2.0 * pop / GV                                            # temps de vol que le terrain ajoute à l'impulsion des jambes
	var fall := -(vel.y - pop * normal.y)                                      # pente assez raide et assez de vitesse : on s'éloigne du sol
	_prise = maxf(smoothstep(0.12, 0.45, real), smoothstep(2.6, 4.2, fall))
	_elan = maxf(smoothstep(4.0, 9.0, Vector2(vel.x, vel.z).length()), 0.8 * smoothstep(0.3, 1.0, real))

## temps avant de toucher la neige, sur la trajectoire actuelle
func _air_left() -> float:
	var u := 0.1
	while u < 4.0:
		if _ground_soon(u): sol = hf.normal(pos.x + vel.x * u, pos.z + vel.z * u); return u - 0.05
		if _fil_soon(u): return u - 0.05
		u += 0.1
	return u

## un câble, un rail ou un box sous la trajectoire : c'est lui qui finit le vol ; la figure se règle dessus, pas sur la neige en dessous
func _fil_soon(u: float) -> bool:
	if _rail_no > 0.0 or vel.y - GV * u > 0.0: return false
	var p := pos + vel * u + Vector3.DOWN * 0.5 * GV * u * u; var avant := p.y - (vel.y - GV * u) * 0.12; var hv := Vector2(vel.x, vel.z); var k := Vector2i(floori(p.x / 8.0), floori(p.z / 8.0))
	for l in [parc.rails_at(p.x, p.z) if parc != null else [], station.cables.get(k, []) if station != null else []]:
		for r in l:
			var q := Vector2(p.x, p.z) - (r.o as Vector2); var x := q.dot(r.f); var vf := hv.dot(r.f)
			if r.has("arc") or x < r.a - 0.3 or x > r.b or absf(q.dot(r.w)) > 1.0 or vf < 2.0 or absf(hv.dot(r.w)) > vf * 0.7: continue
			var y := Parc.rail_y(r, maxf(x, r.a)); if p.y <= y + 0.05 and avant > y - 0.4: return true
	return false

## figures : tout part d'un appui donné en l'air ou juste avant, jamais d'une touche tenue depuis longtemps au décollage
func _tricks(dt: float, inp: Dictionary, steer: float) -> void:
	eta -= dt
	if fmod(air_time, 0.05) < dt: eta = _air_left()
	big = big or air_time + eta > 0.95
	var f: float = inp.get("flip", 0.0)
	if absf(f) < 0.3 or absf(f) > 0.5 and _tenu == 0.0: _fresh.f = true      # lâché, ou l'autre touche vient d'être appuyée
	if not inp.jump and not inp.get("grab2", false): _fresh.j = true
	# --- salto : la vitesse se règle sur le temps de vol, pour finir debout si on part à temps
	_tape = maxf(0.0, _tape - dt)
	if flip_way == 0 and _hold_flip == 0.0 and _tape == 0.0 and absf(f) > 0.5 and _fresh.has("f") and eta > 0.95: _tape = TAPE; _tape_s = signf(f)
	if _tape > 0.0 and absf(f) < 0.3: f = _tape_s
	var hold := absf(f) > 0.5 and _fresh.has("f")
	if flip_way == 0:
		_hold_flip = _hold_flip + dt if hold else 0.0
		if _hold_flip > 0.07 and (Vector2(vel.x, vel.z).length() > 7.0 or eta > 0.9 and _prise > 0.5) and eta > lerpf(1.7, 0.55 if _popped else 0.8, _prise): flip_way = 1 if f > 0.0 else -1; _hold_flip = 0.0; flip_v = 2.5; events.append("trick")
	if flip_way != 0:
		var a := absf(flip); var left := TAU - a; var same := hold and signf(f) == float(flip_way)
		var need := left / maxf(0.12, eta - 0.16)
		if not same and not reste and absf(_flips) > 1.5 * TAU and a < 0.9: reste = true; flip_v *= _elan_reste()      # lâché juste après la verticale
		if same: reste = false                                           # il en remet un
		var w := lerpf(clampf(need, 7.4, 8.8), 8.8, boule if same else 0.0)      # touche tenue : groupé, il tourne à sa vitesse ; un peu plus vite si le sol approche
		if not same:
			if reste: w = -5.0 if absf(f) > 0.5 or flip_v < 0.0 else flip_v * exp(-1.6 * dt)
			elif absf(f) > 0.5 and a > 0.5: w = 0.7                           # touche inverse : il s'ouvre en grand et tient sa position, pour choisir son moment
			elif a < 0.9 or a < 1.9 and need > 7.0: w = -7.0                 # simple tape, ou tour qu'il n'a plus le temps de finir : il revient, rien de grave
			else: w = clampf(need, 2.4, 6.0)                                 # touche lâchée : il s'ouvre, et finit debout s'il en a le temps
		if w > 0.7: w = maxf(w * (1.0 - CORK * smoothstep(0.3, 1.2, absf(spin))), minf(w, need))      # salto et vrille ensemble : plus lent, sauf s'il ne restait plus le temps de finir
		flip_v = move_toward(flip_v, w, dt * (34.0 if w > flip_v else 24.0))      # il se lance, se groupe, s'ouvre : jamais d'un coup
		var a2 := maxf(0.0, a + flip_v * dt)
		if a2 >= TAU:
			_flips += TAU * flip_way
			if same and (eta > 0.3 or absf(_flips) > 1.5 * TAU): a2 -= TAU; events.append("trick")        # touche tenue : il repart pour un tour, le jeu ne l'arrête pas ; c'est au joueur de lâcher (sauf le premier, debout juste avant le sol : il se pose)
			elif absf(_flips) > 1.5 * TAU or absf(spin) > 2.0 * PI and absf(spin_v) > 3.0: a2 -= TAU; reste = true; flip_v *= _elan_reste() * (1.0 if absf(_flips) > 1.5 * TAU else 0.75); _fresh.erase("f")      # ouvert tôt, il arrive lentement et tient presque debout ; ouvert tard, il continue de basculer
			else: a2 = 0.0; flip_way = 0; _fresh.erase("f")
		elif a2 == 0.0 and not same: flip_way = 0; reste = false; _fresh.erase("f")
		flip = a2 * (flip_way if flip_way != 0 else 1)
	amorce = move_toward(amorce, signf(f) if flip_way == 0 and hold and _hold_flip > 0.07 and _hold_flip < 0.40 else 0.0, dt * 6.0)
	# --- hors salto : ↑ et ↓ penchent les spatules ; touche lâchée, elles reviennent dans l'axe de la réception
	assiette = move_toward(assiette, 0.5 * signf(f) if flip_way == 0 and absf(f) > 0.5 and _hold_flip == 0.0 or flip_way == 0 and _hold_flip > 0.07 else 0.0, dt * 2.6)
	# --- grab : Espace, tant qu'il est tenu ; chaque nouvel appui change de grab
	var autre: bool = inp.get("grab2", false)                          # V : les quatre autres grabs, à la suite
	var want: bool = (inp.jump or autre) and _fresh.has("j") and eta > 0.22 and (big or eta > 0.45)
	var appui: bool = inp.jump or autre
	if appui and not _grab_app and grab > 0.02: _grab_nou = true      # retapé vite : la main lâche d'abord, puis prend le grab suivant
	_grab_app = appui; _grab_nou = _grab_nou and grab > 0.02 and appui; want = want and not _grab_nou
	if want and grab <= 0.02 and eta < 0.42: want = false      # trop tard pour un grab qui compte : cet appui prépare le saut suivant
	if want and grab <= 0.02:
		grab_kind = _grab_n % 4 if flip_way == 0 else [1, 0][_grab_n % 2]
		if absf(spin_v) > 2.0 and flip_way == 0: grab_kind = [1, 2, 0][_grab_n % 3]
		if autre: grab_kind = 4 + _grab_v % 4; _grab_v += 1; _grab_n -= 1
		_grab_n += 1; grab = 0.03; events.append("grab")
	boule = move_toward(boule, 1.0 if grab > 0.6 and (absf(spin) > 3.0 * PI or absf(_flips) >= TAU) else 0.0, dt * 2.5)
	grab = move_toward(grab, 1.0 if want else 0.0, dt * (6.5 if want else 7.5))
	if grab > 0.6: grabs[grab_kind] = grabs.get(grab_kind, 0.0) + dt

## rotation à plat : on se lance, on garde l'élan, et touche lâchée on finit au demi-tour le plus logique
func _spin(dt: float, steer: float) -> float:
	var off := wrapf((atan2(vel.x, vel.z) if Vector2(vel.x, vel.z).length() > 1.0 else yaw - spin) - yaw, -PI, PI)
	if absf(off) > PI / 2.0: off = wrapf(off - PI, -PI, PI)
	var goal := 0.0; var top := lerpf(3.3, 7.6, _elan)               # sans vitesse, on tourne lentement : un 180 au plus
	top *= (1.0 + 0.35 * boule) * (1.0 - (CORK if flip_way != 0 or _flips != 0.0 else 0.0))
	if absf(steer) < 0.12: _fresh.s = true
	meant = meant or (big and absf(steer) >= 0.12 and (_popped or _fresh.has("s"))) or (_popped and absf(steer) > 0.5 and air_time > 0.08)      # rotation voulue : saut préparé, ou flèche appuyée en l'air
	if absf(steer) >= 0.12:
		goal = -steer * minf(top if meant else minf(top, 4.4), 1.8 + (lerpf(6.0, 13.0 if air_time + eta < 1.4 else 10.0, _elan) if meant else 4.0) * air_time)      # petit saut : il se lance plus sec, sinon un 360 bien préparé passait une fois sur quatre
		if not meant and air_time > 0.3 and eta < 0.42: goal = clampf(off * 14.0, -_aide(), _aide())      # flèche gardée d'un simple virage, sans figure voulue : on finit dans l'axe. Rotation voulue et touche tenue : il continue de tourner, c'est au joueur de lâcher à temps
	else:
		var go := off
		if meant and absf(spin) > 0.6 and absf(spin_v) > 1.0 and signf(off) != signf(spin_v):
			var on := off + PI * signf(spin_v)                       # prochain demi-tour dans le même sens
			if absf(on) < 2.2 and eta > 0.18 and (big and _elan > 0.9 or absf(on) < minf(top, _aide()) * eta): go = on
		if absf(spin) < 0.05 and absf(off) < 0.3: go = 0.0            # rien touché : le cap ne bouge pas
		goal = clampf(go * 9.0, -minf(_aide(), top + 0.4), minf(_aide(), top + 0.4))
	spin_v = move_toward(spin_v, goal, dt * (34.0 if absf(steer) >= 0.12 else 60.0))
	return spin_v * dt

## écart permis (radians) pour un choc de 15, 20, 25, 30 et 38 m/s, soit une chute d'environ 11, 20, 32, 46 et 75 m sur du plat
const DROIT := [0.84, 0.55, 0.38, 0.29, 0.20]      # le salto : 48°, 32°, 22°, 17°, 11°
const AXE := [0.84, 0.58, 0.41, 0.31, 0.22]        # les skis par rapport à la trajectoire
const ARRIERE := 0.85                              # allure en arrière, par rapport à l'endroit
## touche lâchée : vitesse (rad/s) à laquelle il finit seul sa rotation ; entière sur un petit saut (le 180 sautillé), réduite sur un vrai, où lâcher n'importe quand ne suffit plus à se poser
func _aide() -> float: return lerpf(6.5, 3.6, smoothstep(0.75, 1.3, air_time + eta))
func _marge(choc: float, t: Array) -> float:
	const C := [15.0, 20.0, 25.0, 30.0, 38.0]
	for i in 4: if choc < C[i + 1]: return lerpf(t[i], t[i + 1], maxf(0.0, (choc - C[i]) / (C[i + 1] - C[i])))
	return t[4]

# --- élan : une figure posée fait aller un peu plus vite, un moment
const ELAN_T := 20.0                  # secondes
const ELAN_PLEIN := 0.30              # la jauge est pleine ; l'élan, lui, n'a pas de limite (décidé le 2026-12-28)
var elans := []                       # [part de vitesse, secondes restantes] : chaque figure a son propre compte à rebours
const FORCE := 1.25                   # force de l'élan sur la vitesse seule (il ne se sentait pas assez, 2026-12-29) ; les jambes gardent l'ancienne, la hauteur des sauts ne change pas. Contrôle : tests/sauts_payants.gd
var elan_k := 1.0                     # ce qui s'applique : monte et redescend en douceur
const ELAN_VIENT := 2.0               # secondes pour que tout l'élan soit là, même un gros (choisi le 2026-12-31 ; avant, 10 points par seconde : + 75 % en huit secondes)
var _elan_v := 0.10                   # part gagnée par seconde, fixée à chaque figure
var _faites := []                     # figures récentes : [clef, instant]
func elan_total() -> float:
	var o := 0.0
	for e in elans: o += e[0]
	return o

## part de vitesse d'une figure selon sa difficulté : 360 → 1,8 %, Backflip → 2,5 %, Double Cork 720 → 7,5 %, Triple Cork 1440 → 12,5 % ; net = qualité de l'arrivée (0 à 1), qui multiplie par 1 à 1,5
static func part(pts: float, net := 0.0) -> float: return 0.02 * FORCE * pow(pts / 600.0, 0.75) * (1.0 + 0.5 * net)

func _bonus(j: Dictionary) -> void:
	j["elan"] = 0.0; var k: Dictionary = j.trick
	if k.pts <= 0 or (j.d < 3.0 and j.t < 1.2): return                         # sautiller sur place n'est pas une figure
	var clef := "%d %d %s %s %s %s %s" % [k.deg, k.flips, k.back, k.switch, k.genre, k.rewind, k.late]; _faites = _faites.filter(func(q): return t - q[1] < 60.0); var n := _faites.filter(func(q): return q[0] == clef).size(); _faites.append([clef, t])
	j.elan = part(k.pts, j.net) * clampf(maxf(j.d / 10.0, j.t / 1.2), 0.3, 1.0) / (1.0 + n)      # petit saut : moins ; la même refaite dans la minute : deux, puis trois fois moins
	elans.append([j.elan, ELAN_T]); _elan_v = maxf(0.10, (1.0 + elan_total() - elan_k) / ELAN_VIENT); j["chaine"] = elans.size(); j["plein"] = elan_total() >= ELAN_PLEIN

func _elan_step(dt: float) -> void:
	if elans.is_empty() and elan_k == 1.0: return
	for e in elans: e[1] -= dt
	elans = elans.filter(func(e): return e[1] > 0.0); var k0 := elan_k; var but := 1.0 + elan_total()
	elan_k = move_toward(elan_k, but, dt * (_elan_v if but > elan_k else 0.03)); vel *= elan_k / k0

const RESTE := [0.42, 0.62]           # vitesse de salto gardée en passant debout, à partir du deuxième : saltos seuls, puis avec au moins une vrille complète (un cork est plus dur à arrêter)
func _elan_reste() -> float: return lerpf(RESTE[0], RESTE[1], smoothstep(PI, 1.8 * PI, absf(spin)))
const CORK := 0.15                    # salto et vrille ensemble : part de vitesse perdue
const GRABS := ["Safety", "Mute", "Tail", "Truck Driver", "Japan", "Nose", "Blunt", "Octograb"]      # les quatre premiers avec Espace, les autres avec V
const FOIS := ["", "", "Double ", "Triple ", "Quad ", "Quintuple ", "Sextuple ", "Septuple ", "Octuple ", "Nonuple ", "Décuple "]
## le début du nom selon le nombre de saltos ; sans limite : au-delà de dix, « 11x Cork 3960 »
static func fois(n: int) -> String: return FOIS[n] if n < FOIS.size() else "%dx " % n
## nom et points de la figure qui vient de se poser. Salto et vrille ensemble : « Cork » en arrière, « Misty » en avant, « Rodeo » si le salto arrière part avant la vrille.
## « Rewind » : un sens, puis l'autre (les deux comptent) ; « Late » : rien pendant la première moitié du saut, puis tout.
func trick() -> Dictionary:
	var deg := (_demi if _demi >= 0 else roundi(absf(spin) / PI)) * 180; var fl := roundi(absf(_flips) / TAU); var name := ""; var pts := 0; var genre := ""
	var retour := absf((_sp_max if _sp_sens > 0.0 else _sp_min) - spin); var aller := absf(_sp_max if _sp_sens > 0.0 else _sp_min)
	var rewind := _sp_sens != 0.0 and aller > 2.7 and retour > 2.7 and not _travers
	if rewind: deg = (roundi(aller / PI) + roundi(retour / PI)) * 180
	if fl > 0:
		if deg >= 360: genre = "Misty" if _flips > 0.0 else "Rodeo" if _salto_dabord else "Cork"
		name = fois(fl) + ("%s %d" % [genre, deg] if genre != "" else "Frontflip" if _flips > 0.0 else "Backflip"); pts += 600 * fl + 400 * (fl - 1)
	elif _travers:                                           # sorti d'un rail skis en travers : les quarts de tour comptent, à partir de 270
		deg = 180 * int(absf(spin) / PI) + 90; name = "%d out" % deg if deg >= 270 else ""; deg = deg if deg >= 270 else 0
	elif deg > 0: name = str(deg)
	if deg > 0: pts += deg + maxi(0, deg - 360) / 2 + maxi(0, deg - 900)
	if fl > 0 and deg == 180: name += " 180"
	var late := _t_rot >= 0.8 and _t_rot >= 0.45 * _t_vol and (fl > 0 or deg >= 360) and not _travers
	if genre == "Rodeo": pts = roundi(pts * 1.1)
	if rewind: name = "Rewind " + name; pts = roundi(pts * 1.35)
	if late: name = "Late " + name; pts = roundi(pts * 1.3)
	var g := []
	for k in grabs:
		if grabs[k] > 0.12: g.append(GRABS[k]); pts += 100 + int(minf(grabs[k], 1.2) * 200.0)
	if not g.is_empty(): name += (" " if name != "" else "") + " + ".join(PackedStringArray(g))
	if _sw0 and name != "": name = "Switch " + name; pts = roundi(pts * 1.2)
	return {"name": name, "pts": pts, "deg": deg, "flips": fl, "back": _flips < 0.0, "grabs": g, "switch": _sw0, "genre": genre, "rewind": rewind, "late": late, "rail": _du_rail}

## ce qui distingue les figures entre elles : sens de vrille, ordre salto et vrille, moment où tout commence
var _sp_max := 0.0
var _sp_min := 0.0
var _sp_sens := 0.0                   # premier sens où il a vraiment tourné
var _t_rot := -1.0                    # instant du premier vrai mouvement
var _t_vol := 0.0
var _salto_dabord := false
var _du_rail := false                 # sauté d'un rail ou d'un box
func _suivre_figure() -> void:
	_sp_max = maxf(_sp_max, spin); _sp_min = minf(_sp_min, spin); var tete := absf(_flips) + absf(flip)
	if _sp_sens == 0.0 and absf(spin) > 0.5: _sp_sens = signf(spin); _salto_dabord = tete > 2.6
	if _t_rot < 0.0 and (absf(spin) > 0.5 or tete > 0.5): _t_rot = air_time; _t_vol = air_time + eta

func _collide(dt: float) -> void:
	var lim := hf.half - EDGE
	if hf.reach(pos.x, pos.z) > lim:
		pos.x = clampf(pos.x, hf.cx - lim, hf.cx + lim); pos.z = clampf(pos.z, hf.cz - lim, hf.cz + lim)
		vel *= 0.3; events.append("edge")
		var g := hf.height(pos.x, pos.z); pos.y = g if grounded else maxf(pos.y, g)      # en l'air (sauté d'un câble), on continue de tomber au lieu d'être posé d'un coup
	if station != null: station.props.touch(self, dt)
	feuilles = 0.0
	if crash_t > 0.0: return
	if _free > 0.0: _murs(dt); return
	# sapin : seul le tronc arrête ; le feuillage se traverse, il freine d'autant plus qu'on passe près du tronc (Forest.touche : la forme de l'arbre dessiné)
	var tr := forest.nearest(pos.x, pos.z, 4.0); var vu := -1
	if near_i >= 0 and tr.i != near_i:                 # passé : frôlé sans choc, à bonne allure
		if grounded and near_d < forest.rs[near_i] + 1.5 and near_d > 0.0 and speed() > 8.0: events.append("near")
		near_i = -1
	if tr.i >= 0:
		if tr.i != near_i: near_i = tr.i; near_d = 9.0
		near_d = minf(near_d, tr.d)
		for i in forest.around(Vector2(pos.x, pos.z), 6.0):
			var o := Vector2(pos.x - forest.xs[i], pos.z - forest.zs[i]); var l := maxf(0.001, o.length())
			if l > 6.0: continue
			var t := forest.touche(i, pos)
			if t.y > feuilles: feuilles = t.y; vu = i
			if t.x <= 0.0 or l >= t.x + CORPS: continue
			var c := -(vel.x * o.x + vel.z * o.y) / l; near_d = -1.0
			if c > 1.5: forest.shake(i, -o / l, minf(1.0, c / 14.0)); shaken = i; events.append("tree")
			_impact(o / l, t.x + CORPS - l, "Sapin !")
			if crash_t > 0.0: return
		var s := speed()
		if feuilles > 0.02 and s > 2.0:
			var k := minf(0.5, feuilles * (0.5 + 0.17 * s) * dt)      # par mètre traversé, surtout : on perd autant à toute allure que doucement
			vel -= Vector3(vel.x, 0.0 if grounded else vel.y * 0.6, vel.z) * k
			if _branch <= 0.0: _branch = 0.35; events.append("branch"); forest.shake(vu, Vector2(vel.x, vel.z).normalized(), minf(0.3, feuilles * s / 45.0)); shaken = vu
			if s > 9.0: wobble = maxf(wobble, 0.12 + 0.4 * feuilles)
	if crash_t > 0.0: return
	if rocks != null:
		# deux boules, genoux et buste ; une face presque plate est un sol (voir _h), pas un mur
		for up in [0.68, 1.25]:
			var e := rocks.probe(pos + Vector3(0, up, 0), 0.3)
			var m := e.length(); var f := Vector2(e.x, e.z)
			if m < 0.001: continue
			if f.length() < 0.55 * m:
				if e.y > 0.0:
					if vel.length() < 1.0: pos.y += minf(m, 0.12); vel.y = maxf(vel.y, 0.0)       # tombé dans un creux entre deux blocs : on remonte dessus
					else: pos += e * (minf(m, 0.12) / m); vel -= e * (minf(0.0, vel.dot(e)) / (m * m))      # en vol : le corps glisse sur la face, l'élan ne le fait plus monter comme un ascenseur
				continue
			_impact(f.normalized(), m * m / f.length(), "Rocher !", false, f.length() / m); break
	if crash_t > 0.0: return
	_murs(dt)

func _murs(dt: float) -> void:
	if solids != null:
		var h := solids.wall(Vector2(pos.x, pos.z), 0.35, pos.y + 0.3, pos.y + 1.7)
		if h.size() > 4 and not grounded and h[4] > pos.y + 0.7:         # la tête seule touche le dessous d'une gare : on la baisse, sans être poussé de côté ni arrêté net
			vel.y = minf(vel.y, 0.0); pos.y -= minf(pos.y + 1.7 - h[4], 4.0 * dt); return
		if (h.size() > 0 or _hisse) and not grounded and vel.y > -9.0:             # arrivé un peu court : à moins d'un mètre sous le bord d'un toit, on se hisse dessus au lieu de taper dans le mur
			var up: float = solids.ground(pos.x, pos.z, pos.y + 1.05)[0] - pos.y
			if up > 0.3 and up < 1.05 and (h.is_empty() or Vector2(pos.x, pos.z).distance_to(h[0]) < 3.0): _hisse = true; pos.y += minf(up, 0.07); vel.y = maxf(vel.y, 1.5); return      # vite, mais sans élan, et jusqu'en haut : lentement, il traversait le bâtiment sous le toit
		_hisse = false
		if h.size() > 0: _impact(h[1], Vector2(pos.x, pos.z).distance_to(h[0]), h[2], h.size() > 3 and h[3])

## choc contre un obstacle fixe : n = direction qui en éloigne. Seule compte la vitesse à laquelle on fonce DEDANS.
func _impact(n: Vector2, depth: float, msg: String, soft := false, facing := 1.0) -> void:
	var u := Vector3(n.x, 0, n.y)
	pos += u * (depth if depth < 0.6 else 0.10)
	if grounded: pos.y = maxf(_h(pos.x, pos.z) if on_rock == 2 else maxf(hf.height(pos.x, pos.z), solids.cliff(pos.x, pos.z)) if on_rock == 1 else hf.height(pos.x, pos.z), pos.y - 0.15)      # sur un toit, on reste dessus : chaque choc contre la façade d'à côté l'y enfonçait, puis il tombait à travers
	var c := -vel.dot(u)
	if c <= 0.0: return
	var before := vel
	vel += u * c * 1.08                                   # la part de vitesse dirigée vers l'obstacle est perdue, le reste continue
	c *= facing                                             # une face inclinée dévie plus qu'elle n'arrête
	if msg == "Cheminée !" and c < 22.0: vel *= 0.8; _stagger(1.0); events.append("bump"); return      # sur un toit, une cheminée fait trébucher, pas tomber
	if c > (9.5 if soft else 6.5) and safe <= 0.0: before *= 0.92; before.y = minf(before.y, 5.0); _crash(msg, before); doll.recule(Vector3(-before.x, 0, -before.z).limit_length(12.0) * 0.027); return      # un obstacle arrête, il ne lance pas vers le ciel ; le corps repart de l'instant où la poitrine touchait, pas du milieu du tronc
	vel *= 1.0 - minf(0.35, c * 0.05); heurt += u * c
	if c > 1.8: _stagger(c / 6.5); events.append("bump")

## choc avec un autre skieur : c'est l'élan échangé qui décide ; dv = ce qu'il nous donne
func bumped(dv: Vector3) -> void:
	if crash_t > 0.0: return
	var k := dv.length()
	if k > 5.5 and safe <= 0.0: _crash("Collision !", vel + dv * 0.7, dv * 0.7, dv * -0.35); return
	vel += dv; heurt += dv
	if k > 0.5: _stagger(0.3 + k / 5.0)
