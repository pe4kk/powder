## Chrono par piste : une fine ligne verte peinte en haut ; en bas, un damier qu'on ne voit que si le chrono de cette piste tourne. Rien n'arrête le jeu : le panneau dit quelle piste est chronométrée.
class_name Chrono
extends Node3D

const SAVE := "user://chronos.json"
const LEAVE := 34.0                     # au-delà de cette distance de l'axe pendant 2,5 s, on n'est plus sur la piste (dans les bosses)
const LARGE := 65.0                     # et sur une piste sans bosses, où déborder ne fait rien gagner : on peut sortir et revenir (contrôle : tests/deborde.gd)
const HORS := 3.0                        # réserve de secondes à côté de la piste : au-delà, le chrono s'arrête (longer Rouelles dans la poudreuse évitait toutes les bosses) ; elle ne revient que lentement, en restant sur la piste. Seulement là où il y a des bosses à éviter
const COUPE := 75.0                      # mètres de tracé sautés presque d'un coup : couper un lacet de Marsupilami donnait l'or en 34 s au lieu de 83
const PRIX := 1.3                        # un raccourci coûte un tiers de plus que le temps qu'il fait gagner, compté à l'allure de l'or (contrôle : tests/coupe.gd)
const NO_RACE := ["Ski tranquille"]
const APRES := {"Fond Blanc": "Bois de l'Ours"}      # ces chronos partent juste après le croisement avec l'autre piste
var lines: Array = []                   # {name, diff, p: points tous les 6 m, s0, s1, a: [centre, sens, demi-largeur] du départ, b: idem de l'arrivée}
var live: Array = []                    # chronos en cours (deux pistes peuvent se suivre ou se croiser) ; « vedette » est affiché
var best := {}
var guide := {}                         # data/chronos.json : temps d'or, d'argent et de bronze, et course d'exemple (tests/chrono.gd --ecrire)
var vedette := {}                       # le chrono affiché, parmi « live » : le premier lancé, tant qu'on reste sur sa piste
var retry := {}                         # piste finie à l'instant : R la refait (si « refait » le dit)
var refait := Callable()                # main.gd : R refait-il cette piste, ou ramène-t-il au départ choisi plus haut ?
var _ghosts: Array = []                 # le record (bleu), la prochaine médaille (à sa couleur)
var _down := false
const FALL := 3.0                       # secondes ajoutées par chute
const GS := 0.25                        # une position du fantôme tous les quarts de seconde
const MEDALS := ["or", "argent", "bronze"]
const MCOL := {"or": Color(1.0, 0.78, 0.22), "argent": Color(0.80, 0.86, 0.93), "bronze": Color(0.87, 0.54, 0.30)}
var save := true
var shown := {}                         # ce que le panneau affiche : {title, time, info, k (avancement ou -1), col, hot}
var _hold := 0.0
var _prev := Vector2.INF
var hf: HeightField
var _st: Station
var _font: Font
var _ends := {}                         # piste -> son arrivée (damier, deux fanions, panneau), construite la première fois qu'on s'élance
var _last := ""                         # arrivée qu'on vient de franchir : visible encore un instant
var _last_t := 0.0
var mask: Mask
var sounds: Array[String] = []

func _init(features: Dictionary, h: HeightField, m: Mask, st: Station, font: Font, spawns: Array, glades: Array, wild := []) -> void:
	hf = h; mask = m; _st = st; _font = font
	var gj = JSON.parse_string(FileAccess.get_file_as_string("res://data/chronos.json")) if FileAccess.file_exists("res://data/chronos.json") else null
	if gj is Dictionary: guide = gj
	var gm := ShaderMaterial.new(); gm.shader = load("res://shaders/ghost.gdshader")
	for i in 2:
		var g := MeshInstance3D.new(); g.mesh = Crowd.model(); g.material_override = gm; g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; g.visible = false; add_child(g); _ghosts.append(g)
	var j := GameMenu.lire(SAVE)
	for nm in j: if j[nm] is Dictionary and bon(j[nm]): best[nm] = j[nm]; _ancien(nm)
	var by := {}
	for p in features["pistes"]:
		if p.get("area", false) or str(p["name"]) == "" or p["diff"] == "park": continue
		var q := PackedVector2Array(); for e in p["pts"]: q.append(Vector2(e[0], e[1]))
		if not by.has(p["name"]): by[p["name"]] = []
		by[p["name"]].append([q, p["diff"]])
	var tool := SurfaceTool.new(); tool.begin(Mesh.PRIMITIVE_TRIANGLES); var flags := []
	var todo := []
	for nm in by: todo.append(_line(nm, by[nm], spawns, by.get(APRES.get(nm, ""), [])))
	for i in glades.size(): todo.append(_glade("Forêt %d" % (i + 1), glades[i], flags))
	for w in wild: var l := _glade(w[0], w[1], flags, 6.5); l.erase("glade"); l.free = true; todo.append(l)
	for l in todo:
		if l.is_empty(): continue
		var nm: String = l.name
		lines.append(l); var vieux: Array = best.get(nm, {}).get("ghost", [])
		if not vieux.is_empty() and Vector2(vieux[-1][0], vieux[-1][2]).distance_to(l.b[0]) > 200.0: best.erase(nm); vieux = []      # la piste va maintenant bien plus loin (Peisey, 2027-01-01) : un temps sur l'ancien tracé serait imbattable
		if not vieux.is_empty() and Vector2(vieux[0][0], vieux[0][2]).distance_to(l.a[0]) > 60.0: best[nm] = {"time": best[nm].time}      # la ligne de départ a changé : le temps reste, le fantôme et les intermédiaires ne veulent plus rien dire
		paint(tool, hf, l.a, false)
		_sign(self, l.a, "DÉPART CHRONO\n" + nm, Color(0.05, 0.50, 0.20), 46.0, 0.8)
	st._many("Fanion", flags, 420.0, self, false)
	var mi := MeshInstance3D.new(); mi.mesh = tool.commit(); mi.material_override = st.mat; mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(mi)

## petit panneau à droite d'une ligne, tourné vers ceux qui arrivent
func _sign(to: Node3D, e: Array, text: String, edge: Color, far: float, big := 1.0) -> void:
	var d: Vector2 = e[1]; var o: Vector2 = e[0] + Vector2(-d.y, d.x) * (float(e[2]) + 1.6)
	var t := Label3D.new(); t.text = text; t.font = _font; t.font_size = 64; t.pixel_size = 0.011 * big; t.outline_size = 10; t.modulate = Color.WHITE; t.outline_modulate = edge; t.visibility_range_end = far; t.double_sided = false
	t.position = Vector3(o.x, hf.height(o.x, o.y) + 2.7 * big, o.y); t.rotation.y = atan2(-d.x, -d.y); to.add_child(t)

func _end_of(l: Dictionary) -> Node3D:
	if _ends.has(l.name): return _ends[l.name]
	var n := Node3D.new(); n.visible = false; add_child(n); _ends[l.name] = n; var tool := SurfaceTool.new(); tool.begin(Mesh.PRIMITIVE_TRIANGLES); paint(tool, hf, l.b, true); var flags := []
	var d: Vector2 = l.b[1]; var ink := Color(0.03, 0.03, 0.04)
	for sd in [-1.0, 1.0]:
		var q: Vector2 = l.b[0] + Vector2(-d.y, d.x) * sd * (float(l.b[2]) + 0.8)
		flags.append([Transform3D(Basis(Vector3.UP, atan2(-d.x, -d.y) + (PI if sd < 0.0 else 0.0)).scaled(Vector3.ONE * 1.6), Vector3(q.x, hf.height(q.x, q.y), q.y)), ink])
	_st._many("Fanion", flags, 420.0, n, false); _sign(n, l.b, "ARRIVÉE\n" + str(l.name), ink, 65.0)
	var mi := MeshInstance3D.new(); mi.mesh = tool.commit(); mi.material_override = _st.mat; mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; n.add_child(mi); return n

## seules les arrivées des chronos en cours se voient ; appelé quand un chrono part ou s'arrête, jamais à chaque image
func _show_ends() -> void:
	var on := {_last: true}
	for r in live: on[r.line.name] = true; _end_of(r.line)
	for k in _ends: _ends[k].visible = on.has(k)

## bande peinte en travers de la piste : verte et fine au départ, damier à l'arrivée
static func paint(tool: SurfaceTool, h: HeightField, e: Array, finish: bool) -> void:
	var o: Vector2 = e[0]; var f: Vector2 = e[1]; var w := Vector2(-f.y, f.x); var n := maxi(8, roundi(float(e[2]) * 2.0 / 0.8)); var step := float(e[2]) * 2.0 / n
	for r in (2 if finish else 1):
		var th := 0.8 if finish else 0.55
		for i in n:
			var col := Color(0.10, 0.60, 0.30) if not finish else (Color(0.02, 0.02, 0.025) if (i + r) % 2 == 0 else Color(0.95, 0.95, 0.97)); var v := []
			for c in [[i, 0.0], [i + 1, 0.0], [i + 1, th], [i, th]]:
				var q: Vector2 = o + w * (c[0] * step - float(e[2])) + f * (r * th + c[1]); v.append(Vector3(q.x, h.height(q.x, q.y) + 0.07, q.y))
			for k in [0, 2, 1, 0, 3, 2]: tool.set_color(col); tool.set_normal(Vector3.UP); tool.add_vertex(v[k])

## couloir en forêt : mêmes lignes, et des fanions verts de part et d'autre pour suivre le tracé
func _glade(nm: String, raw: PackedVector2Array, flags: Array, wide := 3.6) -> Dictionary:
	var cv := Curve2D.new(); for q in raw: cv.add_point(q)
	var p := PackedVector2Array(); for i in int(cv.get_baked_length() / 6.0) + 1: p.append(cv.sample_baked(i * 6.0))
	var a := _gate(p, 3); var b := _gate(p, p.size() - 3); a[2] = wide + 0.4; b[2] = wide + 0.4; var sd := 1.0
	for k in range(10, p.size() - 8, 9):
		var d := (p[k + 1] - p[k - 1]).normalized(); var q := p[k] + Vector2(-d.y, d.x) * sd * wide; sd = -sd
		flags.append([Transform3D(Basis(Vector3.UP, atan2(-d.x, -d.y) + (PI if sd > 0.0 else 0.0)).scaled(Vector3.ONE * 1.3), Vector3(q.x, hf.height(q.x, q.y), q.y)), Color(0.10, 0.75, 0.32) if wide < 5.0 or Voie.bois(nm) else Color(0.98, 0.50, 0.05)])
	return {"name": nm, "diff": "freeride", "p": p, "s0": 3, "s1": p.size() - 3, "a": a, "b": b, "glade": true}

func medal(nm: String, t: float) -> String:
	var g: Dictionary = guide.get(nm, {})
	for m in MEDALS:
		if g.has(m) and t <= float(g[m]): return m
	return ""

## prochain temps à battre : [nom, temps] ou []
func target(nm: String) -> Array:
	var g: Dictionary = guide.get(nm, {}); var t := float(best.get(nm, {}).get("time", INF)); var out := []
	for m in MEDALS:
		if g.has(m) and t > float(g[m]): out = [m, float(g[m])]
	return out

func goals(l: Dictionary) -> String:
	var g: Dictionary = guide.get(l.name, {}); var t := ""
	for m in MEDALS: if g.has(m): t += "%s %s     " % [m.capitalize(), GameMenu.fmt(g[m])]
	return t.strip_edges()

## résumé pour le plan
func card(l: Dictionary) -> String:
	var b := float(best.get(l.name, {}).get("time", 0.0)); var g := target(l.name); var t: String = l.name
	if b > 0.0: var m := medal(l.name, b); t += "   record " + GameMenu.fmt(b) + ("  (%s)" % m if m != "" else "")
	return t + ("   à battre : %s %s" % [g[0], GameMenu.fmt(g[1])] if not g.is_empty() else "")

## record lisible : un temps, et s'ils y sont, des écarts et un fantôme bien formés (sinon il est ignoré, au lieu de casser la course)
static func bon(r: Dictionary) -> bool:
	var num := func(x): return x is float or x is int
	return GameMenu.nombre(r.get("time")) > 0.0 and r.get("splits", []) is Array and r.get("splits", []).all(num) and r.get("ghost", []) is Array and r.get("ghost", []).all(func(a): return a is Array and a.size() == 5 and a.all(num))

## tronçons du même nom mis bout à bout (la plus longue descente), puis place des deux lignes
func _line(nm: String, segs: Array, spawns: Array, autre := []) -> Dictionary:
	var top := []; var bl := 0.0
	for i in segs.size():
		var c := _chain(segs, i, []); var ln := 0.0
		for k in c: ln += _len(segs[k][0])
		if ln > bl: bl = ln; top = c
	var raw := PackedVector2Array()
	for k in top: raw.append_array(segs[k][0])
	if raw.size() < 2: return {}
	if hf.inside(raw[0].x, raw[0].y) and hf.inside(raw[-1].x, raw[-1].y) and hf.height(raw[0].x, raw[0].y) < hf.height(raw[-1].x, raw[-1].y): raw.reverse()
	var cv := Curve2D.new(); for q in raw: cv.add_point(q)
	var p := PackedVector2Array(); var total := cv.get_baked_length(); var i0 := -1; var best_p := PackedVector2Array()
	for i in int(total / 6.0) + 1:                                             # plus long morceau à l'intérieur du terrain
		var q := cv.sample_baked(i * 6.0)
		if hf.inside(q.x, q.y, 95.0): p.append(q)
		else: p = PackedVector2Array()
		if p.size() > best_p.size(): best_p = p.duplicate()
	p = _downhill(best_p)
	if p.size() < 50: return {}
	var k0 := clampi(int(p.size() * 0.05), 3, 9); var k1 := p.size() - 3
	for s in spawns:                                                            # un départ tout prêt doit se trouver avant la ligne
		for k in int(p.size() * 0.3):
			if p[k].distance_to(s) < 14.0: k0 = maxi(k0, k + 5)
	if not autre.is_empty():
		var croise := -1
		for k in p.size():
			for e in autre: for q in e[0]: if p[k].distance_to(q) < 20.0: croise = k
		if croise >= 0: k0 = maxi(k0, croise + 5)
	while k1 > k0 + 30 and hf.reach(p[k1].x, p[k1].y) > hf.half - Skier.EDGE - 130.0: k1 -= 1      # de quoi s'arrêter avant le bord du domaine
	while k1 > k0 + 30 and not _clear(p, k1): k1 -= 1
	while k1 > k0 + 30 and hf.height(p[k1 - 4].x, p[k1 - 4].y) - hf.height(p[k1].x, p[k1].y) < 24.0 * 0.06: k1 -= 1      # pas d'arrivée au bout d'un replat
	if (k1 - k0) * 6 < 240 or hf.height(p[k0].x, p[k0].y) - hf.height(p[k1].x, p[k1].y) < 30.0: return {}
	var a := _gate(p, k0); var b := _gate(p, k1)
	if nm == "Clair Blanc": while float(a[2]) < 6.0 and k0 < p.size() / 4: k0 += 1; a = _gate(p, k0)      # son entrée est étroite, comme en vrai : on part juste après
	if float(a[2]) < 6.0 or nm in NO_RACE: return {}                             # route forestière, espace débutants
	return {"name": nm, "diff": segs[top[0]][1], "p": p, "s0": k0, "s1": k1, "a": a, "b": b}

## tronçons mal raccordés : coupé là où le tracé repart en arrière ; et si le début remonte de plus de 7 m, on part d'en haut de la bosse
func _downhill(p: PackedVector2Array) -> PackedVector2Array:
	var from := 0; var best := Vector2i.ZERO; var n := p.size()
	for i in range(8, n + 1):
		if i < n and (i > n - 60 or (p[i] - p[i - 3]).normalized().dot((p[i + 3] - p[i]).normalized()) >= -0.9 or p[i - 8].distance_to(p[i + 8]) > 16.0): continue
		if i - from > best.y - best.x: best = Vector2i(from, i)
		from = i
	p = p.slice(best.x, best.y); var low := INF; var k := 0
	var li := 0
	for i in mini(p.size(), 30):
		var h := hf.height(p[i].x, p[i].y)
		if h > low + 7.0 and li < 10:                                          # trop tôt pour avoir pris de l'élan
			k = i
			while k < p.size() - 1 and hf.height(p[k + 1].x, p[k + 1].y) > hf.height(p[k].x, p[k].y): k += 1
			low = INF
		if h < low: low = h; li = i
	return p.slice(k) if k > 0 else p

## endroit droit, sans bâtiment dans les 45 m qui suivent
func _clear(p: PackedVector2Array, k: int) -> bool:
	var a := (p[k] - p[k - 7]).normalized(); var b := (p[mini(k + 2, p.size() - 1)] - p[k - 2]).normalized()
	if a.dot(b) < 0.95: return false
	for q in [0.0, 12.0, 24.0, 36.0, 45.0]:
		for w in [-6.0, 0.0, 6.0]:
			var c: Vector2 = p[k] + b * float(q) + Vector2(-b.y, b.x) * float(w)
			if mask.building(c.x, c.y) > 0.05: return false
	return true

func _len(q: PackedVector2Array) -> float:
	var l := 0.0
	for i in q.size() - 1: l += q[i].distance_to(q[i + 1])
	return l

func _chain(segs: Array, i: int, seen: Array) -> Array:
	var out := [i]; var bl := 0.0; var e: Vector2 = segs[i][0][-1]
	for j in segs.size():
		if j == i or seen.has(j) or (segs[j][0][0] as Vector2).distance_to(e) > 30.0: continue
		var c := _chain(segs, j, seen + [i]); var l := 0.0
		for k in c: l += _len(segs[k][0])
		if l > bl: bl = l; out = [i] + c
	return out

func _gate(p: PackedVector2Array, k: int) -> Array:
	var d := (p[mini(k + 2, p.size() - 1)] - p[maxi(k - 2, 0)]).normalized(); var w := Vector2(-d.y, d.x); var c := p[k]; var l := 3.0; var r := 3.0
	while l < 26.0 and mask.piste(c.x - w.x * (l + 1.0), c.y - w.y * (l + 1.0)) > 0.45: l += 1.0
	while r < 26.0 and mask.piste(c.x + w.x * (r + 1.0), c.y + w.y * (r + 1.0)) > 0.45: r += 1.0
	return [c + w * (r - l) * 0.5, d, (l + r) * 0.5]

## téléportation : on repart de zéro
func reset() -> void:
	retry = {}; for g in _ghosts: g.visible = false
	live.clear(); vedette = {}; _prev = Vector2.INF; _hold = 0.0; shown = {}; _last = ""; _show_ends()

func _cross(g: Array, p: Vector2) -> float:                                    # fraction du pas où la ligne est franchie, ou -1
	var a: float = (_prev - g[0]).dot(g[1]); var b: float = (p - g[0]).dot(g[1])
	if a >= 0.0 or b < 0.0 or b - a > 40.0: return -1.0
	var u: float = a / (a - b); var x := (_prev.lerp(p, u) - g[0] as Vector2).dot(Vector2(-g[1].y, g[1].x))
	return u if absf(x) < float(g[2]) + 5.0 else -1.0

## des bosses à cet endroit de la piste (30 m avant ou après, au milieu ou sur un côté) : les éviter par le bord ne doit pas compter. Cherché une fois par point
func _bosses(l: Dictionary, k: int) -> bool:
	if not l.has("bos"): l.bos = PackedByteArray(); l.bos.resize(l.p.size())
	if l.bos[k] == 0:
		l.bos[k] = 1
		for i in range(maxi(1, k - 5), mini(l.p.size() - 1, k + 6), 2):
			var d: Vector2 = (l.p[i + 1] - l.p[i - 1]).normalized()
			for x in [0.0, -8.0, 8.0]: if hf.bumpy(l.p[i].x - d.y * x, l.p[i].y + d.x * x) > 0.3: l.bos[k] = 2
	return l.bos[k] == 2

## départ lancé : ce que fait gagner la vitesse déjà prise en franchissant la ligne, mesuré piste par piste (« lance » dans chronos.json, tests/lance.gd). Sans cela, arriver d'en haut à 90 km/h donnait l'or sans le mériter, et R ne permettait plus jamais de battre ce temps
func avance(nm: String, kmh: float) -> float:
	var g: Dictionary = guide.get(nm, {}); var t: Array = g.get("lance", []); if t.size() < 2: return 0.0
	if kmh <= float(t[0][0]): return 0.0
	for i in range(1, t.size()): if kmh <= float(t[i][0]): return snappedf(lerpf(t[i - 1][1], t[i][1], (kmh - float(t[i - 1][0])) / (float(t[i][0]) - float(t[i - 1][0]))), 0.1)
	return float(t[-1][1])

## record d'avant la 0.8 : sa vitesse au départ se lit dans ses premières positions, son temps reçoit la même correction (l'ancien reste écrit dans « brut »)
func _ancien(nm: String) -> void:
	var b: Dictionary = best[nm]; if b.has("plus"): return
	var g: Array = b.get("ghost", []); var a := 0.0
	if g.size() > 4: a = avance(nm, Vector2(g[0][0], g[0][2]).distance_to(Vector2(g[3][0], g[3][2])) / (3.0 * GS) * 3.6)
	b = b.duplicate(); b.brut = b.time; b.plus = a; b.time = float(b.time) + a
	if b.has("splits"): b.splits = b.splits.map(func(x): return float(x) + a)
	if a > 0.0: var gg := []; gg.resize(roundi(a / GS)); gg.fill(g[0]); gg.append_array(g); b.ghost = gg
	best[nm] = b

## la course affichée : on n'en change que si l'on a vraiment quitté sa piste alors qu'on est sur une autre
func _choisit() -> void:
	if live.is_empty(): vedette = {}; return
	if vedette.is_empty() or not live.any(func(r): return is_same(r, vedette)):
		vedette = live[0]
		for r in live: if r.bd < 25.0 and vedette.bd > 25.0: vedette = r
	elif vedette.loin_t > 1.5:
		for r in live: if r.bd < 15.0: vedette = r; break

## à l'intermédiaire, sans record : l'écart avec la prochaine médaille, lu sur la course d'exemple à l'endroit même
func _contre(l: Dictionary, k: int) -> float:
	var t := target(l.name); var g: Array = guide.get(l.name, {}).get("ghost", []); if t.is_empty() or g.size() < 8: return -1.0
	var bi := 0; var bd := 1e9
	for i in g.size():
		var d := Vector2(g[i][0], g[i][2]).distance_squared_to(l.p[k])
		if d < bd: bd = d; bi = i
	return float(t[1]) * bi / (g.size() - 1)

## jusqu'où s'écarter de l'axe sans perdre le chrono (la ligne dessinée par voie.gd est exactement là)
static func ecart_permis(l: Dictionary) -> float: return 26.0 if l.has("glade") else 90.0 if l.has("free") else LARGE

## lacet coupé par la neige, ou plus de 150 m sautés d'un coup par une autre piste (les courses d'exemple, qui prennent au plus court sur la neige damée, n'en gagnent jamais plus de 125)
func _triche(r: Dictionary) -> bool: return r.coupe > COUPE and r.neuve > 12.0 or r.coupe > COUPE * 2.0
var _pres := []
var _pres_de := Vector2(1e6, 0)
func step(dt: float, sk: Skier, run: Dictionary) -> void:
	var p := Vector2(sk.pos.x, sk.pos.z); _hold = maxf(0.0, _hold - dt)
	if _prev == Vector2.INF: _prev = p; return
	if _last_t > 0.0:
		_last_t -= dt
		if _last_t <= 0.0: _last = ""; _show_ends()
	var fell := sk.crash_t > 0.0 and not _down; _down = sk.crash_t > 0.0
	if fell:
		for r in live: r.time += FALL; r.falls += 1; _note(r, "Chute : + 3 s", -1)
	for r in live.duplicate():
		var l: Dictionary = r.line; var u := _cross(l.b, p) if r.k > l.s1 - 12 else -1.0
		r.vmax = maxf(r.vmax, sk.speed() * 3.6)
		if u >= 0.0: r.time += dt * u; _fin(r, l); live.erase(r); _done(r, run); _last = l.name; _last_t = 5.0; _show_ends(); continue
		r.time += dt
		var bd := INF; var bk: int = r.k
		for k in range(maxi(0, r.k - 6), mini(l.p.size(), r.k + (40 if l.has("free") else 14))):
			var d: float = l.p[k].distance_to(p)
			if d < bd: bd = d; bk = k
		if not l.has("glade") and not l.has("free"):      # lacet coupé : le tracé avance bien plus que le skieur
			var fait: float = _prev.distance_to(p); r.coupe = maxf(0.0, r.coupe + (maxi(0, bk - int(r.get("loin", l.s0))) * 6.0 if sk.crash_t <= 0.0 else 0.0) - fait * 1.15); r.loin = maxi(bk, int(r.get("loin", l.s0)))
			r.neuve = (minf(60.0, r.neuve + fait) if sk.crash_t <= 0.0 else r.neuve) if sk.mask.piste(p.x, p.y) < 0.3 else maxf(0.0, r.neuve - fait)      # mètres skiés à côté, il y a peu : passer au plus court sur la neige damée est permis
		r.k = bk; var bosses: bool = not l.has("glade") and not l.has("free") and _bosses(l, bk)
		r.away = r.away + dt if bd > (LEAVE if bosses else ecart_permis(l)) or sk.pos.y > r.top + 8.0 else 0.0
		if not l.has("glade") and not l.has("free") and sk.crash_t <= 0.0:
			var axe: Vector2 = l.p[r.k]; var dehors: bool = sk.mask.piste(p.x, p.y) < 0.3 and sk.mask.piste(axe.x, axe.y) > 0.5
			r.dehors = dehors and bosses; r.hors = r.hors + dt if r.dehors else maxf(0.0, r.hors - dt * 0.15)
		var f: float = float(r.k - l.s0) / (l.s1 - l.s0)
		if r.splits.size() < 3 and f >= 0.25 * (r.splits.size() + 1):
			r.splits.append(r.time); var b: Dictionary = best.get(l.name, {}); var i: int = r.splits.size() - 1
			if b.has("splits") and i < b.splits.size(): var e: float = r.time - float(b.splits[i]); _note(r, ("%+.1f s sur ton record" % e).replace(".", ","), -1 if e > 0.0 else 1)
			else:
				var c := _contre(l, r.k); if c > 0.0: var e: float = r.time - c; _note(r, ("%+.1f s sur %s" % [e, {"or": "l'or", "argent": "l'argent", "bronze": "le bronze"}[target(l.name)[0]]]).replace(".", ","), -1 if e > 0.0 else 1)
		r.note_t = maxf(0.0, r.note_t - dt); r.bd = bd; r.loin_t = r.loin_t + dt if bd > 25.0 else 0.0
		# un raccourci ne jette plus la course : il coûte plus qu'il ne rapporte, compté une fois revenu sur la neige damée
		if _triche(r): r.triche = true
		if r.triche:
			r.saute = maxf(r.saute, r.coupe)
			if sk.mask.piste(p.x, p.y) > 0.5 and bd < 20.0 and r.coupe < r.saute - 8.0: var px := _prix(l, r.saute); r.time += px; r.triche = false; r.saute = 0.0; r.coupe = 0.0; r.neuve = 0.0; _note(r, "Raccourci : + %d s" % roundi(px), -1)
		if r.time >= r.rec.size() * GS: r.rec.append([snappedf(sk.pos.x, 0.1), snappedf(sk.pos.y, 0.1), snappedf(sk.pos.z, 0.1), snappedf(sk.yaw, 0.01), snappedf(-sk.lean if sk.switch else sk.lean, 0.01)])
		if r.away > 2.5 or r.hors > HORS or (r.k >= l.p.size() - 1 and bd > 25.0):
			live.erase(r); _show_ends()
			if live.is_empty() and r.time > 6.0: shown = {"title": l.name, "time": -1.0, "info": "Chrono arrêté : raccourci" if _plus_bas(l, r.k, p) else "Chrono arrêté : tu as quitté la piste", "k": -1.0, "diff": l.diff, "hot": 0}; _hold = 3.0
	if p.distance_squared_to(_pres_de) > 3600.0: _pres_de = p; _pres = lines.filter(func(l): return absf(l.a[0].x - p.x) < 110.0 and absf(l.a[0].y - p.y) < 110.0)      # départs des environs seulement
	for l in _pres:
		if absf(l.a[0].x - p.x) > 40.0 or absf(l.a[0].y - p.y) > 40.0 or _cross(l.a, p) < 0.0: continue
		live = live.filter(func(r): return r.line != l)
		var la := avance(l.name, sk.speed() * 3.6)
		live.append({"line": l, "time": dt * (1.0 - _cross(l.a, p)) + la, "plus": la, "k": l.s0, "bd": 0.0, "loin_t": 0.0, "note": "Départ lancé : + %s s" % ("%.1f" % la).replace(".", ",") if la >= 0.1 else "", "note_t": 3.0 if la >= 0.1 else 0.0, "note_h": 0, "triche": false, "saute": 0.0, "away": 0.0, "hors": 0.0, "coupe": 0.0, "neuve": 0.0, "dehors": false, "top": sk.pos.y, "vmax": 0.0, "splits": [], "rec": [], "falls": 0, "jumps": run.get("jumps", 0), "style": int(run.get("style", 0))})
		if retry.is_empty(): _hold = 0.0
		else: _hold = minf(_hold, 5.0)      # le résultat de la piste d'avant reste le temps d'être lu
		sounds.append("go"); _show_ends()
	_choisit(); _prev = p; _ghost_step(p)
	if _hold > 0.0: return
	retry = {}
	if live.is_empty(): shown = {}; return
	var r: Dictionary = vedette; var b: Dictionary = best.get(r.line.name, {})
	shown = {"title": r.line.name, "time": r.time, "k": clampf(float(r.k - r.line.s0) / (r.line.s1 - r.line.s0), 0.0, 1.0), "diff": r.line.diff, "perd": r.away > 0.0 or r.dehors and r.hors > 0.8, "hot": r.note_h if r.note_t > 0.0 else 0,
		"info": r.note if r.note_t > 0.0 else _aim(r.line.name, b)}

## on est bien sur cette piste, mais loin plus bas : trop coupé pour qu'une pénalité ait un sens
func _plus_bas(l: Dictionary, k: int, p: Vector2) -> bool:
	for i in range(k + 14, l.p.size()): if l.p[i].distance_to(p) < 20.0: return true
	return false

func _note(r: Dictionary, t: String, h: int) -> void: r.note = t; r.note_h = h; r.note_t = 3.0
func _prix(l: Dictionary, m: float) -> float: return ceilf(m / ((l.s1 - l.s0) * 6.0 / float(guide.get(l.name, {}).get("or", (l.s1 - l.s0) * 0.4))) * PRIX)
## juste avant l'arrivée : un raccourci pas encore compté l'est
func _fin(r: Dictionary, l: Dictionary) -> void: if r.triche or _triche(r): r.time += _prix(l, maxf(r.saute, r.coupe))

func _aim(nm: String, b: Dictionary) -> String:
	var g := target(nm); var t := "Record %s" % GameMenu.fmt(b.time) if b.has("time") else ""
	return t + ("\n" if t != "" and not g.is_empty() else "") + ("À battre : %s %s" % [g[0], GameMenu.fmt(g[1])] if not g.is_empty() else ("" if t != "" else "Du haut en bas de la piste"))

## fantômes : ton record en bleu, et la prochaine médaille à gagner, à sa couleur, qui passe la ligne pile au temps à battre
func _ghost_step(p: Vector2) -> void:
	for g in _ghosts: g.visible = false
	if live.is_empty(): return
	var r: Dictionary = vedette; var b: Dictionary = best.get(r.line.name, {}); var t := target(r.line.name)
	if b.has("ghost"): _put_ghost(_ghosts[0], b.ghost, r.time, 1.0, Color(0.15, 0.62, 0.95), p)
	if not t.is_empty():
		var g: Array = guide[r.line.name].get("ghost", [])
		_put_ghost(_ghosts[1], g, r.time, (g.size() - 1) * GS / float(t[1]), MCOL[t[0]], p)

func _put_ghost(m: MeshInstance3D, g: Array, time: float, rate: float, col: Color, p: Vector2) -> void:
	var at := time * rate / GS; var i := int(at)
	if i >= g.size() - 1: return
	var a: Array = g[i]; var c: Array = g[i + 1]; var u := at - i; m.visible = true
	var q := Vector3(a[0], a[1], a[2]).lerp(Vector3(c[0], c[1], c[2]), u); m.position = q
	m.set_instance_shader_parameter("fade", smoothstep(1.2, 4.0, Vector2(q.x, q.z).distance_to(p))); m.set_instance_shader_parameter("tint", Vector3(col.r, col.g, col.b))
	var up := hf.normal(q.x, q.z).lerp(Vector3.UP, 0.25).normalized(); var yaw := lerp_angle(a[3], c[3], u)      # posé sur la pente, comme un vrai skieur
	var fw := Vector3(sin(yaw), 0.0, cos(yaw)); fw = (fw - up * fw.dot(up)).normalized()
	m.basis = Basis(up.cross(fw), up, fw) * Basis(Vector3.BACK, lerpf(a[4], c[4], u) * 0.6)

func _done(r: Dictionary, run: Dictionary) -> void:
	var nm: String = r.line.name; var b: Dictionary = best.get(nm, {}); var old := float(b.get("time", 0.0)); var rec: bool = old <= 0.0 or r.time < old
	var t := "Premier temps enregistré" if old <= 0.0 else (("Nouveau record !   %.1f s de mieux" % (old - r.time)) if rec else ("À %.1f s de ton record" % (r.time - old))).replace(".", ",")
	var md := medal(nm, r.time)
	if md != "": t = "Médaille %s\n" % ("d'or" if md == "or" else "d'argent" if md == "argent" else "de bronze") + t
	t += "\nmax %d km/h" % roundi(r.vmax)
	if r.falls > 0: t += "   %d chute%s" % [r.falls, "s" if r.falls > 1 else ""]
	var n: int = int(run.get("jumps", 0)) - int(r.jumps); var st: int = int(run.get("style", 0)) - int(r.style)
	if n > 0: t += "   %d saut%s" % [n, "s" if n > 1 else ""]
	if st > 0: t += "   figures %d" % st
	if not vedette.is_empty() and not is_same(r, vedette) and live.any(func(x): return is_same(x, vedette)):      # une petite piste finie à l'intérieur d'une plus longue : une ligne, sans cacher la course en cours
		_note(vedette, "%s : %s" % [nm, GameMenu.fmt(r.time)] + (", %s" % {"or": "or", "argent": "argent", "bronze": "bronze"}[md] if md != "" else ""), 1 if rec else 0); sounds.append("gate"); _garde(nm, r, rec); return
	retry = r.line; if not refait.is_valid() or refait.call(r.line): t += "\nR : recommencer"
	shown = {"title": nm + "  ·  arrivée", "time": r.time, "info": t, "k": 1.0, "diff": r.line.diff, "hot": 1 if rec else 0}; _hold = 10.0; sounds.append("medal" if rec else "gate")
	_garde(nm, r, rec)

func _garde(nm: String, r: Dictionary, rec: bool) -> void:
	if not rec: return
	best[nm] = {"time": r.time, "splits": r.splits, "ghost": r.rec, "plus": r.get("plus", 0.0)}
	if save:
		_flush(); var copy := best.duplicate()      # les records eux-mêmes ne sont jamais modifiés, seulement remplacés
		_writing = WorkerThreadPool.add_task(func(): GameMenu.ecrire(SAVE, copy))      # 20 ms de mise en forme et d'écriture : hors de l'image

var _writing := -1
func _flush() -> void:
	if _writing >= 0: WorkerThreadPool.wait_for_task_completion(_writing); _writing = -1
func _exit_tree() -> void: _flush()
