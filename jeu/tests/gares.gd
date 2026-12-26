extends SceneTree
# gares.gd : tout ce qui tient au sol autour des remontées touche la neige (pieds, postes, cabanes, barrières, portillons), les sièges passent entre le poste et les barrières sans rien toucher,
# et un skieur lancé de partout contre une gare n'y reste jamais coincé ni dedans.
var bad := {}
func faute(k: String, t: String) -> void: bad[k] = bad.get(k, 0) + 1; if bad[k] <= 6: print("GARES %s : %s" % [k, t])
func _initialize() -> void:
	Relais.coupe = true; var m = load("res://main.tscn").instantiate(); root.add_child(m); await process_frame; m.set_process(false); m.set_physics_process(false); m.menu.close(); m.monde.save = false
	var st: Station = m.station; var hf: HeightField = m.core; var s: Skier = m.skier; var vols := {}; var nb := 0; var barr := 0
	for k in m.solids.boxes: for b in m.solids.boxes[k]:
		if b.msg not in ["Gare !", "Cabane !", "Barrière !", "Portillon !"] or b.h.x > 3.0 or not hf.inside(b.c.x, b.c.y, 20.0): continue
		var cle: String = "%s %.1f %.1f" % [b.msg, b.c.x, b.c.y]; var v: Dictionary = vols.get(cle, {"b": b, "y0": INF, "y1": -INF}); v.y0 = minf(v.y0, b.y0); v.y1 = maxf(v.y1, b.y1); vols[cle] = v
	for cle in vols:
		var b: Dictionary = vols[cle].b; var az := Vector2(-b.ax.y, b.ax.x); var g := INF; var haut := -INF; nb += 1; var fin: bool = b.msg in ["Barrière !", "Portillon !"]; barr += int(fin)
		for u in [-1.0, 0.0, 1.0]: for w in [-1.0, 0.0, 1.0]: var q: Vector2 = b.c + b.ax * b.h.x * u + az * b.h.y * w; var y := hf.height(q.x, q.y); g = minf(g, y); haut = maxf(haut, y)
		if vols[cle].y0 > g + (0.0 if fin else 0.45): faute("en l'air", "%s à %.2f m au-dessus de la neige" % [cle, vols[cle].y0 - g])
		if fin and vols[cle].y1 < haut + 0.3: faute("enfoui", "%s dépasse de %.2f m" % [cle, vols[cle].y1 - haut])
		if fin and vols[cle].y1 > g + 2.4: faute("trop haut", "%s monte à %.2f m" % [cle, vols[cle].y1 - g])
	for l in st.lines:
		if l.mms.size() != 5: continue
		var bb: AABB = l.mms[4].mesh.get_aabb()
		for bout in [0.0, l.half]: for d in range(-120, 121):
			var x: float = fposmod(bout + d * 0.1, l.len); var T := Transform3D(l.turn[st._sur(l, x)], st.cable(l, x))
			for u in [bb.position.x, 0.0, bb.end.x]: for y in [bb.position.y + 0.1, -1.9, -1.2]:
				var p := T * Vector3(u, y, 0.1); var w: Array = m.solids.wall(Vector2(p.x, p.z), 0.0, p.y - 0.05, p.y + 0.05)
				if w.size() > 0 and w[2] != "Quai !": faute("siège dans " + str(w[2]), "%s à %.1f m du bout" % [Vector2(p.x, p.z).round(), d * 0.1])
	seed(7); var essais := 0
	for g in st.gares:
		if not hf.inside(g.x, g.y, 90.0): continue
		for n in 14:
			var a := randf() * TAU; var p: Vector2 = g + Vector2.from_angle(a) * randf_range(9.0, 22.0); var but: Vector2 = g + Vector2(randf_range(-7, 7), randf_range(-7, 7)); var cap := atan2(but.x - p.x, but.y - p.y)
			if not m._is_free(p, 1.0): continue
			s.place(p.x, p.y, cap); s.vel = Vector3(sin(cap), 0, cos(cap)) * [2.0, 8.0, 16.0, 28.0].pick_random()
			if n % 3 == 0: s._take_off(); s.pos.y += randf_range(1.0, 11.0)
			var ancre := s.pos; var fige := 0.0; var dedans := 0; essais += 1
			for k in 3000:      # bloqué 3 s, il fait comme un joueur : une flèche tenue, puis l'autre
				s.step(1.0 / 120.0, {"steer": (1.0 if fige < 7.0 else -1.0) if fige > 3.0 else sin(k * 0.01 + n) if k % 480 > 240 else 0.0, "tuck": 0.0, "brake": 0.0, "push": 1.0, "jump": k % 200 > 180 and fige < 3.0, "flip": 0.0}); s.events.clear()
				if s.crash_t > 0.0 or not s.assis.is_empty() or s.riding: ancre = s.pos; fige = 0.0; dedans = 0; continue
				if s.pos.distance_to(ancre) > 1.5: ancre = s.pos; fige = 0.0
				fige += 1.0 / 120.0; var w: Array = m.solids.wall(Vector2(s.pos.x, s.pos.z), 0.02, s.pos.y + 0.5, s.pos.y + 1.2); dedans = dedans + 1 if w.size() > 0 else 0
				if dedans > 40: faute("dedans", "%s en %s" % [w[2], s.pos]); break
				if fige > 11.0: faute("coincé", "%s, gare %s, parti de %s cap %.2f" % [s.pos, g.round(), p.round(), cap]); break
				if s.speed() > 45.0: faute("envol", str(s.pos)); break
				if Vector2(s.pos.x, s.pos.z).distance_to(g) > 45.0: break
	print("GARES bilan : %d volumes au sol dont %d morceaux de barrières, %d lancers, %s" % [nb, barr, essais, bad]); quit()
