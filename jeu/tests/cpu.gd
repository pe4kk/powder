extends SceneTree
# cpu.gd : temps processeur d'une image (sans dessin), à quatre endroits, le skieur descendant seul 6 s ; puis le coût de chaque fonction appelée à chaque image.
#   tests/banc.sh cpu [--ips=15]   (images par seconde simulées : à 15, trois à huit pas de physique par image)
const PLACES := [["piste", 377.0, 807.0, -1.75], ["forêt dense", 154.0, -1345.0, 0.0], ["station", -560.0, -560.0, -2.6], ["poudreuse", 690.0, 390.0, -1.0]]
func _initialize() -> void:
	var m = load("res://main.tscn").instantiate(); root.add_child(m); await process_frame; m.menu.close()
	if m.args.has("qualite"): m.menu.opts.quality = int(m.args.qualite); m._apply_options()
	m.set_process(false); m.bench.core = m.core; m.bench.skier = m.skier; m.bench.place = 0; m.bench.on = true; m.bench.set_process(false)
	var dt := 1.0 / float(m.args.get("ips", "30"))
	for p in PLACES:
		m._depart(Vector3(p[1], 0, p[2]), p[3]); var t := PackedFloat32Array(); var fn := {}
		for i in int(6.0 / dt):
			m.bench._t += dt; var a := Time.get_ticks_usec(); m._process(dt); t.append((Time.get_ticks_usec() - a) / 1000.0)
			if i % 6 == 0:
				for e in [["8 pas de physique", func(): for k in 8: m.skier.step(1.0 / 120.0, m.bench.input())], ["skieurs", m.crowd.update.bind(0.033, m.skier.pos)], ["corps", m._update_body.bind(0.033)], ["caméra", m._update_camera.bind(0.033, false)], ["sapins", m.forest.see_through.bind(m.camera.position, m.v_pos + Vector3(0, 0.7, 0))],
					["neige", m._update_snow_fx], ["interface", m._update_hud.bind(0.033)], ["station", m.station.update.bind(0.033, m.camera.position)], ["ombre", m._shade.bind(0.033)], ["terrain", m.terrain.update.bind(m.camera.position)], ["objets", m._objects.bind(0.033)], ["bord", m._edge.bind(0.033)], ["trajet", m._track_run.bind(0.033)], ["son", m.audio.update.bind(0.033, m.skier, false, 1e9, m.crowd.who, m.camera.position)], ["vent", m.forest.nearest.bind(m.skier.pos.x, m.skier.pos.z, 3.2)]]:
					var b := Time.get_ticks_usec(); e[1].call(); fn[e[0]] = fn.get(e[0], 0.0) + (Time.get_ticks_usec() - b) / 1000.0
			await process_frame
		var s := t.duplicate(); s.sort(); var sum := 0.0
		for v in s: sum += v
		var n := ceili(t.size() / 6.0); var o := ""
		var keys := fn.keys(); keys.sort_custom(func(x, y): return fn[x] > fn[y])
		for k in keys: o += "%s %.2f · " % [k, fn[k] / n]
		print("CPU %-12s moyenne %.2f ms, médiane %.2f, pic %.1f   |  %s" % [p[0], sum / s.size(), s[s.size() / 2], s[-1], o])
	quit()
