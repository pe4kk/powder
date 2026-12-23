extends SceneTree
# télésiège : s'asseoir sur un siège qui monte. Parties (toutes par défaut) : prise (réussite selon l'écart et la vitesse), quai (à l'arrêt, en poussant, de travers),
# montee (chaque ligne en entier : décalage, à-coups, sortie en haut), saut (Espace en route)
var m; var s: Skier; var st: Station; var L := []
const DT := 1.0 / 120.0
func _initialize() -> void:
	m = load("res://main.tscn").instantiate(); root.add_child(m); await process_frame; m.set_process(false); m.set_physics_process(false); s = m.skier; st = m.station
	for l in st.lines: if l.has("places") and l.mms.size() == 5 and not l.tram: L.append(l)
	var a := OS.get_cmdline_user_args(); var all := a.is_empty()
	print("TÉLÉSIÈGE : %d lignes, %d quais" % [L.size(), st.quais.size()])
	if all or a.has("quai"): _quais()
	if all or a.has("prise"): _prise()
	if all or a.has("montee"): _montee(int(a[a.find("montee") + 1]) if a.size() > a.find("montee") + 1 and a[a.find("montee") + 1].is_valid_int() else 1, 0)
	if all or a.has("saut"): _saut()
	quit()

func _inp(o := {}) -> Dictionary: return {"steer": 0.0, "tuck": 0.0, "brake": 0.0, "push": 0.0, "jump": false, "flip": 0.0}.merged(o, true)
func _tick(o := {}) -> void: st._t += DT; s.step(DT, _inp(o))
func _dir(l: Dictionary, x: float) -> Vector3: return (st.cable(l, x + 0.5) - st.cable(l, x - 0.5)).normalized()

## lancé en l'air pour passer, 0,3 s plus tard, à un écart choisi d'une place libre : de côté (dx), en hauteur (dy) ; redescend à 1 m/s à ce moment-là
func _lance(l: Dictionary, i: int, dx: float, dy: float, kmh: float) -> bool:
	var T := 0.3; var x := st.abscisse(l, i, 0.0); x = fposmod(x, l.len); var x1: float = x + l.speed * T; var d := _dir(l, x1); var f := Vector3(d.x, 0, d.z).normalized(); var w := Vector3(f.z, 0, -f.x); var fr: Array = Station.LIBRES[l.places][st.occupe(i)]
	var px := st.place_x(l, fr[0] if dx <= 0.0 else fr[-1])          # la place du bord, écart vers l'extérieur
	var q := st.cable(l, x1) + w * (px + dx) + f * Station.PIEDS.z + Vector3(0, Station.PIEDS.y + dy, 0); var v := f * kmh / 3.6 + Vector3(0, -1.0 + 9.81 * T, 0)
	s.place(q.x, q.z, atan2(f.x, f.z)); s._take_off(); s.pos = q - f * kmh / 3.6 * T - Vector3(0, -1.0 * T + 0.5 * 9.81 * T * T, 0); s.vel = v; s._rail_no = 0.0; s.events.clear()
	for k in 90:
		_tick()
		if not s.assis.is_empty(): return true
		if s.crash_t > 0.0 or s.grounded: return false
	return false
func _siege(l: Dictionary, frac: float) -> int:                          # un siège à peu près à cette hauteur de la ligne
	var step: float = l.len / l.n; return posmod(roundi((frac * l.half - st._t * l.speed) / step), l.n)

func _prise() -> void:
	var spd := [10.0, 20.0, 30.0, 40.0, 50.0, 60.0]
	print("PRISE de côté (hauteur juste), % assis selon l'écart en m\n   km/h   0,0  0,2  0,4  0,6  0,8  1,0  1,2  1,5  2,0")
	for v in spd: _ligne(v, [0.0, 0.2, 0.4, 0.6, 0.8, 1.0, 1.2, 1.5, 2.0], func(e): return [e, 0.0])
	print("PRISE en hauteur (de côté juste), % assis ; + : trop haut\n   km/h  -1,5 -1,2 -0,9 -0,6 -0,3  0,0 +0,3 +0,6 +1,0 +1,5 +2,0")
	for v in spd: _ligne(v, [-1.5, -1.2, -0.9, -0.6, -0.3, 0.0, 0.3, 0.6, 1.0, 1.5, 2.0], func(e): return [0.0, e])
func _ligne(v: float, es: Array, f: Callable) -> void:
	var o := "   %4d " % v
	for e in es:
		var n := 0; var ok := 0
		for l in L:
			for fr in [0.25, 0.5, 0.75]:
				for sg in [-1.0, 1.0]: n += 1; var c: Array = f.call(e); ok += 1 if _lance(l, _siege(l, fr), c[0] * sg, c[1], v) else 0
		o += " %4d" % roundi(100.0 * ok / n)
	print(o)

func _quais() -> void:
	var tot := {}
	for j in L.size():
		var l: Dictionary = L[j]; var q: Array = _quai_de(l)
		if q.is_empty(): print("  ligne %2d : pas de quai (bord du domaine)" % j); continue
		var c: Vector2 = q[1]; var f: Vector2 = q[0]; var w := Vector2(f.y, -f.x); var out: String = "  ligne %2d :" % j
		for e in [["arrêt", 1.0, 0.0, 0.0], ["arrêt +0,5", 1.0, 0.5, 0.0], ["arrêt -0,5", 1.0, -0.5, 0.0], ["arrêt de travers", 1.0, 0.0, 1.2], ["arrêt à l'envers", 1.0, 0.0, PI], ["arrière du quai", -1.5, 0.0, 0.0], ["en poussant", 99.0, 0.0, 0.0], ["par devant", 99.0, 0.0, PI]]:
			var back: float = e[1]; var push := back > 50.0
			if push: back = -float(q[2]) - 1.0
			var av: bool = e[0] == "par devant"; var tour := false; if av: back = float(q[4]) + 1.0
			var p: Vector2 = c + f * back + w * float(e[2]); s.place(p.x, p.y, atan2(f.x, f.y) + e[3])
			if not push: s.pos.y = q[3]
			else: s.vel = Vector3(f.x, 0, f.y) * (-4.0 if av else 4.0)
			var r := "raté"; var t := 0.0; var up := 0.0; var u0 := (Vector2(s.pos.x, s.pos.z) - c).dot(f); var y0 := float(q[3]) - s.pos.y
			for i in 120 * 16:
				var u := (Vector2(s.pos.x, s.pos.z) - c).dot(f); var goes: bool = push or e[0] == "arrière du quai"; var v := (Vector2(s.pos.x, s.pos.z) - c).dot(w); var err := wrapf(s.yaw - atan2(f.x, f.y) + clampf(v * 0.4, -0.7, 0.7), -PI, PI) if goes else 0.0
				if av:                                  # monte par l'avant, dos à la pente, puis se retourne sur place
					tour = tour or u < 2.2; var e2 := wrapf(s.yaw - atan2(f.x, f.y) + (0.0 if tour else PI - clampf(v * 0.4, -0.7, 0.7)), -PI, PI); _tick({"steer": clampf(e2 * 2.0, -1.0, 1.0), "push": 0.0 if tour or s.speed() > 3.0 else 1.0, "brake": 0.6 if tour and s.speed() > 0.3 else 0.0})
				else: _tick({"steer": clampf(err * 2.0, -1.0, 1.0), "push": 1.0 if goes and u < 0.0 and s.speed() < 3.0 else 0.0, "brake": 0.6 if goes and u > 0.0 else 0.0})
				t += DT; up = maxf(up, s.pos.y - float(q[3]))
				if not s.assis.is_empty(): r = "assis"; break
				if s.crash_t > 0.0: r = "CHUTE " + s.crash_msg; break
			if push and r == "raté": out += " [arrêté à %.1f, de côté %.1f, sous le quai de %.1f m]" % [(Vector2(s.pos.x, s.pos.z) - c).dot(f), (Vector2(s.pos.x, s.pos.z) - c).dot(w), float(q[3]) - s.pos.y]
			var k: String = e[0] + " : " + r; tot[k] = tot.get(k, 0) + 1; out += " %s %s %.1f s%s ;" % [e[0], r, t, " (parti de %.1f m, %.1f m sous le dessus)" % [u0, y0] if av else ""]
		if OS.get_cmdline_user_args().has("quai"): print(out)
	print("QUAI (attente jusqu'à 16 s) : ", tot)
## [axe, point du câble côté montée à la gare du bas, longueur de la rampe arrière, hauteur du dessus]
func _quai_de(l: Dictionary) -> Array:
	var d := _dir(l, 0.6); var f := Vector2(d.x, d.z).normalized(); var p: Vector3 = l.path[0]
	for q in st.quais: if not q[3] and (q[0] as Vector2).distance_to(Vector2(p.x, p.z)) < q[2] + 1.0: var mid: float = ((q[0] as Vector2) - Vector2(p.x, p.z)).dot(f); return [f, Vector2(p.x, p.z), q[2] - mid, p.y - 5.0 + 1.70, q[2] + mid]
	return []

func _assis(l: Dictionary, x: float) -> bool:                           # posé d'office au-dessus d'un siège
	for k in 6:
		if _lance(l, posmod(_siege(l, x / l.half) + k, l.n), 0.0, 0.1, 18.0): return true
	return false

func _montee(pas: int, from: int) -> void:
	var tot := {}; var pire := 0.0; var acc := 0.0; var occ := 0; var fin := []
	for j in range(from, L.size(), pas):
		var l: Dictionary = L[j]
		if not _assis(l, 30.0): tot["pas assis"] = tot.get("pas assis", 0) + 1; continue
		var i: int = s.assis.i; var n: int = roundi(s.assis.x / 0.52 + (l.places - 1) * 0.5); if not n in Station.LIBRES[l.places][st.occupe(i)]: occ += 1
		var off := 0.0; var t := 0.0; var v0 := Vector3.INF; var a := 0.0; var ou := 0.0; var low := 99.0; var sac := 0.0; var p0 := s.pos; var pv := Vector3.INF
		while not s.assis.is_empty() and t < 900.0:
			p0 = s.pos; _tick(); t += DT
			if s.assis.is_empty(): break
			var v := (s.pos - p0) / DT
			if t > 1.0:
				var T := st.suspendu(l, st.abscisse(l, i, s.assis.s), s.assis.yaw, s.assis.a); off = maxf(off, (T * (Station.PIEDS + Vector3(s.assis.x, 0, 0))).distance_to(s.pos)); low = minf(low, s.pos.y - m.core.height(s.pos.x, s.pos.z))
				if pv != Vector3.INF and (v - pv).length() > a: a = (v - pv).length(); ou = s.assis.s
			pv = v
		pire = maxf(pire, off); acc = maxf(acc, a); s.events.clear(); var top := s.pos; var res := "repart"; var d := 0.0; var vmin := 99.0; var air := 0.0; var q0 := s.pos
		for k in 120 * 6:
			_tick(); d += Vector2(s.pos.x - q0.x, s.pos.z - q0.z).length(); q0 = s.pos; vmin = minf(vmin, s.speed()); air += 0.0 if s.grounded else DT
			for e in s.events: if e in ["stagger", "bump", "crash"]: res = ("CHUTE " + s.crash_msg) if e == "crash" else "choc"
			s.events.clear()
			if res.begins_with("CHUTE"): break
		if res == "repart" and d < 8.0: res = "s'arrête vite"
		tot[res] = tot.get(res, 0) + 1
		print("  ligne %2d : %4d m en %3.0f s, décalage %.3f m, à-coup %.2f m/s (à %.0f m), au plus bas %.1f m de la neige ; en haut : %s, %.0f m en 6 s, mini %.1f m/s, en l'air %.1f s, piste %.1f" % [j, l.half, t, off, a, ou, low, res, d, vmin, air, m.mask.piste(s.pos.x, s.pos.z)])
	print("MONTÉE : ", tot, ", décalage maximal %.3f m, à-coup maximal %.2f m/s, assis dans un passager %d" % [pire, acc, occ])

func _saut() -> void:
	var par := {}
	for j in L.size():
		var l: Dictionary = L[j]
		for fr in [0.08, 0.2, 0.35, 0.5, 0.65, 0.8, 0.92]:
			for tenu in [0.05, 0.4]:
				if not _assis(l, fr * l.half): continue
				for k in 90: _tick()
				for k in int(tenu / DT): _tick({"jump": true})
				_tick(); if not s.assis.is_empty(): print("  toujours assis après Espace, ligne %d" % j); continue
				var h: float = s.pos.y - m.core.height(s.pos.x, s.pos.z); s.events.clear(); var res := "posé"
				for k in 120 * 6:
					_tick()
					if not s.assis.is_empty(): res = "RASSIS"; break
					if s.crash_t > 0.0: res = "chute " + s.crash_msg; break
					if s.grounded: break
				var c: String = "%2d à %2d m" % [int(h / 3.0) * 3, int(h / 3.0) * 3 + 3]; if not par.has(c): par[c] = {}
				par[c][res] = par[c].get(res, 0) + 1
	var ks := par.keys(); ks.sort(); print("SAUT en route, selon la hauteur :"); for c in ks: print("   ", c, " : ", par[c])
