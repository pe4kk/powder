extends SceneTree
# test_fluidite.gd --fps=20 [--n=6] [--graine=1] (lancer avec « --fixed-fps 20 » avant « -s », voir DESSUS dans banc.sh, ou à la main) : les cinq descentes de « Tester la fluidité », vraie boucle du jeu, à-coup de chargement compris.
# --place=1 --biais=-0.6,-0.3,0,0.3 : cherche de quel côté passer
# Le skieur du test ne doit jamais tomber ni rester coincé : la mesure serait fausse (corps au sol, caméra arrêtée)
func _initialize() -> void:
	Relais.coupe = true; MemoireNeige.coupe = true
	var m = load("res://main.tscn").instantiate(); root.add_child(m); await process_frame; root.disable_3d = true; m.slalom.save = false; m.chrono.save = false
	m._menu("resume"); m.menu.visible = false; await process_frame
	var s: Skier = m.skier; var b: Bench = m.bench; b.skier = s; seed(int(m.args.get("graine", 1)))
	b._ouvre(); b.set_process(false); var fps := float(m.args.get("fps", 20)); var mal := 0; var par := {}; var tours := int(m.args.get("n", 6))
	var seul := int(m.args.get("place", -1)); var essais: Array = Array(String(m.args.biais).split(",")).map(func(x): return float(x)) if m.args.has("biais") else [null]
	for tour in tours * essais.size():
		var bi = essais[tour % essais.size()]
		for q in 5:
			if seul >= 0 and q != seul: continue
			if bi != null: Bench.BIAIS[q] = bi
			b.place = q - 1; b._next(); b._t = randf() * 0.6; var avant := false; var t := 0.0; var lent := 0.0; var chemin := 0.0; var p0 := s.pos; var chocs := 0; var vmax := 0.0
			while t < Bench.WARM + Bench.LAST:
				await process_frame; t += 1.0 / fps; b._t += 1.0 / fps; chemin += s.pos.distance_to(p0); p0 = s.pos; vmax = maxf(vmax, s.speed()); chocs += int("bump" in s.events)
				lent = lent + 1.0 / fps if s.speed() < 2.0 and t > 1.5 else 0.0
				if lent > 1.0: lent = -99.0; mal += 1; par[bi] = par.get(bi, 0) + 1; print("FLUIDITÉ DÉFAUT %s : coincé à (%.0f, %.0f), %.1f s" % [Bench.PLACES[q][0], s.pos.x, s.pos.z, t])
				var tombe := s.crash_t > 0.0 or s.doll != null
				if tombe and not avant: mal += 1; par[bi] = par.get(bi, 0) + 1; print("FLUIDITÉ DÉFAUT %s : %s à %.1f s, (%.0f, %.0f), %.0f km/h" % [Bench.PLACES[q][0], s.crash_msg, t, s.pos.x, s.pos.z, s.speed() * 3.6])
				avant = tombe
			if tour < 2: print("FLUIDITÉ %s : %.0f m, %.0f km/h au plus, %d heurts, fin (%.0f, %.0f)" % [Bench.PLACES[q][0], chemin, vmax * 3.6, chocs, s.pos.x, s.pos.z])
	print("FLUIDITÉ bilan : %d défauts" % mal, "" if seul < 0 else " par biais %s" % par); quit()
