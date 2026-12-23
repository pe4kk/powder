extends SceneTree
# arriere.gd : ski en arrière. Demi-tour d'un petit saut, longue descente dos à la pente, retour par un second demi-tour ; et tout ce qui ne doit PAS y faire entrer ou en faire sortir
class Damee extends Mask:
	func piste(_x: float, _z: float) -> float: return 1.0
var s: Skier; var hf; var bad := 0
const DT := 1.0 / 120.0
func _inp(o := {}) -> Dictionary: return {"steer": 0.0, "tuck": 0.0, "brake": 0.0, "push": 0.0, "jump": false, "flip": 0.0}.merged(o, true)
func _ok(b: bool, t: String) -> void: print("ARRIERE %s %s" % ["ok " if b else "NON", t]); if not b: bad += 1
func _run(sec: float, o := {}) -> void:
	for i in int(sec / DT): s.step(DT, _inp(o))
func _half(dir := 1.0, hold := 0.12, extra := {}) -> Dictionary:
	_run(hold, {"jump": true}.merged(extra)); var v := s.speed(); var tr := {}; s.events.clear(); s.jump_info = {}
	for i in 300:
		var air := not s.grounded; s.step(DT, _inp({"steer": dir if absf(s.spin) < 1.2 or not air else 0.0}.merged(extra)))
		if air and s.grounded: tr = s.trick(); break
	return {"t": tr.get("name", ""), "v0": v * 3.6, "v1": s.speed() * 3.6, "crash": s.events.has("crash"), "stag": s.events.has("stagger"), "clean": s.jump_info.get("clean", null), "k": tr}
func _start(kmh: float) -> void: s.place(0.0, 0.0, 0.0); s.vel = Vector3(0, 0, kmh / 3.6); s.events.clear()
func _initialize() -> void:
	var m = load("res://main.tscn").instantiate(); root.add_child(m); await process_frame; m.set_process(false); s = m.skier; var parc: Parc = m.parc; var core: HeightField = m.core; var msk: Mask = m.mask; var rk = s.rocks; var so = s.solids; var st = s.station
	hf = load(get_script().resource_path.get_base_dir() + "/pente.gd").new(); s.hf = hf; s.mask = Damee.new("res://data/core_mask_low.png", hf); s.forest.xs.fill(1e6); s.rocks = null; s.solids = null; s.station = null; s.parc = null; hf.tilt = 12.0
	for v in [25.0, 40.0, 60.0]:
		_start(v); var a := _half(); _ok(s.switch and not a.crash and not a.stag, "petit saut à %d km/h → en arrière [%s] %d → %d km/h, propre %s" % [v, a.t, a.v0, a.v1, a.clean])
		_run(3.0); var v3 := s.speed(); _ok(s.switch and v3 > v / 3.6 * 0.8, "3 s plus tard, toujours en arrière, %d km/h" % (v3 * 3.6))
		var b := _half(-1.0); _ok(not s.switch and not b.crash and not b.stag and b.t.begins_with("Switch 180"), "second demi-tour → face à la pente [%s] %d → %d km/h  %s" % [b.t, b.v0, b.v1, b.k])
	_start(40.0); _half(); var x0 := s.pos.x; _run(0.9, {"steer": 1.0}); _ok(s.pos.x < x0 - 1.0 and s.switch and s.vel.x < 0.0, "→ va à droite (%.1f m)" % (x0 - s.pos.x)); _run(1.8, {"steer": -1.0}); _ok(s.vel.x > 0.0 and s.switch, "← va à gauche")
	seed(2)
	for i in 40: _run(1.2, {"steer": randf_range(-1, 1), "brake": 1.0 if randf() < 0.25 else 0.0, "tuck": 1.0 if randf() < 0.3 else 0.0, "push": 1.0 if randf() < 0.3 and s.speed() > 3.0 else 0.0})
	_ok(s.switch, "48 s de virages, freinages et ↑ au hasard : toujours en arrière")
	for t in [0.0, 1.0]:
		_start(40.0); _run(14.0, {"tuck": t, "push": t}); var f := s.speed() * 3.6; _start(40.0); _half(); _run(14.0, {"tuck": t, "push": t}); _ok(s.switch, "allure après 14 s, ↑ %s : face %d km/h, en arrière %d km/h" % ["tenue" if t > 0.0 else "lâchée", f, s.speed() * 3.6])
	_start(40.0); _half(1.0, 0.12, {"tuck": 1.0, "push": 1.0}); _run(1.0, {"tuck": 1.0, "push": 1.0}); _ok(s.switch, "demi-tour avec ↑ tenue : reste en arrière")
	_start(40.0); _half(); _run(8.0, {"brake": 1.0, "steer": 0.6}); _run(3.0, {"brake": 1.0}); _ok(s.switch, "freiné jusqu'à %.1f km/h : reste en arrière" % (s.speed() * 3.6)); hf.tilt = 0.0; s.vel = Vector3.ZERO; s.pos.y = 0.0; _run(0.2); _run(0.8, {"push": 1.0, "tuck": 1.0}); _ok(not s.switch, "à l'arrêt, ↑ : se retourne et pousse (%.1f km/h)" % (s.speed() * 3.6)); hf.tilt = 12.0
	_start(40.0); _half(); s._crash("essai"); _ok(not s.switch, "chute : fini"); _start(40.0); _ok(not s.switch, "départ : face à la pente")
	var n := 0
	for i in 60:                                                # sans saut, jamais en arrière
		_start(randf_range(5, 90)); _run(1.0, {"steer": 1.0 if i % 2 else -1.0, "brake": 1.0}); _run(1.0, {"steer": -1.0 if i % 2 else 1.0, "brake": randf()}); s.bumped(Vector3(randf_range(-5, 5), 0, randf_range(-5, 5))); _run(1.0)
		if s.switch: n += 1
	_ok(n == 0, "virages très freinés et chocs entre skieurs : %d / 60 passés en arrière" % n)
	# un saut sans toucher à la direction, ou en gardant la flèche d'un virage : bosses et ondulations comprises
	hf.amp = 0.5; hf.wave = 16.0; n = 0
	for i in 30:
		_start(30.0 + 2.0 * i); _run(6.0, {"steer": [-1.0, -0.7, 0.0, 0.7, 1.0][i % 5]}); if s.switch: n += 1
	_ok(n == 0, "ondulations, flèche tenue, sans Espace : %d / 30 passés en arrière" % n); hf.amp = 0.0
	# rails : demi-tour avant de monter, sortie en arrière
	s.hf = core; s.mask = msk; s.parc = parc; s.rocks = rk; s.solids = so; s.station = st; var on := 0; var outb := 0; var kept := 0; var names := {}; var c := 0
	for r in parc.rails:
		var q: Vector2 = r.o - r.f * 12.0; s.place(q.x, q.y, r.yaw); s.vel = Vector3(r.f.x, 0, r.f.y) * 45.0 / 3.6; s.events.clear(); var was := false; c += 1
		for i in 660:
			var u: float = (Vector2(s.pos.x, s.pos.z) - r.o).dot(r.f); var in_air := not s.grounded and not s.riding and not was
			s.step(DT, _inp({"steer": 1.0 if in_air and absf(s.spin) < 1.9 else s.redresse(), "jump": u < -0.2 and u > -5.0}))
			if s.riding: was = true
			if s.events.has("railed"): names[s.rail_info.name] = names.get(s.rail_info.name, 0) + 1; if s.switch: outb += 1
			if s.events.has("crash"): print("ARRIERE rail chute ", s.crash_msg); break
			s.events.clear()
			if was and s.grounded and not s.riding: _run(0.5); if s.switch: kept += 1; break
		if was: on += 1
	print("ARRIERE rails abordés après un demi-tour : %d / %d montés, %d quittés en arrière, %d posés et restés en arrière  %s" % [on, c, outb, kept, names])
	print("ARRIERE bilan : %d défauts" % bad)
	quit()
