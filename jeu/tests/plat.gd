extends SceneTree
# plat.gd : se poser sur du plat au Clocheret. 1) quelle précision faut-il selon la hauteur (écart du salto, écart des skis avec la trajectoire) ; « . » posé, sinon la chute.
# 2) un joueur imprécis (±0,10 s sur ses gestes, réaction 0,2 s) saute des sièges puis d'un très grand tremplin inventé : combien de fois il se pose.
const DT := 1.0 / 120.0
var m; var s: Skier; var rng := RandomNumberGenerator.new()
func _inp(o := {}) -> Dictionary: return {"steer": 0.0, "tuck": 0.0, "brake": 0.0, "push": 0.0, "jump": false, "flip": 0.0}.merged(o, true)
func _lance(p: Vector2, y: float, haut: float, v: Vector3) -> void:
	s.place(p.x, p.y, y); s._take_off(); s.pos = Vector3(p.x, m.core.height(p.x, p.y) + haut, p.y); s.vel = v; s.air_time = 0.0; s.crash_msg = ""; s.events.clear(); s._popped = true; s.eta = s._air_left(); s.big = true; s._elan = 1.0; s._prise = 1.0
## touches d'un joueur : c = [saltos, demi-tours]. Il lâche un peu tôt ou un peu tard, puis redresse avec la touche inverse quand il voit qu'il bascule
func _vol(c: Array) -> Array:
	var e1 := rng.randfn(0.0, 0.10); var e2 := rng.randfn(0.0, 0.10); var vu := []
	for i in 1200:
		var o := {}; var t := s.air_time; var tot := absf(s._flips) + absf(s.flip)
		if t > 0.12 and c[0] > 0 and tot + s.flip_v * e1 < TAU * c[0] - 0.9 and s.eta > 0.25: o.flip = -1.0
		elif s.reste: vu.append(wrapf(absf(s.flip), -PI, PI)); if vu.size() > 24 and vu[-24] > 0.20: o.flip = 1.0
		if t > 0.12 and c[1] > 0 and absf(s.spin) + absf(s.spin_v) * (0.10 + e2) < c[1] * PI - 0.35 and s.eta > 0.25: o.steer = 1.0
		s.step(DT, _inp(o))
		if s.crash_t > 0.0: return [false, s.crash_msg, t]
		if s.grounded:
			for k in 240: s.step(DT, _inp()); if s.crash_t > 0.0: return [false, "après : " + s.crash_msg, t]
			return [true, str(s.jump_info.get("trick", {}).get("name", "")), t]
	return [false, "rien", 0.0]
func _initialize() -> void:
	m = load("res://main.tscn").instantiate(); root.add_child(m); await process_frame; m.set_process(false); m.set_physics_process(false); m.menu.close(); s = m.skier; rng.seed = 5
	var P := Vector2(136.0, 1105.0); var n: Vector3 = m.core.normal(P.x, P.y); var y := atan2(n.x, n.z); var f := Vector3(sin(y), 0, cos(y))
	for H in [8.0, 12.0, 17.0, 22.0, 27.0, 32.0, 40.0]:
		var li := ""
		for up in [0, 10, 20, 30, 45, 60]:
			li += "  %d° " % up
			for al in [0, 10, 20, 35, 50]:
				_lance(P, y, 0.05, f * 12.0 + Vector3.DOWN * sqrt(2.0 * 9.81 * H)); s.meant = true; s.air_time = 2.0; s.yaw = y + deg_to_rad(al); s.flip = deg_to_rad(up); var c := "."
				for i in 360:
					s.step(DT, _inp())
					if s.crash_t > 0.0: c = {"Réception trop violente": "V", "Réception de travers": "T"}.get(s.crash_msg, "S" if "Salto" in s.crash_msg else "?") if i < 6 else "!"; break
				li += c
		print("PLAT chute de %2.0f m (salto à finir : skis à 0, 10, 20, 35, 50° de la trajectoire) %s" % [H, li])
	for g in [["siège, 12 m", 12.0, 5.0, 3.0], ["siège, 17 m", 17.0, 5.0, 3.0], ["tremplin, 15 m + élan", 15.0, 17.0, 9.0], ["énorme, 30 m", 25.0, 17.0, 10.0], ["énorme, 40 m", 34.0, 20.0, 11.0]]:
		for c in [[0, 0], [1, 0], [2, 0], [3, 0], [0, 2], [0, 4], [1, 2], [2, 4]]:
			var ok := 0; var why := {}; var noms := {}; var N := 40; var t := 0.0
			for i in N:
				_lance(P, y, g[1], f * g[2] + Vector3.UP * g[3]); var r := _vol(c); t = r[2]
				if r[0]: ok += 1; noms[r[1]] = noms.get(r[1], 0) + 1
				else: why[r[1]] = why.get(r[1], 0) + 1
			print("PLAT %-22s %d salto, %d demi-tours : posé %3d %% (%.1f s) %s %s" % [g[0], c[0], c[1], 100 * ok / N, t, noms, why])
	quit()
