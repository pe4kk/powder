extends SceneTree
# souple.gd : la résolution automatique (aisance.gd) face à des PC imaginaires, écran à 60 images/s : durée d'image = part fixe + part qui suit les pixels.
class PC extends Aisance:
	var gpu := 0.0; var su := true
	func carte_3d() -> float: return gpu - 1.0 if su else 0.0
	func carte() -> float: return gpu if su else 0.0
	func mesure(_o: bool) -> void: pass
var mal := 0
func dit(ok: bool, t: String) -> void: print("SOUPLE %s  %s" % ["ok   " if ok else "DÉF  ", t]); if not ok: mal += 1
## joue sec secondes ; charge(t) -> [processeur, part fixe de la carte, part des pixels à la netteté de départ] en ms ; rend [images/s de la fin, k de la fin, changements, k le plus bas]
func joue(a: PC, sec: float, charge: Callable) -> Array:
	var t := 0.0; var ch := 0; var k0 := a.k; var fin := []; var bas := 9.0
	while t < sec:
		var c: Array = charge.call(t); a.gpu = c[1] + c[2] * a.k * a.k; var ms := maxf(maxf(16.67, c[0]), a.gpu); a._process(ms / 1000.0); t += ms / 1000.0
		if a.k != k0: ch += 1; k0 = a.k
		if t > sec - 20.0: fin.append(1000.0 / ms); bas = minf(bas, a.k)
	return [fin.reduce(func(x, y): return x + y) / fin.size(), a.k, ch, bas]
func pc(su := true, l := 0) -> PC: var a := PC.new(); a.su = su; root.add_child(a); a.set_process(false); a.setup(l); return a
func _initialize() -> void:
	await process_frame
	for su in [true, false]:
		var q := "" if su else " (temps de la carte inconnu)"
		var r := joue(pc(su), 120.0, func(_t): return [5.0, 6.0, 14.0]); dit(r[0] > 57.0 and r[3] > 0.84, "50 images/s : monte à %.0f, netteté %.2f, %d changements%s" % [r[0], r[1], r[2], q])
		r = joue(pc(su), 120.0, func(_t): return [5.0, 6.0, 17.0]); dit(r[0] > 48.0 and r[1] > 0.84, "43 images/s : monte à %.0f, netteté %.2f, %d changements%s" % [r[0], r[1], r[2], q])
		r = joue(pc(su), 200.0, func(_t): return [19.0, 6.0, 8.0]); dit(r[1] > 0.99 if su else r[2] <= 8, "processeur trop lent (53) : netteté %.2f, %d changements%s" % [r[1], r[2], q])
		r = joue(pc(su), 200.0, func(_t): return [5.0, 18.0, 1.0]); dit(r[1] > 0.91 and r[2] <= 8, "les pixels n'y sont pour rien : netteté %.2f, %d changements%s" % [r[1], r[2], q])
		r = joue(pc(su), 120.0, func(_t): return [5.0, 8.0, 24.0]); dit(r[1] < 0.8, "31 images/s : descend au plancher, %.0f, netteté %.2f%s" % [r[0], r[1], q])
		r = joue(pc(su), 300.0, func(t): return [5.0, 5.0, 14.5 if fmod(t, 40.0) < 20.0 else 6.0]); dit(r[2] <= 26, "forêt puis piste toutes les 20 s, cinq minutes : %d changements%s" % [r[2], q])
	var g := joue(pc(), 120.0, func(_t): return [5.0, 3.0, 5.0]); dit(g[1] > 1.15, "très à l'aise : plus net, %.2f" % g[1])
	# puce intégrée, au-dessus de Très légère : la plus nette qui tienne 45 images/s ; [part fixe, part des pixels à la taille de l'écran]
	for cas in [["Aspire, station", [9.0, 7.5], 0.99, 57.0], ["Aspire, poudreuse", [10.9, 20.0], 0.6, 44.0], ["Aspire, Cachette", [7.5, 17.0], 0.8, 43.0], ["puce très faible", [25.0, 30.0], 0.59, 25.0], ["puce à l'aise", [3.0, 5.0], 0.99, 59.0]]:
		for su in [true, false]:
			var a := pc(su); a.net = true; var t := 0.0; var ch := 0; var n0 := a.nette; var fin := []
			while t < 300.0:
				a.gpu = cas[1][0] + cas[1][1] * a.nette * a.nette; var ms := maxf(16.67, a.gpu); if su and fmod(t, 6.0) < 0.3: ms = 180.0      # des à-coups, comme sur un vrai PC
				a._process(ms / 1000.0); t += ms / 1000.0
				if a.nette != n0: ch += 1; n0 = a.nette
				if t > 150.0: fin.append(1000.0 / ms)
			var im: float = fin.reduce(func(x, y): return x + y) / fin.size(); dit(a.nette >= cas[2] and im >= cas[3] and ch <= 14, "%s, netteté d'abord : %d %% de l'écran, %.0f images/s, %d changements%s" % [cas[0], roundi(a.nette * 100.0), im, ch, "" if su else " (temps de la carte inconnu)"])
	# façons de peindre : prix de chacune [native, contours, agrandie] ; charge(t) -> durée de la montagne en façon agrandie, à la netteté de départ
	for cas in [["Aspire, forêt et poudreuse", [10.2, 8.5, 6.5], func(_t): return 11.0, 0, 50.0, 0], ["Aspire, piste et station", [10.2, 8.5, 6.5], func(_t): return 8.0, 0, 57.0, 0], ["Aspire, passage lourd", [10.2, 8.5, 6.5], func(t): return 17.0 if fmod(t, 120.0) < 20.0 else 9.0, -1, 50.0, 14], ["bonne puce", [9.0, 4.0, 3.2], func(_t): return 3.2, 0, 57.0, 2], ["puce moyenne", [22.0, 9.5, 7.5], func(_t): return 7.5, 1, 57.0, 2], ["puce faible, contours chers", [40.0, 36.0, 12.0], func(_t): return 12.0, 2, 57.0, 2],
			["puce faible", [55.0, 22.0, 17.0], func(_t): return 17.0, -1, 48.0, 14], ["puce très faible", [80.0, 34.0, 26.0], func(_t): return 26.0, 2, 40.0, 6], ["natif juste en forêt, dix minutes", [13.0, 5.5, 4.4], func(t): return 6.6 if fmod(t, 60.0) < 25.0 else 3.6, -1, 57.0, 12]]:
		var a := pc(); a._libre = true; a._vue = true; a.couts = cas[1]; a._peins(a._debut()); var t := 0.0; var ch := 0; var f0 := a.facon; var fin := []; var c: Array = cas[1]; var beau := 0.0
		while t < 600.0:
			var part: float = (c[0] - c[2]) / 3.0; a.gpu = 1.0 + cas[2].call(t) / c[2] * (c[0] if a.facon == 0 else c[a.facon] + part * (a.k * a.k - 1.0)); var ms := maxf(16.67, a.gpu); a._process(ms / 1000.0); t += ms / 1000.0
			if a.facon != f0: ch += 1; f0 = a.facon
			if t > 300.0: fin.append(1000.0 / ms); beau += ms / 300000.0 * float(a.facon < 2)
		var im: float = fin.reduce(func(x, y): return x + y) / fin.size(); dit((cas[3] < 0 or a.facon == cas[3]) and im >= cas[4] and ch <= cas[5], "%s : %s, %.0f images/s, %d changements de façon, contours nets %d %% du temps, netteté %.2f" % [cas[0], Aisance.FACONS[a.facon], im, ch, roundi(beau * 100.0), a.k])
	# Haute, « Rester fluide » : durée de la carte à l'image pleine, vrai prix des paliers (différent de l'estimation), palier attendu au moins et au plus
	var vrai := [1.0, 0.78, 0.66, 0.55, 0.48]
	for cas in [["PC habituel (Haute)", func(_t): return 7.4, 0, 0, 57.0, 0], ["46 images/s : rien ne change", func(_t): return 21.7, 0, 0, 44.0, 0], ["36 images/s", func(_t): return 27.5, 1, 2, 40.0, 2], ["26 images/s", func(_t): return 38.0, 2, 3, 40.0, 3], ["20 images/s", func(_t): return 48.0, 3, 4, 38.0, 3],
			["12 images/s", func(_t): return 83.0, 4, 4, 23.0, 2], ["forêt puis piste, dix minutes", func(t): return 40.0 if fmod(t, 80.0) < 40.0 else 24.0, 0, 4, 40.0, 16], ["processeur trop lent (25)", func(_t): return 14.0, 0, 0, 24.0, 0]]:
		for su in [true, false]:
			var a := pc(su, 3); a.souple = true; var cpu := 40.0 if cas[0].begins_with("processeur") else 0.0; var t := 0.0; var ch := 0; var p0 := 0; var fin := []; var tot := 600.0
			if cpu > 0.0 and not su: continue      # sans temps de la carte, impossible de le savoir
			while t < tot:
				a.gpu = cas[1].call(t) * vrai[a.palier]; var ms := maxf(maxf(16.67, cpu), a.gpu); a._process(ms / 1000.0); t += ms / 1000.0
				if a.palier != p0: ch += 1; p0 = a.palier
				if t > tot * 0.5: fin.append(ms)
			var im: float = 1000.0 * fin.size() / fin.reduce(func(x, y): return x + y); dit(a.palier >= cas[2] and a.palier <= cas[3] and im >= cas[4] and ch <= cas[5], "%s : palier %d, %.0f images/s, %d changements%s" % [cas[0], a.palier, im, ch, "" if su else " (temps de la carte inconnu)"])
	print("SOUPLE bilan : %d défauts" % mal); quit()
