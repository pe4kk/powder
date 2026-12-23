extends SceneTree
# nature.gd [i/n] [--quoi=rocher,sapin,paroi,partout,rebord,saut,couture,bord] [--graine=1] [--duree=60] [--sauts] [--touches=tenu|martele|demi|salto|rien] [--ou=x,z,cap,km/h] : skieurs lancés dans la nature, touches au hasard (--sauts : Espace tenu, martelé, 180, salto) ;
# signale l'énergie sortie de nulle part, les sauts de position, traversées, coincés, chutes sans cause, et le skieur sous la neige. « catapulte » seul, sans vitesse gagnée, est une pente raide prise vite.
# Défauts corrigés, à ne pas revoir : --ou=2191.5,2894.5,1.07,59 --touches=martele ; --ou=555.4,5716.6,1.17,45 --touches=martele ; --ou=2244.7,2877.3,4.85,35 --touches=salto (envol sur un caillou) ; --ou=-1106.8,-937.2,0.82,84 (élan gagné en montant)
var m; var s: Skier; var hf: HeightField; var bad := {}; var msgs := {}
func _note(k: String, txt: String) -> void:
	bad[k] = bad.get(k, 0) + 1
	if bad[k] <= int(m.args.get("max", 4)): print("NATURE %s : %s" % [k, txt])
func _initialize() -> void:
	m = load("res://main.tscn").instantiate(); root.add_child(m); await process_frame; m.set_process(false); m.menu.close(); s = m.skier; hf = m.core; m.monde.save = false
	var part := [0, 1]
	for x in OS.get_cmdline_user_args(): if x.contains("/") and not x.begins_with("--"): part = [int(x.split("/")[0]), int(x.split("/")[1])]
	var rng := RandomNumberGenerator.new(); rng.seed = int(m.args.get("graine", 1)) * 1000 + part[0]; var kinds := String(m.args.get("quoi", "rocher,sapin,paroi,partout,rebord,saut,couture,bord")).split(","); var t0 := Time.get_ticks_msec(); var n := {}
	var R: Rocks = m.rocks; var F: Forest = m.forest; var tri: PackedVector3Array = m.solids._tri; var kicks: Array = m._kicks + JSON.parse_string(FileAccess.get_file_as_string("res://data/sauts.json"))
	var L: float = hf.half - 70.0; var q := 0; var falls := 0; var worst := 0.0
	while Time.get_ticks_msec() - t0 < int(m.args.get("duree", 60)) * 1000:
		var kind := kinds[q % kinds.size()]; q += 1; var c: Vector2; var an := rng.randf() * TAU; var far := rng.randf_range(4.0, 25.0)
		match kind:
			"rocher":
				var i := rng.randi() % R.xs.size()
				while R._raw[i * 6 + 2] < 0.31: i = rng.randi() % R.xs.size()
				c = Vector2(R.xs[i], R.zs[i]) + Vector2(rng.randf_range(-1, 1), rng.randf_range(-1, 1)) * R._raw[i * 6 + 2]
			"sapin": var i := rng.randi() % F.count; c = Vector2(F.xs[i], F.zs[i])
			"paroi": var i := rng.randi() % (tri.size() / 3) * 3; c = Vector2(tri[i].x, tri[i].z)
			"saut": var k: Dictionary = kicks[rng.randi() % kicks.size()]; c = Vector2(k.x, k.z); an = k.yaw + rng.randf_range(-0.3, 0.3)
			"rebord":
				while true:
					c = Vector2(hf.cx + rng.randf_range(-L, L), hf.cz + rng.randf_range(-L, L)); var p: float = m.mask.piste(c.x, c.y)
					if p > 0.2 and p < 0.8: break
			"couture": c = Vector2(2048.0, rng.randf_range(-2048 + 70, 6144 - 70)); if rng.randf() < 0.5: c = Vector2(c.y, c.x)
			"bord":
				var e := L + rng.randf_range(-40.0, 5.0); c = Vector2(e * [1, -1][rng.randi() % 2], rng.randf_range(-L, L)); if rng.randf() < 0.5: c = Vector2(c.y, c.x)
				c += Vector2(hf.cx, hf.cz)
			_: c = Vector2(hf.cx + rng.randf_range(-L, L), hf.cz + rng.randf_range(-L, L))
		var d := Vector2(sin(an), cos(an)); var p0 := c - d * far; var v := rng.randf_range(2.0, 34.0)
		if m.args.has("ou"): var o := String(m.args.ou).split(","); p0 = Vector2(float(o[0]), float(o[1])); an = float(o[2]); d = Vector2(sin(an), cos(an)); v = float(o[3]) / 3.6
		if not hf.inside(p0.x, p0.y, 62.0): continue
		# départ sensé : ni dans un arbre, ni dans la roche, ni dans un bâtiment
		var t := F.nearest(p0.x, p0.y, 4.0); var y := hf.height(p0.x, p0.y)
		if (t.i >= 0 and t.d < t.rad + 0.3) or R.probe(Vector3(p0.x, y + 0.7, p0.y), 0.5) != Vector3.ZERO or R.probe(Vector3(p0.x, y + 1.3, p0.y), 0.5) != Vector3.ZERO or m.solids.cliff(p0.x, p0.y) > y + 0.05 or m.solids.ground(p0.x, p0.y, y + 9.0)[0] > y + 0.05 or not m.solids.wall(p0, 0.6, y, y + 2.0).is_empty() or m.mask.building(p0.x, p0.y) > 0.1: continue
		s.place(p0.x, p0.y, an); s.vel = Vector3(d.x, 0, d.y); var nn := hf.normal(p0.x, p0.y); s.vel = (s.vel - nn * s.vel.dot(nn)).normalized() * v; s.events.clear(); n[kind] = n.get(kind, 0) + 1
		var jeu: String = ["hasard", "tenu", "martele", "demi", "salto", "rien"][rng.randi() % 6] if m.args.has("sauts") else "hasard"; if m.args.has("touches"): jeu = m.args.touches
		var lache := rng.randf_range(0.05, 1.6); var exces := 0.0; var way: float = [-1.0, 1.0][rng.randi() % 2]; var haut := 0.0; var matiere := 0
		var inp := {"steer": 0.0, "tuck": 0.0, "brake": 0.0, "push": 1.0, "jump": false, "flip": 0.0}; var trace := []; var where := "%s %s départ --ou=%.1f,%.1f,%.2f,%.0f" % [kind, jeu, p0.x, p0.y, an, v * 3.6]; var still := 0.0; var done := {}; var calm := rng.randf() < 0.5; var fell := 0.0; var deepw := 0.0; var held := 0.0
		for i in 120 * (9 if i_long(q) else 5):
			if i % 40 == 0 and not calm: inp.steer = [0.0, 0.0, rng.randf_range(-1, 1)][rng.randi() % 3]; inp.jump = rng.randf() < 0.3; inp.tuck = float(rng.randf() < 0.4)
			match jeu:
				"tenu": inp.steer = 0.0; inp.jump = fmod(i / 120.0, lache + 0.1) < lache
				"martele": inp.steer = 0.0; inp.jump = i % 14 < 7; inp.tuck = 0.0
				"demi": inp.jump = i / 120.0 < lache and s.grounded; inp.steer = way if not s.grounded and absf(s.spin) < 2.6 else 0.0
				"salto": inp.jump = i / 120.0 < lache and s.grounded; inp.steer = 0.0; inp.flip = way if not s.grounded and s.air_time > 0.05 and absf(s.flip) + absf(s._flips) < 5.5 else 0.0
				"rien": inp.steer = 0.0; inp.jump = false; inp.tuck = 0.0
			var va := s.vel; var pa := s.pos; var cr := s.crash_t; var ga := s.grounded; var nr := s.on_rock
			s.step(1.0 / 120.0, inp)
			var h := s.pos.y - hf.height(s.pos.x, s.pos.z); var now := i / 120.0
			if m.args.has("ou") and (i % int(m.args.get("pas", 6)) == 0 or not s.events.is_empty()): print("  %.2f s (%.1f, %.1f, %.1f) %.0f km/h vy %.1f haut %.2f sol %s matière %d chute %.1f n.y %.2f %s" % [now, s.pos.x, s.pos.y, s.pos.z, s.vel.length() * 3.6, s.vel.y, h, s.grounded, s.on_rock, s.crash_t, s.normal.y, s.events])
			trace.append("%.3f s (%.1f, %.1f, %.1f) %.0f km/h vy %.1f haut %.2f sol %s matière %d chute %.1f exc %.1f %s" % [now, s.pos.x, s.pos.y, s.pos.z, s.vel.length() * 3.6, s.vel.y, h, s.grounded, s.on_rock, s.crash_t, exces, s.events]); if trace.size() > 10: trace.pop_front()
			var why := ""; var pop := s.events.has("jump"); var gain := s.vel.length() - va.length(); var dE := 0.5 * (s.vel.length_squared() - va.length_squared()) + 9.81 * (s.pos.y - pa.y)
			if not s.pos.is_finite() or not s.vel.is_finite(): why = "position folle"
			elif cr <= 0.0 and s.crash_t <= 0.0:
				if pop and s.vel.length() > va.length() + 6.45: why = "saut trop fort"
				if pop and s.vel.y > maxf(va.y, 0.0) + 9.5: why = "saut trop haut"
				var libre := 0.45 * 9.81 * maxf(0.0, pa.y - s.pos.y) + 12.0 / 120.0 + (0.5 * (s.vel.length_squared() - va.length_squared()) if pop or s.events.has("bounce") else 0.0) + (9.0 * va.length() / 120.0 if va.length() < 13.0 else 0.0)
				exces = maxf(0.0, exces * (1.0 - 1.0 / 120.0) + dE - libre)
				if exces > 14.0: why = "énergie de nulle part"
				haut = maxf(haut, s.vel.y)
				if gain > 2.0 and not pop and not s.events.has("bounce") and s._free <= 2.49: why = "élan gagné"; worst = maxf(worst, gain)
				elif pa.distance_to(s.pos) > va.length() / 120.0 + 0.6 : why = "saut de position"
				elif h < -0.35: why = "sous la neige"
				elif s.vel.y > 27.0 or s.vel.length() > 60.0: why = "vitesse"
				if s.vel.y > maxf(va.y, 0.0) + 6.0 and not pop: why = "catapulte"
				if s.grounded: matiere = s.on_rock
				elif matiere == 1 and s.vel.y > maxf(7.0, 1.0 - (hf.normal(s.pos.x, s.pos.z).x * s.vel.x + hf.normal(s.pos.x, s.pos.z).z * s.vel.z) / hf.normal(s.pos.x, s.pos.z).y): why = "envol de roche"      # quitter un rocher ne monte jamais plus fort qu'un saut
				if s._free <= 0.0:
					var dp := minf(R._deep(s.pos + Vector3(0, 0.9, 0)), R._deep(s.pos + Vector3(0, 1.5, 0))); deepw = deepw + 1.0 / 120.0 if dp < -0.12 else 0.0
					if deepw > 0.12: why = "dans la roche"
					var tr := F.nearest(s.pos.x, s.pos.z, 4.0)
					if tr.i >= 0 and tr.d < tr.rad * 0.45 and s.pos.y < hf.height(s.pos.x, s.pos.z) + F.hs[tr.i] * 0.7: why = "dans un tronc"
				still = still + 1.0 / 120.0 if s.vel.length() < 0.6 else 0.0
				if still > 3.2: why = "coincé"
				fell = 0.0
			elif s.crash_t > 0.0 and not s.rising and s.doll != null:
				fell += 1.0 / 120.0
				if fell > 0.03 and gain > 1.2: why = "chute qui accélère"
				if s.doll.com.y < _sol(s.doll.com) - 0.4: why = "corps sous la neige"
				if s.vel.length() > 60.0: why = "chute à toute vitesse"
				if fell > 7.5: why = "chute sans fin"
			if cr <= 0.0 and s.crash_t > 0.0:
				falls += 1; msgs[s.crash_msg] = msgs.get(s.crash_msg, 0) + 1
				# cause visible ?
				var ok := true
				if s.crash_msg == "Rocher !": ok = R.probe(s.pos + Vector3(0, 0.68, 0), 0.9) != Vector3.ZERO or R.probe(s.pos + Vector3(0, 1.25, 0), 0.9) != Vector3.ZERO or nr == 1 or s.on_rock == 1
				if s.crash_msg == "Sapin !": var tr := F.nearest(s.pos.x, s.pos.z, 4.0); ok = tr.i >= 0 and tr.d < tr.rad + 0.8
				if s.crash_msg == "Atterri sur la roche": ok = m.solids.ground(s.pos.x, s.pos.z, s.pos.y + 1.0)[0] > hf.height(s.pos.x, s.pos.z) + 0.02
				if not ok: why = "chute sans cause (" + s.crash_msg + ")"
			s.events.clear()
			if why != "":
				if not done.has(why): done[why] = true; _note(why, where + "\n   " + "\n   ".join(trace.slice(-int(m.args.get("lignes", 4)))))
				if why in ["position folle", "coincé", "chute sans fin", "chute à toute vitesse"]: break
		if m.args.has("ou"): break
	print("NATURE bilan : essais %s, %d chutes %s, anomalies %s, plus gros élan gagné %.1f m/s" % [n, falls, msgs, bad, worst]); quit()
func i_long(q: int) -> bool: return q % 4 == 0
func _sol(p: Vector3) -> float: return hf.height(p.x, p.z)
