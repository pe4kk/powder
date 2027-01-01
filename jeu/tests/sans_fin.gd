extends SceneTree
# sans_fin.gd : les noms, les points et le carnet ne s'arrêtent jamais. Corks, saltos et rotations de plus en plus grands : nom juste, points qui montent, clef cochée, et toujours une figure de plus à tenter
var bad := 0
func _ok(b: bool, t: String) -> void: print("SANSFIN %s %s" % ["ok " if b else "NON", t]); if not b: bad += 1
func _initialize() -> void:
	var m = load("res://main.tscn").instantiate(); root.add_child(m); await process_frame; m.set_process(false); m.menu.close(); var s: Skier = m.skier; var f: Figures = m.figures; f.save = false; f.done.clear()
	var avant := 0; var n0 := f.count().y; _ok(n0 == Figures.LIST.size(), "carnet neuf : %d figures" % n0)
	for fl in range(1, 14):
		s._flips = -TAU * fl; s._demi = maxi(2, fl); s.grabs = {}; var k := s.trick(); f.jump({"trick": k, "d": 60.0, "t": 5.0}, k.pts, false, 0)
		var clef := "x%dcork" % fl; _ok(k.name == Skier.fois(fl) + "Cork %d" % k.deg and k.pts > avant and (fl < 5 or f.done.has(clef)) and Figures.niveau_nom(k.name) == Figures.niveau(k.pts, k.flips), "%s : %d points, coché « %s »" % [k.name, k.pts, Figures.nom(clef) if fl >= 5 else "-"]); avant = k.pts
		if fl >= 8: var l := f.liste().filter(func(e): return e[1] == 2); _ok(l[-1][0] == "x%dcork" % (fl + 1) and not f.done.has(l[-1][0]), "    ensuite : %s, %s" % [l[-1][3], l[-1][4]])
	for av in [-1.0, 1.0]: for fl in [4, 5, 6, 7]: s._flips = TAU * fl * av; s._demi = 0; var k := s.trick(); f.jump({"trick": k}, k.pts, false, 0); _ok(k.name == Skier.fois(fl) + ("Backflip" if av < 0.0 else "Frontflip") and f.liste().any(func(e): return e[0] == "x%d%s" % [fl + 1, "back" if av < 0.0 else "front"]) == (fl > 4 or av > 0.0), k.name)
	for q in [16, 17, 18, 21]: s._flips = 0.0; s._demi = q; var k := s.trick(); f.jump({"trick": k}, k.pts, false, 0); var l := f.liste().filter(func(e): return e[1] == 0); _ok(f.done.has(str(q * 180)) and l[-1][0] == str(q * 180 + 180), "%s, ensuite %s : %s" % [k.name, l[-1][3], l[-1][4]])
	var cl := f.liste().map(func(e): return e[0]); _ok(cl.all(func(k): return cl.count(k) == 1), "aucune clef en double (%s)" % f.count())
	for i in 1000: var k: String = ["x4cork", "x8cork", "x9rien", "2881", "720", "xcork", "", "sapins8", "x-9cork"][i % 9]; if not Figures.au_dela(k).is_empty(): _ok(false, "clef « %s » prise pour une figure" % k); break
	f.points = 0
	for i in range(1, Figures.RANKS.size()):
		var p: int = Figures.RANKS[i][1]; f.points = p - 1; var bas := f.rank(); var r := f.gain(1); m._find_t = 0.0; m._gain(0); _ok(p > int(Figures.RANKS[i - 1][1]) and bas == i - 1 and r == i, "rang %s à %s points" % [Figures.RANKS[i][0], Figures.spaced(p)])
	f.points = 250000000; _ok(f.rank() == Figures.RANKS.size() - 1 and f.gain(9000) == -1 and f.points == 250009000, "au-delà du dernier rang, les points montent encore")
	print("SANSFIN bilan : %d défauts" % bad); quit()
