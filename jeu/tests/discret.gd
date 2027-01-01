extends SceneTree
# discret.gd : l'écran ne dit que l'utile. Règle (2027-01-01) : jamais ce que le joueur voit, sait ou vient de choisir ; les touches, aux cinq premières parties seulement.
var m; var s: Skier; var mal := 0
func ok(v: bool, t: String) -> void: print("DISCRET %s  %s" % ["ok    " if v else "DÉFAUT", t]); mal += int(not v)
func vide() -> void: m._message("", 0.0); m._tell("", 0.0)
func dit() -> String: return (m.hud_msg.text + "|" + (m.hud_found.text if m._find_t > 0.0 else "")).replace("\n", " / ")
func chute(t: String) -> String:
	m._restart(true); vide(); s.safe = 0.0; s._crash(t); for i in 3: await process_frame
	return dit()
func _initialize() -> void:
	Relais.coupe = true; m = load("res://main.tscn").instantiate(); root.add_child(m); for i in 3: await process_frame
	s = m.skier; m.chrono.save = false; m.monde.save = false; m.figures.save = false; m.slalom.save = false; m._menu("free"); m._first_run = false; await process_frame
	m._neuf = false
	for t in ["Sapin !", "Rocher !", "Collision !", "Filet !"]: var r: String = await chute(t); ok(r == "|", "chute « %s » : « %s »" % [t, r])
	for t in ["Salto trop court !", "Réception de travers", "Perte de carre !", "Secoué par les bosses !"]: var r: String = await chute(t); ok(r == t + "|", "chute « %s » : « %s »" % [t, r])
	m._restart(true); vide(); s.switch = true; var vu := ""
	for i in 60 * 6:
		if s.crash_t > 0.0: m._restart(true); s.switch = true
		await process_frame
		if m.hud_msg.text != "" and not m.hud_msg.text in ["Réception de travers", "Perte de carre !"]: vu = m.hud_msg.text
	ok(vu == "", "six secondes en arrière : « %s »" % vu)
	vide(); s.events.append("edgewarn"); s.events.append("assis"); await process_frame; ok(dit() == "|", "carres, siège, joueur habitué : « %s »" % dit())
	m._neuf = true; s.events.append("assis"); await process_frame; ok("Espace" in dit(), "siège, première partie : « %s »" % dit()); m._neuf = false
	var b: Vector2 = m.lifts[0].bottom; vide(); m._restart(true); s.place(b.x, b.y, 0.0); s.vel = Vector3.ZERO; for i in 5: await process_frame
	ok(m._at_lift >= 0 and dit() == "|E : " + m.lifts[m._at_lift].name, "au pied d'une remontée : « %s »" % dit())
	vide(); m._restart(); ok(dit() == "|", "touche R : « %s »" % dit())
	vide(); m._spawn_at_lift(0); ok(dit() == "|", "arrivée en haut : « %s »" % dit())
	vide(); var l: Dictionary = m.chrono.lines.filter(func(x): return x.name == "Cachette")[0]; m._start_race(l); ok(dit().begins_with("Or "), "départ d'une piste : « %s »" % dit())
	vide(); m._start_race(l); ok(dit() == "|", "la même, refaite : « %s »" % dit())
	vide(); m._new_tricks(PackedStringArray([Figures.LIST[3][0]])); ok(dit().begins_with("|Nouvelle figure") and dit().count("·") == 1, "nouvelle figure : « %s »" % dit())
	vide(); m._new_tricks(PackedStringArray([Figures.EXPLOITS[0][0]])); ok(dit().begins_with("|Exploit"), "exploit : « %s »" % dit())
	vide(); m._found(m.monde.places[0], 3, 80); ok(not "découvert" in dit(), "lieu : « %s »" % dit())
	print("DISCRET : %d défaut" % mal); m.queue_free(); quit(int(mal > 0))
