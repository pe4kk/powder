class_name Jauge
extends Control
## élan des figures, en haut à droite : la vitesse en plus à cet instant (elle met deux secondes à venir, puis plus à partir : jamais le total promis, 2026-12-31), et combien de temps il reste. Rien quand il n'y a pas d'élan, et aucune explication (demande de l'utilisateur).

const L := 260.0                       # longueur de la barre, pleine à Skier.ELAN_PLEIN
var police: Font
var gras: Font
var plein := 0.0                       # ce qui est dessiné : rejoint le vrai élan en douceur
var parts := []                        # une par figure, la plus récente d'abord : [largeur 0..1, temps qui reste 0..1]
var _eclat := 0.0                      # vient de monter
var _n := 0
var _a := 0.0                          # opacité

func _init(p: Font, g: Font) -> void: police = p; gras = g; mouse_filter = Control.MOUSE_FILTER_IGNORE; visible = false

## la jauge prend les couleurs des figures, de plus en plus chaude jusqu'au plein
static func teinte(k: float) -> Color:
	var x := clampf(k, 0.0, 1.0) * 4.0; var i := mini(int(x), 3); return Figures.TEINTES[i].lerp(Figures.TEINTES[i + 1], x - i)

func suivre(s: Skier, dt: float) -> void:
	var k := (s.elan_k - 1.0) / Skier.ELAN_PLEIN; var plus := maxf(Skier.ELAN_PLEIN, s.elan_total())      # au-delà, la barre reste pleine et chacune y prend sa part ; le chiffre, lui, continue de monter
	var on := s.elan_k > 1.005
	if s.elans.size() > _n: _eclat = 1.0
	_n = s.elans.size(); _eclat = move_toward(_eclat, 0.0, dt * 1.4)
	plein = lerpf(plein, k, 1.0 - exp(-dt * 7.0)) if absf(plein - k) > 0.001 else k
	if on and _n > 0:      # la dernière figure finie, la barre garde son morceau et se vide avec l'élan qui part
		parts.clear(); var o := 0.0                          
		for i in range(_n - 1, -1, -1): var e: Array = s.elans[i]; var l := minf(e[0] / plus, 1.0 - o); o += l; parts.append([l, e[1] / Skier.ELAN_T])
	_a = move_toward(_a, 1.0 if on else 0.0, dt * (6.0 if on else 2.0))
	visible = _a > 0.0
	if visible: queue_redraw()

func _texte(p: Vector2, t: String, f: Font, taille: int, c: Color) -> void:      # finit en p.x ; mêmes halos que le reste de l'affichage
	p.x -= f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, taille).x
	draw_string_outline(f, p + Vector2(0, 3), t, HORIZONTAL_ALIGNMENT_LEFT, -1, taille, 16, Color(0.08, 0.12, 0.27, 0.20 * c.a)); draw_string_outline(f, p, t, HORIZONTAL_ALIGNMENT_LEFT, -1, taille, 7, Color(0.08, 0.12, 0.27, 0.22 * c.a)); draw_string(f, p, t, HORIZONTAL_ALIGNMENT_LEFT, -1, taille, c)

var _boite := StyleBoxFlat.new()
func _barre(x0: float, x1: float, y: float, e: float, c: Color) -> void:      # barre aux bouts ronds
	_boite.bg_color = c; _boite.set_corner_radius_all(ceili(e * 0.5)); draw_style_box(_boite, Rect2(x0, y - e * 0.5, maxf(x1 - x0, minf(e, 2.0)), e))

## chaque figure est un morceau de la barre ; le trait dessous est le temps qui lui reste, puis le morceau s'en va
func _draw() -> void:
	var c := teinte(plein).lerp(Color.WHITE, _eclat * 0.7); c.a = _a; var blanc := Color(1, 1, 1, _a); var nuit := Color(0.08, 0.12, 0.27, 0.30 * _a)
	_texte(Vector2(0, 40), Langue.dit("+ %d %%" % roundi(plein * Skier.ELAN_PLEIN * 100.0)), gras, roundi(44 + 6 * _eclat), c); _texte(Vector2(-L + police.get_string_size(Langue.dit("Flow"), HORIZONTAL_ALIGNMENT_LEFT, -1, 30).x, 38), Langue.dit("Flow"), police, 30, blanc)
	_barre(-L - 4, 4, 62, 20, nuit); _barre(-L, 0, 62, 12, Color(1, 1, 1, 0.35 * _a))
	var tot := 0.0; for p in parts: tot += p[0]
	var x := -L; var f := minf(plein, 1.0) / maxf(tot, 0.0001)
	for p in parts:
		var l: float = p[0] * f * L; if l < 1.0: continue
		var fin: float = 1.0 if p[1] > 0.15 else 0.6 + 0.4 * cos(p[1] * Skier.ELAN_T * TAU * 1.5)      # ses trois dernières secondes, il bat
		var y: float = maxf(l - 4.0, 2.0); _barre(x, x + y, 62, 12, Color(c, _a * fin))
		if p[1] * y > 1.0: _barre(x - 2, x + p[1] * y + 2, 81, 8, nuit); _barre(x, x + p[1] * y, 81, 4, blanc)
		x += l
