extends SceneTree
# elan_vrai.gd : la jauge dit-elle vrai ? Vitesse après 1 à 15 s sur la même pente, avec et sans élan de + 75 %, piste et poudreuse (à lire, pas de verdict)
class Sol extends Mask:
	var p := 1.0
	func piste(_x: float, _z: float) -> float: return p
var s: Skier; var hf
const DT := 1.0 / 120.0
func _inp(o := {}) -> Dictionary: return {"steer": 0.0, "tuck": 0.0, "brake": 0.0, "push": 0.0, "jump": false, "flip": 0.0}.merged(o, true)
func va(e: float, tuck: float, vir: float, v0: float) -> Array:
	s.place(0.0, 0.0, 0.0); var f := Vector3(0, -sin(deg_to_rad(hf.tilt)), cos(deg_to_rad(hf.tilt))); s.vel = f * v0; var o := []; var ks := []
	if e > 0.0: s.elans = [[e * 0.4, 20.0], [e * 0.6, 20.0]]; s._elan_v = maxf(0.10, e / Skier.ELAN_VIENT)      # comme _bonus
	for i in range(1, 120 * 16):
		var st := signf(sin(i * DT * PI / 1.6)) * vir; s.step(DT, _inp({"tuck": tuck, "steer": st})); s.events.clear()
		if i % 120 == 0 and i / 120 in [1, 2, 4, 8, 15]: o.append(s.vel.length() * 3.6); ks.append(s.elan_k)
	return [o, ks]
func croise(tuck: float, vir: float) -> float:
	s.place(0.0, 0.0, 0.0); s.elans = []; s.elan_k = 1.0
	for i in 120 * 25: s.step(DT, _inp({"tuck": tuck, "steer": signf(sin(i * DT * PI / 1.6)) * vir})); s.events.clear()
	return s.vel.length()
func _initialize() -> void:
	var m = load("res://main.tscn").instantiate(); root.add_child(m); await process_frame; m.set_process(false); s = m.skier
	hf = load("res://tests/pente.gd").new(); s.hf = hf; var sol := Sol.new("res://data/core_mask_low.png", hf); s.mask = sol; s.forest.xs.fill(1e6); s.rocks = null; s.solids = null; s.station = null; s.parc = null; m.core = hf
	for p in [1.0, 0.0]:
		sol.p = p
		for a in [4.0, 8.0, 15.0, 25.0]:
			hf.tilt = a
			for g in [[0.0, 0.0, "droit"], [1.0, 0.0, "schuss"], [0.0, 0.6, "virages"]]:
				var v0 := croise(g[0], g[1]); var r := va(0.0, g[0], g[1], v0); var q := va(0.75, g[0], g[1], v0); var t := ""
				for i in 5: t += "  %d s: %3.0f->%3.0f (%+3.0f %%, k %.2f)" % [[1, 2, 4, 8, 15][i], r[0][i], q[0][i], (q[0][i] / maxf(r[0][i], 0.1) - 1.0) * 100.0, q[1][i]]
				print("VRAI %s %2d° %-8s%s" % ["piste " if p > 0.5 else "poudre", a, g[2], t])
	quit()
