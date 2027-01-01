extends SceneTree
# grands_sauts.gd --but=x,z --sortie=/tmp/x.json [--sec=110] [--large=22] [--g=graine] [--de=Aiguille_Rouge|plan] [--clic=1 : aussi les départs par un clic sur le plan] [--seuil=0.15]
# Cherche, depuis un vrai départ du jeu et sans rien donner (ni élan, ni vitesse), un enchaînement de touches qui mène à un octuple cork près de « but ». Les touches sont gardées : les rejouer par _depart() redonne la même descente, tant que glisse et relief ne changent pas.
# Trouvés en 0.9.0 : 4924,5566 (Col de la Gurraz, --de=plan), 3431,3589 (Arandelières, --de=Aiguille_Rouge), 5373,113 (Planay, --de=plan). Le hasard compte : essayer plusieurs graines. DUREE=200 tests/banc.sh grands_sauts …
const DT := 1.0 / 120.0
const SAUF := ["hf", "mask", "forest", "rocks", "station", "solids", "parc", "doll"]
var m; var s: Skier; var st := 0.0; var noms := []; var rec := PackedByteArray(); var rng := RandomNumberGenerator.new()
func _pret() -> void:
	m = load("res://main.tscn").instantiate(); root.add_child(m); await process_frame; m.set_process(false); m.set_physics_process(false); m.menu.close(); s = m.skier; m.figures.save = false; m.monde.save = false; m.chrono.save = false
	for p in s.get_property_list(): if p.usage & PROPERTY_USAGE_SCRIPT_VARIABLE and not p.name in SAUF: noms.append(p.name)
func garde() -> Array:
	var o := [st]
	for n in noms: var v = s.get(n); o.append(v.duplicate(true) if n in ["elans", "_faites", "grabs", "_fresh", "jump_info", "events"] else v)
	return o
func rends(o: Array) -> void:
	st = o[0]; s.doll = null
	for i in noms.size(): var v = o[i + 1]; s.set(noms[i], v.duplicate(true) if noms[i] in ["elans", "_faites", "grabs", "_fresh", "jump_info", "events"] else v)
## un pas ; les touches sont notées (gauche 1, droite 2, haut 4, bas 8, espace 16)
func pas(o: Dictionary) -> void:
	var w: int = signi(int(signf(o.get("steer", 0.0)) if absf(o.get("steer", 0.0)) > 0.0 else 0.0)); var b := (1 if w < 0 else 2 if w > 0 else 0) | (4 if o.get("haut", false) else 0) | (8 if o.get("bas", false) else 0) | (16 if o.get("jump", false) else 0)
	rec.append(b); touche(b)
func touche(b: int) -> void:
	var want := (1.0 if b & 2 else 0.0) - (1.0 if b & 1 else 0.0); var ba := 1.0 if b & 8 else 0.0; var ha := 1.0 if b & 4 else 0.0
	if s.grounded: want *= lerpf(1.0, 0.7, smoothstep(11.5, 19.0, s.speed()) * (1.0 - ba))
	st = move_toward(st, want, (7.0 if want == 0.0 else 9.0 if st * want < 0.0 else 4.0) * DT)
	s.step(DT, {"steer": st, "tuck": ha, "brake": ba, "push": ha, "jump": (b & 16) != 0, "grab2": false, "flip": ha - ba})
func air(c: Dictionary, o: Dictionary) -> void:
	var tt := s.air_time; var a := absf(s._flips) + absf(s.flip); var but: float = TAU * c.fl; var av: bool = c.get("avant", false)
	if c.fl > 0 and tt > 0.02 + c.get("e1", 0.0):
		if s.reste or s.flip_way == 0 and absf(s._flips) >= but - 0.1:
			if absf(s.flip) > 0.12 and s.flip_way != 0 and absf(s._flips) >= but - 0.1: o["bas" if av else "haut"] = true
		elif a < but - 0.9 + c.get("e2", 0.0) * 5.0: o["haut" if av else "bas"] = true
	var fin: bool = absf(s.spin) + absf(s.spin_v) * 0.10 >= c.demi * PI - 0.35 + c.get("e3", 0.0) * 3.0
	if c.demi > 0 and not fin and (tt > c.tv or c.get("coup", false) and tt < 0.28): o.steer = 1.0
	if c.get("g", false) and tt > 0.2 and s.eta > 0.45: o.jump = true
## vol en cours jusqu'au sol ; vrai si posé debout, avec la figure voulue
func vole(c: Dictionary) -> bool:
	for i in 1700:
		var o := {}; air(c, o); pas(o)
		if s.crash_t > 0.0 or s.riding or not s.assis.is_empty(): return false
		if s.grounded: return c.fl == 0 or s.events.has("jumped") and s.jump_info.trick.flips == c.fl and s.jump_info.trick.deg == c.demi * 180
	return false
func flow(reste: float) -> float:
	var e := 0.0
	for q in s.elans: e += q[0] if q[1] > reste else maxf(0.0, q[0] - 0.03 * (reste - q[1]))
	return e
var buts := []; var vus := {}; var suivi := {}; var Tv := 0.0; var but: Vector2; var fini := []; var dejavu := {}
func note(D: float) -> float: return flow(D / 33.0) + 0.004 * s.speed()
func departs() -> Array:
	var o := []
	if not m.args.has('clicseul'): for l in m.lifts: var a: Array = m._arrivee(l.top, l.bottom) if not l.has("yaw") else [Vector3(l.top.x, 0, l.top.y), l.yaw]; o.append([a[0], a[1], "remontée " + str(l.name)])
	for l in m.chrono.lines: var k: int = maxi(0, l.s0 - 3); var d: Vector2 = l.p[k + 1] - l.p[k]; o.append([Vector3(l.p[k].x, 0, l.p[k].y), atan2(d.x, d.y), "piste " + str(l.name)])
	if m.args.has("clic"):
		var r := float(m.args.get("dmax", 1600)) * 0.95; var y0: float = m.core.height(but.x, but.y)
		for i in 400:
			var w := but + Vector2.from_angle(i * 2.39996) * r * sqrt(i / 400.0)
			if w.distance_to(but) < 250.0 or not m.core.inside(w.x, w.y, 90.0) or m.core.height(w.x, w.y) < y0 + 100.0 or not m._is_free(w, 2.6): continue
			var g: Array = m._way_down(w); if g[1] < 0.15: continue
			o.append([Vector3(w.x, 0, w.y), g[0], "plan (%d, %d)" % [w.x, w.y]])
	return o
func _initialize() -> void:
	await _pret(); var b := str(m.args.but).split(","); but = Vector2(float(b[0]), float(b[1])); rng.seed = int(m.args.get("g", 1)); var large := int(m.args.get("large", 60)); var fin := Time.get_ticks_msec() + int(m.args.get("sec", 200)) * 1000; var pasD := 50.0; var seaux := {}; var ymin: float = m.core.height(but.x, but.y); var dmax := float(m.args.get("dmax", 1600))
	for q in departs():
		var D := Vector2(q[0].x, q[0].z).distance_to(but)
		if D > dmax or D < 120.0 or m.core.height(q[0].x, q[0].z) < ymin + 60.0 or dejavu.has(q[2]): continue
		if m.args.has("de") and not str(q[2]).contains(str(m.args.de).replace("_", " ")): continue
		dejavu[q[2]] = 1; s.place(q[0].x, q[0].z, q[1]); s.vel = Vector3(sin(q[1]), 0, cos(q[1])) * 5.0; s.t = 0.0; s.events.clear(); st = 0.0
		var k := int(D / pasD); seaux[k] = seaux.get(k, []) + [{"n": 0.0, "e": garde(), "p": null, "r": PackedByteArray(), "d": q, "h": "", "x": Vector2(q[0].x, q[0].z)}]
		print("LIGNE départ ", q[2], " à %d m, +%d m" % [D, m.core.height(q[0].x, q[0].z) - ymin])
	var ex := 0; var tour := 0; buts = BUTS
	while Time.get_ticks_msec() < fin and tour < int(m.args.get("tours", 1)):
		tour += 1; var S := {}; for k in seaux: S[k] = seaux[k].duplicate()
		for k in range(int(dmax / pasD) + 3, -1, -1):
			if not S.has(k): continue
			var la := Time.get_ticks_msec(); var bout: int = la + int(float(fin - la) / (S.keys().filter(func(z): return z <= k).size() * 0.4 + minf(k, 800.0 / pasD) * 0.6 + 1.0))
			var l: Array = S[k]; l.sort_custom(func(a, c): return a.n > c.n); var cases := {}; var choisi := []
			for e in l:
				var c := Vector2i(e.x / 20.0); if cases.get(c, 0) >= 3: continue
				cases[c] = cases.get(c, 0) + 1; choisi.append(e); if choisi.size() >= large: break
			if choisi.size() > 0 and tour == 1: print("LIGNE   %d m : %d états, flow %.0f %%, %s" % [k * pasD, l.size(), choisi[0].n * 100.0, choisi[0].h])
			for e in choisi:
				if Time.get_ticks_msec() > bout: break
				_finale(e, S, pasD, k)
				for dev in [0.0, 0.35, -0.35, 0.8, -0.8]: for saut in ([0, 1, 2] if absf(dev) < 0.5 else [0]):
					rends(e.e); rec = PackedByteArray(); ex += 1; _glisse(e, dev + rng.randf_range(-0.12, 0.12), saut, S, pasD, k)
		S.clear()
	print("LIGNE fini : %d essais, %d octuples " % [ex, fini.size()], vus); fini.sort_custom(func(a, c): return a.net > c.net)
	for cc in suivi: print("LIGNE but ", cc, " essais %d, partis %d, plus long %.2f s, vmax %d, " % [suivi[cc][0], suivi[cc][1], suivi[cc][2], suivi[cc][4]], suivi[cc][3])
	var f := FileAccess.open(str(m.args.get("sortie", "/tmp/grands_sauts.json")), FileAccess.WRITE); f.store_string(JSON.stringify(fini.slice(0, 40))); f.close(); quit()
func _range(e: Dictionary, h: String, S: Dictionary, pasD: float, k0: int) -> void:
	if s.crash_t > 0.0 or not s.grounded or s.riding or s.switch: return
	var D := Vector2(s.pos.x, s.pos.z).distance_to(but); var k := int(D / pasD); if k >= k0: return
	var l: Array = S.get(k, []); S[k] = l; var n := note(D); if l.size() > 3000: return
	s.events.clear(); l.append({"n": n, "e": garde(), "p": e, "r": rec.duplicate(), "d": e.d, "h": e.h + h, "x": Vector2(s.pos.x, s.pos.z)})
## vise une des grandes cassures connues, Espace tenu jusqu'au point choisi
func _finale(e: Dictionary, S: Dictionary, pasD: float, k0: int) -> void:
	if flowde(e) < float(m.args.get("seuil", 0.25)): return
	var n := 0
	for q in buts:
		var L := Vector2(q[2], q[3]); var d := Vector2(sin(q[4]), cos(q[4])); var v: Vector2 = L - e.x; var D := v.length()
		if D < 25.0 or D > 190.0 or v.dot(d) < 0.55 * D: continue
		n += 1; if n > 4: return
		for off in [-5.0, 1.0]:
			rends(e.e); rec = PackedByteArray(); var parti := false; var i := 0
			while i < 1500:
				i += 1; var p := Vector2(s.pos.x, s.pos.z) - L; var u := p.dot(d); var o := {}
				if s.grounded:
					if u > off + 12.0: break
					var vise: Vector2 = -d * maxf(-25.0, -u * 0.5) if u < -6.0 else d * 30.0
					vise -= p; var x := wrapf(s.yaw - atan2(vise.x, vise.y), -PI, PI)
					if absf(x) > 0.04: o.steer = signf(x)
					o.haut = absf(x) < 0.25; o.jump = u > off - 22.0 and u < off; if o.jump: o.haut = u < off - 8.0
				else:
					if u > off - 9.0 and s.air_time > 0.03: parti = true; break
					o.jump = u > off - 22.0
				pas(o)
				if s.crash_t > 0.0 or s.riding or not s.assis.is_empty(): break
			var cc := '%d,%d' % [L.x, L.y]; var z: Array = suivi.get(cc, [0, 0, 0.0, {}, 0.0]); suivi[cc] = z; z[0] += 1; if not parti: var w: String = s.crash_msg if s.crash_t > 0.0 else 'sol'; z[3][w] = z[3].get(w, 0) + 1
			if parti: z[1] += 1; Tv = 0.0; z[4] = maxf(z[4], s.speed() * 3.6); _vols(e, S, pasD, k0); z[2] = maxf(z[2], Tv)
func flowde(e: Dictionary) -> float: return e.n
func _glisse(e: Dictionary, dev: float, saut: int, S: Dictionary, pasD: float, k0: int) -> void:
	var n := rng.randi_range(110, 260); var i := 0; var lim := 900
	while i < lim:
		i += 1; var o := {}
		if s.grounded:
			var v := but - Vector2(s.pos.x, s.pos.z); if v.length() < 15.0: return
			var x := wrapf(s.yaw - atan2(v.x, v.y) - dev, -PI, PI)
			if absf(x) > 0.05: o.steer = signf(x)
			o.haut = absf(x) < 0.25
			if saut > 0 and i > n - 50: o.jump = true; o.haut = false
			if i >= n: if saut == 0 or saut == 1 and i >= n: o.jump = false
			if saut == 2 and i > n - 50 and i < n + 200: o.jump = true      # Espace tenu : part à la prochaine cassure
			if i >= n and saut == 0: break
		elif s.air_time > 0.02 and (s._popped or saut == 0):
			s.eta = s._air_left()
			if s.eta > 0.75: break
		pas(o)
		if s.crash_t > 0.0 or s.riding or not s.assis.is_empty(): return
		if i > n + 5 and s.grounded and s.air_time > 0.0 and saut > 0 and not s._jump_held and i > n + 120: break
	if s.grounded: _range(e, "", S, pasD, k0); return
	_vols(e, S, pasD, k0)
func _vols(e: Dictionary, S: Dictionary, pasD: float, k0: int) -> void:
	# en l'air : durée du vol sans rien faire, puis les figures qui tiennent dedans
	var g := garde(); var r0 := rec.duplicate(); var t0 := s.air_time
	var plat := vole({"fl": 0, "demi": 0, "tv": 9.0}); var T := s.air_time
	if plat: _range(e, "", S, pasD, k0)
	Tv = T
	if T > 5.0: var cle := 'vol %d' % int(T * 2.0); vus[cle] = vus.get(cle, 0) + 1
	if T < 1.2: return
	var mx := clampi(int((T - 0.05) / 0.80), 1, 9); var l := []
	for fl in ([mx, mx - 1] if mx > 1 else [1]): for c in ([[2, 0.02, false], [0, 9.0, false], [0, 9.0, true]] if fl == mx else [[2, 0.02, false]]) if fl < 4 else [[2, 0.02, false], [2, maxf(0.3, T - 3.4), true], [4, 0.02, false]]:
		l.append({"fl": fl, "demi": c[0], "tv": c[1], "coup": c[2] and fl > 3, "avant": c[2] and fl < 4, "g": T > 1.9})
	if T > 5.9 and mx != 8: l.append({"fl": 8, "demi": 2, "tv": T - 3.4, "coup": true, "g": true}); l.append({"fl": 8, "demi": 2, "tv": 0.02, "g": true})
	for c in l:
		rends(g); rec = r0.duplicate(); var k1 := s.elan_k; var p0 := Vector2(s.pos.x, s.pos.z); var v0 := s.speed() * 3.6
		if not vole(c): continue
		var j: Dictionary = s.jump_info
		if c.fl >= 7: print("LIGNE ***** ", j.trick.name, " %.2f s, %d km/h, flow +%d %%, net %.2f, (%d, %d), départ %s, %s" % [j.t, v0, (k1 - 1.0) * 100.0, j.net, p0.x, p0.y, e.d[2], e.h])
		if c.fl >= 8:
			var tout := rec.duplicate(); var q = e; while q != null and q.p != null: tout = q.r + tout; q = q.p
			fini.append({"nom": j.trick.name, "t": j.t, "v": v0, "flow": k1 - 1.0, "net": j.net, "x": p0.x, "z": p0.y, "depart": [e.d[0].x, e.d[0].z, e.d[1], e.d[2]], "h": e.h, "duree": tout.size() * DT, "touches": Marshalls.raw_to_base64(tout), "dernier": rec.size() - r0.size(), "c": c, "d": j.d, "pts": j.trick.pts})
		_range(e, "%s (%.1f s) > " % [j.trick.name, j.t], S, pasD, k0)

# grandes cassures : élan d'essai, temps en l'air alors (s), x, z, cap
const BUTS := [[1, 7, 4918.4, 5577.5, 2.356], [1, 7, 4924.5, 5565.8, 2.487], [1, 7, 4928, 5550, 2.4], [1, 7, 4915, 5560, 2.3], [1, 7, 3610, 3675, 3.8], [1, 7, 3432, 3587, 4.19], [1, 7, 5373, 113, 2.2], [1.6, 7.52, 5583.3, 5542.0, 1.309], [1.6, 7.25, 3698.7, 3795.3, 3.796], [1.6, 6.9, 3940.1, 5933.5, 5.89], [1.6, 6.72, 290.1, 3584.0, 4.712], [1.3, 6.64, 3560.4, 3482.7, 4.189], [1.6, 6.59, 5373.1, 114.9, 2.356], [1.6, 6.58, 4134.9, 4152.6, 1.44], [1.6, 6.58, 3595.3, 3415.0, 4.451], [1.3, 6.53, 3596.6, 3413.3, 4.32], [1.6, 6.53, 3782.7, 4053.8, 4.581], [1.6, 6.38, 3542.4, 5975.5, 0.393], [1.6, 6.31, 1739.9, 878.0, 3.011], [1.6, 6.17, 5455.8, 5219.8, 4.058], [1.6, 6.16, 3920.0, 2383.1, 1.963], [1.6, 6.02, 3886.8, 3963.4, 2.749], [1.6, 5.98, 2826.8, 5223.1, 4.581], [1.3, 5.93, 3345.9, 3930.1, 5.498], [1.6, 5.86, -553.7, 5513.0, 5.105], [1.6, 5.85, 1173.8, 3341.2, 2.487], [1.6, 5.85, 4035.0, 1333.8, 1.178], [1.6, 5.84, -213.6, 4754.8, 4.32], [1.3, 5.84, 5658.9, 2701.6, 2.225], [1.3, 5.83, 5306.3, 39.5, 2.618], [1.3, 5.83, 3881.2, 3960.7, 2.88], [1.6, 5.8, 3735.7, 2910.9, 3.665], [1.3, 5.79, 5369.3, 112.0, 2.094], [1.6, 5.78, 3442.8, 1707.2, 1.309], [1.6, 5.73, 5659.4, 2702.7, 2.094], [1.6, 5.73, 3389.6, 3136.8, 4.189], [1.6, 5.72, 958.1, 1671.6, 5.236], [1.3, 5.72, 3409.7, 3204.8, 3.796], [1.6, 5.71, 2095.7, 5772.7, 0.131], [1.6, 5.7, 5286.8, 1276.2, 1.833], [1.6, 5.69, 933.4, 282.4, 3.534], [1.6, 5.68, 3889.3, 3964.8, 3.272], [1.6, 5.68, 1550.5, 3.1, 2.618], [1.6, 5.68, 3514.6, 3516.5, 3.796], [1.3, 5.66, 1733.2, 868.9, 2.749], [1.6, 5.63, 4062.5, 3996.4, 1.178], [1.6, 5.63, 5963.5, 3138.5, 2.749], [1.6, 5.63, 3024.8, 4551.3, 4.32], [1.6, 5.61, 3627.4, 2264.0, 4.712], [1.3, 5.58, 5169.2, 6050.7, 1.309], [1.6, 5.56, 3270.1, 3748.1, 3.403], [1.6, 5.55, 3401.5, 3190.6, 3.796], [1.3, 5.53, 5068.8, 3316.6, 1.702], [1.6, 5.51, 3612.5, 3394.1, 3.665], [1.3, 5.48, 3542.1, 5982.8, 0.262], [1.3, 5.47, 2978.9, 3888.8, 4.974], [1.3, 5.46, 1623.9, 1284.6, 0.654], [1.6, 5.45, 3322.6, 3689.4, 3.665], [1.6, 5.45, 5599.1, 5106.3, 3.272], [1.3, 5.45, 3444.6, 1679.8, 1.44], [1.3, 5.43, 3782.3, 4053.8, 4.581], [1.6, 5.43, 3709.1, 3324.5, 3.534], [1.6, 5.4, 3197.1, 5848.5, 4.581], [1.6, 5.39, 3422.6, 4566.1, 5.236], [1.6, 5.39, 5646.8, 3105.6, 3.011], [1.3, 5.38, 4926.2, 5318.1, 2.094], [1.6, 5.37, 5311.6, 40.5, 2.094], [1.6, 5.35, 1365.6, 1767.3, 1.178], [1.3, 5.34, 2096.1, 5775.6, 0.131], [1.3, 5.34, 3351.0, -294.1, 2.88], [1.6, 5.34, 1695.2, 936.1, 1.44], [1.3, 5.32, 5321.6, 48.6, 2.094], [1.3, 5.31, 3884.7, 3961.7, 3.403], [1.6, 5.3, 3948.8, 5076.6, 2.618]]
