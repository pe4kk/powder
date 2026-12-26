extends SceneTree
# ecart_parois.gd : écart entre la paroi dessinée et la surface portée, sans puis avec relief ; coût du calcul (sans écran)
func _initialize() -> void:
	var m = load("res://main.tscn").instantiate(); root.add_child(m); await process_frame; m.set_process(false); m.set_physics_process(false); var S: Solids = m.solids; if S._job >= 0: S.finish()
	var ks: Array = S._tg.keys(); var rng := RandomNumberGenerator.new(); rng.seed = 3; m.rocks.parois.regle(1.0)
	for on in [false, true]:
		S.parois = m.rocks.parois if on else null; var l := []; var ln := []; var roc := 0; var nt := 0; rng.seed = 3; var hs := []
		for i in 60000:
			var k: Vector2i = ks[rng.randi() % ks.size()]; var x := (k.x + rng.randf()) * 4.0; var z := (k.y + rng.randf()) * 4.0; var p := S.paroi(x, z); if p == -INF: continue
			var h: float = m.core.height(x, z); nt += 1; if p < h: continue
			roc += 1; var c := maxf(S.cliff(x, z), h); var n: Vector3 = m.core.normal(x, z, 6.0); l.append(absf(p - c)); ln.append(absf(p - c) * n.y); hs.append((p - h) * n.y)
		l.sort(); ln.sort(); hs.sort(); var q := func(a: Array, f: float): return snappedf(a[int(a.size() * f)], 0.01)
		print("ECART relief ", on, " : roche visible ", snappedf(100.0 * roc / nt, 0.1), " % ; écart vertical médian/95/99/max ", q.call(l, 0.5), " ", q.call(l, 0.95), " ", q.call(l, 0.99), " ", l[-1], " ; à angle droit ", q.call(ln, 0.5), " ", q.call(ln, 0.95), " ", q.call(ln, 0.99), " ; roche hors neige (perp.) ", q.call(hs, 0.5), " ", q.call(hs, 0.95))
		var t := Time.get_ticks_usec(); for i in 20000: var k: Vector2i = ks[i % ks.size()]; S.cliff(k.x * 4.0 + 1.0, k.y * 4.0 + 1.0)
		print("ECART coût ", (Time.get_ticks_usec() - t) / 20000.0, " us par question")
	quit()
