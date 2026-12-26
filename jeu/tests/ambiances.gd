extends SceneTree
# la montagne selon l'endroit (scripts/ambiances.gd), en temps accéléré : toutes les pistes parcourues à 40 km/h, puis une heure à l'arrêt dans quatre lieux.
# ambiances i/n : une piste sur n (ambiances 0/4 suffit d'ordinaire ; tout : environ 2 min sur une machine chargée).
# Vérifie : un seul lieu à la fois, silence entre deux lieux, jamais plus fort que prévu, bruits rares vraiment rares, jamais deux ensemble.
const DT := 1.0 / 30.0
var m; var li; var t := 0.0; var fautes := 0; var evts := {}; var fin := 0.0; var temps := {}; var chang := 0; var avant := ""; var fort := 0.0; var dernier := -99.0; var court := 1e9
func _initialize() -> void:
	m = load("res://main.tscn").instantiate(); root.add_child(m); await process_frame; await process_frame
	m.set_process(false); li = m.audio.lieux; var s: Skier = m.skier; var n := 0
	var a := OS.get_cmdline_user_args(); var part: Array = a[0].split("/") if a.size() > 0 else ["0", "1"]; var num := 0
	for p in m.features.pistes:
		num += 1
		if num % int(part[1]) != int(part[0]): continue
		var l: Array = p.pts.duplicate(); if l.size() < 6 or not m.core.inside(l[0][0], l[0][1], 75.0): continue
		if m.core.height(l[0][0], l[0][1]) < m.core.height(l[-1][0], l[-1][1]): l.reverse()
		n += 1
		for i in l.size() - 1:
			var d := Vector2(l[i][0], l[i][1]); var b := Vector2(l[i + 1][0], l[i + 1][1]); var L := d.distance_to(b); if not m.core.inside(b.x, b.y, 75.0): break
			for k in ceili(L / 11.0 / DT): _pas(d.lerp(b, k * 11.0 * DT / L), 11.0)
	var mn := t / 60.0; print("AMBIANCES %d pistes, %.0f min de ski : lieux %s, %.1f changements par minute, durée la plus courte %.1f s, bruits rares %s" % [n, mn, temps.keys().map(func(k): return "%s %.0f %%" % [k if k != "" else "rien", 100.0 * temps[k] / t]), chang / mn, court, evts])
	for q in [["terrasse", Vector2(-1085, 2183)], ["forêt", Vector2(-1018, -484)], ["remontée", Vector2(915.8, 878)], ["sommet", Vector2(3859, 4022)]]:
		evts = {}; temps = {}; var t0 := t; avant = ""
		while t < t0 + 3600.0: _pas(q[1], 0.0)
		print("AMBIANCES une heure à l'arrêt, %s : lieu %s, bruits rares %s" % [q[0], temps.keys(), evts])
	print("AMBIANCES volume le plus fort %.2f ; %d faute(s)" % [fort, fautes]); quit(1 if fautes > 0 else 0)

func _pas(p: Vector2, v: float) -> void:
	var s: Skier = m.skier; t += DT; s.pos = Vector3(p.x, m.core.height(p.x, p.y), p.y); s.vel = Vector3(v, 0, 0); var cam := s.pos + Vector3(0, 3, 0); var arbres := 0.0
	if int(t / 0.4) != int((t - DT) / 0.4):
		for a in 6: if s.forest.nearest(p.x + cos(a * 1.05) * 9.0, p.y + sin(a * 1.05) * 9.0, 7.0).i >= 0: arbres += 1.0 / 6.0
		m.audio._trees_goal = arbres
	m.audio._trees = move_toward(m.audio._trees, m.audio._trees_goal, DT * 0.8); var st: Station = m.station; st._t += DT; st.lift_near = 1e9
	for l in st.lines:
		if cam.clamp(l.box.position, l.box.end).distance_to(cam) < 90.0: for q in l.knots: st.lift_near = minf(st.lift_near, cam.distance_to(q))
	if li._evt.playing and t > fin: li._evt.stop()
	var jouait: bool = li._evt.playing; var saut: bool = li._cam.distance_to(cam) > 60.0; var ici: String = li.ici; var part: float = li.part; var son: AudioStream = li._evt.stream
	li.update(DT, s, false, false, st.lift_near, m.audio._trees, cam)
	if li.ici != ici:
		chang += 1; if part > 0.05 and not saut: _faute("passe de %s à %s sans s'éteindre (%.2f)" % [ici, li.ici, part])
		if ici != "" and not saut and li.ici != "": court = minf(court, t - dernier)
		dernier = t
	temps[li.ici] = temps.get(li.ici, 0.0) + DT
	var a: bool = not li._voix.stream_paused; var b: bool = not li._cable.stream_paused; if a and b: _faute("terrasse et remontée ensemble")
	if (a or b) and li._evt.playing: _faute("un bruit rare par-dessus %s" % li.ici)
	for q in [li._voix, li._cable, li._evt] + li._galets: if q.playing and not q.stream_paused: fort = maxf(fort, db_to_linear(q.volume_db)); if db_to_linear(q.volume_db) > 0.41: _faute("trop fort")
	if li._evt.playing and (not jouait or li._evt.stream != son):
		if jouait: _faute("deux bruits rares ensemble")
		var nom: String = li._evt.stream.resource_path.get_file().split("_")[0]; evts[nom] = evts.get(nom, 0) + 1; fin = t + li._evt.stream.get_length() / li._evt.pitch_scale
func _faute(q: String) -> void:
	fautes += 1
	if fautes < 8: print("AMBIANCES faute à %.1f s : %s" % [t, q])
