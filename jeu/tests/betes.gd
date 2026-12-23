extends SceneTree
# betes.gd [--duree=60] [--graine=1] : chaque animal tient-il à une place libre, sabots sur la neige ? Puis un skieur les fait fuir : ni saut de position, ni sapin, ni rocher, ni mur, sabots toujours sur la neige, sans patiner
func _initialize() -> void:
	var m = load("res://main.tscn").instantiate(); root.add_child(m); await process_frame; m.set_process(false); m.menu.close(); m.monde.save = false; var B: Betes = m.monde.betes; var hf: HeightField = m.core; var n := 0; var mal := 0; var loin := 0.0; var pire := 0.0; var haut := []
	for t in B.troupes: for b in t.l:
		n += 1; if not b.la: mal += 1; print("BETES sans place : %s %s" % [b.k, b.p])
		loin = maxf(loin, b.c.distance_to(b.p)); haut.append(ecart(hf, b))
	haut.sort(); print("BETES à l'arrêt : %d dans %d troupes, %d sans place ; écart sabots-neige médian %.1f cm, pire %.1f cm" % [n, B.troupes.size(), mal, haut[haut.size() / 2] * 100, haut[-1] * 100])
	var rng := RandomNumberGenerator.new(); rng.seed = int(m.args.get("graine", "1")); var t0 := Time.get_ticks_msec(); var bad := {}; var fui := 0; var essais := 0; var vmax := 0.0; var dist := []; var h2 := []; var us := 0; var pas := 0; var ordre := range(B.troupes.size()); var k := 0
	while Time.get_ticks_msec() - t0 < int(m.args.get("duree", "60")) * 1000 and k < ordre.size() * 3:
		var t: Dictionary = B.troupes[ordre[k % ordre.size()]]; k += 1; essais += 1; var a := rng.randf() * TAU; var v := rng.randf_range(4.0, 25.0); var d := Vector3(sin(a), 0, cos(a)); var at := Vector3(t.c.x, 0, t.c.y) - d * 60.0; var dep := []
		for b in t.l: dep.append(b.p); b.fuite = 0.0; b.v = 0.0; b.alerte = -1.0
		for i in 60 * 11:
			at += d * v / 60.0; at.y = hf.height(at.x, at.z); var av := []; for b in t.l: av.append(b.p)
			var u0 := Time.get_ticks_usec(); B.step(1.0 / 60.0, at, d * v); us += Time.get_ticks_usec() - u0; pas += 1
			for j in t.l.size():
				var b: Dictionary = t.l[j]; var why := ""; var s := Vector2(b.p.x - av[j].x, b.p.z - av[j].z).length()
				if s > 11.0 / 60.0 or not (b.p as Vector3).is_finite(): why = "saut de position"
				if s > 0.0 and m.forest.nearest(b.p.x, b.p.z, 3.0).d < m.forest.nearest(b.p.x, b.p.z, 3.0).rad: why = "dans un sapin"
				if s > 0.0 and m.rocks.probe(b.p + Vector3(0, 0.45, 0), 0.05) != Vector3.ZERO: why = "dans un rocher"
				if s > 0.0 and not m.solids.wall(Vector2(b.p.x, b.p.z), 0.05, b.p.y + 0.2, b.p.y + 1.2).is_empty(): why = "dans un mur"
				if why != "": bad[why] = bad.get(why, 0) + 1; if bad[why] < 4: print("BETES %s : %s en %s" % [why, b.k, b.p])
				vmax = maxf(vmax, b.v); if i % 30 == 0: h2.append(ecart(hf, b))
		for j in t.l.size():
			var l: float = (t.l[j].p as Vector3).distance_to(dep[j]); if l > 2.0: fui += 1; dist.append(l)
			pire = maxf(pire, (t.l[j].c as Vector3).distance_to(t.l[j].p))
	dist.sort(); h2.sort(); print("BETES fuites : %d passages, %d animaux partis, distance médiane %.0f m (%.0f à %.0f), jusqu'à %.0f km/h, plus loin de leur coin %.0f m ; écart sabots-neige médian %.1f cm, 99 %% %.1f cm ; anomalies %s ; %.0f µs par image" % [essais, fui, dist[dist.size() / 2], dist[0], dist[-1], vmax * 3.6, pire, h2[h2.size() / 2] * 100, h2[int(h2.size() * 0.99)] * 100, bad, float(us) / pas]); quit()

## plus grand écart entre un sabot posé (comme dans bete.gdshader) et la neige
func ecart(hf: HeightField, b: Dictionary) -> float:
	var out := 0.0; var f := Vector2(sin(b.yaw), cos(b.yaw)); var l := Vector2(f.y, -f.x)
	for q in [b.o.fa, b.o.fb]: for s in [-1.0, 1.0]:
		var x: float = s * q.x; var z: float = q.z; var w := Vector2(b.p.x, b.p.z) + (l * x + f * z) * float(b.s); out = maxf(out, absf(b.p.y + (b.gz * z + b.gx * x) * float(b.s) - hf.height(w.x, w.y)))
	return out
