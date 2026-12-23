extends SceneTree
# équilibre sur les rails, les box et les câbles : combien vont au bout, selon la façon de jouer (rien, joueur qui corrige avec 0,3 s de retard, flèche toujours tenue)
var m; var s: Skier; const DT := 1.0 / 120.0
func _initialize() -> void:
	seed(3); m = load("res://main.tscn").instantiate(); root.add_child(m); await process_frame; m.set_process(false); m.set_physics_process(false); m.menu.close(); s = m.skier
	for r in m.parc.rails if not OS.get_cmdline_user_args().has("cables") else []:
		var o := ""
		for v in [7.0, 12.5, 18.0]:
			o += "\n    %2.0f km/h" % (v * 3.6)
			for who in ["rien", "joueur", "tenu", "swap"]: var t := _serie([r], v, who, 40); o += " | %s : au bout %3.0f %%, appuis %.1f, chutes %.0f %%" % [who, t[0], t[1], t[3]]
		print("%s %s %.0f m :%s" % [r.ligne, "box" if r.box else "rail", r.len, o])
	var starts := []; var seen := {}                     # le brin le plus haut de chaque câble
	for k in m.station.cables:
		for r in m.station.cables[k]:
			if r.has("arc"): continue
			var key := "%d %s" % [m.station.lines.find(r.line), r.yaw > 0.0]; if not seen.has(key) or Parc.rail_y(r, 0.0) > Parc.rail_y(seen[key], 0.0): seen[key] = r
	starts = seen.values()
	for who in ["rien", "joueur"]: var t := _serie(starts, 9.0, who, starts.size()); print("CÂBLES %s : %d essais, au bout %.0f %%, appuis %.1f, tombés %.0f %%, distance médiane %.0f m (%.0f à %.0f), %.0f s, points %.0f" % [who, starts.size(), t[0], t[1], t[3], t[2][t[2].size() / 2], t[2][0], t[2][-1], t[4], t[5]])
	quit()

## [% au bout, appuis par essai, distances triées, % de chutes, durée moyenne, points moyens]
func _serie(list: Array, v: float, who: String, n: int) -> Array:
	var ok := 0; var taps := 0; var ds := []; var fell := 0; var tm := 0.0; var pts := 0.0
	for i in n:
		var r: Dictionary = list[i % list.size()]; var u: float = r.a + 0.1; var q := Parc.rail_at(r, u); s.place(q.x, q.z, r.yaw); s._take_off(); s.pos = q; s.events.clear(); s.rail_info = {}; s._grimpe(r, u, 0.0, 0.0, v)
		var hist := []; var st := 0.0; var press := 0.0; var t := 0.0; var d := 0.0; var end := false
		while s.riding and t < 200.0:
			hist.append(s.equi + s._equi_v * 0.22); var want := 0.0
			if who == "joueur":
				var b: float = hist[maxi(0, hist.size() - 37)]
				if press == 0.0 and absf(b) > 0.3: press = -signf(b); taps += 1
				elif press != 0.0 and b * -press < 0.05: press = 0.0
				want = press
			if who == "tenu": want = 1.0
			if who == "swap": want = 1.0 if t * v < r.len * 0.45 else -1.0
			st = move_toward(st, want, DT * (4.0 if want != 0.0 and st * want >= 0.0 else 8.0)); m.station._t += DT; s.step(DT, {"steer": st, "tuck": 0.0, "brake": 0.0, "push": 0.0, "jump": false, "flip": 0.0}); t += DT; d += s.speed() * DT
			if s.events.has("railed"): end = true
		if s.crash_t > 0.0: fell += 1
		elif end: ok += 1; pts += s.rail_info.pts
		ds.append(d); tm += t
	ds.sort(); return [100.0 * ok / n, float(taps) / n, ds, 100.0 * fell / n, tm / n, pts / maxf(1.0, ok)]
