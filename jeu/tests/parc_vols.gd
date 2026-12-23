extends SceneTree
# parc_vols.gd [--part=i/n] : chaque table et chaque module du snowpark, lancé de l'élan à plusieurs vitesses (visée à la lèvre, -20 %, +20 %), droit, sauté, avec 360, avec salto, décalé ;
# puis des descentes complètes, touche ↑ tenue ou non, Espace à chaque lèvre ou non. Donne vitesse à la lèvre, longueur, hauteur, temps en l'air, choc (chute au-delà de 15) et chutes.
# arguments : --vise=bleue:55,rouge:62,noire:70 (km/h à la lèvre)
var m; var s: Skier; var P: Parc; var tot := {}
func _initialize() -> void:
	m = load("res://main.tscn").instantiate(); root.add_child(m); await process_frame; m.set_process(false); s = m.skier; P = m.parc
	var vise := {"bleue": 56.0, "rouge": 62.0, "noire": 70.0}; var part: PackedStringArray = str(m.args.get("part", "0/1")).split("/"); var n := -1
	for q in str(m.args.get("vise", "")).split(",", false): vise[q.get_slice(":", 0)] = float(q.get_slice(":", 1))
	for e in P.mods:
		if not e.kind in ["table", "forme", "doux"]: continue
		n += 1
		if n % int(part[1]) != int(part[0]): continue
		var v0: float = vise[e.ligne]; var out := []
		for c in [["droit", 0.8], ["droit", 1.0], ["droit", 1.2], ["Espace", 0.8], ["Espace", 1.0], ["Espace", 1.2], ["360", 0.8], ["360", 1.0], ["360", 1.2], ["salto", 0.8], ["salto", 1.0], ["salto", 1.2], ["décalé", 1.0], ["biais", 1.0]]: out.append(_un(e, c[0], v0 * c[1]))
		print("%s %s %s s=%d plat %.0f m\n   %s" % [e.kind, e.get("nom", ""), e.ligne, e.s, e.gap, "\n   ".join(PackedStringArray(out))])
	if part[0] == "0": for l in [["bleue", 25.0], ["rouge", 1.0], ["noire", -24.0]]: for tk in [0.0, 0.35, 1.0]: for sp in [false, true]: _passage(l[0], l[1], tk, sp)
	print("TOTAL %s" % tot); quit()
func _inp(o := {}) -> Dictionary: return {"steer": 0.0, "tuck": 0.0, "brake": 0.0, "push": 0.0, "jump": false, "flip": 0.0}.merged(o, true)
func _compte(k: String, chute: bool) -> void:
	if not tot.has(k): tot[k] = [0, 0]
	tot[k][0] += 1; tot[k][1] += int(chute)

## lancé 1 m avant le début de la forme ; la vitesse de départ est ajustée pour donner la vitesse voulue à la lèvre
func _un(e, c: String, want: float) -> String:
	var v := want * 1.08; var r := {}
	for k in 6 if e.get("net", true) else 1:
		r = _vol(e, "droit", v)
		if not r.vol: v *= 1.06; continue
		if absf(r.v - want) < 0.7: break
		v = maxf(20.0, v + (want - r.v) * 0.9)
	if not e.get("net", true): v = want
	if c != "droit": r = _vol(e, c, v)
	_compte(c, r.chute != "")
	return "%s %.0f km/h : %s%.0f m, %.1f s, +%.1f m, choc %.0f%s" % [c, r.v if e.get("net", true) else want, ("CHUTE " + r.chute + " ") if r.chute != "" else ("court " if r.d < e.gap and e.kind == "table" else ""), r.d, r.t, r.h, r.choc, r.fig]
func _vol(e, c: String, kmh: float) -> Dictionary:
	var a: float = -e.u0 + 1.0; var dv := 0.0; var yw := 0.0
	if c == "décalé": dv = e.wk - 0.5
	if c == "biais": yw = 0.12; dv = -a * sin(yw) * 0.8
	var q: Vector2 = e.o - e.f * a + e.w * dv; s.place(q.x, q.y, e.yaw - yw); s.vel = Vector3(sin(s.yaw), 0, cos(s.yaw)) * kmh / 3.6; s.events.clear(); s.safe = 0.0
	var r := {"v": 0.0, "d": 0.0, "t": 0.0, "h": 0.0, "choc": 0.0, "chute": "", "vol": false, "fig": ""}; var fly := false; var saut := c in ["Espace", "360", "salto"]; var fini := false; var x0 := 0.0
	for i in 720:
		var u: float = (Vector2(s.pos.x, s.pos.z) - e.o).dot(e.f); var air := not s.grounded; var pre: Vector3 = s.vel
		s.step(1.0 / 120.0, _inp({"jump": saut and u > -7.0 and s.grounded and not fly and not fini, "steer": 1.0 if c == "360" and air and absf(s.spin) < 4.6 else 0.0, "flip": 1.0 if c == "salto" and air and s.air_time > 0.06 and s._flips == 0.0 else 0.0}))
		if s.events.has("crash"): r.chute = s.crash_msg + (" choc %.0f" % -pre.dot(s.normal)); break
		if not s.grounded and not fly and not fini and u > (-1.0 if e.get("net", true) else 0.0): fly = true; r.vol = true; r.t = 0.0; r.v = pre.length() * 3.6; x0 = u
		if fly and not s.grounded: r.h = maxf(r.h, s.pos.y - P.hf.height(s.pos.x, s.pos.z)); r.t = s.air_time; r.d = u - x0
		if fly and s.grounded and r.t < 0.15: fly = false
		elif fly and s.grounded: fly = false; fini = true; r.choc = maxf(r.choc, -pre.dot(s.normal)); if c in ["360", "salto"] and s.events.has("jumped"): r.fig = " [" + s.jump_info.trick.name + "]"
		s.events.clear()
		if u > e.u1 + 12.0 and s.grounded: break
	return r

func _passage(nom: String, v: float, tk: float, saut: bool) -> void:
	var a := P.at(20.0); s.place(a.x, a.z, P.yaw_at(20.0)); s.vel = Vector3(sin(s.yaw), 0, cos(s.yaw)) * 5.0; s.events.clear(); var t := 0.0; var log := []; var falls := 0; var top := 0.0; var air := 0.0; var pre := Vector3.ZERO; var was := true
	for i in 120 * 110:
		var p := Vector2(s.pos.x, s.pos.z); var w := P.where(p)
		if w.x > 705.0 or (w.x < 0.0 and t > 3.0): break
		var g := P.at(minf(w.x + 9.0 + s.speed() * 0.8, 728.0), v * smoothstep(60.0, 116.0, w.x) * (1.0 - smoothstep(645.0, 685.0, w.x))); var off := wrapf(atan2(g.x - s.pos.x, g.z - s.pos.z) - s.yaw, -PI, PI); var j := false
		if saut: for e in P.mods: if e.kind in ["table", "forme"] and e.ligne == nom: var u: float = (p - e.o).dot(e.f); j = j or (u > -8.0 and u < 0.5)
		pre = s.vel; was = s.grounded; var st := clampf(-off * 2.0, -1.0, 1.0) if s.grounded else 0.0      # comme un joueur : il se relève pour tourner
		s.step(1.0 / 120.0, _inp({"steer": st, "tuck": tk * (1.0 - smoothstep(0.1, 0.4, absf(st))), "push": 1.0 if s.speed() < 6.0 or tk > 0.0 else 0.0, "jump": j and s.grounded})); t += 1.0 / 120.0
		if was and not s.grounded: log.append("%.0f km/h s%.0f" % [pre.length() * 3.6, w.x]); top = 0.0
		if not s.grounded: air += 1.0 / 120.0; top = maxf(top, s.pos.y - P.hf.height(s.pos.x, s.pos.z))
		if not was and s.grounded and log.size() > 0: log[-1] += " → %.0f m %.1f s +%.1f choc %.0f" % [Vector2(s.pos.x - s.takeoff.x, s.pos.z - s.takeoff.z).length(), s.jump_info.get("t", 0.0) if s.events.has("jumped") else 0.0, top, -pre.dot(s.normal)]
		for ev in s.events:
			if ev == "crash": falls += 1; log.append("CHUTE %s s%.0f choc %.0f" % [s.crash_msg, w.x, -pre.dot(s.normal)])
			if ev == "railed": log.append(s.rail_info.name)
		s.events.clear()
	_compte("passage", falls > 0)
	print("PASSAGE %s ↑ %d %% %s : %.0f s, en l'air %.1f s, chutes %d\n   %s" % [nom, roundi(tk * 100), "Espace" if saut else "droit", t, air, falls, " | ".join(PackedStringArray(log.filter(func(q): return not q.contains(" 0.0 s"))))])
