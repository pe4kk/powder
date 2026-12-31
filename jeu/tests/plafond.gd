extends SceneTree
# plafond.gd : l'élan a-t-il un maximum caché ? Figures géantes posées toutes les 5 s, différentes ou toujours la même : total, élan appliqué, chiffre de la jauge, vitesse gardée sur une pente régulière
class Sol extends Mask:
	func piste(_x: float, _z: float) -> float: return 1.0
var m; var s: Skier; var hf; var bad := 0
const DT := 1.0 / 120.0
func _inp() -> Dictionary: return {"steer": 0.0, "tuck": 1.0, "brake": 0.0, "push": 0.0, "jump": false, "flip": 0.0}
func _fig(fl: int, demi: int, net: float) -> Dictionary:
	s._demi = demi; s._flips = -TAU * fl; s.spin = PI * demi; s._sp_max = s.spin; s._sp_min = 0.0; s._sp_sens = 1.0; s._salto_dabord = false; s._t_rot = 0.0; s._t_vol = 3.0; s.grabs = {}; s._sw0 = false; s._travers = false
	var j := {"t": 4.0, "d": 80.0, "spin": 0.0, "clean": true, "net": net, "trick": s.trick()}; s._bonus(j); s._demi = -1; s._flips = 0.0; s.spin = 0.0; return j
func _serie(titre: String, l: Array, net: float) -> float:
	s.place(0.0, 0.0, 0.0); s.vel = Vector3(0, -0.2, 1) * 28.0; var o := []; var haut := 0.0
	for i in l.size():
		var j := _fig(l[i][0], l[i][1], net)
		for k in 600: s.step(DT, _inp()); s.events.clear(); m.jauge.suivre(s, DT)
		haut = maxf(haut, s.elan_k - 1.0); o.append("%s +%.0f -> total %.0f, applique %.0f, jauge %.0f, %.0f km/h" % [j.trick.name, j.elan * 100.0, s.elan_total() * 100.0, (s.elan_k - 1.0) * 100.0, m.jauge.plein * Skier.ELAN_PLEIN * 100.0, s.speed() * 3.6])
		if absf(m.jauge.plein * Skier.ELAN_PLEIN - s.elan_k + 1.0) > 0.01 or absf(s.elan_k - 1.0 - s.elan_total()) > 0.35: bad += 1
	print("PLAFOND %s\n   %s" % [titre, "\n   ".join(PackedStringArray(o))]); return haut
func _initialize() -> void:
	m = load("res://main.tscn").instantiate(); root.add_child(m); await process_frame; m.set_process(false); m.set_physics_process(false); s = m.skier
	hf = load("res://tests/pente.gd").new(); hf.tilt = 15.0; s.hf = hf; s.mask = Sol.new("res://data/core_mask_low.png", hf); s.forest.xs.fill(1e6); s.rocks = null; s.solids = null; s.station = null; s.parc = null; m.core = hf
	_serie("la meme, tres bien posee", [[7, 8], [7, 8], [7, 8], [7, 8], [7, 8], [7, 8]], 1.0)
	_serie("differentes, posees de justesse", [[7, 8], [7, 9], [7, 10], [6, 8], [6, 9], [7, 11]], 0.0)
	var h := _serie("differentes, tres bien posees", [[7, 8], [7, 9], [7, 10], [6, 8], [6, 9], [7, 11]], 1.0)
	if h < 1.0: bad += 1
	print("PLAFOND bilan : %d défauts, le plus haut + %.0f %%" % [bad, h * 100.0]); quit()
