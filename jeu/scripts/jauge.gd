class_name Jauge
extends Control
## élan des figures, en haut à droite : combien de vitesse en plus, et combien de temps il reste. Rien quand il n'y a pas d'élan.

const L := 260.0                       # longueur de la barre, pleine à Skier.ELAN_MAX
var police: Font
var gras: Font
var plein := 0.0                       # ce qui est dessiné : rejoint le vrai élan en douceur
var reste := 0.0                       # part des 15 s qui reste
var _eclat := 0.0                      # vient de monter
var _vu := 0.0
var _a := 0.0                          # opacité
var _lecons := 3                       # l'explication s'affiche aux trois premières figures de la partie
var _lecon_t := 0.0

func _init(p: Font, g: Font) -> void: police = p; gras = g; mouse_filter = Control.MOUSE_FILTER_IGNORE; visible = false

## la jauge prend les couleurs des figures, de plus en plus chaude jusqu'au plein
static func teinte(k: float) -> Color:
	var x := clampf(k, 0.0, 1.0) * (Figures.TEINTES.size() - 1); var i := mini(int(x), Figures.TEINTES.size() - 2); return Figures.TEINTES[i].lerp(Figures.TEINTES[i + 1], x - i)

func suivre(s: Skier, dt: float) -> void:
	var e := s.elan_total(); var k := e / Skier.ELAN_MAX
	if e > 0.0 and s.elans.size() > 0:
		var r: float = s.elans[-1][1] / Skier.ELAN_T
		if r > reste + 0.02 or e > _vu + 0.0005:
			_eclat = 1.0
			if _lecons > 0: _lecons -= 1; _lecon_t = 7.0
		reste = r
	else: reste = 0.0; _lecon_t = minf(_lecon_t, 0.3)
	_vu = e; _eclat = move_toward(_eclat, 0.0, dt * 1.4); _lecon_t -= dt
	plein = lerpf(plein, k, 1.0 - exp(-dt * 7.0)) if absf(plein - k) > 0.001 else k
	_a = move_toward(_a, 1.0 if e > 0.0 else 0.0, dt * (6.0 if e > 0.0 else 2.0))
	visible = _a > 0.0
	if visible: queue_redraw()

func _texte(p: Vector2, t: String, f: Font, taille: int, c: Color) -> void:      # finit en p.x ; mêmes halos que le reste de l'affichage
	p.x -= f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, taille).x
	draw_string_outline(f, p + Vector2(0, 3), t, HORIZONTAL_ALIGNMENT_LEFT, -1, taille, 16, Color(0.08, 0.12, 0.27, 0.20 * c.a)); draw_string_outline(f, p, t, HORIZONTAL_ALIGNMENT_LEFT, -1, taille, 7, Color(0.08, 0.12, 0.27, 0.22 * c.a)); draw_string(f, p, t, HORIZONTAL_ALIGNMENT_LEFT, -1, taille, c)

var _boite := StyleBoxFlat.new()
func _barre(x0: float, x1: float, y: float, e: float, c: Color) -> void:      # barre aux bouts ronds
	_boite.bg_color = c; _boite.set_corner_radius_all(ceili(e * 0.5)); draw_style_box(_boite, Rect2(x0, y - e * 0.5, maxf(x1 - x0, e), e))

func _draw() -> void:
	var c := teinte(plein).lerp(Color.WHITE, _eclat * 0.7)      # s'éclaire quand elle vient de monter
	var fin := 1.0 if reste > 0.2 or reste <= 0.0 else 0.62 + 0.38 * cos(reste * Skier.ELAN_T * TAU * 1.5)      # les trois dernières secondes, elle bat
	c.a = _a * fin; var blanc := Color(1, 1, 1, _a * fin); var nuit := Color(0.08, 0.12, 0.27, 0.30 * _a); var n := "+ %d %%" % roundi(plein * Skier.ELAN_MAX * 100.0)
	_texte(Vector2(0, 40), n, gras, roundi(44 + 6 * _eclat), c); _texte(Vector2(-L + police.get_string_size("Élan", HORIZONTAL_ALIGNMENT_LEFT, -1, 30).x, 38), "Élan", police, 30, blanc)
	_barre(-L - 4, 4, 62, 20, nuit); _barre(-L, 0, 62, 12, Color(1, 1, 1, 0.35 * _a))
	if plein > 0.004: _barre(-L, -L * (1.0 - minf(plein, 1.0)), 62, 12, c)
	if reste > 0.0: _barre(-L * reste - 2, 2, 81, 8, nuit); _barre(-L * reste, 0, 81, 4, blanc)      # le temps qui reste
	if _lecon_t > 0.0:
		var g := Color(1, 1, 1, _a * clampf(_lecon_t * 2.0, 0.0, 1.0)); var y := 120.0
		_texte(Vector2(0, y), "Tu vas plus vite pendant 15 s", police, 26, g); _texte(Vector2(0, y + 32), "Une autre figure relance tout", police, 26, g)
