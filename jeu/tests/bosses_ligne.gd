extends SceneTree
# bosses_ligne.gd : skie-t-on dans les bosses comme en vrai ? Un pilote au clavier passe entre les bosses, un autre balance gauche-droite sans regarder ; 15 s depuis chaque départ.
# En vrai (démonstrations filmées, 2027-01-01) : un virage par bosse, 0,8 à 0,9 s, skis à 45° environ de chaque côté, 20 à 28 km/h.
const Pil := preload("res://tests/pilote_bosses.gd")
func _initialize() -> void:
	var m = load("res://main.tscn").instantiate(); root.add_child(m); await process_frame
	m.set_process(false); m.menu.close(); var s: Skier = m.skier; var hf: HeightField = m.core; var dep := []
	for p in m.features.pistes:
		if p.get("area", false): continue
		var l := []; var pts: Array = p.pts.duplicate(); if hf.height(pts[0][0], pts[0][1]) < hf.height(pts[-1][0], pts[-1][1]): pts.reverse()
		for i in pts.size() - 1:
			var a := Vector2(pts[i][0], pts[i][1]); var b := Vector2(pts[i + 1][0], pts[i + 1][1]); var u := 0.0
			while u < a.distance_to(b): l.append(a.lerp(b, u / a.distance_to(b))); u += 4.0
		var k := 0
		while k < l.size() - 30:
			var all := true
			for j in range(k, k + 28, 4): all = all and hf.inside(l[j].x, l[j].y, 75.0) and hf.bumpy(l[j].x, l[j].y) > 0.5
			if all: dep.append([p.name, l[k], l[k + 20] - l[k]]); k += 30
			else: k += 5
	print("LIGNE %d départs" % dep.size()); const DT := 1.0 / 120.0
	for c in [["entre les bosses 25", 0, 7.0], ["entre les bosses 35", 0, 9.7], ["entre les bosses 50", 0, 13.9], ["balance 25 km/h", 1, 7.0], ["balance 35 km/h", 1, 9.7], ["balance 50 km/h", 1, 13.9]]:
		var bos := 0.0; var fond := 0.0; var n := 0; var ang := []; var per := []; var ch := 0; var vac := 0; var vit := 0.0; var air := 0; var tps := 0.0
		for d in dep:
			var cap := atan2(d[2].x, d[2].y); s.place(d[1].x, d[1].y, cap); s.vel = Vector3(sin(cap), 0, cos(cap)) * float(c[2]); s.events.clear(); var P = Pil.new(s, hf); P.vmax = c[2] + 0.5; P.part(cap); var st := 0.0; var t := 0.0; var sg := 0.0; var t0 := 0.0; var am := 0.0
			while t < 15.0:
				var q: Array = P.touches(DT) if c[1] == 0 else [signf(sin(t * PI / 0.85)) , clampf((s.speed() - c[2] - 0.5) / 2.0, 0.0, 1.0)]
				if c[1] == 1 and absf(wrapf(s.yaw - cap, -PI, PI)) > 0.9: q[0] = signf(wrapf(s.yaw - cap, -PI, PI))
				if s.pos.distance_to(Vector3(d[1].x, s.pos.y, d[1].y)) > 20.0: var nn := hf.normal(s.pos.x, s.pos.z, 12.0); var c2 := atan2(nn.x, nn.z); cap = lerp_angle(cap, c2, DT * 0.3); P.cap = cap; P.org = P.org + (Vector2(s.pos.x, s.pos.z) - P.org).dot(Vector2(sin(cap), cos(cap))) * Vector2(sin(cap), cos(cap))
				st = m.fleche(st, q[0], q[1], s, 1.0, DT); P.st = st
				s.step(DT, {"steer": st, "tuck": 0.0, "push": 1.0 if s.speed() < 3.5 else 0.0, "brake": q[1], "jump": false, "flip": 0.0}); t += DT
				if s.events.has("stagger"): vac += 1
				if s.events.has("crash"): ch += 1; break
				s.events.clear()
				if s.mogul < 0.3 and t > 3.0: break
				if s.mogul < 0.3: continue
				n += 1; bos += hf.bump(s.pos.x, s.pos.z); vit += s.speed(); air += int(not s.grounded); tps += DT
				var hh := 0.0; for i in 8: hh += hf.bump(s.pos.x + 3.0 * cos(i * PI / 4), s.pos.z + 3.0 * sin(i * PI / 4)) / 8.0
				fond += hh; var e := wrapf(s.yaw - cap, -PI, PI); am = maxf(am, absf(e))
				if signf(e) != sg: 
					if sg != 0.0: ang.append(rad_to_deg(am)); per.append(t - t0)
					sg = signf(e); t0 = t; am = 0.0
		ang.sort(); per.sort()
		print("LIGNE %-20s : neige sous les skis %.2f m (autour %.2f), skis à %2.0f° (un sur quatre plus de %2.0f°), un virage en %.2f s, %2.0f km/h, chutes %d, vacille %.1f par minute, en l'air %.0f %%" % [c[0], bos / n, fond / n, ang[ang.size() / 2], ang[ang.size() * 3 / 4], per[per.size() / 2], vit / n * 3.6, ch, vac / tps * 60.0, 100.0 * air / n])
	quit()
