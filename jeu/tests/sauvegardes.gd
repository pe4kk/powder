extends SceneTree
# sauvegardes.gd cas : le jeu démarre, garde ce qui est lisible et réécrit proprement, quel que soit l'état des sauvegardes
# cas : vide, coupe, faux (mauvais types), vieux (anciennes versions), interrompu (coupure pendant l'écriture), relu (aller-retour)
# Écrit dans user:// : refuse de tourner sans un XDG_DATA_HOME à part.
const F := ["options", "monde", "chronos", "slalom", "figures", "snowpark", "kl"]
class Guet extends Logger:
	var n := 0
	func _log_error(_f: String, _file: String, _line: int, code: String, _why: String, _e: bool, type: int, _bt: Array[ScriptBacktrace]) -> void: if type == Logger.ERROR_TYPE_SCRIPT and not code.contains("leaked"): n += 1; print("  ERREUR ", code, " ", _why, " ", _file, ":", _line)
func put(nm: String, t: String) -> void: var f := FileAccess.open("user://%s.json" % nm, FileAccess.WRITE); f.store_string(t); f.close()
func _initialize() -> void:
	if OS.get_environment("XDG_DATA_HOME") == "": print("XDG_DATA_HOME absent : refusé"); quit(); return
	var g := Guet.new(); OS.add_logger(g); var cas: String = OS.get_cmdline_user_args()[0]; var mal := []
	for f in F: for e in ["", ".tmp"]: DirAccess.remove_absolute("user://%s.json%s" % [f, e])
	var gh := []; for i in 90: gh.append([10.0 + i, 1500.0, 20.0, 0.1, 0.0])
	var ok := {"options": {"volume": 0.4, "mood": 2, "cap": 60}, "monde": {"lieux": {"Le Grand Col": true}, "etoiles": {"1,2": true}}, "chronos": {"Cachette": {"time": 80.5, "splits": [20.0, 40.0, 60.0], "ghost": gh}}, "slalom": {"time": 99.0, "splits": [9.5], "ghost": gh, "gates": -1}, "figures": {"points": 2500, "figures": {"360": [3, 400]}}, "snowpark": {"record": 1200}, "kl": {"record": 151.25}}
	match cas:
		"vide": for f in F: put(f, "")
		"coupe": for f in F: var t := JSON.stringify(ok[f]); put(f, t.substr(0, t.length() * 2 / 3))
		"faux":
			put("options", '{"quality": null, "mood": 9, "volume": "fort", "sens": 0, "cap": 1, "trees": -4, "wear": 99, "lens": [], "cam": {}, "fps": "oui", "trees_v": null}'); put("monde", '{"lieux": ["Le Grand Col"], "etoiles": null}')
			put("chronos", '{"Cachette": {"splits": [1]}, "Arpette": 12, "Belvédère": {"time": "vite"}, "Mont-Blanc": {"time": 90, "ghost": [[1, 2], null], "splits": null}}'); put("slalom", '{"gates": %d, "ghost": 3}' % int(JSON.parse_string(FileAccess.get_file_as_string("res://data/ghost.json")).gates)); put("figures", '{"points": null, "figures": {"360": ["a", null], "180": 4}}'); put("snowpark", '{"record": "beaucoup"}'); put("kl", '{"record": [3]}')
		"vieux": put("options", '{"quality":2,"fps":false,"volume":0.8,"sens":1.0}'); put("chronos", '{"Cachette": {"time": 80.5, "splits": [20.0, 40.0]}}'); put("slalom", '{"time": 99.0, "gates": 12}'); put("figures", '{"points": 10}'); put("monde", '{"lieux": {}}')
		"interrompu": for f in F: put(f, ""); DirAccess.rename_absolute("user://%s.json" % f, "user://%s.json.tmp" % f); put(f, JSON.stringify(ok[f])); FileAccess.open("user://%s.json.tmp" % f, FileAccess.WRITE).store_string('{"lieux": {"Le Gr')
		"relu": for f in F: put(f, JSON.stringify(ok[f])); if f != "figures": DirAccess.rename_absolute("user://%s.json" % f, "user://%s.json.tmp" % f)      # disque coupé entre les deux gestes : il ne reste que la copie
	var m = load("res://main.tscn").instantiate(); root.add_child(m); await process_frame; var o: Dictionary = m.menu.opts
	if cas in ["interrompu", "relu"]:
		if o.volume != 0.4 or int(o.mood) != 2 or int(o.cap) != 60: mal.append("réglages perdus %s" % o)
		if not m.monde.found.has("Le Grand Col") or m.monde.taken.size() != 1: mal.append("lieux perdus")
		if m.chrono.best.get("Cachette", {}).get("time", 0.0) != 80.5: mal.append("records perdus")
		if m.figures.points != 2500 or m.figures.count().x != 1: mal.append("points perdus")
		if m.radar.record != 151.25: mal.append("record du radar perdu")
	elif cas == "vieux" and m.chrono.best.get("Cachette", {}).get("time", 0.0) != 80.5: mal.append("ancien record perdu")
	m.menu.open("options"); await process_frame
	for b in m.menu.boutons(): if b is Button and not b.text.begins_with("Retour") and not b.text.begins_with("Tester"): b.pressed.emit()      # chaque réglage tourné d'un cran, et enregistré
	m.menu.opts.elan_libre = 0; m._apply_options()      # sans limite d'élan, les temps ne sont pas gardés : c'est voulu
	m.menu.open("carnet"); await process_frame; m.menu.open("figures"); await process_frame; m.menu.open("pause", {"feats": m._feats()}); await process_frame; m.menu.close(); m._toggle_map(true); await process_frame; m._toggle_map(false)
	m._start_race(m.chrono.lines.filter(func(l): return l.name == "Cachette")[0])
	for i in 400: await process_frame
	m._menu("slalom"); for i in 300: await process_frame
	m._gain(100); m.figures._add(["360"], 100); m.figures.flush(); m.monde.found["Essai"] = true; m.monde.flush(); m.slalom._finish(); await process_frame
	var p: Dictionary = m._park; m._park = {"on": true, "pts": 5000, "n": 2, "out": 9.0}; m._park_step(0.1)
	m.chrono._done({"line": m.chrono.lines[0], "time": 50.0, "falls": 0, "vmax": 10.0, "jumps": 0, "style": 0, "splits": [1.0], "rec": gh}, {}); m.chrono._flush()
	m.radar._prev = Radar.HAUT + Radar.SENS * 99.9; m.radar._t = 1.0; m.skier.pos = Vector3((Radar.HAUT + Radar.SENS * 100.5).x, 2360.0, (Radar.HAUT + Radar.SENS * 100.5).y); m.skier.crash_t = 0.0; m.skier.assis = {}; m.radar.step(0.01, m.skier)
	for f in F:
		var j = JSON.parse_string(FileAccess.get_file_as_string("user://%s.json" % f)); if not j is Dictionary or j.is_empty(): mal.append(f + " mal réécrit")
		if FileAccess.file_exists("user://%s.json.tmp" % f): mal.append(f + " : copie restée")
	print("SAUVEGARDE %s : %s" % [cas, "ok" if mal.is_empty() and g.n == 0 else "DÉFAUT %s, %d erreurs" % [mal, g.n]]); quit()
