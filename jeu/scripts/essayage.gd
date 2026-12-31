## Onglet « Skieur » des réglages, et pages du carnet : le skieur debout à droite de la liste, pour voir chaque choix aussitôt. Il pivote selon la ligne choisie : de face, le casque de près, les skis, le sac de dos.
## Comme pour le rejeu, notre skieur est mis de côté sans être touché (il peut être en l'air, assis ou par terre) : c'est un autre corps, habillé pareil, posé sur la neige dégagée la plus proche.
class_name Essayage
extends Node3D

const FOV := 38.0
# ligne choisie -> [tour du corps (0 : il regarde la caméra), recul de la caméra (m), hauteur visée (m)]
const VUES := {"": [0.55, 4.7, 0.88], "casque": [0.60, 1.9, 1.32], "lens": [0.42, 1.55, 1.40], "skis": [0.95, 3.7, 0.55], "bag": [2.60, 3.3, 1.12]}

var m                                  # main.gd
var acteur: SkierBody
var _on := false
var _garde := {}
var _p := Vector3.ZERO                 # où il se tient
var _n := Vector3.UP
var _c := Vector3.BACK                 # du skieur vers la caméra
var _vue := Vector3.ZERO               # tour, recul, hauteur du moment
var _t := 0.0
var _lampe: OmniLight3D

func on() -> bool: return _on
func pied() -> Vector3: return _p

## à chaque image, à la place de la caméra du jeu ; rend vrai s'il s'en est occupé
func image(dt: float) -> bool:
	var veut: bool = m.menu.visible and m.menu.montre()
	if veut and not _on: _entre()
	elif not veut and _on: _sort()
	if not _on: return false
	_t += dt; var v: Array = VUES.get(m.menu.ligne, VUES[""]); var but := Vector3(v[0], v[1], v[2])
	_vue = _vue.lerp(but, 1.0 - exp(-5.0 * dt)); _pose(dt); _cadre(); return true

func _entre() -> void:
	var c: Camera3D = m.camera; _garde = {"cam": c.transform, "fov": c.fov, "near": c.near, "corps": m.body.visible, "mains": m.hands.map(func(h): return h.visible)}
	if acteur == null:
		acteur = SkierBody.new(); m.add_child(acteur)
		_lampe = OmniLight3D.new(); _lampe.omni_range = 9.0; _lampe.shadow_enabled = false; _lampe.light_specular = 0.3; _lampe.light_color = Color(1.0, 0.97, 0.93); _lampe.light_cull_mask = 1 << 19; add_child(_lampe)
		for n in acteur.find_children("*", "VisualInstance3D", true, false): n.layers |= 1 << 19      # la lampe n'éclaire que lui, pas la neige
	_on = true; _place(); habille(); acteur.visible = true; m.body.visible = false
	for h in m.hands: h.visible = false
	var v: Array = VUES[""]; _vue = Vector3(v[0], v[1], v[2]); m.rejeu._coupure()

func _sort() -> void:
	_on = false; acteur.visible = false; _lampe.visible = false; var c: Camera3D = m.camera
	c.transform = _garde.cam; c.fov = _garde.fov; c.near = _garde.near; m.body.visible = _garde.corps
	for i in m.hands.size(): m.hands[i].visible = _garde.mains[i]
	m.rejeu._coupure()

## tenue, skis, casque, masque et sac du moment (appelé aussi à chaque choix)
func habille() -> void:
	if _on: m.rejeu.habille(acteur); acteur.weather(0.0, 0.0)

## la neige dégagée la plus proche, et le côté d'où le regarder : au soleil, sans arbre ni mur devant l'objectif
func _place() -> void:
	var o: Vector3 = m.v_pos; var best := INF; var s: Vector3 = Mood.sun_dir(m._mood()); var soleil := Vector2(s.x, s.z).normalized()
	for r: float in [0.0, 5.0, 10.0, 16.0, 24.0, 34.0]:
		for i in (1 if r == 0.0 else 10):
			var q := Vector2(o.x, o.z) + Vector2.from_angle(TAU * i / 10.0) * r
			if not m.core.inside(q.x, q.y, 60.0): continue
			var h: float = m.core.height(q.x, q.y); var n: Vector3 = m.core.base_normal(q.x, q.y); var p := Vector3(q.x, h, q.y)
			var cout := (1.0 - n.y) * 9.0 + r * 0.03 + (0.0 if _libre(q, h, 1.6) else 30.0)
			if cout >= best: continue
			for k in 12:
				var d := soleil.rotated(TAU * k / 12.0); var c2 := cout + 1.1 * absf(absf(angle_difference(soleil.angle(), d.angle())) - 0.7)
				for e: float in [1.6, 3.2, 4.8]:
					var w := q + d * e
					if not _libre(w, h + 0.8, 0.9): c2 += 5.0
					c2 += 4.0 * maxf(0.0, m.core.height(w.x, w.y) - h - 0.5)
				if c2 < best: best = c2; _p = p; _n = n; _c = Vector3(d.x, 0, d.y)
		if best < 1.5: break
	_p.y += 0.03

func _libre(q: Vector2, h: float, r: float) -> bool:
	var a: Dictionary = m.forest.nearest(q.x, q.y, 5.0); var k: Dictionary = m.rocks.nearest(q.x, q.y, 5.0)
	return (a.i < 0 or a.d > r + 0.8 + m.forest.hs[a.i] * 0.10) and (k.i < 0 or k.d > k.rad * 1.5 + r) and m.station.hit(q, r).is_empty() and m.solids.plafond(q.x, q.y, h + 0.5) > h + 6.0 and m.rocks.probe(Vector3(q.x, h + 1.0, q.y), 0.6) == Vector3.ZERO

func _pose(dt: float) -> void:
	var f := _c.rotated(Vector3.UP, _vue.x); f = (f - _n * f.dot(_n)).normalized()
	acteur.global_transform = Transform3D(Basis(_n.cross(f).normalized(), _n, f), _p); acteur.ski_pitch = 0.0
	acteur.neige = m.core; acteur.vite = 0.0; acteur.pas = maxf(dt, 0.004); acteur.au_sol = true; acteur.viv.k = 0.0
	acteur.pose(0.45, 0.10, 0.0, _t, 0.0, 0.0, 0.0, 0, 0.0)

## le skieur au milieu de la partie droite de l'écran, celle que la liste laisse libre
func _cadre() -> void:
	var c: Camera3D = m.camera; var l: float = _vue.y * tan(deg_to_rad(FOV) * 0.5); var e: Vector2 = c.get_viewport().get_visible_rect().size; var rt := Vector3.UP.cross(_c)
	c.fov = FOV; c.position = _p + Vector3(0, _vue.z + 0.12 * _vue.y, 0) + _c * _vue.y - rt * l * e.x / maxf(1.0, e.y) * (0.42 if m.menu.page == "skieur" else 0.62)
	c.position.y = maxf(c.position.y, m.core.height(c.position.x, c.position.z) + 0.45); var vise := c.position - _c * _vue.y; vise.y = _p.y + _vue.z; c.look_at(vise)
	var clair: float = m.forest.sunlit(_p + Vector3(0, 0.9, 0), m.sun.global_basis.z.normalized()) * (1.0 - m._shade_k); acteur.lueur(Mood._v3(m.sun.light_color) * m.sun.light_energy * clair)
	_lampe.visible = true; _lampe.position = _p + _c * 3.0 + Vector3(0, 2.6, 0) - rt * 1.2; _lampe.light_energy = LAMPE.x if m._mood() != 6 else LAMPE.y
const LAMPE := Vector2(0.9, 2.2)      # le jour, la nuit : assez pour voir les couleurs même à l'ombre
