extends SceneTree
# libre.gd [ligne] : sauter d'un siège du télésiège (Clocheret par défaut) tous les 60 m, avec plusieurs figures. Ce qui passe, ce qui tombe et pourquoi ;
# « plat » : angle entre les skis dessinés et la neige à l'instant où l'on touche (0 = parfaitement à plat).
var m; var s: Skier; var st
const DT := 1.0 / 120.0
func _inp(o := {}) -> Dictionary: return {"steer": 0.0, "tuck": 0.0, "brake": 0.0, "push": 0.0, "jump": false, "flip": 0.0}.merged(o, true)
func _tick(o := {}) -> void: st._t += DT; s.step(DT, _inp(o)); m._sync_view(1.0); m._update_body(DT)
func _assis(l: Dictionary, x: float) -> bool:
	var i := 0; var best := INF
	for k in l.n:
		if Station.LIBRES[l.places][st.occupe(k)].is_empty(): continue
		var d := absf(fposmod(k * l.len / l.n + st._tm() * l.speed, l.len) - x); if d < best: best = d; i = k
	var at: float = fposmod(i * l.len / l.n + st._tm() * l.speed, l.len); var p: Vector3 = st.cable(l, at); var f: Vector3 = st.cable(l, at + 1.0) - st.cable(l, at); var y := atan2(f.x, f.z)
	var px: float = st.place_x(l, Station.LIBRES[l.places][st.occupe(i)][0]); var q: Vector3 = st.suspendu(l, at, y, 0.0) * (Station.PIEDS + Vector3(px, 0.0, 0)); s.place(q.x, q.z, y); s._take_off(); s.pos = q + Vector3.UP * 0.05; s.vel = f.normalized() * l.speed; s.events.clear()
	for k in 60: _tick(); if not s.assis.is_empty(): return true
	return false
func _initialize() -> void:
	m = load("res://main.tscn").instantiate(); root.add_child(m); await process_frame; m.set_process(false); m.set_physics_process(false); m.menu.close(); s = m.skier; st = m.station
	var but := "Clocheret"; for a in OS.get_cmdline_user_args(): but = a
	var l := {}; var pres := 1e9
	for f in m.features.lifts:
		if str(f.name) != but: continue
		for e in st.lines:
			for q in e.path:
				var d: float = Vector2(q.x, q.z).distance_to(Vector2(f.pts[0][0], f.pts[0][1]))
				if d < pres: pres = d; l = e
	if l.is_empty() or pres > 40.0: print("LIBRE ligne inconnue : ", but, " ", pres); quit(); return
	for c in ["rien", "un salto tapé", "salto tenu", "vrille tenue", "salto et vrille", "salto, contré à 0,5 s du sol", "salto tenu jusqu'au sol", "vrille tenue jusqu'au sol"]:
		var x := 60.0; var ok := 0; var n := 0; var why := {}; var plats := []; var noms := {}; var hs := []; var im := 0.0
		while x < l.half - 60.0:
			x += 60.0
			if not _assis(l, x): why["pas assis"] = why.get("pas assis", 0) + 1; continue
			hs.append(s.pos.y - m.core.height(s.pos.x, s.pos.z))
			for i in 40: _tick({"jump": true})
			_tick(); n += 1; s.events.clear(); s.jump_info = {}; var res := "?"; var t := 0.0
			for i in 120 * 5:
				var o := {}
				match c:
					"un salto tapé": o.flip = -1.0 if t < 0.45 else 0.0
					"salto tenu": o.flip = -1.0 if t < 0.05 or s.eta > 0.5 else 0.0
					"vrille tenue": o.steer = 1.0 if s.eta > 0.45 else 0.0
					"salto tenu jusqu'au sol": o.flip = -1.0
					"vrille tenue jusqu'au sol": o.steer = 1.0
					"salto et vrille": o.flip = -1.0 if s.eta > 0.5 else 0.0; o.steer = 1.0 if s.eta > 0.5 else 0.0
					"salto, contré à 0,5 s du sol": o.flip = -1.0 if s.eta > 0.5 else (1.0 if s.flip_way != 0 else 0.0)
				if t < 0.02: o = {}
				var b: Basis = m.body.global_transform.basis; var v0 := s.vel.y; _tick(o); t += DT
				if s.grounded or s.crash_t > 0.0:
					var g: Vector3 = m.core.normal(s.pos.x, s.pos.z); plats.append(rad_to_deg(asin(clampf(absf(b.z.normalized().dot(g)), 0.0, 1.0)))); im = maxf(im, -v0)
					res = "ok" if s.crash_t <= 0.0 else s.crash_msg; break
			if res == "ok": ok += 1; var tr: Dictionary = s.jump_info.get("trick", {}); if not tr.is_empty(): noms[tr.name] = noms.get(tr.name, 0) + 1
			else: why[res] = why.get(res, 0) + 1
			for i in 30: if s.crash_t <= 0.0: _tick()
			s._lache()
		plats.sort(); hs.sort(); print("LIBRE %-30s : posé %2d / %2d %s ; skis à plat : médiane %d°, pire %d° ; choc max %.0f m/s ; hauteur %.0f à %.0f m ; %s" % [c, ok, n, why, plats[plats.size() / 2] if plats.size() else -1, plats[-1] if plats.size() else -1, im, hs[0] if hs.size() else 0, hs[-1] if hs.size() else 0, noms])
	quit()
