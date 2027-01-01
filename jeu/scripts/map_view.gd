## Plan des pistes plein écran (M) et mini-carte. Le fond est data/map.jpg (2 m/px, tout le terrain) ; pistes, remontées et noms : scripts/plan.gd.
## Molette, + et −, ou gâchettes : zoom ; glisser : déplacer ; clic : téléportation, n'importe où (les ronds sont des départs tout prêts).
## Clic droit (P, ou Y à la manette) : un ping, qu'on voit ensuite en jouant (repere.gd) ; encore un clic droit dessus l'enlève. Points noirs : les sauts où un octuple cork passe (GRANDS).
## Trois couches : le fond ; deux feuilles (tracés, puis pictogrammes et noms) qu'on fait glisser sans les redessiner ; par-dessus, ce qui suit la souris. Coût : tests/carte.gd.
class_name MapView
extends Control

signal teleport(lift_index: int)
signal teleport_at(world: Vector2)      # clic n'importe où sur la carte
signal race(line: Dictionary)          # clic sur le losange d'une piste chronométrée
signal closed
signal pingue                          # le ping vient d'être posé, déplacé ou enlevé
## les grands sauts : où s'envoler, puis d'où partir et le chemin du robot qui y a posé un octuple cork sans triche (tests/grands_sauts.gd, 0.9.0 ; à revoir si la glisse ou le relief change)
const GRANDS := [
	{"n": "Col de la Gurraz", "at": Vector2(4924, 5566), "vol": Vector2(5035, 5433), "flow": 51, "de": [Vector2(4756, 5915), Vector2(4756, 5868), Vector2(4740, 5832), Vector2(4756, 5790), Vector2(4794, 5733), Vector2(4881, 5668), Vector2(4891, 5601)]},
	{"n": "Arandelières", "at": Vector2(3434, 3588), "vol": Vector2(3284, 3482), "flow": 69, "de": [Vector2(3787, 4092), Vector2(3746, 4043), Vector2(3710, 3999), Vector2(3690, 3942), Vector2(3668, 3896), Vector2(3702, 3827), Vector2(3697, 3795), Vector2(3663, 3753), Vector2(3618, 3721), Vector2(3557, 3657)]},
	{"n": "Planay", "at": Vector2(5373, 115), "vol": Vector2(5563, 5), "flow": 85, "de": [Vector2(4669, 596), Vector2(4808, 519), Vector2(4851, 464), Vector2(4906, 402), Vector2(4971, 373), Vector2(5035, 337), Vector2(5148, 313), Vector2(5234, 270), Vector2(5301, 234), Vector2(5320, 175)]}]
var grand := {}                  # celui qu'on vise : son chemin se montre
var ping := Vector2.INF
var pings: Array = []            # ceux des amis : [position, couleur, nom]
var wild: Array = []             # grands itinéraires hors-piste (lignes du chrono)
var neuf := false               # une des premières parties : la légende en haut
var places: Array = []           # lieux nommés (scripts/monde.gd)
var found := {}
var races: Array = []            # {at, col, line}
var chrono: Chrono

var plan: Plan
var tex: Texture2D
var _top: Control               # survol, viseur, skieur, bandeau
var _on := {}                    # piste survolée
var _zoom_t := 0.0
var half := Annexe.DEMI
var mid := Vector2.ZERO          # centre du terrain
var mini := false
var center := Vector2.ZERO       # monde (x, z) au centre de la vue
var mpp := 3.0                   # mètres par pixel écran
var player := Vector3.ZERO
var player_yaw := 0.0
var amis: Array = []                   # skieurs de la même partie : [position, cap, nom]
func voir_amis() -> void: if _top != null: _top.queue_redraw()
var lifts: Array = []            # [{name, top: Vector2, bottom: Vector2}]
var _drag := false
var _drag_from := Vector2.ZERO
var _drag_center := Vector2.ZERO
var _moved := false
var font: Font
var info: Callable                # (monde) -> texte affiché sous la souris
var _hover := Vector2(-1, -1)
const BAR := 74.0                # bandeau du haut
var sel := -1                    # sommet choisi au clavier ou à la manette

## sommet suivant dans une direction de l'écran
func move_sel(dir: Vector2) -> void:
	var from: Vector2 = lifts[sel].top if sel >= 0 else center
	var best := INF; var pick := sel
	for i in lifts.size():
		if i == sel: continue
		var d: Vector2 = lifts[i].top - from
		var along := d.dot(dir)
		if along < 5.0: continue
		var score := along + 2.2 * absf(d.cross(dir))
		if score < best: best = score; pick = i
	sel = pick
	if sel >= 0: center = center.lerp(lifts[sel].top, 0.6)
	_shift()

func _init(t: Texture2D, lift_list: Array, is_mini := false) -> void:
	tex = t
	lifts = lift_list
	mini = is_mini
	mouse_filter = Control.MOUSE_FILTER_IGNORE if mini else Control.MOUSE_FILTER_STOP
	font = ThemeDB.fallback_font
	if mini:
		var sm := ShaderMaterial.new(); sm.shader = load("res://shaders/plan_rond.gdshader"); material = sm
		_four = SubViewport.new(); _four.disable_3d = true; _four.gui_disable_input = true; _four.size_2d_override_stretch = true; _four.render_target_update_mode = SubViewport.UPDATE_DISABLED; add_child(_four)
		for f in [_mini_traces, _mini_dessus]: var s := Node2D.new(); s.draw.connect(f); (_four if _sheets.is_empty() else self).add_child(s); _sheets.append(s)
	else:
		for i in 2: var s := Node2D.new(); s.draw.connect(_sheet.bind(i)); add_child(s); _sheets.append(s)
		resized.connect(refresh)
		_top = Control.new(); _top.mouse_filter = Control.MOUSE_FILTER_IGNORE; _top.set_anchors_preset(Control.PRESET_FULL_RECT); _top.draw.connect(_draw_top); add_child(_top)

func _notification(what: int) -> void:
	if what == NOTIFICATION_VISIBILITY_CHANGED: _drag = false
	elif what == NOTIFICATION_TRANSLATION_CHANGED and plan != null: plan.relangue(); refresh()
func _exit_tree() -> void: if plan != null: plan.stop()

## la même chose que la molette, au clavier (+ −, Page haut et bas) et à la manette (gâchettes)
func _process(dt: float) -> void:
	if mini or not is_visible_in_tree(): return
	if _settle > 0.0:                                 # zoom posé : une feuille par image
		_settle -= dt
		if _settle <= 0.0: for i in 2: if _ref[i][1] != mpp: _sheets[i].queue_redraw(); _settle = 0.001; break
	_zoom_t -= dt; if _zoom_t > 0.0: return
	var z := 0
	if Input.is_key_pressed(KEY_KP_ADD) or Input.is_key_pressed(KEY_PAGEUP) or Input.is_key_pressed(KEY_EQUAL) or Input.get_joy_axis(0, JOY_AXIS_TRIGGER_RIGHT) > 0.5: z = 1
	elif Input.is_key_pressed(KEY_KP_SUBTRACT) or Input.is_key_pressed(KEY_PAGEDOWN) or Input.is_key_pressed(KEY_MINUS) or Input.get_joy_axis(0, JOY_AXIS_TRIGGER_LEFT) > 0.5: z = -1
	if z != 0: _zoom_t = 0.09; _zoom(z > 0, world_to_screen(lifts[sel].top) if sel >= 0 else size / 2.0)

func _zoom(closer: bool, at: Vector2) -> void:
	var before := screen_to_world(at); mpp = clampf(mpp * (0.87 if closer else 1.15), 0.4, minf(14.0, 2.0 * half / maxf(size.y - BAR, 1.0))); center += before - screen_to_world(at)
	_shift(); _aim(); _drag_from = _hover; _drag_center = center      # zoom pendant qu'on fait glisser : on repart d'ici, sans saut

## la carte remplit toujours l'écran
func _frame() -> void:
	mpp = minf(mpp, 2.0 * half / maxf(size.y - BAR, 1.0))      # au plus large, tout le domaine tient dans la hauteur
	var lim := (Vector2(half, half) - size * mpp / 2.0).max(Vector2.ZERO)
	center = center.clamp(mid - lim - Vector2(0, BAR * mpp), mid + lim)      # le haut du terrain reste visible sous le bandeau

## piste sous la souris
func _aim() -> void: _on = plan.pick(screen_to_world(_hover), maxf(14.0 * mpp, 26.0)) if plan != null and _hover.y > BAR and not _drag else {}

## le saut visé : son point noir, puis, une fois montré, tout son chemin, pour pouvoir aller jusqu'au départ
func _saut(p: Vector2) -> Dictionary:
	for g in GRANDS: if world_to_screen(g.at).distance_to(p) < 13.0: return g
	if not grand.is_empty():
		var l: Array = grand.de + [grand.at]
		for i in l.size() - 1: if Geometry2D.get_closest_point_to_segment(p, world_to_screen(l[i]), world_to_screen(l[i + 1])).distance_to(p) < 16.0: return grand
	return {}

## pose le ping à ce point de l'écran (accroché au saut, au sommet ou au départ de piste qui s'y trouve) ; le même endroit l'enlève
func pinguer(p: Vector2) -> void:
	if ping != Vector2.INF and (world_to_screen(ping).distance_to(p) < 14.0 or Rect2(world_to_screen(ping) - Vector2(15, 46), Vector2(30, 52)).has_point(p)): ping = Vector2.INF
	else:
		var w := screen_to_world(p); var i := _dot(p); var rc := _race(p)
		for g in GRANDS: if world_to_screen(g.at).distance_to(p) < 13.0: w = g.at; i = -1; rc = {}
		if not rc.is_empty(): w = rc.at
		elif i >= 0: w = lifts[i].top
		ping = w.clamp(mid - Vector2(half, half) + Vector2(20, 20), mid + Vector2(half, half) - Vector2(20, 20))
	pingue.emit(); _top.queue_redraw()
func pinguer_ici() -> void:      # au clavier ou à la manette : le sommet choisi, sinon sous la souris
	if sel >= 0 and (_hover.x < 0.0 or _dot(_hover) != sel): pinguer(world_to_screen(lifts[sel].top))
	elif _hover.y > BAR: pinguer(_hover)

func _noir(ci: CanvasItem, p: Vector2, q: float) -> void: ci.draw_circle(p, q + 1.6, Color(1, 1, 1, 0.9), true, -1.0, true); ci.draw_circle(p, q, Color(0.03, 0.04, 0.06), true, -1.0, true)
func _xf() -> Transform2D: return Transform2D(0.0, Vector2.ONE / mpp, 0.0, size / 2.0 - center / mpp)

func world_to_screen(w: Vector2) -> Vector2: return size / 2.0 + (w - center) / mpp
func screen_to_world(s: Vector2) -> Vector2: return center + (s - size / 2.0) * mpp

## couloirs en forêt : pointillés verts
const GLADE := Color(0.25, 0.85, 0.45)
func _glades(rad: float, ci: CanvasItem = self) -> void:
	for l in lifts:
		if not l.has("line"): continue
		if mini:
			if not l.has("line_box"): var b := Rect2(l.line[0], Vector2.ZERO); for q in l.line: b = b.expand(q); l.line_box = b
			if not (l.line_box as Rect2).grow(rad * mpp + 1.0).has_point(center): continue
		for q in l.line:
			var p := world_to_screen(q)
			if p.distance_to(size / 2.0) < rad: ci.draw_circle(p, 2.6 if mini else 3.4, GLADE)

## itinéraires : tirets orange
func _wilds(rad: float, ci: CanvasItem = self) -> void:
	for l in wild:
		for i in range(0, l.p.size() - 2, 4):
			var a := world_to_screen(l.p[i]); if a.distance_to(size / 2.0) > rad: continue
			ci.draw_line(a, world_to_screen(l.p[mini(i + 2, l.p.size() - 1)]), Color(0.05, 0.09, 0.15, 0.75), 6.0); ci.draw_line(a, world_to_screen(l.p[mini(i + 2, l.p.size() - 1)]), Color(1.0, 0.55, 0.10), 3.6)

func _draw() -> void:
	if mini: _draw_mini(); return
	_frame()
	var r := Rect2(Vector2.ZERO, size)
	draw_rect(r, Color(0.08, 0.1, 0.14, 0.92)); draw_rect(r, Color(0.80, 0.86, 0.92))
	_carte(self, Color.WHITE)

## le fond : la carte du premier domaine, et celles de l'annexe (ouest et sud) tout autour
var _autour: Array = [load(Annexe.DOS + "carte_o.jpg"), load(Annexe.DOS + "carte_s.jpg")]
func _carte(ci: CanvasItem, c: Color) -> void:
	var v := Annexe.VIEUX; var u := Annexe.rect(); var l := [[tex, v], [_autour[0], Rect2(u.position, Vector2(v.position.x - u.position.x, v.size.y))], [_autour[1], Rect2(u.position.x, v.end.y, u.size.x, u.end.y - v.end.y)]]
	for e in l: var w0 := world_to_screen(e[1].position); ci.draw_texture_rect(e[0], Rect2(w0, world_to_screen(e[1].end) - w0), false, c)

## petite carte : fond, tracés et noms sont peints une fois sur une feuille plus grande que le disque, refaite tous les 120 m environ ; chaque image n'en montre qu'un morceau, coupé en rond, anneau compris (plan_rond.gdshader).
## Dessinés trait par trait à chaque image, ils coûtaient un dixième de la qualité Très légère.
const DEBORD := 130.0      # mètres
var _four: SubViewport
func _draw_mini() -> void:
	var cote := ceilf(size.x + 2.0 * DEBORD / mpp); var e := get_viewport().get_screen_transform().get_scale().x; var px := Vector2i.ONE * maxi(2, ceili(cote * e))
	if center.distance_to(_ref[0][0]) > DEBORD * 0.9 or _ref[0][1] != mpp or _four.size != px:
		_ref[0] = [center, mpp]; _four.size = px; _four.size_2d_override = Vector2i.ONE * int(cote); _sheets[0].queue_redraw(); _four.render_target_update_mode = SubViewport.UPDATE_ONCE
	(material as ShaderMaterial).set_shader_parameter("centre", size / 2.0); (material as ShaderMaterial).set_shader_parameter("rayon", size.x / 2.0 + 1.5)
	var r := Rect2(Vector2.ZERO, size).grow(2.0); var k := px.x / cote
	draw_texture_rect_region(_four.get_texture(), r, Rect2(((Vector2(cote, cote) - size) / 2.0 + (center - _ref[0][0]) / mpp + r.position) * k, r.size * k))
	_sheets[1].queue_redraw()

func _mini_traces() -> void:
	var ci := _sheets[0]; var m := DEBORD / mpp; var bord := (Vector2.ONE * float(_four.size_2d_override.x) - size) / 2.0; ci.position = bord      # la feuille déborde du disque de tous côtés
	var now := center; center = _ref[0][0]; var view := Rect2(screen_to_world(Vector2.ZERO), size * mpp).grow(DEBORD); var xf := _xf()
	ci.draw_rect(Rect2(-bord, size + bord * 2.0), Color(0.70, 0.76, 0.85)); _carte(ci, Color(0.86, 0.89, 0.96))      # au-delà du terrain : fond uni
	if plan != null: plan.draw_lines(ci, xf, view, mpp, true)
	_glades(size.x / 2.0 + m, ci); _wilds(size.x / 2.0 + m, ci)
	for g in GRANDS: if view.has_point(g.at): _noir(ci, world_to_screen(g.at), 4.0)
	if plan != null: plan.draw_labels(ci, xf, view, mpp, ["piste", "freeride"])
	center = now

func _mini_dessus() -> void:
	var ci := _sheets[1]
	_arrow(ci)

## les deux feuilles posées sur le fond : tracés, puis pictogrammes et noms. Elles débordent de l'écran ; glisser ne fait que les déplacer, elles sont redessinées quand on en sort ou quand le zoom s'est posé
const SPARE := [0.30, 0.45]      # débord de chaque côté, en part d'écran : différent, pour ne pas redessiner les deux à la même image
var _sheets: Array[Node2D] = []      # Node2D : étirer un Control le redessine
var _ref := [[Vector2.ZERO, 0.0], [Vector2.ZERO, 0.0]]      # vue dans laquelle chaque feuille a été dessinée : centre, mètres par pixel
var _settle := 0.0
func _spread(i: int) -> Rect2: return Rect2(-size * SPARE[i], size * (1.0 + 2.0 * SPARE[i]))
func _sheet(i: int) -> void:
	if plan == null: return
	_frame(); _ref[i] = [center, mpp]; _place(i); var ci := _sheets[i]; var r := _spread(i); var view := Rect2(screen_to_world(r.position), r.size * mpp); var xf := _xf()
	if i == 0:
		plan.draw_lines(ci, xf, view, mpp)
		if mpp < 4.0: _glades(1e6, ci)
		_wilds(1e6, ci)
		if mpp < Plan.CLOSE: plan.draw_arrows(ci, xf, view, mpp)
		return
	var ik := Plan.icon(mpp)
	for l in lifts:
		var p := world_to_screen(l.top); if not r.has_point(p): continue
		var wood: bool = l.has("line") and mpp > 3.4      # vue d'ensemble : la forêt s'efface derrière les sommets
		if wood: ci.draw_circle(p, 6.0 * ik, Color(0.05, 0.09, 0.15)); ci.draw_circle(p, 4.5 * ik, GLADE); continue
		ci.draw_circle(p, 11.0 * ik, GLADE if l.has("line") else Color(1, 1, 1)); ci.draw_arc(p, 11.0 * ik, 0, TAU, 28, Color(0.05, 0.09, 0.15), 3.0 * ik)
	for l in places:                   # lieux
		var p := world_to_screen(Vector2(l.x, l.z)); if not r.has_point(p) or not found.has(l.n): continue
		var q := 11.0 * ik if mpp < 7.5 else 5.0
		ci.draw_circle(p, q, Color(0.05, 0.09, 0.15, 0.9)); ci.draw_circle(p, q - 2.5, Color(1.0, 0.76, 0.22))
	for rc in (races if mpp < 6.5 else []):                   # losange à la couleur de la piste, cerclé de la médaille obtenue
		var p := world_to_screen(rc.at); if not r.has_point(p): continue
		var b := float(chrono.best.get(rc.line.name, {}).get("time", 0.0)); var md := chrono.medal(rc.line.name, b) if b > 0.0 else ""
		for e in [[13.0, Color(0.05, 0.09, 0.15)], [11.0, Chrono.MCOL.get(md, Color.WHITE)], [6.5, rc.col]]:
			var k: float = e[0] * ik; ci.draw_colored_polygon(PackedVector2Array([p + Vector2(0, -k), p + Vector2(k, 0), p + Vector2(0, k), p + Vector2(-k, 0)]), e[1])
	for g in GRANDS: if r.has_point(world_to_screen(g.at)): _noir(ci, world_to_screen(g.at), maxf(4.2, 6.5 * ik))
	plan.draw_labels(ci, xf, view, mpp)

func _place(i: int) -> void: var k: float = _ref[i][1] / mpp; _sheets[i].scale = Vector2(k, k); _sheets[i].position = size / 2.0 * (1.0 - k) + (_ref[i][0] - center) / mpp

## la vue a bougé : le fond suit, les feuilles glissent (ou s'étirent, le temps d'un zoom)
func _shift() -> void:
	_frame(); queue_redraw(); _top.queue_redraw(); var all := Rect2(mid - Vector2(half, half), Vector2(half, half) * 2.0); var seen := Rect2(screen_to_world(Vector2.ZERO), size * mpp).intersection(all)
	for i in _sheets.size():
		if _ref[i][1] <= 0.0: _sheets[i].queue_redraw(); continue
		_place(i); var m: float = _ref[i][1]; var r := _spread(i)
		if not Rect2(_ref[i][0] + (r.position - size / 2.0) * m, r.size * m).grow(1.0).encloses(seen): _sheets[i].queue_redraw()
		elif m != mpp: _settle = 0.10

## tout redessiner : ouverture, noms prêts, lieu trouvé
func refresh() -> void:
	queue_redraw(); if mini: _ref[0] = [Vector2.ZERO, 0.0]
	if _top != null: _top.queue_redraw()
	for s in _sheets: s.queue_redraw()

## joueur : flèche orientée
func _arrow(ci: CanvasItem) -> void:
	for a in amis:
		var o := world_to_screen(a[0]); var u := Vector2(sin(a[1]), cos(a[1])); var v := Vector2(-u.y, u.x); var m := 8.0 if mini else 11.0
		if mini and o.distance_to(size / 2.0) > size.x / 2.0 - 9.0: o = size / 2.0 + (o - size / 2.0).limit_length(size.x / 2.0 - 9.0); ci.draw_circle(o, 6.0, Color.WHITE, true, -1.0, true); ci.draw_circle(o, 4.2, Color(0.05, 0.50, 0.42), true, -1.0, true); continue
		ci.draw_circle(o, m * 1.6, Color(1, 1, 1, 0.85), true, -1.0, true); ci.draw_colored_polygon(PackedVector2Array([o + u * m * 1.3, o - u * m * 0.8 + v * m * 0.8, o - u * m * 0.4, o - u * m * 0.8 - v * m * 0.8]), Color(0.05, 0.50, 0.42))
		if not mini: var w := font.get_string_size(a[2], HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x; ci.draw_string_outline(font, o + Vector2(-w / 2.0, -m * 2.0), a[2], HORIZONTAL_ALIGNMENT_LEFT, -1, 22, 7, Color.WHITE); ci.draw_string(font, o + Vector2(-w / 2.0, -m * 2.0), a[2], HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color(0.03, 0.36, 0.30))
	for e in pings + ([[ping, Repere.COL, ""]] if ping != Vector2.INF else []):
		var o := world_to_screen(e[0]); var loin := mini and o.distance_to(size / 2.0) > size.x / 2.0 - 22.0
		if loin: o = size / 2.0 + (o - size / 2.0).limit_length(size.x / 2.0 - 9.0); ci.draw_circle(o, 7.0, Color.WHITE, true, -1.0, true); ci.draw_circle(o, 5.2, e[1], true, -1.0, true)
		else: Repere.epingle(ci, o, 7.0 if mini else 12.0, 1.0, e[1])
		if not mini and e[2] != "": var w := font.get_string_size(e[2], HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x; ci.draw_string_outline(font, o + Vector2(-w / 2.0, 24), e[2], HORIZONTAL_ALIGNMENT_LEFT, -1, 22, 7, Color.WHITE); ci.draw_string(font, o + Vector2(-w / 2.0, 24), e[2], HORIZONTAL_ALIGNMENT_LEFT, -1, 22, (e[1] as Color).darkened(0.35))
	var pp := world_to_screen(Vector2(player.x, player.z)); var f := Vector2(sin(player_yaw), cos(player_yaw)); var sd := Vector2(-f.y, f.x); var k := 9.0 if mini else 12.0
	if not mini: ci.draw_circle(pp, k * 1.9, Color(1, 1, 1, 0.85))
	ci.draw_colored_polygon(PackedVector2Array([pp + f * k * 1.4, pp - f * k * 0.8 + sd * k * 0.8, pp - f * k * 0.4, pp - f * k * 0.8 - sd * k * 0.8]), Color(0.95, 0.15, 0.1))

func _draw_top() -> void:
	var w := Plan.line_width(mpp); var dh := _dot(_hover) if _hover.y > BAR else -1; var rh := _race(_hover) if _hover.y > BAR and not _drag else {}
	grand = _saut(_hover) if _hover.y > BAR and not _drag else {}
	var on := _on if grand.is_empty() else {}
	if not grand.is_empty(): rh = {}; dh = -1; _chemin()
	if not rh.is_empty(): on = {"n": rh.line.name, "diff": rh.line.diff}
	elif dh >= 0: on = {}
	if not on.is_empty():                                                      # toute la piste visée, d'un bout à l'autre
		var xf := _xf(); var q := []
		for p in plan.paths: if p.n == on.n and (p.diff == on.diff or not rh.is_empty()): q.append([xf * (p.p as PackedVector2Array), p.col])
		for e in [[w + 13.0, Color(0.05, 0.09, 0.15, 0.55)], [w + 9.0, Color(1.0, 0.80, 0.25)]]: for p in q: _top.draw_polyline(p[0], e[1], e[0], true); _top.draw_circle(p[0][0], e[0] / 2.0, e[1]); _top.draw_circle(p[0][-1], e[0] / 2.0, e[1])
		for p in q: _top.draw_polyline(p[0], p[1], w + 2.0, true)
	if sel >= 0:
		var p := world_to_screen(lifts[sel].top); _top.draw_circle(p, 15.0, Color(1.0, 0.48, 0.12)); _top.draw_arc(p, 15.0, 0, TAU, 28, Color(0.05, 0.09, 0.15), 3.0, true)
		if _hover.x < 0.0 or dh != sel: _tag(p, _lift_tag(sel))
	_arrow(_top)
	if not grand.is_empty(): _tag(_hover, "Octuple cork   ·   %s\nClic : départ conseillé   ·   %d %% de Flow à prendre en route" % [grand.n, grand.flow])
	_top.draw_rect(Rect2(0, 0, size.x, 74), Color(0.045, 0.085, 0.14))
	_top.draw_string(font, Vector2(36, 49), Langue.dit("Clic : tu pars de là        Clic droit : ping" if not neuf else "Clic : tu pars de là        Clic droit : ping    (ronds blancs : sommets, verts : forêt, jaunes : lieux, losanges : pistes chronométrées)    molette : zoom    M : fermer"), HORIZONTAL_ALIGNMENT_LEFT, -1, 30, Color(1, 1, 1))
	if _hover.y <= BAR or _drag or not grand.is_empty(): return
	if not rh.is_empty(): _tag(_hover, chrono.card(rh.line)); return
	if dh >= 0:
		if lifts[dh].has("line"): for l in chrono.lines: if l.name == lifts[dh].name: _tag(_hover, chrono.card(l)); return
		_tag(_hover, _lift_tag(dh)); return
	for e in [[6.0, Color(0.05, 0.09, 0.15)], [3.0, Color(1.0, 0.48, 0.12)]]: _top.draw_arc(_hover, 13.0, 0, TAU, 28, e[1], e[0], true)
	_top.draw_circle(_hover, 3.0, Color(1.0, 0.48, 0.12))
	_tag(_hover, (plan.about(on) + "\n" if not on.is_empty() else "") + str(info.call(screen_to_world(_hover), "" if on.is_empty() else "Ici") if info.is_valid() else ""))

## du départ conseillé au point noir, puis le vol
func _chemin() -> void:
	var l := PackedVector2Array(); for q in grand.de + [grand.at]: l.append(world_to_screen(q))
	var c := Color(0.03, 0.04, 0.06); var a: Vector2 = l[-1]; var b := world_to_screen(grand.vol); var d := (b - a).normalized(); var n := Vector2(-d.y, d.x)
	for e in [[5.5, Color(1, 1, 1, 0.9)], [2.4, c]]:
		_top.draw_polyline(l, e[1], e[0], true); _top.draw_dashed_line(a, b, e[1], e[0], 9.0, true, true); _top.draw_polyline(PackedVector2Array([b - d * 9.0 + n * 7.0, b, b - d * 9.0 - n * 7.0]), e[1], e[0], true)
	_top.draw_circle(l[0], 8.5, c, true, -1.0, true); _top.draw_circle(l[0], 5.8, Color.WHITE, true, -1.0, true); _noir(_top, a, 7.0)

## clic sur un grand saut : on part du départ conseillé, le ping sur l'endroit d'où s'envoler
func _part_du_haut(g: Dictionary) -> void:
	ping = g.at; pingue.emit()
	for i in lifts.size(): if not lifts[i].has("line") and lifts[i].top.distance_to(g.de[0]) < 45.0: teleport.emit(i); return
	teleport_at.emit(g.de[0])

## « Télésiège Bois de l'Ours » : une remontée ne doit pas passer pour la piste du même nom
func _lift_tag(i: int) -> String:
	for c in plan.cables: if c.n == lifts[i].name and c.b.distance_to(lifts[i].top) < 60.0: return "Sommet   ·   " + c.full
	return str(lifts[i].name)

func _tag(at: Vector2, t: String) -> void:
	var ls := Langue.dit(t).split("\n"); var w := 0.0
	for l in ls: w = maxf(w, font.get_string_size(l, HORIZONTAL_ALIGNMENT_LEFT, -1, 24).x)
	var o := at + Vector2(24 if at.x + w + 50.0 < size.x else -36.0 - w, 9 if at.y + 30.0 * ls.size() < size.y else -30.0 * (ls.size() - 1))
	_top.draw_rect(Rect2(o - Vector2(12, 28), Vector2(w + 24, 10 + 30 * ls.size())), Color(0.045, 0.085, 0.14, 0.94))
	for i in ls.size(): _top.draw_string(font, o + Vector2(0, 30 * i), ls[i], HORIZONTAL_ALIGNMENT_LEFT, -1, 24, Color(1, 1, 1, 1.0 if i == 0 else 0.8))

func _race(p: Vector2) -> Dictionary:
	var out := {}; var bd := 16.0; var i := _dot(p)
	if i >= 0: bd = minf(bd, world_to_screen(lifts[i].top).distance_to(p))
	for r in races:
		var d := world_to_screen(r.at).distance_to(p)
		if d < bd: bd = d; out = r
	return out

## rond sous ce point de l'écran, ou -1
func _dot(p: Vector2) -> int:
	for i in lifts.size():
		if world_to_screen(lifts[i].top).distance_to(p) < 18.0: return i
	return -1

func _gui_input(e: InputEvent) -> void:
	if mini: return
	if e is InputEventMouseButton:
		var mb := e as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_WHEEL_UP or mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			if mb.pressed: _hover = mb.position; _zoom(mb.button_index == MOUSE_BUTTON_WHEEL_UP, mb.position)
		elif mb.button_index == MOUSE_BUTTON_RIGHT:
			if mb.pressed and not _drag and mb.position.y > BAR: _hover = mb.position; pinguer(mb.position)
		elif mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				_drag = true; _moved = false; _drag_from = mb.position; _drag_center = center
			else:
				var held := _drag and visible; _drag = false      # plan fermé bouton enfoncé : Godot envoie un faux relâcher, qui ne choisit rien
				if held and not _moved and mb.position.y > BAR:      # le bandeau du haut cache la carte : rien à choisir dessous
					var g := _saut(mb.position)
					if not g.is_empty(): _part_du_haut(g); return
					var i := _dot(mb.position)
					var rc := _race(mb.position)
					if not rc.is_empty(): race.emit(rc.line)
					elif i >= 0: teleport.emit(i)
					else: teleport_at.emit(screen_to_world(mb.position))
	elif e is InputEventMouseMotion and not _drag:
		_hover = (e as InputEventMouseMotion).position; _aim(); _top.queue_redraw()
	elif e is InputEventMouseMotion:
		var mm := e as InputEventMouseMotion
		if not mm.button_mask & MOUSE_BUTTON_MASK_LEFT: _drag = false; _hover = mm.position; _aim(); _top.queue_redraw(); return      # bouton lâché ailleurs, ou plan fermé entre-temps
		if mm.position.distance_to(_drag_from) > 4.0: _moved = true
		center = _drag_center - (mm.position - _drag_from) * mpp; _hover = mm.position
		_on = {}; _shift()
