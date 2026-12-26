extends SceneTree
# rampes.gd controle            : chaque rampe de data/rampes.json, à quatre vitesses et deux écarts : se pose-t-on sur le toit, ou sur le câble ?
# rampes.gd i/n --ecrire=f.json : cherche des endroits (toits, gares, câbles bas) où une rampe de neige marche vraiment, et les note. Lancer sans data/rampes.json.
var m; var s: Skier; var hf: HeightField
const DT := 1.0 / 120.0
const VIT := [30.0, 40.0, 50.0, 60.0]
func _inp(o := {}) -> Dictionary: return {"steer": 0.0, "tuck": 0.0, "brake": 0.0, "push": 0.0, "jump": false, "flip": 0.0}.merged(o, true)
func _initialize() -> void:
	m = load("res://main.tscn").instantiate(); root.add_child(m); await process_frame; m.set_process(false); m.set_physics_process(false); m.menu.close(); s = m.skier; hf = m.core
	var a := OS.get_cmdline_user_args()
	if a.has("controle"): _controle(); quit(); return
	var fils := []
	var part := a[0].split("/"); var out := []; var t0 := Time.get_ticks_msec()
	var but := []; var seen := {}
	for k in m.station._polys: for h in m.station._polys[k]: if not seen.has(h.c): seen[h.c] = true; but.append(["toit", h.c, h.rp])
	if a.has("remontees"): but.clear()
	if a.has("toits"): fils.clear()
	else: for q in m.station.gares: but.append(["gare", q, PackedVector2Array([q + Vector2(-7, -7), q + Vector2(7, -7), q + Vector2(7, 7), q + Vector2(-7, 7)])])

	if not a.has("toits"): for k in m.station.cables: for r in m.station.cables[k]: if not r.has("arc") and not seen.has(r): seen[r] = true; fils.append(r)
	for i in but.size(): if i % int(part[1]) == int(part[0]): _toit(but[i], out)
	var n := out.size()
	for i in fils.size(): if i % int(part[1]) == int(part[0]): _fil(fils[i], out)
	print("RAMPES %d toits et gares, %d câbles : %d rampes vers un toit, %d vers un câble ; %.0f s" % [but.size(), fils.size(), n, out.size() - n, (Time.get_ticks_msec() - t0) / 1000.0]); print("RAMPES refus ", non)
	for x in a: if x.begins_with("--ecrire="): FileAccess.open(x.trim_prefix("--ecrire="), FileAccess.WRITE).store_string(JSON.stringify(out))
	quit()

func _top(p: Vector2) -> float: return m.solids.ground(p.x, p.y, 9999.0)[0]
func _libre(p: Vector2, arbre: float) -> bool:
	return hf.inside(p.x, p.y, 110.0) and m.mask.building(p.x, p.y) < 0.15 and not m.solids.near(p.x, p.y) or (hf.inside(p.x, p.y, 110.0) and m.solids.ground(p.x, p.y, 9999.0)[1] == 0 and m.station.hit(p, 1.0, hf.height(p.x, p.y) + 0.5).is_empty() and m.mask.building(p.x, p.y) < 0.3) and m.forest.nearest(p.x, p.y, arbre + 1.0).d > arbre

## place pour la rampe et l'élan : descente douce, rien en travers, pas au milieu d'une piste ; rend la forme, ou {}
var non := {}
var genre := ""
func _non(r: String) -> Dictionary: non[genre + " " + r] = non.get(genre + " " + r, 0) + 1; return {}
func _place(lip: Vector2, d: Vector2, y: float, pente_r := 0.36) -> Dictionary:
	var g := hf.height(lip.x, lip.y); var h := y - g; var w := Vector2(-d.y, d.x)
	if h < 0.9 or h > (3.4 if genre == "toit" else 5.6): return _non("trop bas" if h < 0.9 else "trop haut")
	if m.mask.piste(lip.x, lip.y) > 0.6 and genre == "toit": return _non("sur une piste")
	var L := clampf(2.0 * h / pente_r, 12.0, 26.0); var E := maxf(L + 6.0, 28.0 if genre == "toit" else 18.0); var hb := hf.height(lip.x - d.x * E, lip.y - d.y * E); var pente := (hb - g) / E
	if pente < (0.07 if genre == "toit" else 0.02) or pente > 0.5: return _non("pente")
	for u: float in [0.0, 5.0, 10.0, 15.0, E]:
		var p := lip - d * u
		if u > 0.0 and hf.height(p.x, p.y) < g - 0.5: return _non("creux")
		for v: float in [-3.0, 0.0, 3.0]: if not _libre(p + w * v, 1.6): return _non("encombré")
	if hf.bumpy(lip.x, lip.y) > 0.05 or (hf.parc_box as Rect2).grow(20.0).has_point(lip): return _non("bosses ou parc")
	return {"x": snappedf(lip.x, 0.1), "z": snappedf(lip.y, 0.1), "y": snappedf(y, 0.01), "cap": snappedf(atan2(d.x, d.y), 0.001), "pente": pente_r, "l": 2.4 if h < 3.4 else 3.0, "L": snappedf(L, 0.1), "h": snappedf(h, 0.01)}

func _pres_piste(p: Vector2) -> float:
	for r in [0.0, 6.0, 12.0, 20.0, 30.0, 45.0]:
		for k in 12: if m.mask.piste(p.x + cos(k * TAU / 12.0) * r, p.y + sin(k * TAU / 12.0) * r) > 0.5: return r
	return 99.0

## essaie la rampe pour de vrai ; note de 0 à 8
func _note(f: Dictionary, fil: bool, dit := false) -> int:
	var d := Vector2(sin(f.cap), cos(f.cap)); var w := Vector2(-d.y, d.x); var ok := 0; var log := []
	for v: float in VIT:
		for e: float in PackedFloat32Array([-0.55, 0.4] if fil else [-0.9, 0.6]):
			var p: Vector2 = Vector2(f.x, f.z) - d * (float(f.L) + 1.5) + w * e; s.place(p.x, p.y, f.cap); s.vel = Vector3(d.x, 0, d.y) * v / 3.6; s.events.clear(); var pose := -1.0; var res := "raté"; var vol := false
			for i in 120 * 6:
				s.step(DT, _inp()); vol = vol or not s.grounded
				if s.events.has("crash"): res = "chute " + s.crash_msg; break
				s.events.clear()
				if pose < 0.0 and (s.riding if fil else s.grounded and s.on_rock == 2): pose = i * DT
				if pose >= 0.0 and i * DT > pose + 0.8: res = "ok"; break
				if pose < 0.0 and vol and s.grounded and s.on_rock != 2 and i > 200: break
			if res == "ok": ok += 1
			log.append("%d:%s" % [v, res])
	if dit: print("RAMPE %-5s (%.0f, %.0f) hauteur %.1f : %d / 8   %s" % [f.genre, f.x, f.z, f.h, ok, " ".join(PackedStringArray(log)) if ok < 6 else ""])
	return ok

func _garde(cand: Array, genre: String, out: Array) -> void:
	cand.sort_custom(func(a, b): return a[0] < b[0]); var best := {}
	for c in cand.slice(0, 9 if genre == "cable" else 5):
		var f: Dictionary = c[1]; f.genre = genre; var av := hf.rampe(f); f.note = _note(f, genre == "cable"); for k in av: hf.data[k] = av[k]
		non[genre + " note %d" % f.note] = non.get(genre + " note %d" % f.note, 0) + 1
		if f.note >= 5 and (best.is_empty() or f.note > best.note): best = f
		if not best.is_empty() and best.note == 8: break
	if not best.is_empty(): best.piste = _pres_piste(Vector2(best.x, best.z)); out.append(best)

func _toit(e: Array, out: Array) -> void:
	genre = e[0]; var c: Vector2 = e[1]; var rp: PackedVector2Array = e[2]; var r := 0.0; var cand := []
	if not hf.inside(c.x, c.y, 130.0): return
	for q in rp: r = maxf(r, q.distance_to(c))
	for k in 16:
		var d := Vector2.from_angle(k * TAU / 16.0); var w := Vector2(-d.y, d.x)
		var hb := hf.height(c.x - d.x * (r + 30.0), c.y - d.y * (r + 30.0)); if hb < hf.height(c.x - d.x * r, c.y - d.y * r) + 1.5: continue
		for off: float in [-0.3, 0.0, 0.3]:
			var u := -r - 1.0; var o: Vector2 = c + w * off * r
			while u < r and _top(o + d * u) < hf.height((o + d * u).x, (o + d * u).y) + 0.8: u += 0.5
			if u >= r - 5.0: continue
			var edge := o + d * (u + 0.5); var top := _top(edge); var fond := edge + d * 5.0
			if _top(fond) < hf.height(fond.x, fond.y) + 0.8 or _top(fond) > top + 3.6: continue      # toit trop court, ou versant trop raide en face
			for gap: float in [3.0, 4.2]:
				var lip: Vector2 = edge - d * gap
				for dy: float in [0.5, 0.0]:
					var f := _place(lip, d, top - dy)
					if not f.is_empty(): cand.append([absf(f.h - 1.8) + _pres_piste(lip) * 0.03 + absf(off), f]); break
	_garde(cand, e[0], out)

func _fil(r: Dictionary, out: Array) -> void:
	genre = "cable"; var cand := []; var u: float = r.a + 1.0; var d := Vector2(r.f)
	while u < r.b - 12.0:
		var q := Parc.rail_at(r, u); var p := Vector2(q.x, q.z); u += 5.0
		if q.y - hf.height(p.x, p.y) > 7.0 or q.y - hf.height(p.x, p.y) < 1.2: non["cable hauteur"] = non.get("cable hauteur", 0) + 1; continue
		for v: Array in [[3.0, -0.3, 0.28], [2.5, 0.2, 0.20], [4.0, -0.7, 0.36]]:
			var f := _place(p - d * v[0], d, q.y + v[1], v[2])
			if not f.is_empty(): cand.append([absf(f.h - 2.0) + _pres_piste(p) * 0.03, f])
	_garde(cand, "cable", out)

func _controle() -> void:
	var n := 0; var bon := 0
	for f in JSON.parse_string(FileAccess.get_file_as_string("res://data/rampes.json")).filter(func(q): return q.genre != "saut"): n += 1; bon += int(_note(f, f.genre == "cable", true) >= 5)
	print("RAMPES controle : %d bonnes sur %d" % [bon, n])
