extends SceneTree
# Lancer : . tests/env.sh; DISPLAY par xvfb-run -a -s "-screen 0 1280x720x24" godot --path . --rendering-driver vulkan --windowed --resolution 1280x720 --fixed-fps 30 -s tests/skieur_vues.gd -- arguments
# --q=N : qualité (2 Haute, 1 Moyenne, 0 Légère, -1 Très légère). 11e champ : inclinaison ; 12e : tenue/casque/skis/neige. Mode arret : skieur immobile, essoufflé.
# skieur_vues.gd sortie "nom:x,z,cap,ambiance,secondes,cam[,mode[,vitesse[,nb,pas]]];…" : vraie boucle du jeu, touches simulées
# cam : jeu fps loin contre dos cote face haut mains pieds oeil<h> ; mode : virages droit chute saut salto arret
class Oeil extends Node:
	var m; var k := "jeu"; var p0 := Vector3.ZERO; var cap := 0.0; var tilt := 0.0
	func _process(_d: float) -> void:
		var c: Camera3D = m.camera; var p: Vector3 = m.v_pos
		m.body.visible = not k.begins_with("oeil")
		if k == "jeu" or k == "fps": return
		if k == "foule":
			var b = null; var bd := 1e9
			for w in m.crowd.who:
				if w.n.visible and w.vel.length() > 2.0 and w.n.global_position.distance_to(p) < bd: bd = w.n.global_position.distance_to(p); b = w
			if b == null: print("AB personne"); return
			var q: Vector3 = b.n.global_position; var dd: Vector3 = b.vel.normalized(); var sd := dd.cross(Vector3.UP).normalized(); c.fov = 45.0
			c.look_at_from_position(q - dd * 2.6 + sd * 2.6 + Vector3(0, 1.6, 0), q + Vector3(0, 0.7, 0)); print("AB foule a ", bd); m.body.visible = true
			m.terrain.update(c.position); m.rocks.suit(c.position); RenderingServer.global_shader_parameter_set("g_eye", c.position); return
		if k.begins_with("oeil"):
			var h := float(k.trim_prefix("oeil")); c.fov = 60.0; var e := p0 + Vector3(0, h, 0); c.look_at_from_position(e, e + Vector3(sin(cap), tan(deg_to_rad(tilt)), cos(cap)) * 10.0)
		else:
			var v := Vector3(m.skier.vel.x, 0, m.skier.vel.z); if v.length() < 0.5: v = Vector3(sin(m.v_yaw), 0, cos(m.v_yaw))
			var bz := v.normalized(); var bx := bz.cross(Vector3.UP).normalized(); c.fov = 45.0
			if k == "contre": var d := Vector3(m.sun.global_basis.z.x, 0, m.sun.global_basis.z.z).normalized(); c.fov = 62.0; c.look_at_from_position(p + Vector3(0, 2.6, 0) - d * 5.0, p + Vector3(0, 1.8, 0) + d * 20.0)
			else:
				var o: Dictionary = {"dos": -bz * 3.6 + bx * 0.5 + Vector3(0, 1.9, 0), "profil": bx * 1.45 + bz * 0.75 + Vector3(0, 1.12, 0), "presjeu": -bz * 2.6 + bx * 0.9 + Vector3(0, 2.0, 0), "ski": -bz * 1.3 + bx * 0.9 + Vector3(0, 1.1, 0), "cote": bx * 3.0 - bz * 0.3 + Vector3(0, 0.9, 0), "face": bz * 3.4 + bx * 1.6 + Vector3(0, 1.0, 0), "haut": -bz * 5.5 + Vector3(0, 4.6, 0), "tete": bz * 1.3 + bx * 0.7 + Vector3(0, 1.45, 0), "pieds": -bz * 1.7 + bx * 1.3 + Vector3(0, 0.9, 0)}
				var a: Dictionary = {"haut": -bz * 1.5, "tete": Vector3(0, 1.25, 0), "pieds": Vector3(0, 0.1, 0), "profil": Vector3(0, 1.45, 0) + bz * 0.35, "presjeu": Vector3(0, 0.95, 0) + bz * 0.4, "ski": Vector3(0, 0.05, 0) + bz * 0.5}
				c.look_at_from_position(p + o[k], p + (a[k] if a.has(k) else Vector3(0, 0.6, 0)))
		m.terrain.update(c.position); m.rocks.suit(c.position); RenderingServer.global_shader_parameter_set("g_eye", c.position)
func touche(n: String, v: float) -> void:
	if v > 0.02: Input.action_press(n, v)
	else: Input.action_release(n)
func _initialize() -> void:
	var a := OS.get_cmdline_user_args(); var m = load("res://main.tscn").instantiate(); root.add_child(m); await process_frame
	m.menu.opts.quality = 2; for w in a: if w.begins_with("--q="): m.menu.opts.quality = int(w.substr(4))
	m._apply_options(); m.menu.close(); m._first_run = false; m.rocks.finish(); var s: Skier = m.skier; var c = m.core
	var ui := "--ui" in a
	var oe := Oeil.new(); oe.m = m; oe.process_priority = 1000; root.add_child(oe)
	if not ui: for l in m.get_children(): if l is CanvasLayer and l != m.aisance.get("_toile"): l.visible = false
	for i in 20: await process_frame
	for v in a[1].split(";", false):
		var nom := v.get_slice(":", 0); var o := v.get_slice(":", 1).split(","); var x := float(o[0]); var z := float(o[1]); var mood := int(o[3]); var tt := float(o[4]); var k: String = o[5]
		var mode: String = o[6] if o.size() > 6 else "virages"; var vit := float(o[7]) if o.size() > 7 else 12.0; var nb := int(o[8]) if o.size() > 8 else 1; var pas := int(o[9]) if o.size() > 9 else 3
		m.menu.opts.mood = mood
		if o.size() > 11: var w := o[11].split("/"); m.menu.opts.wear = int(w[0]); m.menu.opts.casque = int(w[1]); m.menu.opts.skis = int(w[2])
		m._apply_options(); m.aisance.coupe(true)
		var cap := float(o[2]); if cap > 90.0: var n0: Vector3 = c.normal(x, z, 10.0); cap = atan2(n0.x, n0.z)
		if absf(cap) > 7.0: cap = deg_to_rad(cap)
		m.cam_mode = 2 if k == "fps" else 0; oe.k = k; oe.cap = cap; oe.tilt = float(o[10]) if o.size() > 10 else 0.0
		m._depart(Vector3(x, 0, z), cap); s.vel = Vector3(sin(cap), 0, cos(cap)) * (0.0 if mode == "arret" else vit); oe.p0 = Vector3(x, m._ground(x, z), z); m._snap_view()
		var n := int(tt * 30.0); var vp: Viewport = m.aisance.vue(); var e0 := vp.scaling_3d_scale; var tombe := false; var air := 0
		for i in n + nb * pas:
			var t := i / 30.0
			if i == maxi(0, n - 24): m.aisance.coupe(false); vp.scaling_3d_scale = 0.25
			var reste := i - n
			var prend := reste >= 0 and reste % pas == 0
			if prend: vp.scaling_3d_scale = e0
			elif i > n: vp.scaling_3d_scale = 0.25
			var err := wrapf(s.yaw - cap, -PI, PI); var want := 0.6 * sin(t * TAU / 2.8) if mode in ["virages"] else 0.0
			var st := clampf((err - want) * 1.8, -0.9, 0.9) if mode != "arret" else 0.0
			if mode in ["saut", "salto", "vrille"] and not s.grounded: st = 1.0 if mode == "vrille" else 0.0; air += 1
			touche("right", st); touche("left", -st)
			touche("tuck", 1.0 if (mode in ["schuss"]) or (mode == "salto" and not s.grounded) else 0.0)
			touche("jump", 1.0 if mode in ["saut", "salto", "vrille"] and i < n and s.grounded and i > 6 else 0.0)
			touche("brake", 1.0 if mode == "frein" and i > n - 15 else 0.0)
			if mode == "chute" and not tombe and i >= n - 12: tombe = true; s._crash("essai", s.vel)
			if o.size() > 11: var w := o[11].split("/"); if w.size() > 3: m._snowy = float(w[3])
			if mode == "arret" and "effort" in m.body.viv: m.body.viv.effort = 0.8
			if mode == "arret": s.vel = Vector3.ZERO
			await process_frame
			if prend:
				await RenderingServer.frame_post_draw
				root.get_texture().get_image().save_jpg("%s_%s%s.jpg" % [a[0], nom, "" if nb == 1 else "_%d" % (reste / pas)], 0.93)
				print("AB ", nom, " pos ", Vector2(s.pos.x, s.pos.z).round(), " alt ", int(s.pos.y), " cap ", snappedf(s.yaw, 0.01), " v ", snappedf(s.speed() * 3.6, 1), " sol ", s.grounded, " piste ", snappedf(s.on_piste, 0.1), " chute ", s.crash_t > 0.0, " msg ", s.crash_msg)
			if reste >= (nb - 1) * pas and reste >= 0: break
		vp.scaling_3d_scale = e0
		for q in ["left", "right", "tuck", "jump", "brake"]: Input.action_release(q)
		if s.crash_t > 0.0: s.crash_t = 0.0; s.doll = null; s.rising = false
	quit()
