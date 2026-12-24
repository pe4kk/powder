extends SceneTree
# place_gens.gd : ce que font les gens du domaine -> data/gens.json. Usage : DUREE=900 tests/banc.sh tools/place_gens.gd   (à relancer si le relief, les pistes, les remontées ou data/village.json changent)
#   pistes : pour chaque piste de Crowd (même ordre), où elle mène : une autre piste, une file d'attente, un endroit où l'on déchausse, ou un coin où l'on souffle ; avec le chemin pour y aller
#   files : places d'attente derrière chaque quai de télésiège, de la première à la dernière ; boucles : chemins fermés des passants ; groupes, assis, fixations, attente : [x, z, cap, …]
const BANC := 0.72                 # du milieu de la table au milieu du banc
var m; var hf: HeightField; var st: Station; var so: Solids; var rng := RandomNumberGenerator.new()
var axes := {}                     # case de 16 m -> tronçons de pistes
var bas := {}                      # case de 4 m -> tronçons où les sièges passent trop bas
var pris: Array = []               # [Vector2, rayon]
var vu := {}                       # case de 1 m -> libre
func ck(p: Vector2, c: float) -> Vector2i: return Vector2i(floori(p.x / c), floori(p.y / c))
func _range(d: Dictionary, a: Vector2, b: Vector2, c: float, r: float) -> void:
	for i in range(floori((minf(a.x, b.x) - r) / c), floori((maxf(a.x, b.x) + r) / c) + 1):
		for j in range(floori((minf(a.y, b.y) - r) / c), floori((maxf(a.y, b.y) + r) / c) + 1): var k := Vector2i(i, j); _mets(d, k, [a, b])
func _mets(d: Dictionary, k: Vector2i, v: Array) -> void:
	if not d.has(k): d[k] = []
	d[k].append(v)
func _loin(d: Dictionary, p: Vector2, c: float) -> float:
	var o := INF
	for s in d.get(ck(p, c), []): o = minf(o, Geometry2D.get_closest_point_to_segment(p, s[0], s[1]).distance_to(p))
	return o
func h(p: Vector2) -> float: return hf.height(p.x, p.y)
func pente(p: Vector2) -> float: var n := hf.normal(p.x, p.y, 1.5); return Vector2(n.x, n.z).length() / n.y
func bati(p: Vector2, r: float) -> int:
	var n := 0
	for b in _bats: if b.distance_to(p) < r: n += 1
	return n
var _bats: Array[Vector2] = []
## un corps de rayon r tient ici : ni mur, ni sapin, ni rocher, ni objet, ni siège qui passe
func libre(p: Vector2, r: float) -> bool:
	if not hf.inside(p.x, p.y, 40.0) or st._in_park(p) or pente(p) > 0.36: return false
	var y := h(p)
	if not st.hit(p, r + 0.3, y + 0.5).is_empty() or not so.wall(p, r, y + 0.2, y + 1.7).is_empty() or so.cliff(p.x, p.y) > y + 0.1 or so.rocks.probe(Vector3(p.x, y + 0.7, p.y), r + 0.2) != Vector3.ZERO: return false
	if so.ground(p.x, p.y, y + 2.4)[0] > y + 0.15: return false
	for id in m.forest.around(p, r + 2.0): if Vector2(m.forest.xs[id], m.forest.zs[id]).distance_to(p) < m.forest.rs[id] + r + 0.25: return false
	for e in st.props.grid.get(ck(p, 4.0), []): if Vector2(e.o.x, e.o.z).distance_to(p) < e.w + r + 0.3: return false
	return _loin(bas, p, 4.0) > 1.7 + r
func case_libre(k: Vector2i) -> bool:
	if not vu.has(k): vu[k] = libre(Vector2(k.x + 0.5, k.y + 0.5), 0.62)
	return vu[k]
func pas_pris(p: Vector2, r: float) -> bool: return not pris.any(func(q): return (q[0] as Vector2).distance_to(p) < r + q[1])

## chemin de a vers b sur une grille de 1 m (axe : distance gardée aux pistes ; monte : on peut remonter)
func chemin(a: Vector2, b: Vector2, marge: float, axe: float, monte: float) -> PackedVector2Array:
	var lo := Vector2(minf(a.x, b.x), minf(a.y, b.y)) - Vector2.ONE * marge; var hi := Vector2(maxf(a.x, b.x), maxf(a.y, b.y)) + Vector2.ONE * marge; var g := AStarGrid2D.new(); g.region = Rect2i(Vector2i(lo.floor()), Vector2i((hi - lo).ceil())); g.offset = Vector2(0.5, 0.5)
	g.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES; g.update()
	var A := Vector2i(a.floor()); var B := Vector2i(b.floor())
	for i in range(g.region.position.x, g.region.end.x):
		for j in range(g.region.position.y, g.region.end.y):
			var k := Vector2i(i, j); var c := Vector2(i + 0.5, j + 0.5)
			if k == A or k == B: continue
			if not case_libre(k) or axe > 0.0 and _loin(axes, c, 16.0) < axe or axe > 0.0 and not pas_pris(c, 0.5): g.set_point_solid(k)
			elif monte > 0.0: g.set_point_weight_scale(k, 1.0 + monte * maxf(0.0, h(c) - h(a) + 0.02 * c.distance_to(a)))      # au-dessus de la ligne qui descend doucement : cher
	if g.is_point_solid(A) or g.is_point_solid(B): return PackedVector2Array()
	return g.get_point_path(A, B)
func _droit(a: Vector2, b: Vector2, r: float) -> bool:
	var n := maxi(1, ceili(a.distance_to(b) / 0.5))
	for i in n + 1: if not case_libre(ck(a.lerp(b, float(i) / n), 1.0)): return false
	return true
func longueur(p: PackedVector2Array) -> float:
	var o := 0.0
	for i in p.size() - 1: o += p[i].distance_to(p[i + 1])
	return o
## tendu, arrondi, un point par mètre
func lisse(p: PackedVector2Array) -> PackedVector2Array:
	var t := PackedVector2Array([p[0]]); var i := 0
	while i < p.size() - 1:
		var j := p.size() - 1; while j > i + 1 and not _droit(p[i], p[j], 0.5): j -= 1
		t.append(p[j]); i = j
	for k in 3:
		var o := PackedVector2Array([t[0]])
		for q in t.size() - 1:
			var a := t[q]; var b := t[q + 1]; var e := minf(0.25, 2.2 / maxf(0.1, a.distance_to(b)))
			o.append(a.lerp(b, e)); o.append(a.lerp(b, 1.0 - e))
		o.append(t[-1]); t = o
	return egal(t, 1.0)
func egal(t: PackedVector2Array, pas: float) -> PackedVector2Array:
	var L := longueur(t); var n := maxi(1, roundi(L / pas)); var o := PackedVector2Array(); var i := 0; var c := 0.0
	for k in n + 1:
		var s := L * k / n
		while i < t.size() - 2 and c + t[i].distance_to(t[i + 1]) < s: c += t[i].distance_to(t[i + 1]); i += 1
		o.append(t[i].lerp(t[i + 1], clampf((s - c) / maxf(0.001, t[i].distance_to(t[i + 1])), 0.0, 1.0)))
	return o
## aller et retour côte à côte, demi-tour à pied aux deux bouts
func boucle(p: PackedVector2Array) -> PackedVector2Array:
	const E := 0.55; var o := PackedVector2Array(); var n := p.size()
	for cote in 2:
		for q in n:
			var i := q if cote == 0 else n - 1 - q; var d := (p[mini(i + 1, n - 1)] - p[maxi(i - 1, 0)]).normalized() * (1.0 if cote == 0 else -1.0); o.append(p[i] + Vector2(-d.y, d.x) * E)
		var f := o[-1]; var d := (p[n - 1] - p[n - 2]).normalized() if cote == 0 else (p[0] - p[1]).normalized(); var c := p[n - 1] if cote == 0 else p[0]
		for a in [45, 90, 135]: o.append(c + (f - c).rotated(-deg_to_rad(a)))
	return o
func ar(p: PackedVector2Array) -> Array:
	var o := []
	for q in p: o.append(snappedf(q.x, 0.01)); o.append(snappedf(q.y, 0.01))
	return o
func pt(p: Vector2, yaw: float, plus := []) -> Array: return [snappedf(p.x, 0.01), snappedf(p.y, 0.01), snappedf(wrapf(yaw, -PI, PI), 0.001)] + plus

func _initialize() -> void:
	m = load("res://main.tscn").instantiate(); root.add_child(m); await process_frame; m.set_process(false); m.menu.close(); hf = m.core; st = m.station; so = m.solids; rng.seed = 11; var t0 := Time.get_ticks_msec()
	for q in st._polys.values(): for b in q: if not _bats.has(b.c): _bats.append(b.c)
	for p in m.features["pistes"]:
		if p.get("area", false): continue
		for i in p["pts"].size() - 1: var a := Vector2(p["pts"][i][0], p["pts"][i][1]); var b := Vector2(p["pts"][i + 1][0], p["pts"][i + 1][1]); if hf.inside(a.x, a.y, 20.0) and hf.inside(b.x, b.y, 20.0): _range(axes, a, b, 16.0, 16.0)
	for l in st.lines:
		for i in l.path.size() - 1: var a: Vector3 = l.path[i]; var b: Vector3 = l.path[i + 1]; if hf.inside(a.x, a.z, 20.0) and minf(a.y - h(Vector2(a.x, a.z)), b.y - h(Vector2(b.x, b.z))) < 6.5: _range(bas, Vector2(a.x, a.z), Vector2(b.x, b.z), 4.0, 4.0)
	var out := {"pistes": [], "files": [], "boucles": [], "groupes": [], "assis": [], "fixations": [], "attente": []}
	# ---- files d'attente : sur la rampe de neige du quai, du côté extérieur, puis derrière
	for li in st.lines.size():
		var l: Dictionary = st.lines[li]; if l.mms.size() != 5: continue
		var k: Vector3 = l.knots[0]; var f := Vector2(l.knots[1].x - k.x, l.knots[1].z - k.z).normalized(); var w := Vector2(f.y, -f.x); var o := Vector2(k.x, k.z) - w * 2.9; if st.quai_pres(o) > 12.0: continue
		var pl := []
		for n in 6:
			var p := o + f * (-2.4 - 1.85 * n) - w * (0.85 + (0.15 * sin(n * 2.4) if n > 1 else 0.0)); var y := h(p); var g := maxf(y, so.ground(p.x, p.y, y + 3.8)[0])
			if not st.hit(p, 0.7, y + 0.5).is_empty() or not so.wall(p, 0.3, g + 0.3, g + 1.7).is_empty(): break
			if g < y + 0.05 and not libre(p, 0.4): break
			pl.append(pt(p, atan2(f.x, f.y)))
		if pl.size() >= 3:
			out.files.append({"l": li, "place": pl, "o": [snappedf(o.x, 0.01), snappedf(o.y, 0.01)], "f": [f.x, f.y]})
			for q in pl: pris.append([Vector2(q[0], q[1]), 0.9])
		else: print("   pas de file : ligne ", li, " ", o, " places ", pl.size())
	for l in st.lines: if l.has("knots"): for e in [l.knots[0]]: pris.append([Vector2(e.x, e.z), 4.0])
	# ---- terrasses
	var v: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/village.json"))
	var pieds := []                                        # [bas ou haut d'une remontée, nombre de maisons autour, bas ?]
	for l in m.lifts: for e in [l.bottom, l.top]: if hf.inside(e.x, e.y, 60.0): pieds.append([e, bati(e, 130.0), e == l.bottom])
	var tables: Array = v["tables"].filter(func(q): return hf.inside(q[0], q[1], 40.0)); tables.sort_custom(func(a, b): return pieds.reduce(func(d, e): return minf(d, (e[0] as Vector2).distance_to(Vector2(a[0], a[1]))), INF) < pieds.reduce(func(d, e): return minf(d, (e[0] as Vector2).distance_to(Vector2(b[0], b[1]))), INF))
	var nt := 0
	for q in tables:
		var c := Vector2(q[0], q[1]); var autour: int = out.assis.filter(func(a): return Vector2(a[0], a[1]).distance_to(c) < 60.0).size(); if autour >= 9 or out.assis.size() > 110 or rng.randf() < 0.35: continue
		var ax := Vector2(cos(q[2]), -sin(q[2])); var az := Vector2(sin(q[2]), cos(q[2])); nt += 1      # Basis(UP, cap) : X et Z de la table
		var n: int = [1, 2, 2, 3][rng.randi() % 4]; var sieges := [[-0.42, 1.0], [0.42, -1.0], [0.42, 1.0], [-0.42, -1.0]]; if rng.randf() < 0.5: sieges = [[0.42, -1.0], [-0.42, 1.0], [-0.42, -1.0], [0.42, 1.0]]
		for i in n: var e: Array = sieges[i]; var p: Vector2 = c + ax * e[0] + az * e[1] * BANC; var d: Vector2 = -az * e[1]; out.assis.append(pt(p, atan2(d.x, d.y), [snappedf(h(c) - 0.06, 0.01), (i + nt) % 2]))
	for q in v["tables"]: pris.append([Vector2(q[0], q[1]), 1.6])
	for q in v["rateliers"]: pris.append([Vector2(q[0], q[1]), 1.5])
	# ---- groupes, passants, gens qui règlent leurs fixations
	pieds.sort_custom(func(a, b): return a[1] > b[1])
	var foule := func(p: Vector2, r: float) -> int: return out.groupes.reduce(func(n, g): return n + (g.size() if Vector2(g[0][0], g[0][1]).distance_to(p) < r else 0), 0) + out.boucles.reduce(func(n, b): return n + (b.n if Vector2(b.pts[0], b.pts[1]).distance_to(p) < r else 0), 0)
	var place := func(c: Vector2, r0: float, r1: float, r: float) -> Vector2:
		for i in 260:
			var p := c + Vector2.from_angle(rng.randf() * TAU) * sqrt(rng.randf_range(r0 * r0, r1 * r1))
			if pente(p) < 0.16 and _loin(axes, p, 16.0) > 8.0 and pas_pris(p, r) and range(8).all(func(a): return libre(p + Vector2.from_angle(a * PI / 4.0) * (r - 0.5), 0.45)): return p
		return Vector2.INF
	for e in pieds:
		var c: Vector2 = e[0]; var ville: bool = e[1] >= 5
		for n in (2 if ville else 1):                       # petits cercles de deux à quatre
			if foule.call(c, 45.0) >= (9 if ville else 3) or not e[2] and not ville and rng.randf() < 0.5: break
			var g := place.call(c, 8.0, 36.0 if ville else 30.0, 1.5) as Vector2; if g == Vector2.INF: break
			var k: int = [2, 3, 3, 4][rng.randi() % 4] if ville else 2 + rng.randi() % 2; var a0 := rng.randf() * TAU; var l := []; var r: float = [0.0, 0.0, 0.58, 0.72, 0.84][k]
			for i in k: var a := a0 + i * TAU / k + rng.randf_range(-0.18, 0.18); var p := g + Vector2.from_angle(a) * r * rng.randf_range(0.95, 1.12); var d := g - p; l.append(pt(p, atan2(d.x, d.y) + rng.randf_range(-0.15, 0.15)))
			out.groupes.append(l); pris.append([g, 1.3])
	for q in v["rateliers"]:                               # à côté d'un râtelier sur deux ou trois
		var c := Vector2(q[0], q[1]); if not hf.inside(c.x, c.y, 60.0) or rng.randf() < 0.55 or out.fixations.any(func(a): return Vector2(a[0], a[1]).distance_to(c) < 35.0): continue
		var p := place.call(c, 2.2, 6.0, 1.1) as Vector2; if p != Vector2.INF: var n := hf.normal(p.x, p.y, 2.0); out.fixations.append(pt(p, atan2(n.x, n.z) + PI / 2.0 + rng.randf_range(-0.3, 0.3))); pris.append([p, 1.2])
	for l in m.lifts:                                      # en haut, un ou deux amis qui attendent, skis aux pieds
		if not hf.inside(l.top.x, l.top.y, 60.0) or rng.randf() < 0.35: continue
		var g := place.call(l.top, 9.0, 32.0, 1.8) as Vector2; if g == Vector2.INF: continue
		var n := hf.normal(g.x, g.y, 4.0); var a := atan2(n.x, n.z) + PI * 0.5 * (1.0 if rng.randf() < 0.5 else -1.0)      # skis en travers de la pente
		for i in 1 + rng.randi() % 2: var p: Vector2 = g + Vector2(sin(a + PI / 2.0), cos(a + PI / 2.0)) * 1.1 * i; out.attente.append(pt(p, a + rng.randf_range(-0.12, 0.12)))
		pris.append([g, 2.0])
	for e in pieds:
		var c: Vector2 = e[0]; var ville: bool = e[1] >= 5; var voulu: int = (3 if e[1] >= 12 else 2) if ville else (1 if e[2] and e[1] >= 1 else 0); var fait := 0
		for essai in 26:
			if fait >= voulu or out.boucles.filter(func(b): return Vector2(b.pts[0], b.pts[1]).distance_to(c) < 70.0).size() >= voulu + 1: break
			var a := place.call(c, 5.0, 45.0, 0.9) as Vector2; var b := place.call(c, 5.0, 75.0, 0.9) as Vector2
			if a == Vector2.INF or b == Vector2.INF or a.distance_to(b) < 22.0 or a.distance_to(b) > 80.0: continue
			var p := chemin(a, b, 22.0, 6.5, 0.0); if p.size() < 12 or longueur(p) > a.distance_to(b) * 1.7: continue
			p = lisse(p); var bo := boucle(p)
			if Array(p).any(func(q): return pente(q) > 0.24) or Array(bo).any(func(q): return not libre(q, 0.34) or not pas_pris(q, 0.4)): continue
			fait += 1; out.boucles.append({"pts": ar(bo), "n": 2 if longueur(p) > 26.0 and rng.randf() < 0.75 else 1, "porte": int(rng.randf() < 0.45)})
			for i in range(0, p.size(), 2): pris.append([p[i], 1.0])
	print("GENS files %d, boucles %d (%d passants), groupes %d (%d), assis %d, fixations %d, attente %d ; %d s" % [out.files.size(), out.boucles.size(), out.boucles.reduce(func(n, b): return n + b.n, 0), out.groupes.size(), out.groupes.reduce(func(n, g): return n + g.size(), 0), out.assis.size(), out.fixations.size(), out.attente.size(), (Time.get_ticks_msec() - t0) / 1000])
	# ---- où mène chaque piste
	var P: Array = m.crowd.paths.filter(func(q): return not q.get("bout")); var compte := {}
	for i in P.size():
		var p: Crowd.Path = P[i]; var e := p.pts[-1]; var ici := h(e); var r := {"nom": p.name, "bout": [snappedf(e.x, 0.1), snappedf(e.y, 0.1)]}; var best := INF
		for j in P.size():
			if j == i or not P[j].box.grow(45.0).has_point(e): continue
			for q in P[j].pts.size() - 1:
				var c := Geometry2D.get_closest_point_to_segment(e, P[j].pts[q], P[j].pts[q + 1]); var d := c.distance_to(e); if d > 80.0: continue
				var s: float = P[j].cum[q] + c.distance_to(P[j].pts[q]); var s2 := minf(s + d * 0.8 + 4.0, P[j].len - 12.0)
				if P[j].len - s < 45.0 + d or s2 <= s: continue
				var c2: Vector2 = m.crowd._pt(P[j], s2); if h(c2) > ici + 0.6 + d * 0.01 or d >= best: continue
				if d > 5.0 and longueur(PackedVector2Array([e, c2])) > 3.0 and not _glisse(e, c2): continue
				best = d; r.vers = [j, snappedf(s2, 0.1)]; r.pts = ar(egal(PackedVector2Array([e, c2]), 4.0)) if d > 5.0 else []
		if not r.has("vers"):                              # vrai bout : la file la plus proche, sinon un endroit où déchausser près des maisons, sinon il souffle au bord
			var buts := []
			for fi in out.files.size(): var q: Array = out.files[fi].place[-1]; var d := Vector2(q[0], q[1]).distance_to(e); if d < 260.0: buts.append([d, Vector2(q[0], q[1]) - Vector2(out.files[fi].f[0], out.files[fi].f[1]) * 3.0, "file", fi])
			for bi in out.boucles.size():
				var bp: Array = out.boucles[bi].pts; var bd := INF; var bs := 0
				for q in range(0, bp.size(), 2): var d := Vector2(bp[q], bp[q + 1]).distance_to(e); if d < bd: bd = d; bs = q / 2
				if bd < 220.0: buts.append([bd + 25.0, Vector2(bp[bs * 2], bp[bs * 2 + 1]), "pied", [bi, bs]])
			buts.sort_custom(func(a, b): return a[0] < b[0]); r.but = "repos"; r.pts = []
			for b in buts.slice(0, 5):
				if h(b[1]) > ici + 2.0: continue
				var c := chemin(e, b[1], 40.0, 0.0, 4.0); if c.size() < 2 or longueur(c) > b[0] * 1.8 + 20.0: continue
				c = lisse(c); var haut := 0.0
				for q in c.size() - 1: haut += maxf(0.0, h(c[q + 1]) - h(c[q]))
				if haut > 3.0: continue
				r.but = b[2]; r.id = b[3]; r.pts = ar(egal(c, 3.0)); break
		else: r.but = "piste"
		compte[r.but] = compte.get(r.but, 0) + 1; out.pistes.append(r)
		if r.but == "repos": print("   souffle au bout : ", p.name, " ", e.round(), " remontée à %.0f m" % pieds.reduce(func(d, q): return minf(d, (q[0] as Vector2).distance_to(e)), INF))
	print("GENS bouts de piste : ", compte, " ; %d s" % ((Time.get_ticks_msec() - t0) / 1000))
	var f := FileAccess.open("res://data/gens.json", FileAccess.WRITE); f.store_string(JSON.stringify(out)); f.close(); quit()
func _glisse(a: Vector2, b: Vector2) -> bool:
	var n := ceili(a.distance_to(b))
	for i in n + 1: if not case_libre(ck(a.lerp(b, float(i) / n), 1.0)): return false
	return true
