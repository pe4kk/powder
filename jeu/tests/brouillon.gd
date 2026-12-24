extends SceneTree
# brouillon.gd [nombre] : la réception pardonne-t-elle trop ? Trois joueurs sur quatre tailles de saut (pente de 14°) :
# « au hasard » change de touches n'importe quand jusqu'au sol ; « lâche au hasard » lance une figure et la lâche à un moment tiré au sort ; « soigné » vise une figure, à ±0,08 s près.
# Rend : posé net / posé en vacillant / chute, en %.
class Damee extends Mask:
	func piste(_x: float, _z: float) -> float: return 1.0
var s: Skier; var rng := RandomNumberGenerator.new()
const DT := 1.0 / 120.0
func _inp(o := {}) -> Dictionary: return {"steer": 0.0, "tuck": 0.0, "brake": 0.0, "push": 0.0, "jump": false, "flip": 0.0}.merged(o, true)
func _vol(saut: Array, joueur: String, c: Array) -> int:
	s.place(0.0, 0.0, 0.0); s._take_off(); s.vel = Vector3(0, saut[1], saut[0] / 3.6); s.air_time = 0.0; s.events.clear(); s.jump_info = {}; s._popped = true; s.eta = s._air_left(); s.big = true; s._elan = 1.0; s._prise = 1.0
	var fin := rng.randf_range(0.25, s.eta); var st := 0.0; var fl := 0.0; var tg := 0.0; var e1 := rng.randfn(0.0, 0.08); var e2 := rng.randfn(0.0, 0.08)
	for i in 1200:
		var t := s.air_time; var o := {}
		match joueur:
			"au hasard":
				if t >= tg: tg = t + rng.randf_range(0.1, 0.5); st = float(rng.randi_range(-1, 1)); fl = float(rng.randi_range(-1, 1))
				if t > 0.1: o = {"steer": st, "flip": fl}
			"lâche au hasard":
				if t > 0.12 and t < fin: o = {"steer": 1.0 if c[1] > 0 else 0.0, "flip": -1.0 if c[0] > 0 else 0.0}
			"soigné":
				var tot := absf(s._flips) + absf(s.flip)
				if t > 0.12 and c[0] > 0 and tot + s.flip_v * e1 < TAU * c[0] - 0.9 and s.eta > 0.25: o.flip = -1.0
				if t > 0.12 and c[1] > 0 and absf(s.spin) + absf(s.spin_v) * (0.10 + e2) < c[1] * PI - 0.35 and s.eta > 0.25: o.steer = 1.0
		s.step(DT, _inp(o))
		if s.crash_t > 0.0: return 2
		if s.grounded: return 1 if s.events.has("stagger") else 0
	return 2
func _initialize() -> void:
	var m = load("res://main.tscn").instantiate(); root.add_child(m); await process_frame; m.set_process(false); m.set_physics_process(false); m.menu.close(); s = m.skier; rng.seed = 7
	var hf = load(get_script().resource_path.get_base_dir() + "/pente.gd").new(); s.hf = hf; s.mask = Damee.new("res://data/core_mask_low.png", hf); s.forest.xs.fill(1e6); s.rocks = null; s.solids = null; s.station = null; s.parc = null; hf.tilt = 14.0
	var a := OS.get_cmdline_user_args(); var N := int(a[0]) if a.size() > 0 else 200; var tot := {}
	for saut in [["petit", 40.0, 3.5], ["moyen", 55.0, 6.0], ["grand", 65.0, 9.0], ["énorme", 75.0, 13.0]]:
		for j in [["au hasard", [[0, 0]]], ["lâche au hasard", [[0, 1], [1, 0], [1, 1]]], ["soigné", [[0, 1], [0, 2], [1, 0], [1, 2]] if saut[0] in ["petit", "moyen"] else [[0, 2], [0, 3], [1, 2], [2, 0], [2, 2]]]]:
			var li := ""
			for c in j[1]:
				var r := [0, 0, 0]
				for i in N: r[_vol(saut.slice(1), j[0], c)] += 1
				li += "   %s%3d / %3d / %3d" % ["" if j[0] == "au hasard" else "%d salto %d demi-tours " % c, r[0] * 100 / N, r[1] * 100 / N, r[2] * 100 / N]
				if not tot.has(j[0]): tot[j[0]] = [0, 0, 0, 0]
				for k in 3: tot[j[0]][k] += r[k]
				tot[j[0]][3] += N
			print("BROUILLON %-7s %-16s%s" % [saut[0], j[0], li])
	for j in tot: print("BROUILLON total %-16s net %3d %%, vacille %3d %%, chute %3d %%" % [j, 100 * tot[j][0] / tot[j][3], 100 * tot[j][1] / tot[j][3], 100 * tot[j][2] / tot[j][3]])
	quit()
