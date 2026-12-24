extends SceneTree
# camera_bosses.gd [--pistes=Tuffes,Crêtes] : le vrai jeu, touches simulées : descente en godille dans les bosses, puis sur une piste lisse. Combien la caméra monte et descend par rapport à sa trajectoire lissée,
# combien de fois par seconde, et quelle part vient du creux des réceptions
func _initialize() -> void:
	var m = load("res://main.tscn").instantiate(); root.add_child(m); await process_frame; m._menu("free"); await process_frame; var s: Skier = m.skier; m.chrono.save = false
	for nom in str(m.args.get("pistes", "Tuffes,Crêtes,Cachette")).split(","): for creux in [true, false]:
		var l: Dictionary = {}
		for c in m.chrono.lines: if c.name.begins_with(nom) and l.is_empty(): l = c
		var p: PackedVector2Array = l.p; var k := 4
		for i in range(4, p.size() - 20): if m.core.bumpy(p[i].x, p[i].y) > 0.5: k = i; break
		var d := p[k + 1] - p[k]; m._depart(Vector3(p[k].x, 0, p[k].y), atan2(d.x, d.y)); s.vel = Vector3(d.x, 0, d.y).normalized() * 8.0; m._snap_view()
		var ys := []; var cr := []; var n := 0; var falls := 0; var vm := 0.0; var land := 0; var g0 := true; var sens := 1.0; var chrono := 0.0
		for i in 1500:
			var at := Vector2(s.pos.x, s.pos.z); for j in range(k, mini(k + 12, p.size())): if p[j].distance_squared_to(at) < p[k].distance_squared_to(at): k = j
			if k > p.size() - 8: break
			var to := p[mini(k + 4, p.size() - 1)] - at; var e := wrapf(s.heading() - atan2(to.x, to.y), -PI, PI); chrono += 1.0 / 60.0
			if chrono > 0.62: chrono = 0.0; sens = -sens
			var key := signf(e) if absf(e) > 0.5 else sens
			for a in ["left", "right"]: Input.action_release(a)
			Input.action_press("right" if key > 0.0 else "left")
			if s.speed() > 11.0: Input.action_press("brake")
			else: Input.action_release("brake")
			if s.speed() < 4.0: Input.action_press("tuck")
			else: Input.action_release("tuck")
			if not creux: m._creux = 0.0; m._creux_v = 0.0
			await process_frame
			if s.crash_t > 0.0: falls += 1; ys.clear(); continue
			if not g0 and s.grounded: land += 1
			g0 = s.grounded; ys.append(m.camera.position.y); cr.append(m._creux); n += 1; vm += s.speed() * 3.6
		var ec := 0.0; var pas := 0.0; var bas := 0.0; var nb := 0
		for i in range(12, ys.size() - 12):
			var moy := 0.0
			for j in range(-12, 13): moy += ys[i + j] / 25.0
			ec = maxf(ec, absf(ys[i] - moy)); pas += absf(ys[i - 1] - 2.0 * ys[i] + ys[i + 1])
		for i in range(1, cr.size()): bas = minf(bas, cr[i]); nb += int(cr[i] < -0.03 and cr[i - 1] >= -0.03)
		print("CAMBOSSES %s %s : %d images, moyenne %d km/h, réceptions %d, images de chute %d ; écart max à la trajectoire %.3f m, secousse moyenne %.2f mm par image² ; creux le plus bas %.3f m, %.1f par 10 s" % [l.name, "avec creux" if creux else "sans creux", n, vm / maxi(1, n), land, falls, ec, 1000.0 * pas / maxi(1, ys.size()), bas, nb * 600.0 / maxi(1, n)])
	quit()
