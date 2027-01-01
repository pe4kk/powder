class_name Repere
extends Control
## Le ping posé sur le plan (clic droit, map_view.gd), vu en jouant : une épingle à sa place dans la montagne, même cachée par le relief, et la distance. Hors de l'image, elle se tient au bord, du côté où tourner.
## Arrivé dessus, il s'éteint ; il revient dès qu'on repart d'en haut (touche R, plan, remontée), pour refaire le même saut autant qu'on veut. Il ne s'enlève que sur le plan.

const COL := Color(0.93, 0.13, 0.47)      # ni une couleur de piste, ni l'orange des itinéraires, ni le rouge de notre flèche
const PRES := 28.0                     # mètres : on y est
const BORD := Vector2(96, 150)         # marge au bord de l'écran
var police: Font
var at := Vector2.INF                  # monde (x, z)
var haut := 0.0                        # hauteur du sol à cet endroit
var atteint := false
var ecran := Vector2.ZERO              # pointe de l'épingle à l'écran
var cote := 0                          # 0 : à sa vraie place ; -1, 1 : au bord gauche, droit
var _dist := 0.0
var _a := 0.0
var _vu := Vector3.INF                 # où l'on était à l'image d'avant

func _init(p: Font) -> void: police = p; mouse_filter = Control.MOUSE_FILTER_IGNORE; visible = false; set_anchors_preset(Control.PRESET_FULL_RECT)
func actif() -> bool: return at != Vector2.INF
func pose(p: Vector2, y: float) -> void: at = p; haut = y; atteint = false; _a = 0.0; _vu = Vector3.INF

func suivre(cam: Camera3D, foy: Vector3, montre: bool, dt: float) -> void:
	if not actif(): visible = false; return
	var d := Vector2(foy.x, foy.z).distance_to(at)
	if atteint and (_vu.distance_to(foy) > 60.0 or (d > 150.0 and foy.y > haut + 30.0)): atteint = false      # reparti d'ailleurs, ou remonté au-dessus
	if d < PRES: atteint = true
	_vu = foy; _dist = Vector3(at.x, haut, at.y).distance_to(foy)
	_a = move_toward(_a, 0.0 if atteint else 1.0, dt * 4.0); visible = montre and _a > 0.0
	if visible: _place(cam); queue_redraw()

## calculé à la main : en Très légère, la montagne est peinte dans une petite vue à part, et la caméra n'a pas la taille de l'écran
func _place(cam: Camera3D) -> void:
	var p := cam.global_transform.affine_inverse() * Vector3(at.x, haut, at.y); var f := size.y * 0.5 / tan(deg_to_rad(cam.fov) * 0.5); var lim := size.x * 0.5 - BORD.x
	var x := p.x / -p.z * f if p.z < -0.1 else INF
	if absf(x) <= lim: cote = 0; ecran = size * 0.5 + Vector2(x, clampf(-p.y / -p.z * f, BORD.y - size.y * 0.5, size.y * 0.5 - BORD.y)); return
	if cote == 0 or absf(atan2(p.x, -p.z)) < 2.9: cote = 1 if p.x > 0.0 else -1      # droit derrière : elle ne saute pas d'un bord à l'autre
	ecran = size * 0.5 + Vector2(cote * lim, size.y * 0.04)

static func distance(m: float) -> String: return "%d m" % (roundi(m / 10.0) * 10) if m < 995.0 else ("%.1f km" % (m / 1000.0)).replace(".", ",")

## la même épingle sur le plan, la petite carte et la montagne ; p : sa pointe, r : rayon de sa tête
static func epingle(ci: CanvasItem, p: Vector2, r: float, a := 1.0) -> void:
	var c := p - Vector2(0, r * 2.1)
	for e in [[r * 0.28, Color(1, 1, 1, a)], [0.0, Color(COL, a)]]:
		var q := PackedVector2Array([p + Vector2(0, e[0] * 1.3)]); var s: float = r + e[0]
		for i in 25: q.append(c + Vector2.from_angle(lerpf(PI - 0.5, TAU + 0.5, i / 24.0)) * s)
		ci.draw_colored_polygon(q, e[1]); q.append(q[0]); ci.draw_polyline(q, e[1], 1.0, true)
	ci.draw_circle(c, r * 0.36, Color(1, 1, 1, a), true, -1.0, true)

func _draw() -> void:
	var t := Langue.dit(distance(_dist)); var w := police.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 28).x; var o := ecran + Vector2(-w * 0.5, 34)
	if cote != 0:                      # au bord : une petite flèche dit de quel côté tourner
		var b := ecran + Vector2(cote * 34.0, -21.0); var k := Vector2(cote * 13.0, 0)
		for e in [[7.0, Color(1, 1, 1, _a)], [3.6, Color(COL, _a)]]: draw_polyline(PackedVector2Array([b - k * 0.5 + Vector2(0, -12), b + k * 0.5, b - k * 0.5 + Vector2(0, 12)]), e[1], e[0], true)
	epingle(self, ecran, 11.0, _a)
	draw_string_outline(police, o + Vector2(0, 2), t, HORIZONTAL_ALIGNMENT_LEFT, -1, 28, 14, Color(0.08, 0.12, 0.27, 0.20 * _a)); draw_string_outline(police, o, t, HORIZONTAL_ALIGNMENT_LEFT, -1, 28, 7, Color(0.08, 0.12, 0.27, 0.26 * _a)); draw_string(police, o, t, HORIZONTAL_ALIGNMENT_LEFT, -1, 28, Color(1, 1, 1, _a))
