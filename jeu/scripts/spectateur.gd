## Regarder un ami skier : la caméra quitte notre skieur, qui attend immobile, et se place derrière l'ami (ou dans ses yeux) comme si on jouait à sa place.
## Tout vient des poses déjà reçues (reseau.gd) : rien de plus ne passe sur le réseau.
class_name Spectateur
extends Node

var m                                  # main.gd
var id := 0                            # l'ami regardé, 0 : personne
var nom: Label                         # qui on regarde, en bas au milieu
var _elan := Vector3.ZERO              # vitesse de notre skieur, rendue au retour
var _dir := Vector3.FORWARD
var _off := Vector3.ZERO
var _vers := Vector3.ZERO
var _yeux := 0                         # l'ami dont la tête est cachée (vue par ses yeux)

func on() -> bool: return id != 0
func ami() -> Reseau.Ami: return m.reseau.amis.get(id)
func visibles() -> Array: return m.reseau.amis.keys().filter(func(k): return not m.reseau.amis[k].poses.is_empty())

func entre(i := 0) -> bool:
	var l := visibles(); if l.is_empty(): return false
	if not l.has(i): i = l[0]
	if id == 0:
		if m.menu.visible and m.menu._from == "home" and float(m.run.get("time", 0.0)) <= 0.0: m._restart(true)      # l'affiche avait tourné le skieur : au retour, il est face à la pente
		if m.slalom.state != "off": m.slalom.stop(); m.chrono.reset(); m.chrono.visible = true; m.crowd.quiet = false; m.hud_msg.text = ""      # slalom abandonné : chronos des pistes et skieurs du domaine reviennent
		_elan = m.skier.vel; m.skier.vel = Vector3.ZERO; m._fig_t = 0.0; m._hint_t = 0.0
	id = i; m.look_off = Vector2.ZERO; m.body.set_first_person(false); m.reseau.montrer(ami().pos); m.reseau.montrer(ami().pos); image(1.0, true)
	m._tell("%sC : changer de vue   ·   Échap : revenir à ton skieur" % ("← → : un autre ami   ·   " if l.size() > 1 else ""), 5.0); return true

## assis sur un siège quand on s'est mis à regarder : le siège l'emmène quand même ; déposé en haut, il attend là
func porte() -> bool: return id != 0 and not m.skier.assis.is_empty()
func depose() -> void: _elan = m.skier.vel; m.skier.vel = Vector3.ZERO

func suivant(s: int) -> void:
	var l := visibles(); if l.size() > 1: entre(l[posmod(l.find(id) + s, l.size())])

func sort() -> void:
	if id == 0: return
	_tete(0); id = 0; if m.skier.speed() == 0.0: m.skier.vel = _elan
	m.skier._need_release = true; m.skier._jump_held = false; nom.visible = false; m.look_off = Vector2.ZERO; m._fig_t = 0.0; m._snap_view()

func _tete(i: int) -> void:            # sa tête et ses bâtons, cachés quand on est dans ses yeux
	if i == _yeux: return
	for k in [_yeux, i]: if m.reseau.amis.has(k): m.reseau.amis[k].corps.set_first_person(k == i)
	_yeux = i

## l'ami vient de réussir une figure : son nom s'affiche comme si c'était la nôtre
func figure(t: String) -> bool:
	if id == 0 or ami() == null or not t.begins_with(ami().nom + " : "): return false
	var f := t.trim_prefix(ami().nom + " : "); m._figure(f, Figures.niveau_nom(f)); return true

func image(dt: float, snap := false) -> void:
	var a := ami()
	if a == null or a.poses.is_empty(): sort(); m._tell("Ton ami est parti", 3.0); return
	for h in m.hands: h.visible = false
	var c: Camera3D = m.camera; var sp := a.vel.length(); var yeux: bool = m.cam_mode == 2; _tete(id if yeux else 0); a.badge.visible = false
	nom.text = a.nom; nom.visible = not m.menu.visible and not m.map_view.visible; nom.reset_size(); nom.position = Vector2((m.ui.size.x - nom.size.x) * 0.5, m.ui.size.y - 64.0)
	c.near = 0.04 if yeux else 0.3
	if yeux:
		var b := a.corps.global_transform.basis.orthonormalized(); var oeil := a.corps.eye_position() + b.z * 0.12; oeil.y = maxf(oeil.y, m.core.height(oeil.x, oeil.z) + 0.16); c.position = oeil
		var plat := Vector3(b.z.x, 0, b.z.z); var h := b.y.lerp(Vector3.UP, 0.6).normalized() if b.y.y > 0.3 else b.y
		if plat.length() < 0.05: h = b.y
		c.look_at(oeil + b.z.rotated(Vector3.UP, m.look_off.x) * 10.0 - b.y * (4.0 - m.look_off.y * 9.0), h); c.fov = 86.0 + minf(8.0, sp * 0.25)
		return
	var tete := Vector3(sin(a.cap), 0, cos(a.cap)); var v := Vector3(a.vel.x, 0, a.vel.z); var veut := v.normalized() if v.length() > 2.5 else tete if snap or _dir.dot(tete) > -0.5 else _dir
	_dir = veut if snap else _dir.lerp(veut, minf(1.0, dt * 2.5 * (1.0 if v.length() > 2.5 else 0.4))).normalized()
	var p := a.pos; var vite := smoothstep(10.0, 26.0, sp); var loin: float = 0.8 if m.cam_mode == 0 else 1.0
	var d: float = ((6.6 - 0.5 * vite) * loin if m.cam_mode == 0 else 16.0) * m.cam_zoom; var h: float = ((4.0 - 1.1 * vite) * loin if m.cam_mode == 0 else 9.6) * m.cam_zoom
	var r: Array = m._derriere(p, _dir.rotated(Vector3.UP, m.look_off.x), d, h, dt, snap)
	_off = r[0] - p if snap else _off.lerp(r[0] - p, 1.0 - exp(-6.0 * dt)); _vers = r[1] - p if snap else _vers.lerp(r[1] - p, 1.0 - exp(-10.0 * dt))
	var q := p + _off; q.y = maxf(q.y, m.core.height(q.x, q.z) + 1.2); c.position = q; c.look_at(p + _vers); m.cam_pos = q; m.cam_look = p + _vers
	c.fov = 62.0 + minf(22.0, sp * 0.62) if snap else lerpf(c.fov, 62.0 + minf(22.0, sp * 0.62), minf(1.0, dt * 2.0))
