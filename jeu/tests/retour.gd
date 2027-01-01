extends SceneTree
# retour.gd : R ramène au départ choisi, même si l'on a franchi en chemin la ligne de départ d'une piste (en course, puis à l'arrivée). Si le départ choisi est plus bas (monté en télésiège), R refait la piste.
var m; var s: Skier; var mal := 0
func dit(v: bool, t: String) -> void: print("RETOUR %s  %s" % ["ok    " if v else "DÉFAUT", t]); mal += int(not v)
func loin(p: Vector3) -> float: return Vector2(s.pos.x, s.pos.z).distance_to(Vector2(p.x, p.z))
func place(q: Vector2, d: Vector2, v: float) -> void: s.place(q.x, q.y, atan2(d.x, d.y)); s.vel = Vector3(d.x, 0, d.y) * v; m.chrono._prev = q
## franchit pour de vrai la ligne de départ
func passe(l: Dictionary) -> void:
	place(l.a[0] - l.a[1] * 4.0, l.a[1], 10.0)
	for i in 120: await process_frame; if not m.chrono.live.is_empty(): break
func finit(l: Dictionary) -> void:
	m.chrono.live[-1].k = l.s1 - 2; m.chrono.live[-1].loin = l.s1; place(l.b[0] - l.b[1] * 4.0, l.b[1], 12.0)
	for i in 120: await process_frame; if not m.chrono.retry.is_empty(): break
func tape() -> void:
	for v in [true, false]:
		var e := InputEventKey.new(); e.physical_keycode = KEY_R; e.keycode = KEY_R; e.pressed = v; Input.parse_input_event(e); await process_frame; await process_frame
func _initialize() -> void:
	Relais.coupe = true; m = load("res://main.tscn").instantiate(); root.add_child(m); await process_frame; await process_frame; s = m.skier
	m.chrono.save = false; m.monde.save = false; m.figures.save = false; m.slalom.save = false; m._menu("free"); await process_frame
	var l: Dictionary = m.chrono.lines.filter(func(x): return x.name == "Cachette")[0]; var haut := Vector3(l.p[0].x, 0, l.p[0].y)
	var h := func(q: Vector2) -> float: return m.core.height(q.x, q.y)
	var pts: Array = m.lifts.map(func(x): return x.top); pts.sort_custom(func(a, b): return h.call(a) > h.call(b)); var sommet: Vector2 = pts[0]
	m._spawn_at(sommet); var chez: Vector3 = m.home_spot[0]; await process_frame
	await passe(l); dit(not m.chrono.live.is_empty(), "chrono de Cachette lancé en passant"); await tape(); dit(loin(chez) < 15.0, "départ plus haut, R en pleine piste : à %d m du départ choisi" % loin(chez))
	await passe(l); s._crash("Chute"); await process_frame; await tape(); dit(loin(chez) < 15.0 and s.crash_t <= 0.0, "R pendant une chute : à %d m" % loin(chez))
	await passe(l); await finit(l); dit(not m.chrono.retry.is_empty() and not m.chrono.shown.info.contains("recommencer"), "arrivée : pas de « R : recommencer »"); await tape(); dit(loin(chez) < 15.0, "R à l'arrivée : à %d m" % loin(chez))
	m._start_race(l); dit(m.hud_msg.text.contains("Or ") and not m.hud_msg.text.contains("Départ"), "piste choisie : ses temps, une fois"); chez = m.home_spot[0]; await passe(l); await tape(); dit(loin(chez) < 15.0 and m.hud_msg.text == "", "piste choisie sur le plan : R la refait, sans rien redire")
	await passe(l); await finit(l); dit(m.chrono.shown.info.contains("recommencer"), "arrivée : « R : recommencer »"); await tape(); dit(loin(chez) < 15.0 and m.hud_msg.text == "", "R à l'arrivée la refait")
	m._spawn_at(l.p[-1]); await process_frame; await passe(l); await tape(); dit(loin(haut) < 90.0, "départ choisi plus bas : R refait la piste (%d m de son début)" % loin(haut))
	print("RETOUR : %d défaut" % mal); m.queue_free(); quit(int(mal > 0))
