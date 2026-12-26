extends SceneTree
# sol.gd [pas=3] : tient-on sur ce qu'on voit ? Tout le domaine : sur une paroi, les skis doivent être sur la roche telle qu'elle est dessinée, relief compris (parois.gd), ou sur la neige,
# et la neige à mailles d'un mètre doit suivre la hauteur jouée. Compte aussi les lames et les trous de neige d'un seul point.
const MAX := 0.25
func _initialize() -> void:
	var a := OS.get_cmdline_user_args(); var pas := float(a[0]) if a.size() > 0 else 3.0
	var m = load("res://main.tscn").instantiate(); root.add_child(m); await process_frame; m.set_process(false); m.set_physics_process(false); var S: Solids = m.solids; var hf: HeightField = m.core; var mask: Mask = m.mask
	if S._job >= 0: S.finish()
	var ks: Array = S._tg.keys(); var res := []; var nt := 4; res.resize(nt)
	var g := WorkerThreadPool.add_group_task(func(t: int) -> void:
		var n := 0; var mal := 0; var fort := 0; var som := 0.0; var cache := 0; var l := []
		for q in range(t, ks.size(), nt):
			var k: Vector2i = ks[q]; var x := k.x * 4.0 + fposmod(q * 0.618, 1.0) * pas; 
			while x < k.x * 4.0 + 4.0:
				var z := k.y * 4.0 + fposmod(q * 0.382, 1.0) * pas
				while z < k.y * 4.0 + 4.0:
					var c := S.cliff(x, z)
					if c > -INF:
						var e := c - maxf(_vu(hf, x, z), S.paroi(x, z) if S.parois != null and S.parois.actif else -INF); n += 1; som += maxf(e, 0.0)
						if e > MAX: mal += 1
						if e > 0.5: fort += 1; if l.size() < 4000: l.append([e, Vector2(x, z)])
						if S.paroi(x, z) - c > 0.35: cache += 1
					z += pas
				x += pas
		res[t] = [n, mal, fort, som, cache, l], nt, -1, true)
	WorkerThreadPool.wait_for_group_task_completion(g)
	var n := 0; var mal := 0; var fort := 0; var som := 0.0; var cache := 0; var l := []
	for r in res: n += r[0]; mal += r[1]; fort += r[2]; som += r[3]; cache += r[4]; l.append_array(r[5])
	l.sort_custom(func(p, q): return p[0] > q[0])
	print("SOL parois : %d points, on se tient %.2f m au-dessus de ce qu'on voit en moyenne ; plus de 25 cm : %d (%.2f %%), plus de 50 cm : %d ; skis enfoncés de plus de 35 cm dans la roche dessinée : %.2f %%" % [n, som / n, mal, 100.0 * mal / n, fort, 100.0 * cache / n])
	for r in l.slice(0, 5): print("SOL    pire %.2f m en %.0f, %.0f" % [r[0], r[1].x, r[1].y])
	var rng := RandomNumberGenerator.new(); rng.seed = 7; var pn := 0.0; var np := 0; var lames := 0; var nl := 0
	for i in 400000:
		var x := rng.randf_range(-2000, 6090); var z := rng.randf_range(-2000, 6090); var e := absf(_vu(hf, x, z) - hf.height(x, z)); pn = maxf(pn, e); np += int(e > MAX)
		if i % 4 == 0:      # au point du relief le plus proche
			x = roundf((x + 1.0) * 0.5) * 2.0 - 1.0; z = roundf((z + 1.0) * 0.5) * 2.0 - 1.0; nl += 1; var h := hf.height(x, z)
			if mask.piste(x, z) < 0.02 and S.paroi(x, z) == -INF and hf.height(x, z) > 0.0: lames += int(maxf(absf(h - (hf.height(x - 2, z) + hf.height(x + 2, z)) * 0.5), absf(h - (hf.height(x, z - 2) + hf.height(x, z + 2)) * 0.5)) > 1.6)
	print("SOL neige : maille dessinée et hauteur jouée, pire écart %.2f m, plus de 25 cm : %d sur 400000 ; lames ou trous de neige d'un point : %d sur %d" % [pn, np, lames, nl])
	print("SOL bilan : ", "bon" if mal < n * 0.01 and fort == 0 and np < 4 and lames < nl * 0.0001 else "À REVOIR"); quit()
## neige dessinée tout près : triangles d'un mètre (terrain.gd, anneau 0), hauteur prise à leurs sommets
func _vu(hf: HeightField, x: float, z: float) -> float:
	var i := floorf(x); var j := floorf(z); var u := x - i; var v := z - j
	if u + v < 1.0: return hf.height(i, j) * (1.0 - u - v) + hf.height(i + 1, j) * u + hf.height(i, j + 1) * v
	return hf.height(i + 1, j + 1) * (u + v - 1.0) + hf.height(i, j + 1) * (1.0 - u) + hf.height(i + 1, j) * (1.0 - v)
