extends SceneTree
# cables_chute.gd : monter sur les câbles partout sur le domaine, ne rien toucher, perdre l'équilibre : il doit retomber debout, jamais en chute
const DT := 1.0 / 120.0
func _initialize() -> void:
	var m = load("res://main.tscn").instantiate(); root.add_child(m); await process_frame; m.set_process(false); m.set_physics_process(false); m.menu.close(); var s: Skier = m.skier
	seed(4); var l := []; for k in m.station.cables: for r in m.station.cables[k]: if not r.has("arc"): l.append(r)
	l.shuffle(); var n := 0; var ok := 0; var why := {}; var hs := []; var t0 := Time.get_ticks_msec(); var bout := 0
	for r in l:
		if Time.get_ticks_msec() - t0 > 55000: break
		var u: float = lerpf(r.a, r.b, 0.15); var p := Parc.rail_at(r, u); s.place(p.x, p.z, r.yaw); s._take_off(); s.pos = p + Vector3.UP * 0.2; s.vel = Vector3(r.f.x, 0, r.f.y) * randf_range(5.0, 16.0); s.events.clear(); s.crash_msg = ""; s.safe = 0.0
		var i := 0; var pris := false; var h := 0.0
		while i < 120 * 60:
			var avant := s.riding; s.step(DT, {"steer": 0.0, "tuck": 0.0, "brake": 0.0, "push": 0.0, "jump": false, "flip": 0.0}); i += 1; pris = pris or s.riding
			if avant and not s.riding: h = s.pos.y - s._h(s.pos.x, s.pos.z); break
			if not pris and i > 60: break
		if not pris or absf(s.equi) < 0.9: bout += 1; continue
		n += 1; hs.append(h); var j := 0
		while j < 120 * 7 and s.crash_t <= 0.0 and not (s.grounded and s.air_time > 0.0 and j > 30): s.step(DT, {"steer": 0.0, "tuck": 0.0, "brake": 0.0, "push": 0.0, "jump": false, "flip": 0.0}); j += 1
		for q in 90: if s.crash_t <= 0.0: s.step(DT, {"steer": 0.0, "tuck": 0.0, "brake": 0.0, "push": 0.0, "jump": false, "flip": 0.0})
		if s.crash_t <= 0.0: ok += 1
		else: why["%s %s" % [s.crash_msg, r.nom if r.has("nom") else ""]] = why.get("%s %s" % [s.crash_msg, r.nom if r.has("nom") else ""], 0) + 1
	hs.sort(); print("CABLES %d pertes d'équilibre, %d posées debout, hauteur médiane %.0f m, au plus %.0f m, autres sorties %d ; chutes : %s" % [n, ok, hs[hs.size() / 2] if n else 0, hs[-1] if n else 0, bout, why]); quit()
