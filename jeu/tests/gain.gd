extends SceneTree
# gain.gd : figures en course. Le chrono recule selon la difficulté, moins si c'est mal posé, répété ou sauté sur place ; jamais sous zéro ; fantômes sans téléportation ; record et fantôme enregistrés cohérents
var bad := 0
func _ok(b: bool, t: String) -> void: print("GAIN %s %s" % ["ok " if b else "NON", t]); if not b: bad += 1
func _j(deg: int, fl := 0, clean := true, d := 25.0, t := 2.0, grabs := []) -> Dictionary:
	var s: Skier = m.skier; s._demi = deg / 180; s._flips = -TAU * fl; s.grabs = {}; for g in grabs: s.grabs[g] = 0.8
	s._sw0 = false; s._travers = false; return {"t": t, "d": d, "spin": 0.0, "clean": clean, "trick": s.trick()}
var m
func _initialize() -> void:
	m = load("res://main.tscn").instantiate(); root.add_child(m); await process_frame; m.set_process(false); m.set_physics_process(false); m.menu.close(); var c: Chrono = m.chrono; var s: Skier = m.skier; c.save = false; c.best = {}
	var prec := 0.0
	for e in [[180, 0], [360, 0], [0, 1], [720, 0], [720, 1], [1080, 0], [720, 2], [1080, 2], [1080, 3]]:
		var j := _j(e[0], e[1]); var g := Chrono.gain(j); _ok(g > prec, "%-18s %s   (mal posé %s)" % [j.trick.name, Chrono.secondes(g), Chrono.secondes(Chrono.gain(_j(e[0], e[1], false)))]); prec = g
	_ok(Chrono.gain(_j(720, 0, true, 1.0, 0.6)) == 0.0, "sauté sur place : rien"); _ok(Chrono.gain(_j(2160, 4)) <= Chrono.GAIN_MAX, "plafond %.0f s" % Chrono.GAIN_MAX)
	_ok(c.figure(_j(360)) == 0.0, "hors course : rien")
	var l: Dictionary; for x in c.lines: if x.name == "Cachette": l = x
	for tour in 2:                                                        # deux courses téléguidées le long du tracé, la seconde contre le fantôme de la première
		c.reset(); var k := float(l.s0 - 2); var saut := 0.0; var avant := Vector3.INF; var fini := false; var n := 0
		while k < l.p.size() - 1.01 and not fini:
			k += 0.05; var q: Vector2 = l.p[int(k)].lerp(l.p[int(k) + 1], fmod(k, 1.0)); s.pos = Vector3(q.x, m.core.height(q.x, q.y), q.y); s.vel = Vector3(18, 0, 0); s.crash_t = 0.0; c.step(1.0 / 60.0, s, {}); n += 1
			if n in [400, 700, 1000] and not c.live.is_empty(): var t0: float = c.live[-1].time; var g := c.figure(_j(720, 2)); print("GAIN    course %d, figure à %.1f s : %s → %.1f s" % [tour + 1, t0, Chrono.secondes(g), c.live[-1].time])
			for f in c._ghosts:
				if f.visible and f == c._ghosts[0]: saut = maxf(saut, 0.0 if avant == Vector3.INF else f.position.distance_to(avant)); avant = f.position
			fini = str(c.shown.get("title", "")).contains("arrivée")
		var b: Dictionary = c.best.get("Cachette", {}); _ok(fini and not b.is_empty(), "course %d finie : %s" % [tour + 1, str(c.shown.info).replace("\n", " / ")])
		_ok(absf((b.ghost.size() - 1) * Chrono.GS - float(b.time) - 5.5) < 0.6, "fantôme de %.1f s de film pour %.1f s au chrono (5,5 s gagnées)" % [(b.ghost.size() - 1) * Chrono.GS, b.time])
		if tour == 1: _ok(saut > 0.0 and saut < 2.0, "plus grand pas du fantôme : %.2f m par image" % saut)
	c.reset(); print("GAIN bilan : %d défauts" % bad); quit()
