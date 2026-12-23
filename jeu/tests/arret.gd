extends SceneTree
# arret.gd : élan pris selon la pente (0 à 30, 50, 80 km/h, vitesse au bout de 40 s), et arrêt complet : en freinant, skis en travers, à plat, puis reste-t-il arrêté ?
class Damee extends Mask:
	func piste(_x: float, _z: float) -> float: return 1.0
var s: Skier; var hf
const DT := 1.0 / 120.0
func _inp(o := {}) -> Dictionary: return {"steer": 0.0, "tuck": 0.0, "brake": 0.0, "push": 0.0, "jump": false, "flip": 0.0}.merged(o, true)
func _initialize() -> void:
	var m = load("res://main.tscn").instantiate(); root.add_child(m); await process_frame; m.set_process(false); s = m.skier
	hf = load(get_script().resource_path.get_base_dir() + "/pente.gd").new(); s.hf = hf; s.mask = Damee.new("res://data/core_mask_low.png", hf); s.forest.xs.fill(1e6); s.rocks = null; s.solids = null; s.station = null; s.parc = null; m.core = hf; hf.amp = 0.0
	for a in [5.0, 10.0, 15.0, 20.0, 27.0, 35.0]:
		hf.tilt = a; s.place(0.0, 0.0, 0.0); var t := 0.0; var T := {}
		while t < 40.0:
			s.step(DT, _inp({"push": 1.0, "tuck": 1.0})); t += DT
			for v in [30, 50, 80]: if s.speed() * 3.6 >= v and not T.has(v): T[v] = snappedf(t, 0.1)
		print("ARRET élan pente %2d° : %s, au bout de 40 s %d km/h" % [a, T, roundi(s.speed() * 3.6)])
	for a in [0.0, 1.0, 5.0, 15.0, 25.0, 33.0, 38.0, 43.0]:
		hf.tilt = a; var o := []
		for c in [["frein", 0.0, {"brake": 1.0}, 12.0], ["en travers", PI / 2.0, {}, 3.0], ["face à la pente", 0.0, {}, 1.0]]:
			s.place(0.0, 0.0, c[1]); s.vel = Vector3(sin(c[1]), 0, cos(c[1])) * c[3]; var t := 0.0; var z := -1.0
			while t < 25.0:
				s.step(DT, _inp(c[2])); t += DT
				if s.speed() < 0.02: if z < 0.0: z = t
				else: pass
			var p := s.pos
			for i in 600: s.step(DT, _inp(c[2]))
			o.append("%s : %s, bouge de %.2f m en 5 s" % [c[0], "arrêté en %.1f s" % z if z >= 0.0 else "ne s'arrête pas (%.1f km/h)" % (s.speed() * 3.6), s.pos.distance_to(p)])
		print("ARRET pente %2d° : " % a, "  |  ".join(PackedStringArray(o)))
	quit()
