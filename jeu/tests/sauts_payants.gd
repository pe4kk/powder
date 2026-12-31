extends SceneTree
# sauts_payants.gd [i/n] [Piste,Piste2] : sauter fait-il gagner du temps ? Le même robot descend chaque piste en restant au sol, en sautant sans figure, en posant un 360, un backflip, puis tour à tour trois figures.
# --modes=0,4 : seulement ces façons de descendre ; --detail : où le temps se gagne et se perd
var m; var s: Skier; var c: Chrono; var detail := false; var modes := [0, 1, 2, 3, 4, 5]
const DT := 1.0 / 120.0
const MODES := ["au sol", "saut nu", "360", "backflip", "variées", "mal posé"]
func _initialize() -> void:
	m = load("res://main.tscn").instantiate(); root.add_child(m); await process_frame; m.set_process(false); m.set_physics_process(false); m.menu.close(); s = m.skier; c = m.chrono; c.save = false; c.guide = {}
	var part := 0; var by := 1; var noms := [];
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--modes="): modes = Array(a.substr(8).split(",")).map(func(v): return int(v))
		elif a == "--detail": detail = true
		elif a.contains("/"): part = int(a.get_slice("/", 0)); by = int(a.get_slice("/", 1))
		elif not a.begins_with("--"): noms = a.replace("_", " ").split(",")
	var ch_t := 0.0; var ch_n := 0; var ch_p := 0; var ch_g := 0; var tot := []; tot.resize(MODES.size()); tot.fill(0.0); var gagne := []; gagne.resize(MODES.size()); gagne.fill(0); var nb := 0; var k := -1
	for l in c.lines:
		if l.has("glade") or l.has("free") or not noms.is_empty() and not noms.has(l.name): continue
		k += 1; if k % by != part: continue
		var o: Array = []; var tx := ""
		for q in MODES.size(): var r := _descend(l, q) if modes.has(q) else {"t": -1.0, "n": 0, "ch": 0}; o.append(r); tx += "  %s %s (%d sauts, %d chutes)" % [MODES[q], "%.1f" % r.t if r.t > 0.0 else "--", r.n, r.ch]
		print("PAYE %-22s%s" % [l.name, tx])
		if modes.has(4): _descend(l, 4); var u := _descend(l, 4, true); if u.t > 0.0 and u.nf > 0: ch_t += u.t - o[0].t; ch_n += u.nf; ch_p += 1; ch_g += int(u.t < o[0].t); print("PAYE    seulement aux bons endroits : %.1f contre %.1f, %d figures, %d chutes" % [u.t, o[0].t, u.nf, u.ch])
		if o[0].t <= 0.0: continue
		nb += 1; for q in MODES.size(): if o[q].t > 0.0: tot[q] += o[q].t / o[0].t - 1.0; gagne[q] += int(o[q].t < o[0].t - 0.05)
	for q in range(1, MODES.size()): print("PAYE bilan %-9s : %+.1f %% de temps en moyenne, plus rapide sur %d pistes sur %d" % [MODES[q], 100.0 * tot[q] / maxi(1, nb), gagne[q], nb])
	print("PAYE bilan choisi : %.2f s par figure posée, %d figures, gagnant sur %d pistes sur %d" % [ch_t / maxi(1, ch_n), ch_n, ch_g, ch_p]); quit()

var ici := []      # où une figure entière a tenu, au premier passage : au second, il ne saute que là
func _descend(l: Dictionary, mode: int, choisi := false) -> Dictionary:
	var bons := []; var kd := 0
	seed(1); c.best = {}; var p: PackedVector2Array = l.p; var k: int = maxi(0, l.s0 - 3); var d := p[k + 1] - p[k]; m._depart(Vector3(p[k].x, 0, p[k].y), atan2(d.x, d.y)); s.events.clear(); c.reset(); s.elans.clear(); s.elan_k = 1.0; s._faites.clear()
	var n := 0; var ch := 0; var rep := 0.0; var pret := 0.0; var res := -1.0; var seen := false; var h := 0; var long := false; var fige := 0; var ls := 0.0; var gain := 0.0; var el := 0.0; var air := 0.0; var i1 := 1.0; var nf := 0
	for i in 60 * 420:
		var q := Vector2(s.pos.x, s.pos.z); while k < p.size() - 1 and q.distance_to(p[k]) < maxf(8.0, s.speed() * 0.8): k += 1
		var a := p[k] - q; var e := wrapf(s.yaw - atan2(a.x, a.y), -PI, PI); var bend := 0.0; var j := k
		while j < p.size() - 4 and (j - k) * 6 < 70: bend = maxf(bend, absf((p[j + 1] - p[j]).angle_to(p[j + 3] - p[j + 2]))); j += 1
		var vm := clampf(118.0 - bend * 130.0, 50.0, 118.0); rep -= 1.0 / 60.0; var sol := s.grounded and s.crash_t <= 0.0
		if mode > 0 and pret <= 0.0 and rep <= 0.0 and sol and bend < 0.16 and absf(e) < 0.10 and s.speed() > 13.0 and s.mogul < 0.05 and j - k > 9 and (not choisi or ici.any(func(v): return absi(v - k) < 2)): pret = 0.36; kd = k
		var fig: int = mode - 2 if mode in [2, 3] else h % 3 if mode == 4 else 0 if mode == 5 else -1      # 0 : 360, 1 : backflip, 2 : frontflip ; seulement si le vol est assez long
		for z in 2:
			var o := {"steer": clampf(e * 2.4, -1, 1), "tuck": 1.0 if absf(e) < 0.12 and s.speed() * 3.6 < vm - 6.0 else 0.0, "push": 1.0 if s.speed() < 5.0 else 0.0, "brake": clampf((s.speed() * 3.6 - vm) / 12.0, 0, 1), "jump": false, "flip": 0.0}
			if s.grounded:
				if pret > 0.0: pret -= DT; o.jump = pret > 0.0; o.steer *= 0.5; ls = s.speed(); if pret <= 0.0: rep = 6.0; fige = 1; n += 1; h += 1
			else:
				o.steer = 0.0; o.brake = 0.0
				if fige == 1 and s.air_time > 0.05 and s.air_time < 0.07: long = s.eta > (1.15 if fig == 0 else 0.88)
				if fige == 1 and s.air_time > 0.05 and (long or mode == 5):
					var but: float = [TAU, 0.0, 0.0][fig] if fig >= 0 else 0.0
					if but > 0.0 and absf(s.spin) + absf(s.spin_v) * 0.10 < but - (0.35 if mode != 5 else 1.0): o.steer = 1.0
					if fig > 0 and absf(s._flips) + absf(s.flip) < TAU - 0.9: o.flip = -1.0 if fig == 1 else 1.0
			var av := s.grounded; s.step(DT, o); if not s.grounded: air += DT
			if not av and s.grounded and fige == 1: 
				fige = 2; gain += s.speed() - ls
				if s.jump_info.get("elan", 0.0) > 0.0 and long and not s.jump_info.has("lu"): nf += 1; bons.append(kd); s.jump_info["lu"] = true
		if s.switch and mode != 0 and s.grounded and s.air_time == 0.0: pass
		if s.events.has("crash"): ch += 1; if detail: print("PAYE      ", MODES[mode], " ", s.crash_msg, " en l'air ", snappedf(s.air_time, 0.01), " figure ", fig)
		if s.events.has("crash"): pret = 0.0; fige = 0
		s.events.clear(); m._track_run(1.0 / 60.0); seen = seen or not c.live.is_empty(); el += s.elan_k - 1.0; i1 += 1.0
		if c.best.has(l.name): res = c.best[l.name].time; break
		if seen and c.live.is_empty(): break
	if detail and n > 0: print("PAYE    %s %s : vitesse perdue à la réception %.1f km/h par saut, %.1f s en l'air, élan moyen %.1f %%, %d figures payées" % [l.name, MODES[mode], -gain / n * 3.6, air, 100.0 * el / maxf(1.0, i1), nf])
	if not choisi: ici = bons
	return {"nf": nf, "t": res, "n": n, "ch": ch}
