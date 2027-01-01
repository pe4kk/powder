extends SceneTree
# virages.gd : les virages sont-ils vifs partout ? Flèche du clavier simulée (Main._steer_axis), pente parfaite de 14°. Pour chaque allure et chaque état (piste, poudreuse, schuss ↑ tenu, élan, en arrière) :
# temps pour dévier la trajectoire de 15° puis 45°, puis « inversé » : lancé en virage d'un côté, temps entre l'appui sur l'autre flèche et la trajectoire qui part vraiment de l'autre côté (15°). Défaut au-delà de MAX.
class Sol extends Mask:
	var p := 1.0
	func piste(_x: float, _z: float) -> float: return p
const DT := 1.0 / 120.0
const MAX := [0.45, 1.05, 0.55]          # s ; au-dessus de 100 km/h, 15 % de plus
const ETATS := {"piste": {}, "schuss": {"tk": 1.0}, "poudreuse": {"p": 0.0}, "poudreuse schuss": {"p": 0.0, "tk": 1.0}, "élan +60 %": {"elan": 0.6}, "élan schuss": {"elan": 0.6, "tk": 1.0}, "en arrière": {"sw": true}}
var m; var s: Skier; var hf; var sol: Sol; var st := 0.0; var e := {}
func _pas(key: float) -> void:
	st = m.fleche(st, key, 0.0, s, 1.0, DT)
	if e.has("elan"): s.elan_k = 1.0 + e.elan
	s.step(DT, {"steer": st, "tuck": e.get("tk", 0.0), "brake": 0.0, "push": e.get("tk", 0.0), "jump": false, "flip": 0.0})
func _cap() -> float: return atan2(s.vel.x, s.vel.z)
func _pose(kmh: float) -> void:
	var a := deg_to_rad(14.0); hf.tilt = 14.0; s.place(0.0, 0.0, PI if e.has("sw") else 0.0); s.switch = e.has("sw"); s.safe = 0.0; st = 0.0; s.normal = Vector3(0, cos(a), sin(a)); sol.p = e.get("p", 1.0)
	s.tuck = e.get("tk", 0.0); s.floaty = 1.0; s.vel = Vector3(0, -sin(a), cos(a)) * kmh / 3.6
func _initialize() -> void:
	m = load("res://main.tscn").instantiate(); root.add_child(m); await process_frame
	m.set_process(false); m.set_physics_process(false); m.menu.close(); s = m.skier
	hf = load(get_script().resource_path.get_base_dir() + "/pente.gd").new(); sol = Sol.new("res://data/core_mask_low.png", hf); s.hf = hf; s.mask = sol; s.forest.xs.fill(1e6); s.rocks = null; s.solids = null; s.station = null; s.parc = null; m.core = hf
	var faux := 0
	for k in ETATS:
		e = ETATS[k]
		for v in [30.0, 50.0, 70.0, 90.0, 120.0, 150.0]:
			_pose(v); var t := 0.0; var t15 := 9.0; var t45 := 9.0
			while t < 4.0 and t45 > 8.0:
				_pas(1.0); t += DT; var c := absf(_cap())
				if t15 > 8.0 and c > deg_to_rad(15.0): t15 = t
				if c > deg_to_rad(45.0): t45 = t
			var reste := s.speed() * 3.6; var fin := s.vel
			_pose(v); t = 0.0
			while t < 0.7: _pas(1.0); t += DT
			var bout := _cap(); var inv := 9.0; t = 0.0; var sg := signf(bout)
			while t < 4.0 and inv > 8.0:
				_pas(-1.0); t += DT; bout = maxf(bout * sg, _cap() * sg) * sg
				if (bout - _cap()) * sg > deg_to_rad(15.0): inv = t
			var q := 1.15 if v > 100.0 else 1.0; var bad := t15 > MAX[0] * q or t45 > MAX[1] * q or inv > MAX[2] * q; faux += int(bad)
			print("%-17s %3d km/h : 15° en %.2f s, 45° en %.2f s (reste %3d km/h), inversé en %.2f s%s" % [k, v, t15, t45, reste, inv, "   < mou" if bad else ""])
	for v in [30.0, 60.0, 90.0, 120.0]:      # petite correction : combien dévie une tape sur la flèche
		var o := []
		for d in [0.05, 0.1, 0.2]:
			e = {}; _pose(v); var t := 0.0
			while t < 0.9: _pas(1.0 if t < d else 0.0); t += DT
			o.append("%.2f s : %.1f°" % [d, absf(rad_to_deg(_cap()))])
		print("TAPE %3d km/h  %s" % [v, ", ".join(PackedStringArray(o))])
	print("VIRAGES : %d cas mous sur %d" % [faux, ETATS.size() * 6]); quit()
