extends SceneTree
# collection.gd : figures vraiment sautées -> entrées cochées, points et rangs, fichier relu (ancienne sauvegarde comprise), exploits comptés à part, et ce que rapporte une descente, le snowpark ou un petit saut répété sur place
const Z := {"steer": 0.0, "tuck": 0.0, "brake": 0.0, "push": 0.0, "jump": false, "flip": 0.0}
var m; var s: Skier; var deg := {}; var far := 0.0
func fly(o: Vector2, yaw: float, back: float, kmh: float, st: float, fl: float, grab: int, until := 0.35) -> void:
	var f := Vector2(sin(yaw), cos(yaw)); s.place(o.x - f.x * back, o.y - f.y * back, yaw); s.vel = Vector3(f.x, 0, f.y) * kmh / 3.6; s.events.clear(); s.safe = 0.0; var flew := false; var n := 0
	for i in 700:
		var u := (Vector2(s.pos.x, s.pos.z) - o).dot(f); var air := not s.grounded; var on := air and s.air_time > 0.08 and s.eta > until
		var j := u > -6.0 and u < -0.2 and not flew if s.grounded else (air and s.eta > 0.3 and s.air_time > 0.2 and grab > 0 and (grab == 1 or int(s.air_time / 0.2) % 2 == 0))
		s.step(1.0 / 120.0, Z.merged({"steer": st if on else 0.0, "flip": fl if on else 0.0, "jump": j}, true)); flew = flew or (air and u > 0.0)
		if s.events.has("crash"): s.events.clear(); return
		if s.events.has("jumped"):
			deg[s.jump_info.trick.name] = deg.get(s.jump_info.trick.name, 0) + 1; far = maxf(far, s.jump_info.d); m._spots.clear(); m._style = {"n": 0}; m._jumped(s.jump_info); s.events.clear(); return
		s.events.clear()
		if flew and u > 90.0: return
func _initialize() -> void:
	m = load("res://main.tscn").instantiate(); root.add_child(m); await process_frame; m.set_process(false); m.menu.close(); s = m.skier; var f: Figures = m.figures; f.done.clear(); f.points = 0; m.monde.save = false
	var spots := []; var P: Parc = m.parc
	for e in P.mods: if e.kind == "table": spots.append([e.o, e.yaw, {"bleue": 44.0, "rouge": 58.0, "noire": 65.0}[e.ligne]])
	var js: Array = JSON.parse_string(FileAccess.get_file_as_string("res://data/sauts.json")); for i in range(0, js.size(), 23): spots.append([Vector2(js[i].x, js[i].z), js[i].yaw, 70.0])
	for k in m._kicks.slice(0, 200, 25): spots.append([Vector2(k.x, k.z), k.yaw, 75.0])
	m._depart(m.spawn, 0.0)
	for q in spots:
		for c in [[1.0, 0.0, 0, 0.35], [1.0, 0.0, 0, 0.9], [1.0, 0.0, 1, 0.35], [0.0, 1.0, 0, 0.35], [0.0, -1.0, 0, 0.35], [0.0, -1.0, 1, 0.35], [1.0, -1.0, 0, 0.35], [0.5, -1.0, 0, 0.6], [0.0, 0.0, 1, 0.35], [0.0, 0.0, 2, 0.2]]:
			for v in [1.0, 1.35]: fly(q[0], q[1], 14.0, q[2] * v, c[0], c[1], c[2], c[3])
	for r in P.rails:
		for c in [[0.0, 0.0], [1.0, 0.0], [1.0, -1.0], [0.0, 0.0, 4.6], [0.0, 0.0, 3.0]]:
			var a: Vector2 = r.o - r.f * 12.0; s.place(a.x, a.y, r.yaw); s.vel = Vector3(r.f.x, 0, r.f.y) * 12.5; s.events.clear()
			for i in 500:
				var u: float = (Vector2(s.pos.x, s.pos.z) - r.o).dot(r.f); var st: float = (c[0] if fmod(u, r.len * 0.66) < r.len * 0.33 else (c[1] if c[1] != 0.0 else c[0])) if s.riding else (1.0 if c.size() > 2 and not s.grounded and absf(s.spin) < c[2] else 0.0)
				s.step(1.0 / 120.0, Z.merged({"steer": s.redresse(st), "jump": c.size() > 2 and u < -0.2 and u > -5.0}, true))
				if s.events.has("railed"): m._railed(s.rail_info)
				if s.events.has("crash") or s.events.has("jumped"): break
				s.events.clear()
	print("COLLECTION sauts réels : %d / %d ; manquent %s\n   plus long %d m ; figures posées %s" % [f.count().x, f.count().y, Figures.LIST.filter(func(e): return not f.done.has(e[0])).map(func(e): return e[3]), far, deg])
	for e in P.mods:                                             # les modules nommés, d'où l'on décolle à plusieurs endroits du dos ou de la lèvre
		if e.nom == "" or e.kind == "box": continue
		for u in ([0.0] if e.net else [5.5, 9.5, 15.5]): for v in [40.0, 55.0, 70.0]: for g in [0, 1]: fly(e.o + e.f * u, e.yaw, 14.0 + (0.0 if e.net else u), v, 1.0 if g == 0 else 0.0, 0.0, g)
	print("COLLECTION exploits réels : %d / %d ; manquent %s" % [f.count(-1, Figures.EXPLOITS).x, f.count(-1, Figures.EXPLOITS).y, Figures.EXPLOITS.filter(func(e): return not f.done.has(e[0])).map(func(e): return e[3])])
	var cl := (Figures.LIST + Figures.EXPLOITS).map(func(e): return e[0]); for k in cl: if cl.count(k) > 1: print("COLLECTION ERREUR : clef en double ", k)
	for t in [["720", 720, 0, false, ["Tail", "Truck Driver"]], ["Switch 180", 180, 0, true, []], ["Backflip", 0, 1, true, []], ["Double Backflip", 0, 2, false, []]]: f.jump({"d": 22.0, "clean": true, "trick": {"name": t[0], "deg": t[1], "flips": t[2], "switch": t[3], "grabs": t[4], "back": t[0].contains("Back"), "pts": 500}}, 900, false, 5)
	for k in ["sw", "sw180", "swsalto", "dback", "720grab", "truck", "cinq"]: if not f.done.has(k): print("COLLECTION ERREUR : %s devrait être coché" % k)
	m._brush = [8, 0.0]; m._brush_end(0.1); print("COLLECTION sapins : ", f.done.has("sapins8"), " ; écriture en attente : ", not f._timer.is_stopped())
	var n := f.points; f.flush(); var g := Figures.new(); print("COLLECTION relue : ", g.done == f.done and g.points == n and g.points > 0, " (%d entrées, %d points)" % [g.done.size(), g.points]); g.free()
	# sauvegarde d'avant les exploits : 49 clefs mêlées, tout doit se relire, et rien de gagné ne se perd
	var vieux := {}; for k in VIEUX: vieux[k] = [2, 300]
	var fic := FileAccess.open(Figures.SAVE, FileAccess.WRITE); fic.store_string(JSON.stringify({"points": 123456, "figures": vieux})); fic.close(); g = Figures.new(); print("COLLECTION ancienne sauvegarde : ", g.done.size() == 49 and g.total() == 49 and g.points == 123456 and g.rank() == 4, " (%s figures, %s exploits, rang %d)" % [g.count(), g.count(-1, Figures.EXPLOITS), g.rank()]); g.free(); f.flush()
	m._find_t = 0.0; m._new_tricks(PackedStringArray(["1080", "sapins3"])); print("COLLECTION annonce : « %s »" % m.hud_found.text.replace("\n", " / ")); m._new_tricks(PackedStringArray(["Câble"])); print("COLLECTION annonce : « %s »" % m.hud_found.text)
	f.points = 1990; m._gain(20); print("COLLECTION rang : « %s »" % m.hud_found.text); print("COLLECTION tenues ouvertes %s, masques %s" % [range(Monde.WEAR.size()).filter(func(i): return m.menu.wear_ok(i)).map(func(i): return Monde.WEAR[i][0]), range(SkierBody.LENS.size()).filter(func(i): return m.menu.lens_ok(i)).map(func(i): return SkierBody.LENS[i][0])])
	# rendement : sautiller une minute sur du plat en alternant deux figures ; puis un passage de snowpark avec des figures variées
	m._spots.clear(); m._style = {"n": 0}; f.points = 0; var l: Dictionary; for x in m.chrono.lines: if x.name == "Belvédère": l = x
	var p: PackedVector2Array = l.p; m._depart(Vector3(p[60].x, 0, p[60].y), atan2(p[61].x - p[60].x, p[61].y - p[60].y)); s.events.clear(); var k := 60; var hops := 0; var turn := 0
	for i in 60 * 120:
		var at := Vector2(s.pos.x, s.pos.z); while k < p.size() - 2 and p[k].distance_to(at) < 14.0: k += 1
		var e := wrapf(s.yaw - atan2(p[k].x - at.x, p[k].y - at.y), -PI, PI); var air := not s.grounded
		s.step(1.0 / 120.0, Z.merged({"steer": (1.0 if turn % 2 == 0 and s.air_time > 0.06 and absf(s.spin) < 2.2 else 0.0) if air else clampf(e * 2.4, -1, 1), "jump": s.air_time > 0.12 and turn % 2 == 1 if air else i % 150 < 60, "push": 1.0 if s.speed() < 5.0 else 0.0, "brake": 1.0 if s.speed() > 7.0 and not air else 0.0}, true))
		if s.events.has("jumped"): turn += 1; if s.jump_info.trick.pts > 0: hops += 1; m._jumped(s.jump_info)
		s.events.clear()
	print("COLLECTION petits sauts à la suite, une minute : %d figures, %d points" % [hops, f.points]); f.points = 0; m._spots.clear(); m._style = {"n": 0}
	var acts := [[1.0, 0.0], [0.0, -1.0], [0.0, 1.0]]; n = 0
	for q in spots.slice(0, 6): 
		var f2 := Vector2(sin(q[1]), cos(q[1])); s.place(q[0].x - f2.x * 14.0, q[0].y - f2.y * 14.0, q[1]); s.vel = Vector3(f2.x, 0, f2.y) * q[2] / 3.6; s.events.clear(); var fl := false
		for i in 600:
			var air := not s.grounded; fl = fl or air; var on := air and s.air_time > 0.08 and s.eta > 0.35
			s.step(1.0 / 120.0, Z.merged({"steer": acts[n % 3][0] if on else 0.0, "flip": acts[n % 3][1] if on else 0.0, "jump": not air and not fl and (Vector2(s.pos.x, s.pos.z) - q[0]).dot(f2) < -0.2}, true))
			if s.events.has("jumped"): m._jumped(s.jump_info); break
			if s.events.has("crash"): break
			s.events.clear()
		n += 1
	print("COLLECTION six tables du snowpark, figures simples variées : %d points" % f.points); f.points = 0; f.done.clear(); f.save = false; quit()

const VIEUX := ["180", "360", "360net", "540", "720", "900", "front", "back", "salto180", "cork", "cork720", "dback", "dfront", "safety", "mute", "tail", "truck", "deuxgrabs", "360grab", "saltograb", "720grab", "sw", "sw180", "sw360", "sw540", "swsalto",
	"box", "slidebox", "sliderail", "swap", "swap2", "in180", "in270", "20m", "35m", "50m", "libre", "sapins3", "sapins8", "bosses8", "bosses25", "cinq", "Toit", "Toit à toit", "Gare", "Câble", "Siège", "Télésiège", "Cabine"]
