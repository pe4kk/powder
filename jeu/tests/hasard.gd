extends SceneTree
# hasard.gd graine [images] : un joueur qui tape n'importe quoi (clavier AZERTY, souris, molette, manette) dans tous les écrans et tous les états ;
# à chaque image : aucune erreur de script, montagne affichée dès que le plan est fermé, jeu jamais figé sans raison, chrono, portes et damiers à leur place, touches jamais coincées
class Guet extends Logger:
	var n := 0; var last := {}
	func _log_error(f: String, file: String, line: int, code: String, why: String, _e: bool, type: int, bt: Array[ScriptBacktrace]) -> void:
		if code.contains("leaked") or type == Logger.ERROR_TYPE_WARNING: return
		n += 1; var k := "%s:%d %s %s %s" % [file.get_file(), line, f, code, why]
		if not last.has(k): last[k] = bt[0].format() if bt.size() > 0 else ""
var m; var guet := Guet.new(); var bad := {}; var held := {}; var hist := []; var seen := {}; var fixe := 0; var pos0 := Vector3.ZERO; var t0 := 0.0
const KEYS := [KEY_LEFT, KEY_RIGHT, KEY_UP, KEY_DOWN, KEY_SPACE, KEY_ESCAPE, KEY_M, KEY_R, KEY_T, KEY_E, KEY_C, KEY_N, KEY_ENTER, KEY_TAB, KEY_PAGEUP, KEY_PAGEDOWN, KEY_F11, KEY_Q, KEY_D, KEY_Z, KEY_S, KEY_BACKSPACE]
const AZERTY := {KEY_Q: KEY_A, KEY_A: KEY_Q, KEY_Z: KEY_W, KEY_W: KEY_Z}
func key(k: int, down: bool) -> void:
	var e := InputEventKey.new(); e.keycode = k; e.physical_keycode = AZERTY.get(k, k); e.pressed = down; Input.parse_input_event(e)
func pad(b: int, down: bool) -> void: var e := InputEventJoypadButton.new(); e.button_index = b; e.pressed = down; Input.parse_input_event(e)
func axe(a: int, v: float) -> void: var e := InputEventJoypadMotion.new(); e.axis = a; e.axis_value = v; Input.parse_input_event(e)
func mouse(p: Vector2, b := 0, down := false) -> void:
	var e: InputEventMouse
	if b == 0: e = InputEventMouseMotion.new(); e.button_mask = 1 if held.has("souris") else 0
	else: e = InputEventMouseButton.new(); e.button_index = b; e.pressed = down
	e.position = p; e.global_position = p; root.push_input(e, true)
func roule(p: Vector2, b: int) -> void: mouse(p, b, true); mouse(p, b, false)
func bascule(k) -> void:
	if held.has(k): held.erase(k)
	else: held[k] = true
func faute(t: String) -> void:
	if not bad.has(t): bad[t] = [0, hist.slice(-9).duplicate()]
	bad[t][0] += 1
func lache() -> void:
	for k in held:
		if k is int: key(k, false)
		elif k is String and k.begins_with("b"): pad(int(k.substr(1)), false)
		elif k is String and k.begins_with("a"): axe(int(k.substr(1)), 0.0)
	held.clear()
func coince() -> void: for n in InputMap.get_actions(): if Input.is_action_pressed(n): faute("touche restée enfoncée : " + n)
func bouton() -> String:
	var l: Array = m.menu.boutons().filter(func(b): return b is Button and not b.disabled); if l.is_empty(): return ""
	var b: Button = l.pick_random(); var t := b.text; b.pressed.emit(); return "bouton « %s »" % t
func rare(s: Skier) -> String:
	var act := ""
	match randi() % 8:
		0: var cl: Dictionary = m.chrono.lines.pick_random(); act = "course " + cl.name; m._start_race(cl)
		1: var l: Dictionary = m.lifts.filter(func(e): return not e.has("line")).pick_random(); act = "pied de " + str(l.name); s.place(l.bottom.x, l.bottom.y, randf() * TAU); m._snap_view()
		2: act = "chute"; if s.crash_t <= 0.0: s._crash("Chute")
		3: var k: Dictionary = m._kicks.pick_random(); act = "tremplin"; s.place(k.x - sin(k.yaw) * 15.0, k.z - cos(k.yaw) * 15.0, k.yaw); s.vel = Vector3(sin(k.yaw), 0, cos(k.yaw)) * 20.0
		4: act = "bord"; s.place(m.core.cx + m.core.half - Skier.EDGE - 3.0, m.core.cz + randf_range(-3000, 3000), PI / 2)
		5:
			if m.slalom.state == "run": act = "fin du slalom"; m.slalom.next = m.slalom.gates.size() - 1; var f: Dictionary = m.slalom.gates[-1]; var q: Vector2 = f.c - f.d * 8.0; s.place(q.x, q.y, atan2(f.d.x, f.d.y)); s.vel = Vector3(f.d.x, 0, f.d.y) * 15.0; m.slalom._prev = q
			elif not m.chrono.live.is_empty(): act = "fin de course"; var lv: Dictionary = m.chrono.live[-1]; var f: Array = lv.line.b; var q: Vector2 = f[0] - f[1] * 6.0; lv.k = lv.line.s1 - 2; s.place(q.x, q.y, atan2(f[1].x, f[1].y)); s.vel = Vector3(f[1].x, 0, f[1].y) * 15.0; m.chrono._prev = q
		6:
			var st: Station = m.station; var tl: Dictionary = st.lines.filter(func(e): return e.has("places") and e.mms.size() == 5 and not e.tram).pick_random(); var i := randi() % int(tl.n); var x := fposmod(st.abscisse(tl, i, 0.0), tl.len)
			if x > 15.0 and x < tl.half - 5.0:
				var d := (st.cable(tl, x + 0.5) - st.cable(tl, x - 0.5)).normalized(); var f := Vector3(d.x, 0, d.z).normalized(); var fr: Array = Station.LIBRES[tl.places][st.occupe(i)]
				var q := st.cable(tl, x) + Vector3(f.z, 0, -f.x) * st.place_x(tl, fr[0]) + f * Station.PIEDS.z + Vector3(0, Station.PIEDS.y, 0); s.place(q.x, q.z, atan2(f.x, f.z)); s._take_off(); s.pos = q; s.vel = d * tl.speed
				act = "siège : %s" % s._assoir(1.0 / 120.0, {"jump": false})
		7: act = "écran d'accueil"; if not m.map_view.visible: m._menu("home")
	return act
func etat() -> String: return ("menu " + m.menu.page) if m.menu.visible else ("plan" if m.map_view.visible else "") + (" slalom " + m.slalom.state if m.slalom.state != "off" else "") + (" chute" if m.skier.crash_t > 0.0 else " assis" if not m.skier.assis.is_empty() else " en l'air" if not m.skier.grounded else " au sol") + (" course" if not m.chrono.live.is_empty() else "") + (" test" if m.bench.on else "")
func voir() -> void:
	var s: Skier = m.skier; var c: Chrono = m.chrono; var st: String = m.slalom.state; var fige: bool = m.menu.visible or m.map_view.visible or st == "count" or m.rejeu.on()      # « revoir son saut » : le jeu attend
	if m.aisance._coupe != m.map_view.visible: faute("montagne coupée %s, plan ouvert %s" % [m.aisance._coupe, m.map_view.visible])
	if m.map_view.visible and m.menu.visible: faute("plan et menu ouverts ensemble")
	if m.menu.visible != (m.menu.page != ""): faute("page du menu « %s », visible %s" % [m.menu.page, m.menu.visible])
	if not s.pos.is_finite() or not s.vel.is_finite() or not m.camera.global_position.is_finite(): faute("position invalide")
	if not fige:
		fixe = fixe + 1 if s.t == t0 else 0
		if fixe > 3: faute("jeu figé sans raison : " + etat())
	elif s.pos.distance_to(pos0) > 0.01 and hist.size() > 0 and fixe == -1 and s.t != t0: faute("le skieur bouge pendant : " + etat())
	fixe = -1 if fige else maxi(fixe, 0)
	t0 = s.t; pos0 = s.pos
	if m.slalom.visible != (st != "off"): faute("portes du slalom visibles %s, état %s" % [m.slalom.visible, st])
	if m.crowd.quiet != (st != "off"): faute("skieurs calmes %s, slalom %s" % [m.crowd.quiet, st])
	if c.visible != (st == "off"): faute("lignes du chrono visibles %s, slalom %s" % [c.visible, st])
	for k in c._ends: if c._ends[k].visible and k != c._last and not c.live.any(func(r): return r.line.name == k): faute("damier d'arrivée resté : " + k)
	if not m.run.is_empty() and not m.run.has("time"): faute("descente sans chrono : %s" % m.run)
	if c.sounds.size() > 6: faute("sons du chrono jamais joués")
	if st == "off" and not fige and m.run.is_empty(): faute("à ski, mais descente non suivie (ni chrono, ni étoiles, ni remontées)")
func _initialize() -> void:
	Relais.coupe = true
	OS.add_logger(guet); var a := OS.get_cmdline_user_args(); var g := int(a[0]) if a.size() > 0 else 1; seed(g); var total := int(a[1]) if a.size() > 1 else 6000
	m = load("res://main.tscn").instantiate(); root.add_child(m); await process_frame; var s: Skier = m.skier; var o0 := 0; var n0 := 0; var mem := 0; var hz := RandomNumberGenerator.new(); hz.seed = g; var rs := {}
	var i := 0; var W := Vector2.ZERO
	while i < total:
		W = m.map_view.size; var r := hz.randf(); var act := ""
		if m.menu.visible: for b in m.menu.boutons(): if b is Button and b.text == "Quitter": b.disabled = true
		if r < 0.42: var k: int = KEYS.pick_random(); act = OS.get_keycode_string(k) + (" lâchée" if held.has(k) else ""); key(k, not held.has(k)); bascule(k)
		elif r < 0.52: var b: int = [0, 1, 2, 3, 4, 6, 9, 10, 11, 12, 13, 14].pick_random(); var k := "b%d" % b; act = "manette " + k; pad(b, not held.has(k)); bascule(k)
		elif r < 0.56: var x: int = [0, 1, 2, 3, 4, 5].pick_random(); var v: float = [0.0, 1.0, -1.0 if x < 4 else 0.6, 0.0].pick_random(); act = "axe %d = %.1f" % [x, v]; axe(x, v); held["a%d" % x] = true
		elif r < 0.70:
			if m.args.has("suivre"): print(i, " clic…")
			var p := Vector2(randf() * W.x, randf() * W.y); act = "clic %s" % p.round(); if held.has("souris"): mouse(p, 1, false)      # deux appuis sans relâcher : impossible en vrai, et le moteur plante
			mouse(p); mouse(p, 1, true); held["souris"] = true; await process_frame; voir()
			if randf() < 0.4: mouse(p + Vector2(randf_range(-200, 200), randf_range(-200, 200))); await process_frame
			if randf() < 0.9: mouse(Vector2(randf() * W.x, randf() * W.y) if randf() < 0.2 else p, 1, false); held.erase("souris")
		elif r < 0.74 and r >= 0.70: act = "molette"; for q in randi_range(1, 6): roule(W * 0.5 + Vector2(randf_range(-300, 300), randf_range(-300, 300)), [4, 5].pick_random())
		elif r >= 0.74 and r < 0.80: act = "tout lâché"; lache(); await process_frame; await process_frame; coince()
		elif r >= 0.80 and r < 0.90 and m.menu.visible: act = bouton()
		elif r >= 0.80 and r < 0.90 and not m.map_view.visible and not m.bench.on:      # un état rare : ligne de départ, pied de remontée, chute, saut, bord du domaine
			act = rare(s)
		elif r >= 0.97: act = "fenêtre"; root.size = [Vector2i(1280, 720), Vector2i(3840, 2160), Vector2i(1024, 768), Vector2i(2560, 1080), Vector2i(800, 1200)].pick_random()
		var w := act.get_slice(" ", 0); rs[w] = rs.get(w, 0) + 1
		if act != "": hist.append(act + " [" + etat() + "]"); if m.args.has("suivre"): print(i, " ", hist[-1])
		if hist.size() > 40: hist = hist.slice(-20)
		if m.bench.on and randf() < 0.05: hist.append("fin du test"); m.bench.place = 4; m.bench._t = 60.0      # le test de fluidité dure 40 s : on n'attend pas
		for q in ([1, 1, 2, 3, 5, 9, 20, 45] if randf() < 0.985 else [600]).pick_random():
			await process_frame; i += 1; voir(); seen[etat()] = seen.get(etat(), 0) + 1
		if guet.n > 0 and not bad.has("erreur"): bad["erreur"] = [1, hist.slice(-9).duplicate()]
		if o0 == 0 and i > total / 4: o0 = Performance.get_monitor(Performance.OBJECT_COUNT); n0 = Performance.get_monitor(Performance.OBJECT_NODE_COUNT); mem = OS.get_static_memory_usage()
	print("HASARD graine %d : %d images, %d états vus, %d fautes, %d erreurs ; objets %+d, nœuds %+d, mémoire %+.1f Mo entre le quart et la fin" % [g, i, seen.size(), bad.size(), guet.n, Performance.get_monitor(Performance.OBJECT_COUNT) - o0, Performance.get_monitor(Performance.OBJECT_NODE_COUNT) - n0, (OS.get_static_memory_usage() - mem) / 1048576.0])
	for b in bad: print("  FAUTE %s × %d\n      %s" % [b, bad[b][0], " > ".join(bad[b][1])])
	for e in guet.last: print("  ERREUR %s\n%s" % [e, guet.last[e]])
	if m.args.has("etats"): print(seen, "\n", " > ".join(hist), "\n", rs)
	quit()
