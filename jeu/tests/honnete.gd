extends SceneTree
# honnete.gd : la même chose, mais un skieur honnête qui serre les virages (--corde=6 : six mètres hors du damé) ou qui tombe (--chutes) : le chrono ne doit jamais dire « raccourci ». DUREE=560 tests/banc.sh honnete 0/4 souple 2 --corde=6 [--piste=A,B]
# humain.gd part/parts modes graines [--ecrire=fichier] : clavier humain sur chaque parcours chronométré ; modes : tenu (↑ sans arrêt), souple (se relève pour tourner), balade, foret, figures (souple, et une figure à chaque belle occasion : 360, 180, salto, cork selon le temps en l'air), chaine (les mêmes sans jamais attendre : ce que vaut l'élan sans limite)
# skieur « humain » au clavier : touches tout ou rien, réaction 0,2 s, erreur de visée ; vrai chrono et vraies médailles
var m
func human(s: Skier, path: PackedVector2Array, mode: String, sd: int, lim: float, c: Chrono, l: Dictionary) -> Dictionary:
	seed(sd)
	var k := 0; var t := 0.0; var falls := []; var key := 0; var up := false; var dn := false; var st := 0.0; var q := []; var noise := 0.0; var el := 0.0; var vols := []; var vs := 0.0; var n := 0; var vx := 0.0; var slow := 0.0; var was := false; var jumps := 0; var air := 0.0; var seen := false; var keys := 0; var fj := 0.0; var fw := 4.0; var plan := []; var nf := 0
	while t < lim:
		var at := Vector2(s.pos.x, s.pos.z); var sp := s.speed()
		for j in range(k, mini(k + 14, path.size())): if path[j].distance_squared_to(at) < path[k].distance_squared_to(at): k = j
		if n % 6 == 0:                      # décision toutes les 0,1 s, appliquée 0,2 s plus tard
			noise = noise * 0.8 + randfn(0.0, 0.03)
			var la := maxi(2, int((6.0 + sp * 1.1 * float(m.args.get("vise", 1.0))) / 6.0)); var to := path[mini(k + la, path.size() - 1)] - at
			var vd := atan2(s.vel.x, s.vel.z) if sp > 3.0 else s.yaw
			var e := wrapf(vd - atan2(to.x, to.y), -PI, PI) + noise
			var nk := key
			if absf(e) > 0.10: nk = int(signf(e))
			elif absf(e) < 0.05 or signf(e) != float(key): nk = 0
			var bend := 0.0; var j2 := k + 2
			while j2 < path.size() - 4 and (j2 - k) * 6 < 20.0 + sp * 2.2: bend = maxf(bend, absf((path[j2 + 1] - path[j2]).angle_to(path[mini(j2 + 5, path.size() - 1)] - path[mini(j2 + 4, path.size() - 2)]))); j2 += 1
			var kmh := sp * 3.6; var u := false; var b := false
			match mode:
				"tenu": u = true
				"balade": u = kmh < 30.0; b = kmh > 65.0 or (absf(e) > 0.6 and kmh > 30.0)
				"souple", "figures", "chaine": u = kmh < 42.0 or (absf(e) < 0.16 and nk == 0); b = absf(e) > 0.75 and kmh > 40.0
				"bon": u = absf(e) < 0.3; b = absf(e) > 0.45 and kmh > 45.0 or kmh > 135.0 - bend * 75.0
				"foret": u = kmh < 20.0; b = kmh > 40.0 or (absf(e) > 0.5 and kmh > 22.0)
				"rien": u = false
			q.append([nk, u, b])
			if q.size() > 2:
				var d: Array = q.pop_front()
				if d[0] != key: keys += 1
				key = d[0]; up = d[1]; dn = d[2]
		var want := float(key) * (lerpf(1.0, 0.7, smoothstep(11.5, 19.0, sp) * (0.0 if dn else 1.0)) if s.grounded else 1.0)
		st = move_toward(st, want, (7.0 if want == 0.0 else (9.0 if st * want < 0.0 else 4.0)) / 60.0)
		var fs := st; var ff := 0.0
		if mode in ["figures", "chaine"]:
			el = maxf(el, s.elan_total())
			if mode == "chaine": s._faites.clear()      # un bon joueur varie : jamais deux fois la même, donc jamais de bonus réduit
			fw -= 1.0 / 60.0
			if s.grounded:
				if fj <= 0.0 and fw <= 0.0 and sp > 11.0 and absf(st) < 0.15 and s.mogul < 0.1 and not s.riding: fj = 0.45
				fj = maxf(0.0, fj - 1.0 / 60.0); plan = []
			else:
				fj = 0.0
				if plan.is_empty() and s.air_time > 0.12:
					fw = 5.0 if mode == "figures" else 1.2; nf += 1; var lib := s.air_time + s.eta
					plan = [0, 1] if lib < 0.9 and s.switch else [0, 2] if lib < 1.25 else [1, 0] if lib < 1.7 and nf % 2 == 0 else [0, 3 if s.switch else 4] if lib < 1.9 else [1, 4]
				if not plan.is_empty():
					fs = 0.0
					if plan[0] > 0 and absf(s._flips) + absf(s.flip) < TAU * plan[0] - 0.9 and s.eta > 0.25: ff = -1.0
					if plan[1] > 0 and absf(s.spin) + absf(s.spin_v) * 0.10 < plan[1] * PI - 0.35 and s.eta > 0.25: fs = 1.0
		for h in 2: s.step(1.0 / 120.0, {"steer": fs, "tuck": 1.0 if up else 0.0, "push": 1.0 if up else 0.0, "brake": 1.0 if dn else 0.0, "jump": fj > 0.0, "flip": ff})
		if m.args.has("chutes") and n % 720 == 719 and s.crash_t <= 0.0: s._crash("Essai")
		if s.events.has("crash"): falls.append("%s(%d,%d)%d" % [s.crash_msg, s.pos.x, s.pos.z, s.vel.length() * 3.6])
		if s.events.has("jumped"):
			jumps += 1
			vols.append([snappedf(t, 0.1), snappedf(s.jump_info.t, 0.01), snappedf(s.jump_info.d, 0.1)])
			if c != null and mode in ["figures", "chaine"]: m._jumped(s.jump_info)
		s.events.clear(); t += 1.0 / 60.0; n += 1; vs += sp * 3.6; vx = maxf(vx, sp * 3.6)
		if sp < 5.5 and s.crash_t <= 0.0: slow += 1.0 / 60.0
		if not s.grounded: air += 1.0 / 60.0
		if c != null:
			m._track_run(1.0 / 60.0); seen = seen or c.live.any(func(r): return r.line == l)
			for rr in c.live:
				if rr.line == l: etat = ["avance %d" % rr.k, "coupe %.0f" % rr.get("coupe", 0), "neuve %.0f" % rr.get("neuve", 0), "hors %.1f" % rr.hors, "away %.1f" % rr.away, "axe à %.0f m" % l.p[rr.k].distance_to(Vector2(s.pos.x, s.pos.z)), "bosses %s" % c._bosses(l, rr.k), "piste %.1f" % m.mask.piste(s.pos.x, s.pos.z)]; trace.append([rr.k, int(rr.get("coupe", 0)), int(rr.get("neuve", 0)), int(s.pos.x), int(s.pos.z)])
			if str(c.shown.get("title", "")).begins_with(l.name + "  ·"): return {"t": c.shown.time, "falls": falls, "v": vs / n, "vx": vx, "slow": slow, "j": jumps, "keys": keys, "el": el, "vols": vols, "end": "ok"}
			if seen and c.live.filter(func(r): return r.line == l).is_empty(): return {"t": t, "falls": falls, "v": vs / n, "vx": vx, "slow": slow, "j": jumps, "keys": keys, "el": el, "vols": vols, "end": "ARRÊTÉ %d/%d" % [k, path.size()]}
		elif k >= path.size() - 2: break
	return {"t": t, "falls": falls, "v": vs / n, "vx": vx, "slow": slow, "j": jumps, "keys": keys, "el": el, "vols": vols, "end": "fin" if t < lim else "TEMPS"}
var etat := []; var trace := []; var tt := {}; var md_ := {}
func corde(p: PackedVector2Array, mm: float) -> PackedVector2Array:
	var R := PackedVector2Array()
	for i in p.size():
		var d := (p[mini(i + 1, p.size() - 1)] - p[maxi(i - 1, 0)]).normalized(); var w := Vector2(-d.y, d.x); var g := 0.0; var h := 0.0
		while g < 30.0 and m.mask.piste(p[i].x - w.x * (g + 1.0), p[i].y - w.y * (g + 1.0)) > 0.35: g += 1.0
		while h < 30.0 and m.mask.piste(p[i].x + w.x * (h + 1.0), p[i].y + w.y * (h + 1.0)) > 0.35: h += 1.0
		R.append(Vector2(g, h) + Vector2(mm, mm))
	var q := p.duplicate()
	for it in 400:
		for i in range(5, q.size() - 5):
			var x := (q[i - 1] + q[i + 1]) * 0.5 - p[i]; var d := (p[i + 1] - p[i - 1]).normalized(); var w := Vector2(-d.y, d.x); q[i] = p[i] + w * clampf(x.dot(w), -R[i].x, R[i].y)
	return q
func _initialize() -> void:
	Relais.coupe = true; m = load("res://main.tscn").instantiate(); root.add_child(m); await process_frame
	m.set_process(false); m.menu.close(); var s: Skier = m.skier; var c: Chrono = m.chrono; c.save = false; c.best = {}; if not m.args.has("medailles"): pass
	var a := OS.get_cmdline_user_args(); var part := a[0].split("/"); var modes := a[1].split(","); var out := {}; var only: String = m.args.get("piste", "")
	for li in c.lines.size():
		if li % int(part[1]) != int(part[0]) or c.lines[li].has("glade") or c.lines[li].has("free"): continue
		var l: Dictionary = c.lines[li]; var res := {}
		if only != "" and not only.split(",").has(l.name.replace(" ", "_")): continue
		for md in modes:
			var mode := "foret" if l.has("glade") and md == "balade" else md; var runs := []
			for sd in int(a[2]):
				c.best = {}; var k: int = maxi(0, l.s0 - 4); var p: PackedVector2Array = l.p.slice(k); var d := p[1] - p[0]; m._depart(Vector3(p[0].x, 0, p[0].y), atan2(d.x, d.y)); s.events.clear()
				var p2 := corde(p, float(m.args.corde)) if m.args.has("corde") else p; var r := human(s, p2, mode, sd + 3, (420.0 if l.p.size() < 700 else 900.0), c, l); runs.append({"ok": r.end == "ok", "t": snappedf(r.t, 0.01), "falls": r.falls.size(), "v": r.v, "slow": r.slow, "el": r.el, "vols": r.vols, "ghost": c.best[l.name].ghost if r.end == "ok" else []})
				if only != "": print("HUMAIN %-20s %-8s %6.1f s, %d saut(s), %d chute(s), médaille %s   %s" % [l.name, mode, r.t, r.j, r.falls.size(), c.medal(l.name, r.t), str(c.shown.get("info", "")).replace("\n", " / ")])
				tt[r.end.get_slice(" ", 0)] = tt.get(r.end.get_slice(" ", 0), 0) + 1; md_[c.medal(l.name, r.t) if r.end == "ok" else "-"] = md_.get(c.medal(l.name, r.t) if r.end == "ok" else "-", 0) + 1
				if r.end.begins_with("ARR"):
					print("   état ", etat); var tr := []; for q in range(maxi(0, trace.size() - 720), trace.size(), 40): tr.append(trace[q])
					print("   suite (avance, coupe, neuve, x, z) ", tr)
					print("STOP %s graine %d à %s : %s ; %s, chutes %s" % [l.name, sd, s.pos.round(), str(c.shown.get("info", "?")), r.end, r.falls.slice(-2)])
			res[md] = runs
		out[l.name] = res
	print("TOTAL %s médailles %s" % [tt, md_])
	if m.args.has("ecrire"): FileAccess.open(m.args["ecrire"], FileAccess.WRITE).store_string(JSON.stringify(out))
	quit()
