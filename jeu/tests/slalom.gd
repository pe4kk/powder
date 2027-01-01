extends SceneTree
# slalom.gd [graines] : le slalom descendu au clavier (touches tout ou rien, 0,2 s de réaction, visée imparfaite). « soigné » se relève pour tourner, « pressé » se redresse à peine, « engagé » ne le fait qu'au dernier moment, « tout droit » ne lâche jamais le schuss : lui doit manquer trop de portes. Sert à caler MEDALS. DUREE=170
var m; var mal := 0
func ok(v: bool, t: String) -> void: print("SLALOM %s  %s" % ["ok    " if v else "DÉFAUT", t]); mal += int(not v)
## lache : au-delà de cet écart de cap, le schuss est lâché ; frein : au-delà, on freine
func essai(lache: float, frein: float, sd: int) -> Dictionary:
	seed(sd); var s: Skier = m.skier; var sl: Slalom = m.slalom; m._start_slalom(); sl.state = "run"; var key := 0; var up := false; var dn := false; var st := 0.0; var q := []; var noise := 0.0; var n := 0; var falls := 0; var vs := 0.0; var cap := 0.0; var tour := 0.0
	while sl.state == "run" and n < 60 * 200:
		var at := Vector2(s.pos.x, s.pos.z); var sp := s.speed()
		if n % 6 == 0:
			noise = noise * 0.8 + randfn(0.0, 0.025); var g: Dictionary = sl.gates[sl.next]; var g2: Dictionary = sl.gates[mini(sl.next + 1, sl.gates.size() - 1)]
			var aim: Vector2 = g.c + (g.c - g2.c).project(Vector2(-g.d.y, g.d.x)).limit_length(1.5) + g.d * 3.0
			if (g.c - at).dot(g.d) < sp * 0.35: aim = aim.lerp(g2.c, 0.4)
			var vd := atan2(s.vel.x, s.vel.z) if sp > 3.0 else s.yaw; tour = lerpf(tour, wrapf(vd - cap, -PI, PI) / 0.1, 0.6); cap = vd
			var e := wrapf(vd + tour * 0.25 - atan2(aim.x - at.x, aim.y - at.y), -PI, PI) + noise; var nk := key
			if absf(e) > 0.18: nk = int(signf(e))
			elif absf(e) < 0.072 or signf(e) != float(key): nk = 0
			q.append([nk, absf(e) < lache or sp < 11.0, absf(e) > frein and sp > 15.0])
			if q.size() > 2: var d: Array = q.pop_front(); key = d[0]; up = d[1]; dn = d[2]
		st = m.fleche(st, float(key), float(dn), s, 1.0, 1.0 / 60.0)
		for h in 2: s.step(1.0 / 120.0, {"steer": st, "tuck": float(up), "push": float(up), "brake": float(dn), "jump": false, "flip": 0.0}); sl.step(1.0 / 120.0, s)
		falls += int(s.events.has("crash")); s.events.clear(); n += 1; vs += sp * 3.6
	return {"t": sl.total(), "manque": sl.missed, "chutes": falls, "v": vs / n, "fin": sl.state == "done"}
func _initialize() -> void:
	Relais.coupe = true; m = load("res://main.tscn").instantiate(); root.add_child(m); await process_frame
	m.set_process(false); m.menu.close(); m.slalom.save = false; var a := OS.get_cmdline_user_args(); var n := int(a[0]) if a.size() > 0 else 3; var mieux := 1e9; var med := 0; var vite := 1e9
	for md in [["soigné", 0.2, 0.5], ["pressé", 0.35, 0.5], ["engagé", 0.6, 0.9], ["tout droit", 9.0, 9.0]]:
		for i in n:
			var r := essai(md[1], md[2], i + 1); var bon: bool = r.fin and r.manque <= Slalom.MAX_MISSED and r.t <= Slalom.MEDALS[2][1]
			print("SLALOM %-10s %d : %6.2f s, %d manquées, %d chutes, %.0f km/h de moyenne%s" % [md[0], i + 1, r.t, r.manque, r.chutes, r.v, "   médaille" if bon else ""])
			if md[0] == "tout droit": ok(not bon, "tout droit en schuss ne donne pas de médaille")
			elif md[0] == "engagé": vite = minf(vite, r.t if r.manque <= Slalom.MAX_MISSED else 1e9)
			else: med += int(bon); mieux = minf(mieux, r.t)
	ok(med * 3 >= n * 2 * 2, "un joueur appliqué a une médaille : %d fois sur %d" % [med, n * 2]); ok(mieux > Slalom.MEDALS[0][1], "l'or se mérite : au mieux %.2f s" % mieux)
	ok(vite < Slalom.MEDALS[0][1], "l'or est à portée d'un joueur engagé : au mieux %.2f s" % vite)
	print("SLALOM bilan : %d défauts" % mal); quit()
