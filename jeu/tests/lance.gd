extends "res://tests/humain.gd"
# lance.gd part/parts [--ecrire=fichier] [--piste=A,B] : ce que fait gagner une ligne de départ franchie déjà lancé. Le même skieur au clavier, quatre essais par vitesse, chronométré sur les 420 premiers mètres. « python3 tools/pose_lance.py dossier » le range dans data/chronos.json (« lance »). À refaire avec les médailles
const M := 70                            # points de 6 m
func _initialize() -> void:
	Relais.coupe = true; m = load("res://main.tscn").instantiate(); root.add_child(m); await process_frame
	m.set_process(false); m.menu.close(); var s: Skier = m.skier; var c: Chrono = m.chrono; c.save = false; c.guide = {}
	var part := OS.get_cmdline_user_args()[0].split("/"); var out := {}; var only: String = m.args.get("piste", ""); var toutes := c.lines.duplicate()
	for li in toutes.size():
		var l: Dictionary = toutes[li].duplicate(); l.erase("bos")
		if li % int(part[1]) != int(part[0]) or only != "" and not only.split(",").has(l.name.replace(" ", "_")): continue
		if l.s1 - l.s0 > M: l.s1 = l.s0 + M; l.b = c._gate(l.p, l.s1); l.b[2] = float(l.b[2]) + 25.0
		c.lines = [l]; var res := []
		for v in [0.0, 60.0, 80.0, 100.0]:
			var ts := []; var vs := []
			for sd in 4:
				c.best = {}; var k: int = maxi(0, l.s0 - (4 if v == 0.0 else 1)); var p: PackedVector2Array = l.p.slice(k); var d := p[1] - p[0]
				m._depart(Vector3(p[0].x, 0, p[0].y), atan2(d.x, d.y)); c._pres_de = Vector2(1e6, 0); if v > 0.0: s.vel = Vector3(d.x, 0, d.y).normalized() * v / 3.6
				s.events.clear(); var r := human(s, p, "foret" if l.has("glade") else "souple", sd + 3, 110.0, c, l)
				if r.end != "ok" or not c.best.has(l.name): continue
				var g: Array = c.best[l.name].ghost; ts.append(r.t); vs.append(Vector2(g[0][0], g[0][2]).distance_to(Vector2(g[3][0], g[3][2])) / 0.75 * 3.6)
			ts.sort(); vs.sort()
			if ts.size() > 1: res.append([snappedf(vs[vs.size() / 2], 0.1), snappedf((ts[(ts.size() - 1) / 2] + ts[ts.size() / 2]) * 0.5, 0.01)])
		out[l.name] = res; print("LANCE %-28s %s" % [l.name, res])
	if m.args.has("ecrire"): FileAccess.open(m.args["ecrire"], FileAccess.WRITE).store_string(JSON.stringify(out))
	c.lines = toutes; quit()
