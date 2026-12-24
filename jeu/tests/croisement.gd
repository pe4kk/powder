extends SceneTree
# croisement.gd : le joueur arrêté, couché ou lent sur le passage des autres skieurs : combien l'évitent, combien le touchent ?
func _initialize() -> void:
	var m = load("res://main.tscn").instantiate(); root.add_child(m); await process_frame; m.menu.close(); m.set_process(false)
	var c: Crowd = m.crowd; var pris := 0; var touche := 0; var ecart := 0.0; var saut := 0.0
	for lieu in [[377.0, 807.0], [-150.0, -100.0], [250.0, 600.0]]:
		c.update(0.0, Vector3(lieu[0], m._ground(lieu[0], lieu[1]), lieu[1]))
		for i in 200: c.update(1.0 / 30.0, Vector3(lieu[0], m._ground(lieu[0], lieu[1]), lieu[1]))
		for w in c.who:
			if w.path < 0 or w.fall > 0.0 or w.pos.distance_to(Vector3(lieu[0], w.pos.y, lieu[1])) > 400.0: continue
			var p: Crowd.Path = c.paths[w.path]; if w.s + 60.0 > p.len: continue
			var a: Vector2 = c._line(p, w)[0]; var garde: float = w.s; w.s += 34.0; var b: Vector2 = c._line(p, w)[0]; w.s = garde
			var me := Vector3(b.x, m._ground(b.x, b.y), b.y); pris += 1; var pres := 1e9; var av := w.pos
			for i in 300:
				c.update(1.0 / 60.0, me); pres = minf(pres, Vector2(w.pos.x - me.x, w.pos.z - me.z).length()); saut = maxf(saut, w.pos.distance_to(av)); av = w.pos
				if w.path < 0: break
			ecart += pres; touche += int(pres < 0.75)
			if pris % 12 == 0: break
	print("CROISEMENT %d skieurs, %d touchent le joueur arrêté, écart moyen %.1f m, plus grand pas %.2f m" % [pris, touche, ecart / maxi(1, pris), saut]); quit()
