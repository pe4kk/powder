## Plan des pistes plein écran (M) et mini-carte. Le fond est data/map.jpg (2 m/px, tout le terrain) ; pistes, remontées et noms : scripts/plan.gd.
## Molette, + et −, ou gâchettes : zoom ; glisser : déplacer ; clic : téléportation, n'importe où (les ronds sont des départs tout prêts).
## Trois couches : le fond ; deux feuilles (tracés, puis pictogrammes et noms) qu'on fait glisser sans les redessiner ; par-dessus, ce qui suit la souris. Coût : tests/carte.gd.
class_name MapView
extends Control

signal teleport(lift_index: int)
signal teleport_at(world: Vector2)      # clic n'importe où sur la carte
signal race(line: Dictionary)          # clic sur le losange d'une piste chronométrée
signal closed
var wild: Array = []             # grands itinéraires hors-piste (lignes du chrono)
var places: Array = []           # lieux à découvrir (scripts/monde.gd)
var found := {}
var races: Array = []            # {at, col, line}
var chrono: Chrono

var plan: Plan
var tex: Texture2D
var _top: Control               # survol, viseur, skieur, bandeau
var _on := {}                    # piste survolée
var _zoom_t := 0.0
var half := 4096.0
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
var _disc := PackedVector2Array()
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
		for f in [_mini_traces, _mini_dessus]: var s := Node2D.new(); s.use_parent_material = true; s.draw.connect(f); add_child(s); _sheets.append(s)
	else:
		for i in 2: var s := Node2D.new(); s.draw.connect(_sheet.bind(i)); add_child(s); _sheets.append(s)
		resized.connect(refresh)
		_top = Control.new(); _top.mouse_filter = Control.MOUSE_FILTER_IGNORE; _top.set_anchors_preset(Control.PRESET_FULL_RECT); _top.draw.connect(_draw_top); add_child(_top)

func _notification(what: int) -> void: if what == NOTIFICATION_VISIBILITY_CHANGED: _drag = false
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
	if mini: (material as ShaderMaterial).set_shader_parameter("centre", global_position + size / 2.0); (material as ShaderMaterial).set_shader_parameter("rayon", size.x / 2.0 + 1.5)
	else: _frame()
	var view := Rect2(screen_to_world(Vector2.ZERO), size * mpp); var xf := _xf()
	var r := Rect2(Vector2.ZERO, size)
	if mini:
		draw_circle(size / 2.0, size.x / 2.0, Color(0.045, 0.085, 0.14, 0.9))
	else:
		draw_rect(r, Color(0.08, 0.1, 0.14, 0.92))
	# portion de la carte visible
	var tl := screen_to_world(Vector2.ZERO)
	var br := screen_to_world(size)
	var px := tex.get_width() / (2.0 * half)
	var src := Rect2((tl - mid + Vector2(half, half)) * px, (br - tl) * px)
	if mini:
		# carte circulaire : on dessine en bandes horizontales découpées au disque
		var rad := size.x / 2.0
		var n := 48
		if maxf(absf(center.x - mid.x), absf(center.y - mid.y)) + rad * mpp < half:      # loin des bords du relevé : un seul polygone au lieu de 96 rectangles
			n = 0
			if _disc.is_empty(): for i in 96: _disc.append(Vector2.from_angle(TAU * i / 96.0))
			var pts := PackedVector2Array(); var uvs := PackedVector2Array(); var o := (center - mid + Vector2(half, half)) / (2.0 * half); var w := rad * mpp / (2.0 * half)
			for d in _disc: pts.append(size / 2.0 + d * rad); uvs.append(o + d * w)
			draw_colored_polygon(pts, Color(0.86, 0.89, 0.96), uvs, tex)
		for i in n:
			var y0 := size.y * i / n
			var y1 := size.y * (i + 1) / n
			var yc := (y0 + y1) / 2.0 - rad
			var hw := sqrt(maxf(0.0, rad * rad - yc * yc))
			var dst := Rect2(rad - hw, y0, 2.0 * hw, y1 - y0)
			var s0 := screen_to_world(dst.position)
			var s1 := screen_to_world(dst.end)
			draw_rect(dst.grow_individual(0, 0, 0, 0.5), Color(0.70, 0.76, 0.85))      # au-delà du terrain : fond uni
			var in0 := s0.clamp(mid - Vector2(half, half), mid + Vector2(half, half)); var in1 := s1.clamp(mid - Vector2(half, half), mid + Vector2(half, half))
			if in1.x <= in0.x or in1.y <= in0.y: continue
			var k := dst.size / (s1 - s0)
			draw_texture_rect_region(tex, Rect2(dst.position + (in0 - s0) * k, (in1 - in0) * k), Rect2((in0 - mid + Vector2(half, half)) * px, (in1 - in0) * px), Color(0.86, 0.89, 0.96))
	else:
		draw_rect(r, Color(0.80, 0.86, 0.92))
		var w0 := world_to_screen(mid - Vector2(half, half)); var w1 := world_to_screen(mid + Vector2(half, half))
		draw_texture_rect(tex, Rect2(w0, w1 - w0), false)
	if mini:
		if center.distance_to(_ref[0][0]) > DEBORD * 0.9 or _ref[0][1] != mpp: _sheets[0].queue_redraw()
		_sheets[0].position = (_ref[0][0] - center) / mpp; _sheets[1].queue_redraw()

## petite carte : les tracés et les noms, longs à dessiner (1 à 2 ms), sont posés une fois sur une feuille plus grande que le disque, qui glisse ; refaite tous les 120 m environ
const DEBORD := 130.0      # mètres
func _mini_traces() -> void:
	var ci := _sheets[0]; _ref[0] = [center, mpp]; ci.position = Vector2.ZERO; var m := DEBORD / mpp; var view := Rect2(screen_to_world(Vector2.ZERO), size * mpp).grow(DEBORD); var xf := _xf()
	if plan != null: plan.draw_lines(ci, xf, view, mpp, true)
	_glades(size.x / 2.0 + m, ci); _wilds(size.x / 2.0 + m, ci)
	if plan != null: plan.draw_labels(ci, xf, view, mpp, ["piste", "freeride"])

func _mini_dessus() -> void:
	var ci := _sheets[1]; ci.draw_arc(size / 2.0, size.x / 2.0 - 2.0, 0, TAU, 72, Color(0.045, 0.085, 0.14, 0.92), 7.0, true)
	var best := {}; var bd := 1100.0      # le lieu inconnu le plus proche : un point d'or, collé au bord s'il est plus loin que la carte
	for l in places:
		var d := Vector2(l.x, l.z).distance_to(center)
		if d < bd and not found.has(l.n) and l.k != "secret": bd = d; best = l
	if not best.is_empty():
		var o := world_to_screen(Vector2(best.x, best.z)) - size / 2.0; var lim2 := size.x / 2.0 - 13.0; var p := size / 2.0 + o.limit_length(lim2)
		ci.draw_circle(p, 8.5, Color(0.05, 0.09, 0.15)); ci.draw_circle(p, 6.0, Color(1.0, 0.76, 0.22))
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
	for l in places:                   # lieux : point d'interrogation, puis étoile et nom une fois trouvés
		var p := world_to_screen(Vector2(l.x, l.z)); var ok: bool = found.has(l.n)
		if not r.has_point(p) or (not ok and l.k == "secret"): continue
		var q := 11.0 * ik if mpp < 7.5 else 5.0
		ci.draw_circle(p, q, Color(0.05, 0.09, 0.15, 0.9 if ok else 0.5)); ci.draw_circle(p, q - 2.5, Color(1.0, 0.76, 0.22) if ok else Color(1, 1, 1, 0.55))
		if not ok and q > 6.0: ci.draw_string(font, p + Vector2(-q * 0.42, q * 0.62), "?", HORIZONTAL_ALIGNMENT_LEFT, -1, int(q * 1.7), Color(0.05, 0.09, 0.15))
	for rc in (races if mpp < 6.5 else []):                   # losange à la couleur de la piste, cerclé de la médaille obtenue
		var p := world_to_screen(rc.at); if not r.has_point(p): continue
		var b := float(chrono.best.get(rc.line.name, {}).get("time", 0.0)); var md := chrono.medal(rc.line.name, b) if b > 0.0 else ""
		for e in [[13.0, Color(0.05, 0.09, 0.15)], [11.0, Chrono.MCOL.get(md, Color.WHITE)], [6.5, rc.col]]:
			var k: float = e[0] * ik; ci.draw_colored_polygon(PackedVector2Array([p + Vector2(0, -k), p + Vector2(k, 0), p + Vector2(0, k), p + Vector2(-k, 0)]), e[1])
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
	var pp := world_to_screen(Vector2(player.x, player.z)); var f := Vector2(sin(player_yaw), cos(player_yaw)); var sd := Vector2(-f.y, f.x); var k := 9.0 if mini else 12.0
	if not mini: ci.draw_circle(pp, k * 1.9, Color(1, 1, 1, 0.85))
	ci.draw_colored_polygon(PackedVector2Array([pp + f * k * 1.4, pp - f * k * 0.8 + sd * k * 0.8, pp - f * k * 0.4, pp - f * k * 0.8 - sd * k * 0.8]), Color(0.95, 0.15, 0.1))

func _draw_top() -> void:
	var w := Plan.line_width(mpp); var dh := _dot(_hover) if _hover.y > BAR else -1; var rh := _race(_hover) if _hover.y > BAR and not _drag else {}
	var on := _on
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
	_top.draw_rect(Rect2(0, 0, size.x, 74), Color(0.045, 0.085, 0.14))
	_top.draw_string(font, Vector2(36, 49), "Clique où tu veux : tu pars de là    (ronds blancs : sommets, verts : forêt, losanges : pistes chronométrées, ? : lieux à découvrir)    molette : zoom    M : fermer", HORIZONTAL_ALIGNMENT_LEFT, -1, 30, Color(1, 1, 1))
	if _hover.y <= BAR or _drag: return
	if not rh.is_empty(): _tag(_hover, chrono.card(rh.line)); return
	if dh >= 0:
		if lifts[dh].has("line"): for l in chrono.lines: if l.name == lifts[dh].name: _tag(_hover, chrono.card(l)); return
		_tag(_hover, _lift_tag(dh)); return
	for e in [[6.0, Color(0.05, 0.09, 0.15)], [3.0, Color(1.0, 0.48, 0.12)]]: _top.draw_arc(_hover, 13.0, 0, TAU, 28, e[1], e[0], true)
	_top.draw_circle(_hover, 3.0, Color(1.0, 0.48, 0.12))
	_tag(_hover, (plan.about(on) + "\n" if not on.is_empty() else "") + str(info.call(screen_to_world(_hover), "" if on.is_empty() else "Ici") if info.is_valid() else ""))

## « Télésiège Bois de l'Ours » : une remontée ne doit pas passer pour la piste du même nom
func _lift_tag(i: int) -> String:
	for c in plan.cables: if c.n == lifts[i].name and c.b.distance_to(lifts[i].top) < 60.0: return "Sommet   ·   " + c.full
	return str(lifts[i].name)

func _tag(at: Vector2, t: String) -> void:
	var ls := t.split("\n"); var w := 0.0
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
		elif mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				_drag = true; _moved = false; _drag_from = mb.position; _drag_center = center
			else:
				var held := _drag and visible; _drag = false      # plan fermé bouton enfoncé : Godot envoie un faux relâcher, qui ne choisit rien
				if held and not _moved and mb.position.y > BAR:      # le bandeau du haut cache la carte : rien à choisir dessous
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
