extends SceneTree
# voisins.gd [--duree=80] [--trace] [--pres=x,z] : immeubles qui se chevauchent : lancé depuis le toit du plus bas contre la façade du plus haut (glissé ou sauté, de face ou de biais), entre-t-on dans les murs ?
const DT := 1.0 / 120.0
func _initialize() -> void:
	var m = load("res://main.tscn").instantiate(); root.add_child(m); await process_frame; seed(3); m.set_process(false); m.set_physics_process(false); m.menu.close(); m.monde.save = false
	var s: Skier = m.skier; var st: Station = m.station; var tous := []; var vu := {}; var rng := RandomNumberGenerator.new(); rng.seed = 2
	for k in st._polys: for h in st._polys[k]: if not vu.has(h.c) and m.core.inside(h.c.x, h.c.y, 62.0): vu[h.c] = true; tous.append(h)
	var n := 0; var bad := {}; var couples := {}; var chutes := 0; var monte := 0
	var fin := Time.get_ticks_msec() + int(m.args.get("duree", 80)) * 1000; tous.shuffle()
	if m.args.has("pres"): var o := Vector2(float(str(m.args.pres).get_slice(",", 0)), float(str(m.args.pres).get_slice(",", 1))); tous = tous.filter(func(h): return h.c.distance_to(o) < 3.0)
	for b in tous:
		if Time.get_ticks_msec() > fin: print("   (arrêté au temps imparti)"); break
		var poly: PackedVector2Array = b.poly
		for i in poly.size():
			var p0 := poly[i]; var p1 := poly[(i + 1) % poly.size()]; var L := p0.distance_to(p1); if L < 1.5: continue
			var nn := Vector2((p1 - p0).y, -(p1 - p0).x) / L
			for k in int(L / 2.5) + 1:
				var q := p0.lerp(p1, (k + 0.5) / (int(L / 2.5) + 1)); var dehors := q + nn * 0.6
				for a in st._polys.get(Vector2i(floori(dehors.x / 24.0), floori(dehors.y / 24.0)), []):
					if a == b or not Geometry2D.is_point_in_polygon(dehors, a.poly) or st._roof(b, q) < st._roof(a, dehors) + 1.2: continue
					couples["%s %s" % [a.c, b.c]] = true
					for saut in [false, true]:
						var d := (-nn).rotated(rng.randf_range(-1.0, 1.0)); var p := q - d * rng.randf_range(1.5, 5.0); if not Geometry2D.is_point_in_polygon(p, a.rp): continue
						if st._polys.get(Vector2i(floori(p.x / 24.0), floori(p.y / 24.0)), []).any(func(h): return h != a and Geometry2D.is_point_in_polygon(p, h.poly) and st._roof(h, p) > st._roof(a, p) + 0.4): continue      # déjà dans un troisième immeuble
						n += 1; var v := rng.randf_range(3.0, 16.0); s.place(p.x, p.y, atan2(d.x, d.y)); s.pos.y = st._roof(a, p) + 0.02; s.vel = Vector3(d.x, 0.0, d.y) * v; s.events.clear(); var long := 0.0; var haut := s.pos.y; var tr := []
						for j in 420:
							s.step(DT, {"steer": 0.0, "tuck": 0.0, "brake": 0.0, "push": 1.0, "jump": saut and j < 20, "flip": 0.0}); var at := Vector2(s.pos.x, s.pos.z)
							if s.events.has("crash"): chutes += 1
							s.events.clear(); var dans := false
							if s.crash_t <= 0.0: for h in st._polys.get(Vector2i(floori(at.x / 24.0), floori(at.y / 24.0)), []): dans = dans or Geometry2D.is_point_in_polygon(at, h.poly) and s.pos.y < st._roof(h, at) - 0.8
							if j % 4 == 0 or dans: tr.append("%.2f %s sol %s toits %s mur %s hisse %s libre %.1f" % [j * DT, s.pos, s.grounded, st._polys.get(Vector2i(floori(at.x / 24.0), floori(at.y / 24.0)), []).filter(func(h): return Geometry2D.is_point_in_polygon(at, h.poly)).map(func(h): return "%.1f" % st._roof(h, at)), m.solids.wall(at, 0.35, s.pos.y + 0.3, s.pos.y + 1.7).slice(0, 2), s._hisse, s._free])
							long = long + DT if dans else maxf(0.0, long - DT); haut = maxf(haut, s.pos.y)
							if long > 0.25: var c := "%.0f, %.0f" % [b.c.x, b.c.y]; bad[c] = bad.get(c, 0) + 1; if m.args.has("trace") and bad[c] == 1: print("ENTRÉ %s saut %s à %d km/h\n   %s" % [c, saut, v * 3.6, "\n   ".join(PackedStringArray(tr.slice(-38, -20) + tr.slice(-3)))])
							if long > 0.25: break
						if haut > st._roof(a, p) + 12.0: monte += 1
	print("VOISINS %d façades au-dessus d'un toit voisin (couples d'immeubles), %d essais : entré dans les murs %d fois en %d lieux %s, chutes %d, envols %d" % [couples.size(), n, bad.values().reduce(func(x, y): return x + y, 0), bad.size(), bad.keys().slice(0, 8), chutes, monte]); quit()
