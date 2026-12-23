extends SceneTree
# elan.gd : figures possibles selon la vitesse et la pente, avec la seule impulsion des jambes (pente parfaite, sans tremplin) ; puis les petites ondulations sans zone de bosses
class Damee extends Mask:
	func piste(_x: float, _z: float) -> float: return 1.0
var s: Skier; var hf
const DT := 1.0 / 120.0
func _inp(o := {}) -> Dictionary: return {"steer": 0.0, "tuck": 0.0, "brake": 0.0, "push": 0.0, "jump": false, "flip": 0.0}.merged(o, true)
## saut préparé pendant « hold » s ; rend le nom de la figure posée, ou la chute
func _jump(kmh: float, hold: float, turn: float, flip: float) -> String:
	s.place(0.0, 0.0, 0.0); var f := Vector3(0, -sin(deg_to_rad(hf.tilt)), cos(deg_to_rad(hf.tilt))); s.vel = f * kmh / 3.6; s.events.clear()
	for i in int(hold / DT): s.step(DT, _inp({"jump": true})); s.vel = f * kmh / 3.6; if not s.grounded: break
	s.jump_info = {}
	for i in 600:
		var air := not s.grounded; var on := air and (absf(s.spin) < turn - 1.7 if turn > 4.0 else absf(s.spin) < 1.2)
		s.step(DT, _inp({"steer": 1.0 if on and turn > 0.0 else 0.0, "flip": flip if air and s.air_time > 0.06 and s._flips == 0.0 else 0.0}))
		if s.events.has("crash"): return "CHUTE " + s.crash_msg
		if air and s.grounded: return "%d%s" % [roundi(absf(s.spin) / PI) * 180, " salto" if absf(s._flips) > 6.0 else ""]
		s.events.clear()
	return "?"
func _initialize() -> void:
	var m = load("res://main.tscn").instantiate(); root.add_child(m); await process_frame; m.set_process(false); s = m.skier
	hf = load(get_script().resource_path.get_base_dir() + "/pente.gd").new(); s.hf = hf; s.mask = Damee.new("res://data/core_mask_low.png", hf); s.forest.xs.fill(1e6); s.rocks = null; s.solids = null; s.station = null; s.parc = null; m.core = hf
	for h in [0.12, 0.6]:
		print("ELAN --- %s" % ("petit saut (Espace tapé)" if h < 0.3 else "grand saut (Espace tenu)"))
		for a in [0.0, 5.0, 10.0, 15.0, 20.0, 25.0, 30.0]:
			hf.tilt = a; var row := []
			for v in [0.0, 10.0, 20.0, 25.0, 30.0, 40.0, 50.0, 70.0]:
				row.append("%2d km/h : %s / %s / %s" % [v, _jump(v, h, PI, 0.0), _jump(v, h, TAU, 0.0), _jump(v, h, 0.0, -1.0)])
			print("ELAN pente %2d° (demande 180 / 360 / salto)   " % a, "  |  ".join(PackedStringArray(row)))
	hf.tilt = 14.0
	for w in [[0.0, 12.0], [0.15, 9.0], [0.25, 12.0], [0.4, 20.0], [0.6, 12.0], [0.9, 16.0]]:
		hf.amp = w[0]; hf.wave = w[1]; var o := []
		for v in [40.0, 60.0, 80.0]:
			s.place(0.0, 0.0, 0.0); s.vel = Vector3(0, 0, v / 3.6); s.events.clear(); var wob := 0; var fl := 0; var air := 0.0; var amax := 0.0; var n := 0
			for i in 120 * 12:
				s.step(DT, _inp()); s.vel = s.vel.limit_length(v / 3.6); if not s.grounded: air += DT; amax = maxf(amax, s.air_time); 
				if s.events.has("stagger"): wob += 1
				if s.events.has("crash"): fl += 1; break
				s.events.clear(); n += 1
			o.append("%d km/h : en l'air %.1f s sur 12 (plus long %.2f), vacille %d, chutes %d, cap %.2f°" % [v, air, amax, wob, fl, rad_to_deg(s.yaw)])
		print("ONDULATIONS %.2f m tous les %d m   " % w, "  |  ".join(PackedStringArray(o)))
	quit()
