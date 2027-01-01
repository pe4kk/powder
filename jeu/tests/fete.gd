extends SceneTree
# fete.gd : la jauge d'élan et la fête des figures. Niveaux, taille et place du nom, accord joué, jauge qui monte, bat, s'efface ; chute, menu, chrono
var bad := 0; var m; var s: Skier
func _ok(b: bool, t: String) -> void: print("FETE %s %s" % ["ok " if b else "NON", t]); if not b: bad += 1
func _hud(sec: float) -> void: for i in roundi(sec * 60.0): m._update_hud(1.0 / 60.0)
func _son() -> String:
	var o := ""
	for p in m.audio._pool: if p.playing and p.stream.resource_path.contains("bravo"): o = p.stream.resource_path.get_file().get_basename()
	return o
func _fig(demi: int, fl: int, g := [], sw := false) -> void:
	for p in m.audio._pool: p.stop()
	m.audio._when.clear(); s._demi = demi; s._flips = -TAU * fl; s.grabs = {}; for k in g: s.grabs[k] = 0.6
	s._sw0 = sw; s._travers = false; var j := {"t": 2.4, "d": 26.0, "spin": 0.0, "clean": true, "net": 0.8, "trick": s.trick()}; s._bonus(j); m._jumped(j)
func _initialize() -> void:
	m = load("res://main.tscn").instantiate(); root.add_child(m); await process_frame; m.set_process(false); m.set_physics_process(false); m.menu.close(); m.menu.visible = false; m.map_view.visible = false; s = m.skier; m.figures.save = false; m.monde.save = false; m.figures.points = 3; m.audio.muted = false
	s.place(s.pos.x, s.pos.z, 0.0); _hud(1.0); _ok(not m.jauge.visible, "pas d'élan : pas de jauge")
	var avant := -1; var tav := 0
	for e in [["180", 1, 0, [], false, 0], ["360", 2, 0, [], false, 0], ["Backflip", 0, 1, [], false, 1], ["720", 4, 0, [], false, 1], ["1080", 6, 0, [], false, 2], ["Double Cork 720", 4, 2, [], false, 3], ["Triple Cork 1440", 8, 3, [], false, 4], ["Quad Cork 1800", 10, 4, [1], true, 5], ["2160", 12, 0, [1, 2], true, 4], ["Sextuple Cork 2160", 12, 6, [], false, 5], ["Septuple Cork 360", 2, 7, [], false, 6], ["Septuple Cork 2520", 14, 7, [], false, 6], ["Sextuple Cork 2160", 12, 6, [1], true, 6], ["Octuple Backflip", 0, 8, [], false, 6], ["11x Cork 3960", 22, 11, [], false, 6], ["2880", 16, 0, [], false, 4]]:
		m.figures.points = 2500; s.elans.clear(); s._faites.clear(); _fig(e[1], e[2], e[3], e[4]); var son := _son(); _hud(0.5); var ta: int = m.hud_fig.get_theme_font_size("font_size")
		var att := "bravo_%d" % e[5] if e[5] > 0 else ""
		_ok(m.hud_fig.text == e[0] and m._fig_n == e[5] and (son == att) and m.hud_fig.visible and ta >= tav, "%-17s niveau %d, lettres %d, « %s », accord %s" % [m.hud_fig.text, m._fig_n, ta, m.hud_sous.text, son if son != "" else "aucun"])
		_ok(absf(m.hud_fig.position.x + m.hud_fig.size.x * 0.5 - m.ui.size.x * 0.5) < 3.0 and (e[4] == m.hud_sous.text.begins_with("Switch")), "    centré, largeur %d" % m.hud_fig.size.x); tav = ta if e[5] < 4 else 0
	s.elans.clear(); _fig(0, 0, [1]); _ok(m.hud_fig.text == "Mute" and not m.hud_sous.text.contains("Mute"), "grab seul : « %s », « %s »" % [m.hud_fig.text, m.hud_sous.text])
	s.elans.clear(); m.jauge.plein = 0.0; s.elan_k = 1.0; _fig(2, 1); s._elan_step(0.2); _hud(1.0); var p1: float = m.jauge.plein; _ok(absf(p1 * Skier.ELAN_PLEIN - 0.02) < 0.002 and s.elan_total() > 0.03, "la jauge dit le gain du moment (%.3f), pas le total promis (%.3f)" % [p1 * Skier.ELAN_PLEIN, s.elan_total()]); _fig(4, 2); for i in 360: s._elan_step(1.0 / 120.0)
	_hud(1.0); _ok(m.jauge.visible and m.jauge.plein > p1 + 0.05 and absf(m.jauge.plein * Skier.ELAN_PLEIN - s.elan_total()) < 0.003, "la jauge monte : %.2f puis %.2f" % [p1, m.jauge.plein])
	for i in 120 * 9 - 360: s._elan_step(1.0 / 120.0)
	_hud(0.1); _ok(m.jauge.parts.size() == 2 and absf(m.jauge.parts[1][1] - 0.55) < 0.02, "après 9 s, il reste %.2f du temps" % m.jauge.parts[1][1]); _fig(2, 0); _hud(0.1); _ok(m.jauge.parts.size() == 3 and m.jauge.parts[0][1] > 0.95 and absf(m.jauge.parts[2][1] - 0.545) < 0.02, "une figure de plus ne relance pas les autres")
	for i in 120 * 12: s._elan_step(1.0 / 120.0)
	_hud(1.0); _ok(m.jauge.parts.size() == 1 and m.jauge.visible, "chacune s'en va à son heure")
	m.menu.visible = true; _hud(0.1); _ok(not m.jauge.visible and not m.hud_fig.visible and not m.hud_sous.visible, "cachée sous le menu"); m.menu.visible = false
	m.chrono.shown = {"title": "Cachette", "time": 42.31, "info": "", "k": 0.4, "hot": 0, "diff": "easy"}; _hud(1.0); _ok(m.hud_title.text == "Cachette" and m.jauge.position.y > m.hud_panel.position.y + m.hud_panel.size.y, "sous le chrono (%d)" % m.jauge.position.y); m.chrono.shown = {}; _hud(1.0); _ok(m.jauge.position.y < 50.0, "remonte ensuite")
	s._crash("essai"); _hud(1.0); _ok(not m.jauge.visible, "chute : plus de jauge")
	s.crash_t = 0.0; m.figures.points = 1990; _fig(4, 2); _ok(_son() == "", "un nouveau rang garde son propre son")
	print("FETE bilan : %d défauts" % bad); quit()
