extends SceneTree
# feuillage.gd [graine] : un robot passe tout droit dans des sapins, à différents écarts du tronc et vitesses. Le tronc arrête, le feuillage freine, on ressort toujours ; le chemin noté pour les branches suit le skieur.
var m; var s: Skier; var F: Forest; var c: HeightField; var bad := 0
func _ok(b: bool, t: String) -> void: print("FEUILLAGE %s %s" % ["ok " if b else "NON", t]); if not b: bad += 1
func _initialize() -> void:
	m = load("res://main.tscn").instantiate(); root.add_child(m); await process_frame; m.menu.close(); m.set_process(false); m.set_physics_process(false); m._first_run = false; s = m.skier; F = m.forest; c = m.core; m.rocks.finish()
	var a := OS.get_cmdline_user_args(); seed(int(a[0]) if a.size() > 0 and a[0].is_valid_int() else 1); var T := []; var essais := 0
	while T.size() < 24 and essais < 200000:      # sapins assez isolés, sur une pente douce
		essais += 1; var i := randi() % F.count; if F.hs[i] < 8.0 or F.hs[i] > 26.0: continue
		var n: Vector3 = c.normal(F.xs[i], F.zs[i]); var p := acos(n.y); if p < 0.1 or p > 0.38 or not c.inside(F.xs[i], F.zs[i], 200.0): continue
		var libre := true
		for j in F.around(Vector2(F.xs[i], F.zs[i]), 9.0): if j != i and Vector2(F.xs[j] - F.xs[i], F.zs[j] - F.zs[i]).length() < 9.0: libre = false
		if libre and m.rocks.nearest(F.xs[i], F.zs[i], 12.0).i < 0 and m.solids.wall(Vector2(F.xs[i], F.zs[i]), 10.0, 0.0, 9999.0).is_empty(): T.append(i)
	print("FEUILLAGE %d sapins" % T.size()); var chemin := 0; var bloque := 0; var dedans := 0
	for v0 in [5.0, 12.0, 25.0]:
		for ec in [0.0, 0.4, 0.8, 1.3, 2.0, 2.8]:
			var perte := 0.0; var chute := 0; var nb := 0; var choc := 0
			for i in T:
				var n: Vector3 = c.normal(F.xs[i], F.zs[i]); var d := Vector2(n.x, n.z).normalized(); var o: Vector2 = Vector2(-d.y, d.x) * ec; var r: float = F.hs[i] * 0.19 + 1.5; var p: Vector2 = Vector2(F.xs[i], F.zs[i]) - d * r + o
				m._depart(Vector3(p.x, 0, p.y), atan2(d.x, d.y)); s.vel = Vector3(d.x, 0, d.y) * v0; s.vel.y = -v0 * tan(acos(n.y)); s.safe = 0.0; var t := 0.0; var tape := false
				while t < 6.0 and s.crash_t <= 0.0 and Vector2(s.pos.x - p.x, s.pos.z - p.y).dot(d) < r * 2.0:
					s.step(1.0 / 120.0, {"steer": 0.0, "tuck": 0.0, "push": float(t > 1.5), "brake": 0.0, "jump": false}); t += 1.0 / 120.0; tape = tape or s.events.has("tree"); s.events.clear()
					if fmod(t, 0.034) < 0.0084: F._last_eye = s.pos; F.passe(s.pos, s.vel, 0.0333); if s.feuilles > 0.05: dedans += 1; if not F._pas.is_empty() and F._pas[0][0].distance_to(s.pos) < 0.01: chemin += 1
				nb += 1; if s.crash_t > 0.0: chute += 1
				elif t >= 6.0 and Vector2(s.pos.x - F.xs[i], s.pos.z - F.zs[i]).length() < 4.5: bloque += 1; print("FEUILLAGE bloqué ", v0, " ", ec, " sapin ", i, " à ", snappedf(Vector2(s.pos.x - F.xs[i], s.pos.z - F.zs[i]).length(), 0.01), " m, ", snappedf(s.speed(), 0.01), " m/s")
				else: perte += 1.0 - Vector2(s.vel.x, s.vel.z).length() / v0
				if tape: choc += 1
				s.crash_t = 0.0
			print("FEUILLAGE %3.0f km/h, écart %.1f m : tronc touché %2d, chutes %2d sur %d, vitesse perdue sinon %3.0f %%" % [v0 * 3.6, ec, choc, chute, nb, 100.0 * perte / maxf(1.0, nb - chute)])
	_ok(T.size() > 10, "assez de sapins"); _ok(bloque == 0, "jamais bloqué (%d)" % bloque); _ok(dedans > 50 and chemin == dedans, "le chemin des branches suit le skieur (%d / %d)" % [chemin, dedans])
	print("FEUILLAGE bilan : %d défauts" % bad); quit(bad)
