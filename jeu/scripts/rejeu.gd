## Revoir son saut : les dernières secondes de glisse sont gardées en permanence, telles qu'on les a vues (corps, skis, bâtons, chute). Une touche (B) les rejoue, vues par un cadreur ;
## puis on repart exactement d'où l'on était. Pendant ce temps notre skieur est mis de côté sans être touché : c'est un autre corps, habillé pareil, qui rejoue la scène.
## Rien n'est envoyé aux amis (ils nous voient attendre), les chronos sont arrêtés comme dans le menu.
class_name Rejeu
extends Node

const GARDE := 1500                    # images gardées, une vingtaine de secondes
const PAS := 1.0 / 72.0                # au plus une image gardée tous les…
const DUREE := 10.0                    # longueur d'un rejeu, au plus (s)
const LENT := 0.35
const VUES := 3                        # de côté, posté au bord, devant lui
const CLE := 0.2                       # la caméra choisit sa place tous les… (s)

class Image_:
	var t := 0.0
	var T := Transform3D()             # corps
	var pos := Vector3.ZERO            # pieds
	var os: Array[Quaternion] = []
	var bassin := Vector3.ZERO
	var mat: Array[Transform3D] = []   # skis, colliers, bâtons
	var libres: Array[Transform3D] = []      # skis déchaussés
	var air := Vector3.ZERO
	var poudre := 0.0                  # neige accrochée à la tenue
	var laboure := 0.0
	var expire := 0.0                  # son souffle, pour la buée
	var effort := 0.0
	var vel := Vector3.ZERO
	var e := PackedFloat32Array()      # état de la glisse, dans l'ordre d'ETAT
	var sol := true
	var fort := false                  # en l'air, sur un rail ou en pleine chute
	var chute := false
	var ev: Array = []                 # bruits et nuages de neige : [événement, force]
const ETAT := ["lean", "skid", "carve", "compress", "mogul", "deep", "sink", "floaty", "brake", "on_piste", "rail_side", "tuck", "on_rock", "switch", "riding"]

var m                                  # main.gd
var acteur: SkierBody
var ombre: Skier                       # l'état de la glisse au moment rejoué : gerbes et bruits s'y lisent comme en jeu
var t := 0.0                           # instant rejoué
var debut := 0.0
var fin := 0.0
var vue := 0
var lent := false
var centre := Vector3.ZERO             # milieu du corps rejoué
var _on := false
var _l: Array[Image_] = []             # anneau
var _tete := 0                         # place de la plus ancienne
var _nb := 0
var _h := 0.0
var _dern := -1.0
var _vu := Vector3.INF
var _ev: Array = []
var _objs: Array[Node3D] = []
var _bassin := -1
var _i := 0
var _vit := 1.0
var _garde := {}                       # ce qu'il faudra rendre tel quel
var _tas: Ragdoll                      # en chute, les gerbes regardent seulement s'il y en a une
var _c := {}                           # vue -> trajet de la caméra
var _cs := PackedVector3Array()        # milieu du corps, lissé, et sens de la course, tous les CLE
var _sens := PackedVector3Array()
var _plan := -1

func on() -> bool: return _on
func _im(i: int) -> Image_: return _l[(_tete + i) % _l.size()]
func coupe() -> void: _nb = 0; _tete = 0; _ev.clear(); _dern = -1.0; _vu = Vector3.INF

# ---------------------------------------------------------------- garder
## les événements de cette image, avant que le jeu ne les efface
func entend(l: Array[String]) -> void:
	for e in l:
		match e:
			"crash": _ev.append([e, m.skier.force, m.skier.crash_msg])
			"land": _ev.append([e, clampf(m.skier.speed() / 28.0, 0.0, 1.0)])
			"thud": _ev.append([e, m.skier.thud])
			"jump", "trick", "grab", "railon", "metal", "stagger", "rise", "branch": _ev.append([e, 1.0])

## à chaque image de jeu, une fois le corps en place
func note(dt: float) -> void:
	_h += dt; var p: Vector3 = m.v_pos
	if _vu != Vector3.INF and p.distance_to(_vu) > 3.0 + m.skier.speed() * dt * 2.0: var ev := _ev.duplicate(); coupe(); _ev = ev      # téléporté : ce qui précède n'a plus de suite
	_vu = p
	if _h - _dern >= (PAS if not SkierBody.compact else 1.0 / 34.0): _prends()      # Très légère : une trentaine par seconde suffisent, le rejeu passe en douceur de l'une à l'autre

func _prends() -> void:
	var b: SkierBody = m.body; var s: Skier = m.skier; var f: Image_
	if _objs.is_empty(): for n in b.skis + b.cuffs + b.poles: _objs.append(n)
	if _bassin < 0: _bassin = b.bi["pelvis"]
	if _nb < _l.size(): f = _im(_nb); _nb += 1
	elif _l.size() < GARDE: f = Image_.new(); f.os.resize(b.sk.get_bone_count()); f.mat.resize(_objs.size()); f.e.resize(ETAT.size()); _l.append(f); _nb += 1      # l'anneau grandit tant qu'il n'est pas plein ; ensuite plus rien n'est créé
	else: f = _l[_tete]; _tete = (_tete + 1) % _l.size()
	var sk := b.sk; var os := f.os
	for i in os.size(): os[i] = sk.get_bone_pose_rotation(i)
	f.bassin = sk.get_bone_pose_position(_bassin); f.T = b.global_transform; f.pos = m.v_pos; f.t = _h; _dern = _h
	for i in _objs.size(): f.mat[i] = _objs[i].transform
	if b._off: f.libres = [(b.skis[0].get_child(0) as Node3D).global_transform, (b.skis[1].get_child(0) as Node3D).global_transform]
	elif not f.libres.is_empty(): f.libres = []
	f.air = b.air; f.poudre = m._snowy; f.expire = b.viv.expire; f.effort = b.viv.effort; f.laboure = m._laboure; f.vel = s.vel; f.sol = s.grounded; f.chute = s.crash_t > 0.0
	f.fort = s.assis.is_empty() and (not s.grounded or s.riding or f.chute); f.ev = _ev; _ev = []
	var e := f.e; e[0] = s.lean; e[1] = s.skid; e[2] = s.carve; e[3] = s.compress; e[4] = s.mogul; e[5] = s.deep; e[6] = s.sink; e[7] = s.floaty; e[8] = s.brake; e[9] = s.on_piste; e[10] = s.rail_side; e[11] = s.tuck; e[12] = s.on_rock; e[13] = float(s.switch); e[14] = float(s.riding)

# ---------------------------------------------------------------- entrer, sortir
## le dernier saut (ou rail, ou chute), son élan et sa réception ; sans saut récent, les six dernières secondes
func _choisit() -> void:
	var n := _nb; fin = _im(n - 1).t; debut = maxf(_im(0).t, fin - 6.0); var a := -1; var z := -1; var i := n - 1
	while i >= 0:
		if _im(i).fort:
			if z < 0 or a >= 0 and _im(a).t - _im(i).t > 0.25:      # un frôlement de la neige entre deux ne coupe pas le saut
				if z >= 0 and _im(z).t - _im(a).t > 0.45: break
				z = i
			a = i
		i -= 1
	if z < 0 or _im(z).t - _im(a).t <= 0.45: return
	var t0 := _im(a).t; fin = minf(fin, _im(z).t + 2.2); debut = maxf(_im(0).t, maxf(t0 - 2.5, fin - DUREE))
	if debut > t0 - 0.6: debut = maxf(_im(0).t, t0 - 1.5); fin = minf(fin, debut + DUREE)

func entre() -> bool:
	if _on or _nb < 2 or m.spect.on() or m.bench.on or m.slalom.state == "count": return false
	_prends(); _choisit()
	if fin - debut < 0.8: return false
	_on = true; t = debut; _i = 0; vue = 0; lent = false; _vit = 1.0; _c.clear(); _plan = -1
	var c: Camera3D = m.camera; _garde = {"cam": c.transform, "fov": c.fov, "near": c.near, "corps": m.body.visible, "ui": m.ui.visible, "look": m.look_off, "zoom": m.cam_zoom, "mains": m.hands.map(func(h): return h.visible)}
	if acteur == null:
		acteur = SkierBody.new(); m.add_child(acteur); ombre = Skier.new(m.core, m.mask, m.forest); ombre.rocks = m.rocks; ombre.station = m.station; ombre.solids = m.solids; ombre.parc = m.parc; _tas = Ragdoll.new(m.core, m.skier.pos, Basis(), Vector3.ZERO)
	_habille(); acteur.visible = true; m.body.visible = false; m.ui.visible = false
	for h in m.hands: h.visible = false
	_neiges(true); _trajet(); _cadre(vue); image(0.0); return true

## tenue, skis, casque, masque et sac du moment
func _habille() -> void:
	var o: Dictionary = m.menu.opts; var b: SkierBody = m.body
	acteur.tissu(SkierBody._fin); acteur.leger(SkierBody.compact); acteur.wear(b.worn); acteur.set_bag(b.bag); acteur.casque(b.porte); Skis.poser(acteur.skis, int(m.args.get("skis", o.get("skis", 0)))); var ln := clampi(int(m.args.get("masque", o.get("lens", 0))), 0, SkierBody.LENS.size() - 1); acteur.lens(ln if m.args.has("masque") or m.menu.lens_ok(ln) else 0); acteur.set_first_person(false)

func _neiges(vide: bool) -> void:
	if vide: m.boules.efface(); m.buee.efface()
	for p: GPUParticles3D in [m.spray, m.plume, m.cloud, m.jet, m.burst]:
		p.speed_scale = 1.0
		if vide: p.emitting = false; p.restart(); p.emitting = false

func sort() -> void:
	if not _on: return
	_on = false; acteur.visible = false; var c: Camera3D = m.camera
	c.transform = _garde.cam; c.fov = _garde.fov; c.near = _garde.near; m.body.visible = _garde.corps; m.ui.visible = _garde.ui; m.look_off = _garde.look; m.cam_zoom = _garde.zoom
	for i in m.hands.size(): m.hands[i].visible = _garde.mains[i]
	_neiges(true); m.vive.coupe(); m.audio.slow = 1.0; m.skier._need_release = true; m.skier._jump_held = false; _coupure()

## la caméra vient de changer de place : ce que la montagne cachait se montre tout de suite
func _coupure() -> void: if m.masquage.actif: m.masquage._avant = Vector3.INF

func _touches() -> void:
	if m.menu.visible or m.map_view.visible: sort(); return
	for a in ["revoir", "quit", "ui_cancel", "map", "reset"]: if Input.is_action_just_pressed(a): sort(); return
	if Input.is_action_just_pressed("camera"): vue = (vue + 1) % VUES; _cadre(vue)
	if Input.is_action_just_pressed("jump"): lent = not lent
	if Input.is_action_just_pressed("mute"): m.audio.toggle_mute()

# ---------------------------------------------------------------- rejouer
## le corps, exactement comme il était à l'instant q
func pose(q: float) -> void:
	_i = clampi(_i, 0, _nb - 2)
	while _i > 0 and _im(_i).t > q: _i -= 1
	while _i < _nb - 2 and _im(_i + 1).t <= q: _i += 1
	var f := _im(_i); var g := _im(_i + 1); var u := clampf((q - f.t) / maxf(1e-5, g.t - f.t), 0.0, 1.0); var a := acteur
	a.global_transform = f.T.interpolate_with(g.T, u); var sk := a.sk
	for i in f.os.size(): sk.set_bone_pose_rotation(i, f.os[i].slerp(g.os[i], u))
	sk.set_bone_pose_position(_bassin, f.bassin.lerp(g.bassin, u)); var k := 0
	for n: Node3D in a.skis + a.cuffs + a.poles: n.transform = f.mat[k].interpolate_with(g.mat[k], u); k += 1
	for i in 2:
		var ski: Node3D = a.skis[i].get_child(0)
		if f.libres.is_empty(): ski.transform = Transform3D()
		else: ski.global_transform = f.libres[i] if g.libres.is_empty() else f.libres[i].interpolate_with(g.libres[i], u)
	a.air = f.air.lerp(g.air, u); a.weather(lerpf(f.poudre, g.poudre, u), smoothstep(5.0, 28.0, f.vel.length())); a._plis(); a.viv.expire = lerpf(f.expire, g.expire, u); a.viv.effort = lerpf(f.effort, g.effort, u)
	var o := ombre; o.vel = f.vel.lerp(g.vel, u); o.pos = f.pos.lerp(g.pos, u); o.grounded = f.sol; o.crash_t = 1.0 if f.chute else 0.0; o.doll = _tas if f.chute else null; o.t = q
	for i in ETAT.size(): var v := lerpf(f.e[i], g.e[i], u); o.set(ETAT[i], v if i < 12 else roundi(f.e[i]) if i == 12 else f.e[i] > 0.5)
	centre = a.global_transform * Vector3(0, 0.95, 0)

func image(vrai: float) -> void:
	if vrai > 0.0: _touches()      # à la première image, la touche qui l'a ouvert est encore enfoncée
	if not _on: return
	var av := t; var dt := minf(vrai, 0.08); _vit = move_toward(_vit, LENT if lent else 1.0, dt * 3.0); t += dt * _vit
	if t >= fin: sort(); return
	var w := dt if m.reseau.ensemble() else dt * _vit      # le monde continue autour, au ralenti lui aussi ; à plusieurs, jamais
	pose(t); m._attend = true
	if m._porte(w): m._sync_view(m.acc / m.STEP); m._update_body(w)      # assis, notre siège continue de monter
	m.crowd.update(w, m.skier.pos); m._traces_foule(); m.station.update(w, m.camera.position); m._ensemble(vrai)
	_filme(dt * _vit, dt <= 0.0)
	# gerbes, ombre de la montagne et bruits : les mêmes fonctions qu'en jeu, le temps de cette image, avec l'état d'alors
	var s0: Skier = m.skier; var b0: SkierBody = m.body; var p0: Vector3 = m.v_pos; var l0: float = m._laboure; var e0: Array[String] = s0.events; var c: Camera3D = m.camera
	m.skier = ombre; m.body = acteur; m.v_pos = ombre.pos; m._laboure = _im(_i).laboure; var o := ombre; var b := acteur.global_transform; var au_sol := o.grounded and o.crash_t <= 0.0 and o.speed() > 0.5
	if o.switch: b.basis = Basis(-b.basis.x, b.basis.y, -b.basis.z)
	for p: GPUParticles3D in [m.spray, m.plume, m.cloud, m.jet, m.burst]: p.speed_scale = _vit
	m.vive.suit(o.pos, o.vel, [acteur.skis[0].global_transform, acteur.skis[1].global_transform], o.deep, o.sink, 0.0, 0.0, false, maxf(dt, 0.004)); m._carre_vif(); m._gerbes(au_sol, b); m._shade(dt); m._souffle(dt * _vit, true)
	m.forest.passe(o.pos, o.vel, dt * _vit); m.forest.frame(dt); m.masquage.suit(dt, o.vel); m.forest.see_through(c.position, centre)
	for i in range(maxi(0, _i - 12), _i + 1): var f := _im(i); if f.t > av and f.t <= t: for e in f.ev: _bruit(e)
	m.audio.slow = _vit; m.audio.update(dt, o, false, m.station.lift_near, m.crowd.who, c.position)
	m.flakes.global_position = c.position + o.vel * 0.45; m.flakes.speed_scale = _vit; (m.flakes.draw_pass_1.surface_get_material(0) as ShaderMaterial).set_shader_parameter("vel", o.vel); m.flakes.amount_ratio = 0.15 + 0.85 * clampf((o.speed() - 6.0) / 22.0, 0.0, 1.0)
	m.skier = s0; m.body = b0; m.v_pos = p0; m._laboure = l0; s0.events = e0; s0.events.erase("metal")
	Mood.sea(int(m.args.get("mood", m.menu.opts.mood)), c.position.y); m.terrain.update(c.position); m.rocks.suit(c.position); m.voie.update(dt, centre); m.frames += 1

func _bruit(e: Array) -> void:
	var a: SkiAudio = m.audio; var f: float = e[1]
	match e[0]:
		"crash": m._puff(0.4 + 0.6 * f); a.crash(e[2], f)
		"land": m._puff(0.5); a.play("land", lerpf(0.15, 1.0, f))
		"thud": m._puff(clampf(f / 10.0, 0.25, 0.8)); a.play("land", clampf(f / 9.0, 0.3, 1.0))
		"jump": a.play("jump", m._loud(0.8))
		"trick": a.play("whoosh", 0.45)
		"grab": a.play("pole", 0.25)
		"railon": m._puff(0.12); a.play("metal", m._loud(0.45), 1.15)
		"metal": a.play("metal", m._loud(0.7))
		"stagger": m._puff(0.3); a.play("land", 0.35)
		"rise": m._puff(0.25)
		"branch": a.play("branch", m._loud(0.6))

# ---------------------------------------------------------------- le cadreur
## Tout le trajet est connu d'avance : la caméra choisit ses places sur l'ensemble de la scène (la suite de places la moins chère, comme un cadreur qui a repéré),
## puis son chemin est lissé, et recommencé s'il passe encore dans un arbre, un mur, un rocher ou la neige.
func _lisse(l: PackedVector3Array, s: float) -> PackedVector3Array:
	var o := PackedVector3Array(); o.resize(l.size()); var r := ceili(s * 2.5)
	for i in l.size():
		var v := Vector3.ZERO; var p := 0.0
		for j in range(-r, r + 1): var k := clampi(i + j, 0, l.size() - 1); var g := exp(-0.5 * (j / s) * (j / s)); v += l[k] * g; p += g      # aux deux bouts, elle s'arrête au lieu de tirer vers le milieu
		o[i] = v / p
	return o

func _trajet() -> void:
	var n := ceili((fin - debut) / CLE) + 1; _cs.resize(n); _sens.resize(n); var c := PackedVector3Array(); var j := 0; c.resize(n); var der := Vector3(sin(m.skier.yaw), 0, cos(m.skier.yaw)); var va := PackedVector3Array(); va.resize(n)
	for k in n:
		var q := debut + k * CLE
		while j < _nb - 2 and _im(j + 1).t <= q: j += 1
		var f := _im(j); c[k] = f.T * Vector3(0, 0.95, 0); va[k] = Vector3(f.vel.x, 0, f.vel.z)
	_cs = _lisse(c, 1.3); va = _lisse(va, 4.0)
	for k in n: if va[k].length() > 0.8: der = va[k].normalized(); break
	for k in n:
		if va[k].length() > 0.8: der = va[k].normalized()
		_sens[k] = der

## 0 : place libre pour la caméra ; sinon ce qui la gêne
func gene(q: Vector3) -> String:
	if not m.core.inside(q.x, q.z, 4.0): return "bord"
	var h: float = m.core.height(q.x, q.z)
	if q.y < h + 0.8: return "neige"
	var pa: float = m.solids.paroi(q.x, q.z)
	if pa > q.y - 0.6 and pa < q.y + 12.0: return "paroi"
	if not m.solids.wall(Vector2(q.x, q.z), 0.5, q.y - 0.4, q.y + 0.4).is_empty(): return "mur"
	if m.rocks.probe(q, 0.5) != Vector3.ZERO: return "rocher"
	var f: Forest = m.forest
	for i in f.around(Vector2(q.x, q.z), 5.0):
		var x := f.xs[i]; var z := f.zs[i]; var d := Vector2(x - q.x, z - q.z).length() - 0.6; var hs := f.hs[i]
		if d < hs * 0.17:
			var k: float = (q.y - m.core.height(x, z)) / hs
			if k < 1.05 and d < hs * 0.17 * maxf(0.0, 1.0 - k): return "sapin"
	return ""

## ce qui s'interpose entre la caméra et lui : 0 rien, 1 à 8 des branches, 30 un mur ou la neige
func _masque(q: Vector3, c: Vector3) -> float:
	var d := c - q; var plat := Vector2(d.x, d.z); var l := plat.length(); var o := 0.0
	for u: float in [0.25, 0.5, 0.75]:
		var p := q + d * u
		if p.y < m.core.height(p.x, p.z) + 0.25 or not m.solids.wall(Vector2(p.x, p.z), 0.1, p.y - 0.1, p.y + 0.1).is_empty() or m.solids.paroi(p.x, p.z) > p.y: return 30.0
		if m.rocks.probe(p, 0.15) != Vector3.ZERO: return 20.0
	var f: Forest = m.forest
	for i in f.around(Vector2(q.x, q.z) + plat * 0.5, l * 0.5 + 2.0):
		var e := Vector2(f.xs[i] - q.x, f.zs[i] - q.z); var u := clampf(e.dot(plat) / maxf(0.01, l * l), 0.0, 1.0); var hs := f.hs[i]; var de := e.distance_to(plat * u) - 0.25
		if u > 0.93 or de > hs * 0.13: continue
		var k: float = (q.y + d.y * u - m.core.height(f.xs[i], f.zs[i])) / hs
		if k < 1.0 and de < hs * 0.13 * (1.0 - maxf(k, 0.0)): o += 4.0
	return minf(o, 12.0)

## places possibles autour de lui, dans le repère de la course : [angle depuis l'avant, recul, hauteur en plus, prix]
static func _places(genre: int) -> Array:
	var o := []; var but := 88.0 if genre == 0 else 28.0
	for a: float in ([0.0, 24.0, -24.0, 48.0, -48.0] if genre == 0 else [0.0, 22.0, 45.0, -16.0]):
		for d: float in ([8.2, 5.4] if genre == 0 else [9.0, 6.0]):
			for h: float in [0.0, 1.5, 3.4]: o.append([deg_to_rad(but + a), d, h, absf(a) / 24.0 * 0.8 + (0.0 if d > 7.0 else 1.0) + h * 0.7])
	return o

func _place(k: int, e: Array, cote: float) -> Vector3:
	var c := _cs[k]; var q: Vector3 = c + _sens[k].rotated(Vector3.UP, e[0] * cote) * e[1]; var h: float = m._ground(q.x, q.z); var bas: float = m._ground(c.x, c.z) + 0.95
	q.y = maxf(h + 1.25, lerpf(bas, c.y, 0.55) + 0.25) + e[2]; return q      # un peu plus bas que lui dès qu'il s'envole

func _suivi(genre: int) -> Dictionary:
	var pl := _places(genre); var n := _cs.size(); var best := {}
	for cote: float in [1.0, -1.0]:
		var o := []; var prix := []
		for k in n:
			var ok := PackedVector3Array(); var pk := PackedFloat32Array()
			for e in pl: var q := _place(k, e, cote); ok.append(q - _cs[k]); pk.append(e[3] + (400.0 if gene(q) != "" else _masque(q, _cs[k])))
			o.append(ok); prix.append(pk)
		for essai in 5:
			var r := _chemin(o, prix); var ch := PackedVector3Array(); for k in n: ch.append(o[k][r[0][k]])
			ch = _lisse(ch, 1.7 - 0.25 * essai); var faux := 0
			for k in (n - 1) * 4 + 1:      # aussi entre deux places, sur le chemin même qu'elle suivra
				var i := mini(k / 4, n - 2); var u := k * 0.25 - i; var q := _courbe(_cs, i, u, n) + _courbe(ch, i, u, n)
				if gene(q) != "":
					faux += 1
					for j in range(maxi(0, i - 1), mini(n, i + 3)): prix[j][r[0][j]] += 60.0
			var total: float = r[1] + faux * 500.0
			if best.is_empty() or total < best.prix: best = {"off": ch, "prix": total, "faux": faux}
			if faux == 0: break
		if cote > 0.0 and best.prix < n * 0.4: break      # déjà très bien de ce côté
	return best

## la suite de places la moins chère, changer de place coûtant d'autant plus qu'elle est loin
func _chemin(o: Array, prix: Array) -> Array:
	var n := o.size(); var c: int = o[0].size(); var cout: PackedFloat32Array = prix[0].duplicate(); var de := []
	for k in range(1, n):
		var nv := PackedFloat32Array(); var d := PackedInt32Array(); nv.resize(c); d.resize(c); var oa: PackedVector3Array = o[k - 1]; var ob: PackedVector3Array = o[k]; var pk: PackedFloat32Array = prix[k]
		for j in c:
			var b := INF; var bi := 0; var q := ob[j]
			for i in c: var v := cout[i] + oa[i].distance_squared_to(q) * 0.45; if v < b: b = v; bi = i
			nv[j] = b + pk[j]; d[j] = bi
		cout = nv; de.append(d)
	var z := 0
	for i in c: if cout[i] < cout[z]: z = i
	var r := PackedInt32Array(); r.resize(n); r[n - 1] = z
	for k in range(n - 2, -1, -1): r[k] = de[k][r[k + 1]]
	return [r, cout[z]]

## posté au bord : une place fixe pour l'élan, une pour le saut, une pour la suite ; il tourne la tête et règle son zoom
func _poste() -> Dictionary:
	var n := _cs.size(); var bouts := [0]; var fort := false
	for i in _nb:
		var f := _im(i); if f.t < debut or f.t > fin: continue
		if f.fort != fort: fort = f.fort; var k := clampi(roundi((f.t - debut + (-0.5 if fort else 1.4)) / CLE), 0, n - 1); if k - bouts[-1] >= 7 and n - k >= 7: bouts.append(k)
	bouts.append(n); var l := []
	for s in bouts.size() - 1:
		var a: int = bouts[s]; var b: int = bouts[s + 1] - 1; var best := []; var bp := INF; var pas := maxi(1, (b - a) / 7)
		for u: float in [0.6, 0.35, 0.85]:
			var i := int(lerpf(a, b, u)); var c := _cs[i]
			for cote: float in [1.0, -1.0]:
				for d: float in [8.0, 12.0, 5.5]:
					for h: float in [1.6, 3.6]:
						var q := c + _sens[i].rotated(Vector3.UP, 1.35 * cote) * d; q.y = m._ground(q.x, q.z) + h
						if gene(q) != "": continue
						var p := h * 0.3 + absf(d - 8.0) * 0.15 + absf(u - 0.6)
						for k in range(a, b + 1, pas): var e := q.distance_to(_cs[k]); p += _masque(q, _cs[k]) + maxf(0.0, 4.5 - e) * 3.0 + maxf(0.0, e - 45.0) * 0.1
						if p < bp: bp = p; best = [a, q]
		l.append(best if not best.is_empty() else [a, Vector3.INF])
	return {"postes": l}

func _cadre(v: int) -> void:
	if not _c.has(v):
		_c[v] = {} if v == 1 else _suivi(0 if v == 0 else 1)
		if v == 1 or _c[v].faux > 0: _c[v] = _poste()      # forêt trop serrée pour le suivre d'un bout à l'autre : elle se poste
	_plan = -1; _coupure()

func _filme(dt: float, coup: bool) -> void:
	var c: Camera3D = m.camera; var x := clampf((t - debut) / CLE, 0.0, _cs.size() - 1.001); var i := int(x); var u := x - i; var d: Dictionary = _c[vue]; var q := Vector3.INF; var fov := 42.0
	if d.has("postes"):
		var j := 0; while j < d.postes.size() - 1 and d.postes[j + 1][0] <= x: j += 1
		if j != _plan: _plan = j; coup = true; _coupure()
		q = d.postes[j][1]; if q != Vector3.INF: fov = clampf(rad_to_deg(2.0 * atan(3.4 / q.distance_to(centre))), 13.0, 58.0)
	if q == Vector3.INF:      # chemin arrondi entre deux places
		var off: PackedVector3Array = d.off if d.has("off") else _c.get_or_add(0, _suivi(0)).off; var n := off.size(); q = _courbe(_cs, i, u, n) + _courbe(off, i, u, n)
		if _plan < 0: _plan = 0; coup = true
	var g := ""
	for k in 12:      # dernier recours : entre deux places vérifiées, elle se rapproche plutôt que de traverser quelque chose
		g = gene(q); if g == "": break
		q = q.lerp(centre, 0.12) if g != "neige" else Vector3(q.x, m._ground(q.x, q.z) + 0.9, q.z)
	c.near = 0.1; c.position = q; c.fov = fov if coup else lerpf(c.fov, fov, 1.0 - exp(-5.0 * dt))
	c.look_at(centre.lerp(_courbe(_cs, i, u, _cs.size()), 0.4))      # le trajet lissé est connu d'avance : elle le suit sans retard ni tremblement

static func _courbe(l: PackedVector3Array, i: int, u: float, n: int) -> Vector3: return l[i].cubic_interpolate(l[mini(i + 1, n - 1)], l[maxi(i - 1, 0)], l[mini(i + 2, n - 1)], u)
