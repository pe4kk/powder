extends SceneTree
# gain.gd : une figure posée donne de la vitesse en plus pendant 20 s. Pourcentages, qualité de l'arrivée, répétition, plafond ; puis vraie descente (pente de 14°) avec et sans, dans plusieurs allures
class Damee extends Mask:
	func piste(_x: float, _z: float) -> float: return 1.0
var bad := 0; var s: Skier
const DT := 1.0 / 120.0
func _ok(b: bool, t: String) -> void: print("GAIN %s %s" % ["ok " if b else "NON", t]); if not b: bad += 1
func _inp(o := {}) -> Dictionary: return {"steer": 0.0, "tuck": 0.0, "brake": 0.0, "push": 0.0, "jump": false, "flip": 0.0}.merged(o, true)
func _j(deg: int, fl: int, net: float, d := 25.0, t := 2.0) -> Dictionary:
	s._demi = deg / 180; s._flips = -TAU * fl; s.grabs = {}; s._sw0 = false; s._travers = false; var j := {"t": t, "d": d, "net": net, "clean": true, "trick": s.trick()}; s._bonus(j); return j
func _zero(kmh := 0.0) -> void: s.place(0.0, 0.0, 0.0); s.vel = Vector3(0, 0, kmh / 3.6)
func _initialize() -> void:
	var m = load("res://main.tscn").instantiate(); root.add_child(m); await process_frame; m.set_process(false); m.set_physics_process(false); m.menu.close(); s = m.skier
	var hf = load(get_script().resource_path.get_base_dir() + "/pente.gd").new(); s.hf = hf; s.mask = Damee.new("res://data/core_mask_low.png", hf); s.forest.xs.fill(1e6); s.rocks = null; s.solids = null; s.station = null; s.parc = null; hf.tilt = 14.0
	var prec := 0.0
	for e in [[180, 0], [360, 0], [0, 1], [720, 0], [720, 1], [1080, 0], [720, 2], [1080, 2], [1080, 3]]:
		_zero(); var a := _j(e[0], e[1], 0.0); _zero(); var b := _j(e[0], e[1], 1.0); _ok(a.elan > prec and absf(b.elan / a.elan - 1.5) < 0.01, "%-18s %s posé de justesse, %s parfait" % [a.trick.name, m._pour_cent(a.elan), m._pour_cent(b.elan)]); prec = a.elan
	_zero(); _ok(_j(720, 0, 1.0, 1.0, 0.6).elan == 0.0 and s.elans.is_empty(), "sauté sur place : rien")
	_zero(); var r := []; for i in 3: r.append(_j(360, 0, 0.0).elan)
	_ok(r[1] < r[0] * 0.51 and r[2] < r[0] * 0.34, "même figure trois fois : %s" % [r.map(m._pour_cent)]); for i in 4: _j(1080, 3 - i % 2, 1.0)
	_ok(s.elan_total() == Skier.ELAN_MAX, "plafond : %s" % m._pour_cent(s.elan_total())); s._crash("essai"); _ok(s.elans.is_empty() and s.elan_k == 1.0, "chute : tout s'efface")
	s.elan_libre = true; _zero(); for i in 4: _j(1080 - 360 * (i % 2), 3 - i % 3, 1.0)
	_ok(s.elan_total() > Skier.ELAN_MAX + 0.05, "sans limite : %s" % m._pour_cent(s.elan_total())); s.elan_libre = false; _ok(s.elan_total() == Skier.ELAN_MAX, "limite remise : %s" % m._pour_cent(s.elan_total())); s._crash("essai")
	# chaque figure garde son propre compte à rebours : un backflip, puis un double cork 5 s plus tard
	_zero(45.0); var f1: float = _j(0, 1, 1.0).elan
	for i in int(5.0 / DT): s._elan_step(DT)
	var f2: float = _j(720, 2, 1.0).elan; var a5 := s.elan_total()
	for i in int(15.1 / DT): s._elan_step(DT)
	var a20 := s.elan_total()
	for i in int(5.0 / DT): s._elan_step(DT)
	_ok(absf(a5 - f1 - f2) < 1e-4 and absf(a20 - f2) < 1e-4 and s.elan_total() == 0.0, "backflip puis double cork 5 s après : %s ; 20 s après le backflip : %s ; 20 s après le double cork : %s" % [m._pour_cent(a5), m._pour_cent(a20), m._pour_cent(s.elan_total())])
	for c in [["en glisse", {}, 0.09], ["↑ tenue", {"tuck": 1.0, "push": 1.0}, 0.09], ["en virages", {"steer": 1.0}, 0.09], ["petit bonus", {}, 0.03]]:
		var v := []; var z := []; var fin := []; var saut := 0.0
		for avec in [false, true]:
			_zero(45.0)
			for i in int(8.0 / DT): s.step(DT, _inp(c[1].merged({"steer": sin(i * DT * 2.5) * 0.6 if c[1].has("steer") else 0.0}, true)))
			if avec: s.elans.append([c[2], Skier.ELAN_T])
			var z0 := s.pos.z; var vm := 0.0; var n := 0
			for i in int(26.0 / DT):
				var v0 := s.speed(); s.step(DT, _inp(c[1].merged({"steer": sin((8.0 + i * DT) * 2.5) * 0.6 if c[1].has("steer") else 0.0}, true))); saut = maxf(saut, absf(s.speed() - v0) / DT) if avec else saut
				if i * DT > 2.0 and i * DT < 14.5: vm += s.speed(); n += 1
				if i == int(15.0 / DT): z.append(s.pos.z - z0)
			v.append(vm / n * 3.6); fin.append(s.speed() * 3.6)
		_ok(absf(v[1] / v[0] - 1.0 - c[2]) < 0.012 and absf(fin[1] / fin[0] - 1.0) < 0.02, "%-12s bonus de %d %% : %.0f → %.0f km/h (%+.1f %%), %.0f m d'avance pendant le bonus, soit %.1f s ; revenu à l'allure normale ensuite (%.0f, %.0f) ; accélération la plus forte %.1f m/s²" % [c[0], roundi(c[2] * 100), v[0], v[1], 100.0 * (v[1] / v[0] - 1.0), z[1] - z[0], (z[1] - z[0]) / (v[0] / 3.6), fin[0], fin[1], saut])
	print("GAIN bilan : %d défauts" % bad); quit()
