## Ce que le plan trace par-dessus son fond : pistes, remontées et noms, avec un détail qui grandit par paliers de zoom.
## Les noms sont placés une fois par palier, pour tout le domaine, puis gardés : glisser ou zoomer ne les fait jamais sauter.
class_name Plan
extends RefCounted

const COL := {"novice": Color(0.10, 0.60, 0.26), "easy": Color(0.10, 0.42, 0.87), "intermediate": Color(0.84, 0.13, 0.16), "advanced": Color(0.07, 0.07, 0.08), "expert": Color(0.07, 0.07, 0.08),
	"freeride": Color(0.93, 0.45, 0.04), "park": Color(0.46, 0.20, 0.76), "foret": Color(0.05, 0.50, 0.24), "remontee": Color(0.20, 0.22, 0.27), "lieu": Color(0.30, 0.31, 0.35)}
const LIFT := {"chair_lift": ["Télésiège", "TS"], "gondola": ["Télécabine", "TC"], "cable_car": ["Téléphérique", "TPH"], "drag_lift": ["Téléski", "TK"], "t-bar": ["Téléski", "TK"], "platter": ["Téléski", "TK"]}
const SECTORS := [["ARC 1600", Vector2(-560, -330)], ["ARC 1800", Vector2(-1500, 1990)], ["VALLANDRY", Vector2(-2780, 3880)], ["PEISEY", Vector2(-3150, 5080)], ["ARC 1950 · 2000", Vector2(2320, 1930)], ["VILLAROGER", Vector2(5250, -500)], ["AIGUILLE ROUGE  3 226 m", Vector2(3790, 4300)], ["COL DE LA CHAL", Vector2(1700, 4640)], ["LA GURRAZ", Vector2(5000, 3300)]]
const ZOOMS := [0.40, 0.54, 0.74, 1.0, 1.37, 1.86, 2.53, 3.44, 4.68, 6.4, 8.7]      # paliers, en mètres par pixel
const WIDE := 10.0                      # au-delà : les secteurs seulement ; en dessous, les grandes pistes
const MIDDLE := 5.0                     # en dessous : toutes les pistes, les remontées, les lieux trouvés
const CLOSE := 1.6                      # en dessous : liaisons fléchées, câbles nommés, couloirs, lieux-dits
const BIG := 1400.0                     # une « grande piste » : sa longueur en mètres
const CELL := 9.0                       # case du plan réservée par un nom, en pixels

var paths: Array = []                   # {n, diff, col, p: tracé adouci, box, len, drop}
var cables: Array = []                  # {n, full, short, a (pied), b (sommet), p}
var chains: Array = []                  # tronçons du même nom mis bout à bout : {n, col, p: un point tous les 6 m, len, rank}
var hf: HeightField
var font: Font
var dots: Array = []                    # sommets et départs : [position, nom]
var marks: Array = []                   # autres pictogrammes à ne pas recouvrir : positions
var towns: Array = []
var places: Array = []
var found := {}
var _total := {}                        # nom + couleur -> longueur
var _near := {}                         # case de 12 m -> numéro de la piste qui y passe, -1 si plusieurs
var _done := {}                         # palier -> {labels, arrows}
var _found_n := -1

func _init(features: Dictionary, h: HeightField, f: Font) -> void:
	hf = h; font = f; var by := {}
	for p in features["pistes"]:
		if p.get("area", false) or p["pts"].size() < 2: continue
		var q := PackedVector2Array(); for e in p["pts"]: q.append(Vector2(e[0], e[1]))
		var cut := _inside(q).map(_downward)
		for c in cut: _path(str(p["name"]), str(p["diff"]), c, COL.get(p["diff"], Color.GRAY))
		if str(p["name"]) == "": continue
		var k := "%s|%s" % [p["name"], COL.get(p["diff"], Color.GRAY)]
		if not by.has(k): by[k] = []
		for c in cut: by[k].append([c, str(p["name"]), COL.get(p["diff"], Color.GRAY)])
	for k in by: _chain(by[k])
	chains = chains.filter(func(c): return c.len > 220.0 or not chains.any(func(o): return o != c and o.n == c.n and o.len > 2.0 * c.len))      # le petit bout bleu au pied d'une noire ne redit pas son nom
	for l in features["lifts"]:
		var q := PackedVector2Array(); for e in l["pts"]: q.append(Vector2(e[0], e[1]))
		if q.size() < 2: continue
		var cut := _inside(q); if cut.is_empty(): continue
		q = cut[-1]; if _h(q[0]) > _h(q[-1]): q.reverse()
		var t: Array = LIFT.get(l["type"], ["Remontée", ""]); cables.append({"n": str(l["name"]), "full": "%s %s" % [t[0], l["name"]], "short": ("%s %s" % [t[1], l["name"]]).strip_edges(), "p": q, "b": q[-1]})
	for t in features.get("places", []):
		var at := Vector2(t.p[0], t.p[1])
		if hf.inside(at.x, at.y): towns.append([at, str(t.name)])

func _h(q: Vector2) -> float: return hf.height(q.x, q.y) if hf.inside(q.x, q.y) else -1.0
func _downward(c: PackedVector2Array) -> PackedVector2Array:
	if _h(c[0]) < _h(c[-1]): c.reverse()
	return c
## ce qui dépasse du terrain n'est pas tracé
func _inside(q: PackedVector2Array) -> Array:
	var c := Vector2(hf.cx, hf.cz); var e := hf.half - 4.0; var o := []
	if Array(q).all(func(p): return absf(p.x - c.x) < e and absf(p.y - c.y) < e): return [q]
	for s in Geometry2D.intersect_polyline_with_polygon(q, PackedVector2Array([c + Vector2(-e, -e), c + Vector2(e, -e), c + Vector2(e, e), c + Vector2(-e, e)])): if s.size() > 1: o.append(s)
	return o
func _path(n: String, diff: String, q: PackedVector2Array, col: Color) -> void:
	var s := q
	for i in 2:                                                                # angles arrondis : le tracé reste à quelques mètres près
		if s.size() < 3: break
		var o := PackedVector2Array([s[0]])
		for k in s.size() - 1: o.append(s[k].lerp(s[k + 1], 0.25)); o.append(s[k].lerp(s[k + 1], 0.75))
		o.append(s[-1]); s = o
	var b := Rect2(s[0], Vector2.ZERO); var l := 0.0
	for k in s.size(): b = b.expand(s[k]); l += s[k].distance_to(s[k - 1]) if k > 0 else 0.0
	paths.append({"n": n, "diff": diff, "col": col, "p": s, "raw": q, "box": b, "len": l}); _total[n + diff] = _total.get(n + diff, 0.0) + l

## couloirs en forêt et itinéraires (lignes du chrono) : nommés comme les pistes, tracés par le plan
func add_line(n: String, diff: String, p: PackedVector2Array) -> void:
	_path(n, diff, p, COL[diff]); paths[-1].own = true; chains.append({"n": n, "col": COL[diff], "p": p, "len": p.size() * 6.0, "rank": p.size() * 6.0, "kind": diff})

func _chain(segs: Array) -> void:
	var left := segs.map(func(s): return s[0]); var total := 0.0; var from := chains.size()
	while not left.is_empty():
		var c: PackedVector2Array = left.pop_front(); var grown := true
		while grown:
			grown = false
			for s in left:
				if s[0].distance_to(c[-1]) < 12.0: c = c + s
				elif s[-1].distance_to(c[0]) < 12.0: c = s + c
				else: continue
				left.erase(s); grown = true; break
		var cv := Curve2D.new(); cv.bake_interval = 6.0
		for q in c: cv.add_point(q)
		var p := PackedVector2Array(); var l := cv.get_baked_length()
		for i in int(l / 6.0) + 1: p.append(cv.sample_baked(i * 6.0))
		if p.size() < 2: continue
		total += l; chains.append({"n": segs[0][1], "col": segs[0][2], "p": p, "len": l, "rank": 0.0, "kind": "piste"})
	for i in range(from, chains.size()): chains[i].rank = total

# ---------------------------------------------------------------- noms
func zoom_level(mpp: float) -> int:
	var best := 0
	for i in ZOOMS.size(): if absf(log(ZOOMS[i] / mpp)) < absf(log(ZOOMS[best] / mpp)): best = i
	return best

## noms et flèches du palier : {labels: [{t: [[texte, position, angle, décalage px]…], fs, col, box, kind, n}], arrows, m} ; vide tant que le calcul, sur un autre cœur, n'est pas fini
func at_level(i: int) -> Dictionary: return _done.get(i, {"labels": [], "arrows": [], "m": ZOOMS[i]})

signal ready_(level: int)
var _ruler: FontVariation               # police réservée aux mesures : celle de l'affichage ne sert qu'au fil principal
var _task := -1
var _stop := false
## au chargement, puis à l'ouverture du plan si des lieux ont été trouvés entre-temps
func prepare() -> void:
	if found.size() == _found_n or (_task >= 0 and not WorkerThreadPool.is_task_completed(_task)): return
	wait(); _found_n = found.size(); _known = found.duplicate()
	if _ruler == null: _ruler = FontVariation.new(); _ruler.base_font = font; _width("Ag", 20); chains.sort_custom(func(a, b): return a.rank > b.rank or (a.rank == b.rank and a.len > b.len))
	_task = WorkerThreadPool.add_task(func():
		for i in [6, 7, 5, 8, 9, 10, 4, 3, 2, 1, 0]:                            # la petite carte et l'ouverture d'abord
			if _stop: return
			_publish.call_deferred(i, _layout(ZOOMS[i])))
## la langue a changé : les noms du plan sont recalculés, les anciens restent en attendant
var _langue := Langue.on
func relangue() -> void:
	if _langue == Langue.on: return
	_langue = Langue.on; stop(); _stop = false; _found_n = -1; prepare()
func _publish(i: int, d: Dictionary) -> void: _done[i] = d; ready_.emit(i)
func wait() -> void: if _task >= 0: WorkerThreadPool.wait_for_task_completion(_task); _task = -1
func stop() -> void: _stop = true; wait()

var _known := {}                        # lieux trouvés, copie pour le calcul
var _occ := {}
var _m := 1.0
var _out: Array = []
func _layout(m: float) -> Dictionary:
	if _near.is_empty(): _grid()
	_occ = {}; _m = m; _out = []; var arrows := []; var r := icon(m)
	if m >= MIDDLE:
		for e in SECTORS: _flat(Langue.dit(e[0]), e[1], 34, Color(1.0, 0.95, 0.82), "secteur", [Vector2(0, 0)], true)
	for q in marks: _block(q, 13.0 * r)
	for d in dots: _block(d[0], 12.0 * r)
	for l in places: if _known.has(l.n) or l.k != "secret": _block(Vector2(l.x, l.z), 11.0 * r)
	if m < WIDE:
		var seen := {}; var vague := {}                                         # « vague » : son nom se lirait comme celui de la voisine, il attend un zoom plus proche
		for turn in 2:                                                         # d'abord un nom par piste, ensuite seulement les répétitions des plus longues
			for i in chains.size():
				var c: Dictionary = chains[i]; var key: String = c.n + str(c.col)
				if (c.kind == "foret" and m > CLOSE) or (c.kind != "foret" and m >= MIDDLE and c.rank < BIG): continue
				var fs := 22 if c.kind == "piste" else 19 if c.kind == "foret" else 21; var slots := clampi(int(c.len / m / 950.0), 1, 7)
				if turn == 0:
					if seen.has(key): continue
					var got := _along(c, fs, 0.5, 0.5)
					if got == 1: seen[key] = true
					elif got == 2: vague[key] = true
				elif slots > 1 or not seen.has(key):
					for s in slots: if _along(c, fs, (s + 0.5) / slots, 0.5 / slots) == 1: seen[key] = true
		if m < MIDDLE:                                                         # pistes trop courtes pour porter leur nom : écrit à côté
			for c in chains:
				if seen.has(c.n + str(c.col)) or vague.has(c.n + str(c.col)) or (c.kind == "foret" and m > CLOSE): continue
				var mid: Vector2 = c.p[c.p.size() / 2]
				if _flat(c.n, mid, 20, c.col, c.kind, _around(c.n, 20, 11.0).filter(func(o): return not _foreign(mid + (o - Vector2(0, 7)) * m, hash(c.n)))): seen[c.n + str(c.col)] = true
	if m < MIDDLE:
		for d in dots:
			var nm: String = d[1]; var forest := nm.begins_with("Forêt")
			if forest: continue
			for c in cables: if c.n == nm and c.b.distance_to(d[0]) < 60.0: nm = c.short
			_flat(nm, d[0], 21, COL.remontee, "sommet", _around(nm, 21, 25.0))
		for l in places:
			if _known.has(l.n) and (m < CLOSE or l.k != "trouvaille"): _flat(Langue.dit(l.n), Vector2(l.x, l.z), 20, Color(0.45, 0.24, 0.0), "trouvé", _around(Langue.dit(l.n), 20, 22.0))
	if m < CLOSE:
		for c in cables: _cable(c)
		for t in towns: if not _known.has(t[1]): _flat(t[1], t[0], 19, COL.lieu, "lieu-dit", [Vector2(0, 7)] + _around(t[1], 19, 8.0))
		for p in paths:                                                        # petites flèches de sens, tous les 150 pixels
			if p.len < 60.0 * m or p.has("own"): continue
			var n := maxi(1, int(p.len / m / 150.0)); var step: float = p.len / n; var at := step * 0.5; var run := 0.0
			for k in p.p.size() - 1:
				var a: Vector2 = p.p[k]; var b: Vector2 = p.p[k + 1]; var l := a.distance_to(b)
				if run + l >= at and l > 0.01: arrows.append([a.lerp(b, (at - run) / l), (b - a) / l]); at += step
				run += l
	return {"labels": _out, "arrows": arrows, "m": m}

func _grid() -> void:
	for i in chains.size():
		for q in chains[i].p:
			var k := Vector2i((q / 12.0).floor()); var id: int = hash(chains[i].n)
			_near[k] = id if not _near.has(k) or _near[k] == id else -1

## une autre piste passe-t-elle plus près de ce point que celle-ci ?
func _foreign(q: Vector2, id: int) -> bool:
	var own := 1e9; var other := 1e9; var e := ceili(60.0 * _m / 12.0); var o := Vector2i((q / 12.0).floor())
	for x in range(-e, e + 1):
		for y in range(-e, e + 1):
			var k := Vector2i(x, y)
			if not _near.has(o + k): continue
			var d := Vector2(k).length_squared()
			if _near[o + k] == id: own = minf(own, d)
			else: other = minf(other, d)
	return other < own

func _key(q: Vector2) -> Vector2i: return Vector2i((q / (_m * CELL)).floor())
func _block(q: Vector2, px: float) -> void:
	var a := _key(q - Vector2(px, px) * _m); var b := _key(q + Vector2(px, px) * _m)
	for x in range(a.x, b.x + 1): for y in range(a.y, b.y + 1): _occ[Vector2i(x, y)] = true

func _width(t: String, fs: int) -> float: return _ruler.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
func _around(t: String, fs: int, d: float) -> Array:
	var w := _width(t, fs) / 2.0
	return [Vector2(d + w, fs * 0.35), Vector2(-d - w, fs * 0.35), Vector2(0, -d), Vector2(0, d + fs * 0.75), Vector2(d + w * 0.7, -d * 0.7), Vector2(-d - w * 0.7, -d * 0.7), Vector2(d + w * 0.7, d * 0.7 + fs * 0.7), Vector2(-d - w * 0.7, d * 0.7 + fs * 0.7)]

## nom à l'horizontale, à la première place libre autour d'un point (décalages en pixels, milieu de la ligne de base)
func _flat(t: String, at: Vector2, fs: int, col: Color, kind: String, offs: Array, force := false) -> bool:
	var w := _width(t, fs)
	for o in offs:
		var a := _key(at + (o + Vector2(-w / 2.0 - 5.0, -fs * 0.80)) * _m); var b := _key(at + (o + Vector2(w / 2.0 + 5.0, fs * 0.22)) * _m); var free := true
		for x in range(a.x, b.x + 1):
			for y in range(a.y, b.y + 1): if _occ.has(Vector2i(x, y)): free = false; break
			if not free: break
		if not free and not force: continue
		for x in range(a.x, b.x + 1): for y in range(a.y, b.y + 1): _occ[Vector2i(x, y)] = true
		_out.append({"t": [[t, at, 0.0, o - Vector2(w / 2.0, 0)]], "fs": fs, "col": col, "kind": kind, "n": t, "at": at + o * _m, "box": Rect2(at + (o + Vector2(-w / 2.0, -fs)) * _m, Vector2(w, fs * 1.4) * _m)}); return true
	return false

func _pt(p: PackedVector2Array, s: float) -> Vector2:
	var x := clampf(s / 6.0, 0.0, p.size() - 1.001); var i := int(x); return p[i].lerp(p[i + 1], x - i)

## nom écrit le long du tracé, au-dessus ou au-dessous, là où il est à peu près droit et où il n'y a personne
func _aside(p: PackedVector2Array, off: float) -> PackedVector2Array:      # la même ligne, décalée de off mètres : les lettres se suivent dessus, pas sur la piste
	var out := PackedVector2Array(); var n := p.size() - 1
	for i in n + 1:
		var t := (p[mini(i + 1, n)] - p[maxi(i - 1, 0)]).normalized(); out.append(p[i] + Vector2(t.y, -t.x) * off)
	return out

func _length(p: PackedVector2Array) -> float:
	var l := 0.0
	for i in p.size() - 1: l += p[i].distance_to(p[i + 1])
	return l

func _at(p: PackedVector2Array, s: float) -> Vector2:      # point à s mètres du début, prolongé tout droit aux deux bouts
	for i in p.size() - 1:
		var d := p[i].distance_to(p[i + 1])
		if s <= d or i == p.size() - 2: return p[i].lerp(p[i + 1], s / maxf(d, 0.01))
		s -= d
	return p[0]

func _along(c: Dictionary, fs: int, where: float, reach: float) -> int:      # 0 : pas de place, 1 : écrit, 2 : ambigu
	var w := _width(c.n, fs); var l: float = w * _m; var p: PackedVector2Array = c.p; var total: float = (p.size() - 1) * 6.0; var id: int = hash(c.n)
	if total < l + 8.0 * _m: return 0
	var soft: float = fs * 0.9 * _m; var lw := line_width(_m) * (0.2 if c.kind == "cable" else 0.5) + 6.0; var n := maxi(3, int(w / 16.0)); var best := []; var bs := 1e9
	for j in [0, 1, -1, 2, -2, 3, -3, 4, -4]:
		var s0: float = clampf(where * total + j * reach * total / 4.5, l / 2.0 + 4.0 * _m, total - l / 2.0 - 4.0 * _m)
		if j != 0 and absf(j) > 1 and reach * total / 4.5 < 6.0: break
		var pts := PackedVector2Array(); var turn := 0.0; var sharp := 0.0; var last := Vector2.ZERO
		for i in n + 1:
			var s := s0 - l / 2.0 + l * i / n; pts.append((_pt(p, s - soft) + _pt(p, s) + _pt(p, s + soft)) / 3.0)
		for i in n:
			var d := (pts[i + 1] - pts[i]).normalized()
			if i > 0: var a := absf(last.angle_to(d)); turn += a; sharp = maxf(sharp, a)
			last = d
		if sharp > 0.42 or turn > 1.5: continue
		var dir := (pts[n] - pts[0]).normalized(); var flip := dir.x < 0.0
		for side in [1.0, -1.0]:
			var sc: float = turn * 0.6 + absf(j) * 0.12 + (0.0 if side > 0.0 else 0.08)
			if sc >= bs: continue
			var ok := true; var arc := _aside(pts, float(side) * (-1.0 if flip else 1.0) * (lw + 1.0 + fs * 0.4) * _m); var al := _length(arc)
			if al < l * 0.9: continue                                           # au creux d'un virage : les lettres se monteraient dessus
			for i in n + 1:
				var t := (pts[mini(i + 1, n)] - pts[maxi(i - 1, 0)]).normalized() * (-1.0 if flip else 1.0); var up: Vector2 = Vector2(t.y, -t.x) * float(side)
				for r in [lw + 1.0, lw + 1.0 + fs * 0.42, lw + 1.0 + fs * 0.85]:
					var q: Vector2 = pts[i] + up * r * _m
					if _occ.has(_key(q)): ok = false; break
				for r in [lw + 1.0 + fs * 0.42, lw + 7.0 + fs * 1.3]:
					if _near.get(Vector2i(((pts[i] + up * r * _m) / 12.0).floor()), id) != id: sc += 0.22      # une autre piste passe sous ces lettres, ou juste derrière : à éviter si on peut
				if not ok: break
			if not ok or sc >= bs: continue
			var mid := pts[n / 2]; var t := (pts[n / 2 + 1] - pts[n / 2 - 1]).normalized() * (-1.0 if flip else 1.0); var rr := (lw + 1.0 + fs * 0.42) * _m; var c0 := mid + Vector2(t.y, -t.x) * float(side) * rr; var other := false
			var e := ceili(rr / 12.0)
			for x in range(-e, e + 1):                                         # une autre piste plus près des lettres que la sienne ?
				for y in range(-e, e + 1):
					if Vector2(x, y).length() * 12.0 < rr * 0.9 and _near.get(Vector2i((c0 / 12.0).floor()) + Vector2i(x, y), id) != id: other = true
			if other: sc += 0.8
			if sc < bs: bs = sc; best = [s0, side, flip, pts, other]
		if bs < 0.25: break
	if best.is_empty(): return 0
	if best[4] and _m > 1.8: return 2
	var side: float = best[1]; var flip: bool = best[2]; var glyphs := []; var x := 0.0; var off := lw if side > 0.0 else -(lw + fs * 0.70); var box := Rect2(best[3][0], Vector2.ZERO)
	for i in n + 1:
		var t: Vector2 = (best[3][mini(i + 1, n)] - best[3][maxi(i - 1, 0)]).normalized() * (-1.0 if flip else 1.0); var up: Vector2 = Vector2(t.y, -t.x) * float(side)
		for r in [lw - 2.0, lw + 1.0 + fs * 0.42, lw + 2.0 + fs * 0.85]:
			for u in ([0.0] if i > 0 and i < n else [0.0, (6.0 if (i == 0) == flip else -6.0)]): _occ[_key(best[3][i] + (up * r + t * u) * _m)] = true
			if i < n: _occ[_key(best[3][i].lerp(best[3][i + 1], 0.5) + up * r * _m)] = true
	var mid_off := (lw + 1.0 + fs * 0.4) * side; var arc := _aside(best[3], mid_off * (-1.0 if flip else 1.0) * _m); var al := _length(arc); var fit := minf(_m, al / w)
	for k in c.n.length():
		var x1 := _width(c.n.substr(0, k + 1), fs); var s: float = al / 2.0 + ((x + x1) / 2.0 - w / 2.0) * fit * (-1.0 if flip else 1.0)
		var d := (_at(arc, s + soft) - _at(arc, s - soft)).normalized() * (-1.0 if flip else 1.0); var q := _at(arc, s) - Vector2(d.y, -d.x) * mid_off * _m
		glyphs.append([c.n[k], q, d.angle(), Vector2(-(x1 - x) / 2.0, -off)]); box = box.expand(q); x = x1
	_out.append({"t": glyphs, "fs": fs, "col": c.col, "kind": c.kind, "n": c.n, "at": best[3][n / 2], "side": side, "box": box.grow((fs + 12.0) * _m)}); return 1

func _cable(c: Dictionary) -> void:
	var p := PackedVector2Array(); var cv := Curve2D.new(); for q in c.p: cv.add_point(q)
	for i in int(cv.get_baked_length() / 6.0) + 1: p.append(cv.sample_baked(i * 6.0))
	if p.size() > 2: _along({"n": Langue.dit(c.full), "col": COL.remontee, "p": p, "kind": "cable"}, 18, 0.5, 0.5)

# ---------------------------------------------------------------- dessin
## taille des pictogrammes : plus petits de loin, pour laisser la place aux noms
static func icon(mpp: float) -> float: return clampf(remap(mpp, 1.8, 4.2, 1.0, 0.6), 0.6, 1.0)
static func line_width(mpp: float) -> float: return clampf(7.0 * pow(mpp, -0.45), 2.6, 9.0)

## pistes et remontées visibles dans « view » (monde), sur n'importe quelle surface de dessin
## les morceaux d'un tracé qui passent dans la vue
static func _bouts(p: PackedVector2Array, view: Rect2) -> Array:
	var out := []; var l := PackedVector2Array(); var v := view.grow(60.0)
	for i in p.size():
		if v.has_point(p[i]) or (i > 0 and v.has_point(p[i - 1])) or (i + 1 < p.size() and v.has_point(p[i + 1])): l.append(p[i]); continue
		if l.size() > 1: out.append(l)
		l = PackedVector2Array()
	if l.size() > 1: out.append(l)
	return out

func draw_lines(ci: CanvasItem, xf: Transform2D, view: Rect2, mpp: float, bouts := false) -> void:
	var w := line_width(mpp); var shown := []
	for c in cables:
		if not view.intersects(Rect2(c.p[0], Vector2.ZERO).expand(c.p[-1]).grow(40.0)): continue
		var q: PackedVector2Array = xf * (c.p as PackedVector2Array); ci.draw_polyline(q, Color(1, 1, 1, 0.75), w * 0.4 + 2.6, true); ci.draw_polyline(q, COL.remontee, maxf(1.4, w * 0.4), true)
	for p in paths: if not p.has("own") and view.intersects(p.box): for q: PackedVector2Array in (_bouts(p.p, view) if bouts else [p.p if mpp < 4.0 else p.raw]): shown.append([p, xf * q])
	for s in shown: ci.draw_polyline(s[1], Color(1, 1, 1, 0.95), w + (3.6 if mpp < 4.0 else 2.4), true)
	for s in shown: ci.draw_polyline(s[1], s[0].col, w if s[0].n != "" else w * 0.72, true)      # liaison sans nom : plus fine

func draw_arrows(ci: CanvasItem, xf: Transform2D, view: Rect2, mpp: float) -> void:
	var w := line_width(mpp) * 0.42
	for a in at_level(zoom_level(mpp)).arrows:
		if not view.has_point(a[0]): continue
		var p: Vector2 = xf * (a[0] as Vector2); var d: Vector2 = a[1]; var n := Vector2(-d.y, d.x)
		ci.draw_polyline(PackedVector2Array([p - d * w + n * w, p + d * w * 0.7, p - d * w - n * w]), Color(1, 1, 1, 0.95), 1.8, true)

func draw_labels(ci: CanvasItem, xf: Transform2D, view: Rect2, mpp: float, kinds := []) -> void:
	var lv := at_level(zoom_level(mpp)); var k: float = lv.m / mpp; var shown := []
	for l in lv.labels: if view.intersects(l.box) and (kinds.is_empty() or l.kind in kinds): shown.append(l)
	for turn in 2:                                                             # tous les liserés, puis toutes les lettres
		for l in shown:
			var fs := roundi(l.fs * k); var sector: bool = l.kind == "secteur"; var col: Color = (Color(0.05, 0.09, 0.15, 0.95) if sector else Color(1, 1, 1, 0.95)) if turn == 0 else l.col
			for g in l.t:
				ci.draw_set_transform(xf * (g[1] as Vector2), g[2], Vector2.ONE)
				if g[0].length() == 1:                                             # lettre seule : pas de mise en page à refaire
					if turn == 0: ci.draw_char_outline(font, g[3] * k, g[0], fs, 7, col)
					else: ci.draw_char(font, g[3] * k, g[0], fs, col)
				elif turn == 0: ci.draw_string_outline(font, g[3] * k, g[0], HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 11 if sector else 7, col)
				else: ci.draw_string(font, g[3] * k, g[0], HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)
	ci.draw_set_transform(Vector2.ZERO)

## la piste nommée la plus proche, à moins de r mètres (couloirs et itinéraires compris)
func pick(w: Vector2, r: float) -> Dictionary:
	var out := {}
	for p in paths:
		if p.n == "" or not (p.box as Rect2).grow(r).has_point(w): continue
		for k in p.p.size() - 1:
			var d := Geometry2D.get_closest_point_to_segment(w, p.p[k], p.p[k + 1]).distance_to(w)
			if d < r: r = d; out = p
	return out

func about(p: Dictionary) -> String:
	var kind: String = {"novice": "piste verte", "easy": "piste bleue", "intermediate": "piste rouge", "advanced": "piste noire", "expert": "piste noire", "freeride": "itinéraire", "park": "snowpark", "foret": "couloir en forêt"}.get(p.diff, "piste"); var l: float = _total[p.n + p.diff]
	return "%s   ·   %s, %s" % [p.n, kind, "%d m" % (roundi(l / 10.0) * 10) if l < 1000.0 else ("%.1f km" % (l / 1000.0)).replace(".", ",")]
