extends "res://tools/place_gens.gd"
# place_decor.gd : la vie des villages (scripts/decor.gd) -> data/decor.bin. Usage : DUREE=300 tests/banc.sh tools/place_decor.gd   (à relancer après gens.json, si le relief, les pistes, les remontées, les sapins ou les façades changent)
# Rien sur les pistes, sur les chemins des gens, devant un départ, sous un siège, ni sur un toit qu'un tremplin de neige vise. Suite de six nombres : sorte (Decor.NOMS), x, y, z, cap, teinte.
var sortie := PackedFloat32Array(); var compte := {}; var toutes := {}      # toutes : tronçons de câbles, à n'importe quelle hauteur
var balcons := {}                  # case de 8 m -> balcons
func pose(nm: String, p: Vector3, cap: float, teinte := -1) -> void:
	sortie.append_array(PackedFloat32Array([Decor.NOMS.find(nm), p.x, p.y, p.z, wrapf(cap, -PI, PI), teinte if teinte >= 0 else rng.randi() % 64])); compte[nm] = compte.get(nm, 0) + 1
func tire(l: Dictionary) -> String:
	var t: float = rng.randf() * l.values().reduce(func(a, b): return a + b, 0.0)
	for k in l: t -= l[k]; if t <= 0.0: return k
	return l.keys()[0]
## un point du sol, au pied d'un mur ou non : ni piste, ni passage, ni sapin, ni rocher, ni autre maison
func sol(p: Vector2, r: float, axe := 6.5) -> bool:
	if not hf.inside(p.x, p.y, 40.0) or st._in_park(p) or not pas_pris(p, r) or _loin(axes, p, 16.0) < axe or _loin(bas, p, 4.0) < 2.0 + r: return false
	var y := h(p)
	if not st.hit(p, 0.12, y + 0.5).is_empty() or not so.wall(p, 0.25, y + 0.2, y + 1.7).is_empty() or so.cliff(p.x, p.y) > y + 0.1 or so.rocks.probe(Vector3(p.x, y + 0.7, p.y), r + 0.2) != Vector3.ZERO: return false
	for id in m.forest.around(p, r + 2.0): if Vector2(m.forest.xs[id], m.forest.zs[id]).distance_to(p) < m.forest.rs[id] + r * 0.6 + 0.2: return false
	for e in st.props.grid.get(ck(p, 4.0), []): if Vector2(e.o.x, e.o.z).distance_to(p) < e.w + r + 0.3: return false
	return true
## objet plaqué à la façade f, centré en x, large de l, profond de d, haut de t : sa hauteur au sol, ou NAN
func mur(f: Dictionary, x: float, l: float, d: float, t: float, jeu: float, vitres: bool) -> float:
	if x - l * 0.5 < 0.25 or x + l * 0.5 > f.L - 0.25: return NAN
	var O := Vector2(f.o.x, f.o.z); var X := Vector2(f.x.x, f.x.z); var Z := Vector2(f.z.x, f.z.z); var lo := INF; var hi := -INF
	for u: float in [-0.5, 0.0, 0.5]:
		for w: float in [Reliefs.PIED + 0.15, Reliefs.PIED + d]: var p := O + X * (x + u * l) + Z * w; var y := h(p); lo = minf(lo, y); hi = maxf(hi, y); if not sol(p, 0.35): return NAN
	if hi - lo > jeu: return NAN
	var devant := O + X * x + Z * (Reliefs.PIED + d + 0.9); if not st.hit(devant, 0.3, lo + 0.5).is_empty(): return NAN      # il faut pouvoir passer devant
	var r: float = lo - f.o.y; if minf(Reliefs.toit(f, x - l * 0.5), Reliefs.toit(f, x + l * 0.5)) < r + t + 0.35: return NAN
	for e in f.get("pris", []): if absf(e[0] - x) < (e[1] + l) * 0.5 + 0.15: return NAN
	if vitres:
		for fl in range(maxi(0, floori(r / 2.9)), maxi(0, floori((r + t) / 2.9)) + 1):
			for i in f.n: var b := Reliefs.baie(f, i, fl); if not b.is_empty() and absf(f.deb + (i + 0.5) * f.larg - x) < f.hx + l * 0.5 - 0.1 and fl * 2.9 + b[0] < r + t - 0.05 and fl * 2.9 + b[1] > r: return NAN
	var c := O + X * x
	for b in balcons.get(ck(c, 8.0), []):
		var q := Vector2(b.o.x, b.o.z); if absf((c - q).dot(Z)) > 0.6: continue
		var u: float = (c - q).dot(X); if u > -l * 0.5 and u < b.L + l * 0.5 and b.o.y - 0.7 < lo + t and b.o.y + 1.0 > lo: return NAN
	return lo
func plaque(nm: String, f: Dictionary, x: float, l: float, y: float, d := 0.6) -> void:
	if not f.has("pris"): f.pris = []
	f.pris.append([x, l]); var p: Vector3 = f.o + f.x * x + f.z * Reliefs.PIED; pose(nm, Vector3(p.x, y - 0.03, p.z), atan2(f.z.x, f.z.z)); prend(Vector2(p.x + f.z.x * d * 0.5, p.z + f.z.z * d * 0.5), d * 0.7)

func _initialize() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path("res://data/decor.bin"))      # sinon les volumes de la fois précédente gêneraient
	m = load("res://main.tscn").instantiate(); root.add_child(m); await process_frame; m.set_process(false); m.menu.close(); hf = m.core; st = m.station; so = m.solids; rng.seed = 21; var t0 := Time.get_ticks_msec(); var maisons := []
	for q in st._polys.values(): for b in q: if not _bats.has(b.c): _bats.append(b.c); maisons.append(b)
	for p in m.features["pistes"]:
		if p.get("area", false): continue
		for i in p["pts"].size() - 1: var a := Vector2(p["pts"][i][0], p["pts"][i][1]); var b := Vector2(p["pts"][i + 1][0], p["pts"][i + 1][1]); if hf.inside(a.x, a.y, 20.0) and hf.inside(b.x, b.y, 20.0): _range(axes, a, b, 16.0, 16.0)
	for l in st.lines:
		for i in l.path.size() - 1:
			var a: Vector3 = l.path[i]; var b: Vector3 = l.path[i + 1]; if not hf.inside(a.x, a.z, 20.0): continue
			_range(toutes, Vector2(a.x, a.z), Vector2(b.x, b.z), 4.0, 5.0); if minf(a.y - h(Vector2(a.x, a.z)), b.y - h(Vector2(b.x, b.z))) < 6.5: _range(bas, Vector2(a.x, a.z), Vector2(b.x, b.z), 4.0, 4.0)
		if l.has("knots"): for e in [l.knots[0], l.knots[-1]]: pris.append([Vector2(e.x, e.z), 7.0])
	# ---- ce qui est déjà pris : mobilier, gens, tremplins vers les toits, itinéraires et sauts
	var v: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/village.json")); var g: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/gens.json")); var centres := []
	for e in [["lampes", 0.6], ["rateliers", 1.8], ["tables", 1.9], ["bonshommes", 0.8]]: for q in v[e[0]]: pris.append([Vector2(q[0], q[1]), e[1]])
	for e in [["assis", 0.8], ["fixations", 1.2], ["attente", 1.2]]: for q in g[e[0]]: pris.append([Vector2(q[0], q[1]), e[1]])
	for q in g.groupes: for e in q: pris.append([Vector2(e[0], e[1]), 0.8])
	for q in g.files: for e in q.place: pris.append([Vector2(e[0], e[1]), 1.2])
	for q in g.boucles: centres.append(Vector2(q.pts[0], q.pts[1])); for i in range(0, q.pts.size(), 2): pris.append([Vector2(q.pts[i], q.pts[i + 1]), 0.75])
	for q in g.pistes: for i in range(0, q.pts.size() - 1, 2): pris.append([Vector2(q.pts[i], q.pts[i + 1]), 1.6])
	for q in v.tables: centres.append(Vector2(q[0], q[1]))
	var vises := []
	for q in JSON.parse_string(FileAccess.get_file_as_string("res://data/rampes.json")):
		var a := Vector2(q.x, q.z); var d := Vector2(sin(q.cap), cos(q.cap)); for i in range(-24, 28, 2): pris.append([a + d * i, 3.2])
		for i in range(0, 34, 4): vises.append(a + d * i)
	for q in pris: prend(q[0], q[1])
	var vivant := func(p: Vector2, r: float) -> int: return centres.reduce(func(s, c): return s + int((c as Vector2).distance_to(p) < r), 0)
	# ---- façades et balcons
	var fac := {}; var bal := []
	for k in st.reliefs._cases:
		for e: Array in st.reliefs._cases[k]:
			if e[0] == "mur": fac[e[2].fac] = e[2]
			elif e[0] == "balcon": bal.append(e[2]); for i in range(floori(minf(e[2].o.x, e[2].o.x + e[2].x.x * e[2].L) / 8.0) - 1, floori(maxf(e[2].o.x, e[2].o.x + e[2].x.x * e[2].L) / 8.0) + 2): for j in range(floori(minf(e[2].o.z, e[2].o.z + e[2].x.z * e[2].L) / 8.0) - 1, floori(maxf(e[2].o.z, e[2].o.z + e[2].x.z * e[2].L) / 8.0) + 2): _mets(balcons, Vector2i(i, j), [e[2]])
	for k in balcons: balcons[k] = balcons[k].map(func(e): return e[0])
	var par := {}; for id in fac: var f: Dictionary = fac[id]; if not par.has(f.h.c): par[f.h.c] = []
	for id in fac: par[fac[id].h.c].append(fac[id])
	var nb := 0
	for hs in maisons:
		if not par.has(hs.c): continue
		var l: Array = par[hs.c].filter(func(f): return f.L > 3.2); l.sort_custom(func(a, b): return a.fac < b.fac); var aire: float = absf(Station._area(hs.poly)); var vie: int = vivant.call(hs.c, 75.0); if l.is_empty(): continue
		# vitrines d'abord, là où il y a du monde ; puis les entrées ; puis ce qui traîne contre les murs
		if vie > 0 and aire > 150.0 and nb < 60:
			for f in l:
				if f.L < 6.0 or vivant.call(Vector2(f.o.x, f.o.z), 60.0) == 0: continue
				var x := 2.9; var ici := 0
				while x < f.L - 2.7 and ici < 2:
					var y := mur(f, x, 4.9, 1.25, 3.2, 0.45, false)
					if is_nan(y): x += 0.9; continue
					plaque("Boutique%d" % (rng.randi() % 3), f, x, 4.9, y, 1.5); nb += 1; ici += 1; x += 5.1
		var petit: bool = aire < 320.0; var voulu := 1 if petit else clampi(int(aire / 550.0), 1, 4); var nm := "Perron" if petit else "Hall"; var larg := 2.5 if petit else 3.75
		for essai in 60:
			if voulu <= 0: break
			var f: Dictionary = l[rng.randi() % l.size()]; if f.L < larg + 0.6: continue
			var x := rng.randf_range(larg * 0.5 + 0.3, f.L - larg * 0.5 - 0.3); if f.n > 0 and essai < 40: x = f.deb + (floorf((x - f.deb) / f.larg) + 0.5) * f.larg      # d'aplomb avec une travée
			var y := mur(f, x, larg, 1.5 if petit else 1.2, 3.45 if petit else 3.0, 0.42, false); if is_nan(y): continue
			voulu -= 1; plaque(nm, f, x, larg, y, 1.6)
			for s in [-1.0, 1.0]: if rng.randf() < 0.28: var xb: float = x + s * (larg * 0.5 + 0.65); var yb := mur(f, xb, 0.95, 0.5, 1.0, 0.25, false); if not is_nan(yb): plaque("Bac", f, xb, 0.95, yb)
		for f in l:
			if rng.randf() < (0.2 if petit else 0.45): continue      # bien des murs n'ont rien : un village, pas un catalogue
			var x := rng.randf_range(1.0, 9.0)
			while x < f.L:
				var s := tire({"Buches": 3.0, "SkisMur": 2.0, "Banc": 2.2, "Luges": 1.6, "Velo": 0.5, "Bac": 0.8} if petit else {"SkisMur": 3.0, "Banc": 2.2, "Bac": 1.8, "Poubelles": 0.9, "Luges": 1.0, "Velo": 0.7, "BacSel": 0.8})
				var o: Array = {"Buches": [2.3, 0.6, 1.4], "SkisMur": [2.2, 0.45, 1.75], "Banc": [1.9, 0.6, 0.9], "Luges": [1.2, 0.45, 1.3], "Velo": [1.75, 0.5, 1.0], "Bac": [1.0, 0.5, 0.8], "Poubelles": [1.7, 0.9, 1.5], "BacSel": [1.0, 0.7, 0.9]}[s]
				var y := mur(f, x, o[0], o[1], o[2], 0.30, s != "Banc" and s != "Bac")
				if is_nan(y): x += 1.1; continue
				plaque(s, f, x, o[0], y); x += o[0] + rng.randf_range(5.0, 15.0 if petit else 26.0)
	# ---- balcons
	for b in bal:
		var x := rng.randf_range(0.7, 1.6); var part: float = [0.0, 0.10, 0.22, 0.45][rng.randi() % 4]      # volets clos, occupé un peu, beaucoup : jamais deux balcons pareils
		while x < b.L - 0.7:
			if rng.randf() < part:
				var s := tire({"SkisBalcon": 2.4, "Linge": 1.2, "TableBalcon": 1.7, "SapinPot": 0.8, "Parabole": 0.4}); var p: Vector3 = b.o + b.x * x + b.z * (0.10 if s == "SkisBalcon" else (0.17 if s == "Parabole" else 0.0))
				pose(s, p + Vector3(0, {"Linge": 0.13, "Parabole": 1.55}.get(s, 0.10), 0), atan2(b.z.x, b.z.z))
			x += rng.randf_range(1.9, 5.5)
	# ---- toits : souches, fumées, sorties d'air, antennes
	for q in st._stacks: var hs = maisons.filter(func(b): return Geometry2D.is_point_in_polygon(Vector2(q.x, q.z), b.poly))[0]; pose("Souche", q, atan2(hs.axis.x, hs.axis.y)); if rng.randf() < (0.55 if hs.gable else 0.35) and _loin(toutes, Vector2(q.x, q.z), 4.0) > 4.0: pose("Fumee", q + Vector3(0, 1.95, 0), 0.0)
	for hs in maisons:
		var aire: float = absf(Station._area(hs.poly)); if aire < 45.0 or vises.any(func(q): return (q as Vector2).distance_to(hs.c) < sqrt(aire) * 0.7 + 5.0): continue
		var veut := ["Events"]; if aire > 400.0: for i in mini(3, int(aire / 700.0) + 1): veut.append("Caisson")
		if aire > 900.0: veut.append("Events")
		if rng.randf() < (0.40 if hs.gable else 0.6): veut.append("Antenne")
		var t2 := Vector2(-hs.axis.y, hs.axis.x); var mis := []; var bb := Rect2(hs.poly[0], Vector2.ZERO); for q in hs.poly: bb = bb.expand(q)
		for s in veut:
			for essai in 30:
				var p := Vector2(rng.randf_range(bb.position.x, bb.end.x), rng.randf_range(bb.position.y, bb.end.y)); if hs.gable and s == "Antenne": p = hs.c + t2 * rng.randf_range(-0.7, 0.7) * hs.ext
				if not Geometry2D.is_point_in_polygon(p, hs.poly) or range(hs.poly.size()).any(func(i): return Geometry2D.get_closest_point_to_segment(p, hs.poly[i], hs.poly[(i + 1) % hs.poly.size()]).distance_to(p) < 1.5): continue
				var y := st._roof(hs, p); if st.roof(p, y + 40.0) > y + 0.02 or _loin(toutes, p, 4.0) < 5.0 or mis.any(func(q): return (q as Vector2).distance_to(p) < 2.4) or Array(st._stacks).any(func(q): return Vector2(q.x, q.z).distance_to(p) < 2.0): continue
				mis.append(p); pose(s, Vector3(p.x, y, p.y), atan2(hs.axis.x, hs.axis.y) + (PI if rng.randf() < 0.5 else 0.0)); break
	# ---- autour des remontées et des terrasses
	var libre2 := func(p: Vector2, r: float, axe: float) -> bool: return pente(p) < 0.17 and pas_pris(p, r) and _loin(axes, p, 16.0) > axe and range(6).all(func(a): return sol(p + Vector2.from_angle(a * PI / 3.0) * r * 0.8, 0.25, axe))
	var autour := func(c: Vector2, r0: float, r1: float, r: float, axe: float) -> Vector2:
		for i in 200: var p := c + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(r0, r1); if libre2.call(p, r, axe): return p
		return Vector2.INF
	for l in m.lifts:
		if not hf.inside(l.bottom.x, l.bottom.y, 60.0): continue
		var p := autour.call(l.bottom, 9.0, 24.0, 1.7, 8.0) as Vector2; if p != Vector2.INF: var d: Vector2 = l.bottom - p; pose("PlanPistes", Vector3(p.x, h(p) - 0.08, p.y), atan2(d.x, d.y) + rng.randf_range(-0.6, 0.6)); prend(p, 1.9)
		p = autour.call(l.bottom, 8.0, 20.0, 0.6, 7.0) as Vector2; if p != Vector2.INF: pose("Corbeille", Vector3(p.x, h(p) - 0.03, p.y), rng.randf() * TAU); prend(p, 0.7)
	var fait := []
	for q in v.tables:
		var c := Vector2(q[0], q[1]); if not hf.inside(c.x, c.y, 60.0) or fait.any(func(o): return (o as Vector2).distance_to(c) < 14.0): continue
		fait.append(c); var p := autour.call(c, 4.0, 11.0, 1.9, 8.0) as Vector2
		if p != Vector2.INF:      # chaises longues en rang, tournées vers le plein sud
			var a := rng.randf_range(-0.5, 0.3); var te := rng.randi() % 8; for i in 2 + rng.randi() % 2: var o := p + Vector2(cos(a), -sin(a)) * (i - 1.0) * 0.95; pose("Transat", Vector3(o.x, h(o) - 0.05, o.y), a + rng.randf_range(-0.06, 0.06), te)
			prend(p, 2.1)
		p = autour.call(c, 2.4, 6.0, 0.5, 7.0) as Vector2; if p != Vector2.INF: pose("Ardoise", Vector3(p.x, h(p) - 0.04, p.y), rng.randf() * TAU); prend(p, 0.6)
	# ---- voitures au bord des rues, en épi, par petits groupes ; elles n'ont pas bougé depuis la dernière chute de neige
	var nv := 0
	for r in m.features["roads"]:
		var pts: Array = r["pts"] if r is Dictionary else r; var acc := 6.0
		for i in pts.size() - 1:
			var a := Vector2(pts[i][0], pts[i][1]); var b := Vector2(pts[i + 1][0], pts[i + 1][1]); var L := a.distance_to(b); if L < 0.5 or not hf.inside(a.x, a.y, 60.0) or not hf.inside(b.x, b.y, 60.0): continue
			var d := (b - a) / L
			while acc < L:
				var c := a + d * acc; var s := 1.0 if fposmod(floorf(c.x / 40.0) + floorf(c.y / 40.0), 2.0) < 1.0 else -1.0; var nn := Vector2(-d.y, d.x) * s; var p := c + nn * 5.0; acc += 2.75
				if nv >= 170 or bati(p, 55.0) < 2 or fposmod(sin(floorf(c.x / 24.0) * 12.9 + floorf(c.y / 24.0) * 78.2) * 43758.5, 1.0) > 0.42 or rng.randf() < 0.22: continue
				if pente(p) > 0.11 or absf(h(p + nn * 2.0) - h(p - nn * 2.0)) > 0.30 or [-2.0, -0.7, 0.7, 2.0].any(func(u): return not sol(p + nn * u, 1.0, 12.0)): continue
				var y: float = [-1.9, 0.0, 1.9].reduce(func(o, u): return minf(o, h(p + nn * u)), INF); nv += 1; var cap := atan2(-nn.x, -nn.y); pose("Voiture%d" % (rng.randi() % 3), Vector3(p.x, y - 0.02, p.y), cap + rng.randf_range(-0.05, 0.05)); prend(p + nn * 1.2, 1.3); prend(p - nn * 1.2, 1.3)
			acc -= L
	var fi := FileAccess.open("res://data/decor.bin", FileAccess.WRITE); fi.store_buffer(sortie.to_byte_array()); fi.close(); print("DECOR ", sortie.size() / 6, " ", compte, " ", (Time.get_ticks_msec() - t0) / 1000, " s"); quit()
var _grille := {}
func prend(p: Vector2, r: float) -> void:
	for i in range(floori((p.x - r - 3.0) / 8.0), floori((p.x + r + 3.0) / 8.0) + 1): for j in range(floori((p.y - r - 3.0) / 8.0), floori((p.y + r + 3.0) / 8.0) + 1): _mets(_grille, Vector2i(i, j), [p, r])
func pas_pris(p: Vector2, r: float) -> bool:
	for q in _grille.get(ck(p, 8.0), []): if (q[0] as Vector2).distance_to(p) < r + q[1]: return false
	return true
