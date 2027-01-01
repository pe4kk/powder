extends SceneTree
# vues.gd sortie "nom:x,z,cap,ambiance,secondes,cam[,mode[,vitesse[,nb,pas]]];…" : vraie boucle du jeu, touches simulées
# cam « surf » : un snowboardeur descend 14 m devant le joueur, vu de derrière ; surfface, surfcote, surfassis (il va s'asseoir au bord)
# mode « bosses » : il passe entre les bosses (pilote_bosses.gd) à l'allure donnée ; « balance » : gauche-droite sans regarder, un virage en 0,85 s ; cam bface, bdos, bcote : fixes par rapport à la descente, pas aux skis
# cam « jeuvers » : vue du jeu, la souris tourne le regard vers le cap donné (à l'arrêt, devant une crête)
# cam « jeusurf » : vue du jeu, un snowboardeur juste devant ; mode « rejeu » : comme grab, puis revoir son saut au ralenti une seconde après la réception
# cam : jeu fps loin contre dos cote face haut mains pieds oeil<h> ; mode : virages droit chute saut salto arret ; casque nuque gants chaussures souffle ; mode grab
const Pil := preload("res://tests/pilote_bosses.gd")
class Oeil extends Node:
	var m; var k := "jeu"; var p0 := Vector3.ZERO; var cap := 0.0; var tilt := 0.0; var surf0 := Vector3.INF; var age := 0.0
	func _process(_d: float) -> void:
		var c: Camera3D = m.camera; var p: Vector3 = m.v_pos
		m.body.visible = not k.begins_with("oeil")
		if k == "jeuvers": var f := -c.global_basis.z; m.look_off.x += wrapf(cap - atan2(f.x, f.z), -PI, PI) * 0.4; return
		if k == "jeusurf" and surf0 != p0 or age > 0.0 and k == "jeusurf" and age < 0.05: surf0 = p0; m.crowd._locate(p); var w = m.crowd.who[7]; w.path = m.crowd._mine[0]; w.s = m.crowd._mine[1] + 20.0; w.v = 13.0; w.amp = 5.0; w.wl = 48.0; w.off = 0.0; w.halte = 99.0; w.frein = 0.0; w.fall = 0.0; m.crowd._put(w)
		if k == "jeu" or k == "fps" or k == "jeusurf": return
		if k.begins_with("surf"):
			var w = m.crowd.who[int(k.right(2))] if k.right(2).is_valid_int() else m.crowd.who[7]
			if surf0 != p0: surf0 = p0; m.crowd._locate(p); w.path = m.crowd._mine[0]; w.s = m.crowd._mine[1] + 14.0; w.v = 10.0; w.amp = 5.5; w.wl = 48.0; w.off = 0.0; w.halte = 99.0; w.frein = 0.0; w.fall = 0.0; m.crowd._put(w); age = 0.0
			age += _d; if "assis" in k and w.arret == null and w.frein == 0.0 and age > 1.0: w.halte = -1.0
			if w.arret != null: w.arret.halte = 1e6
			var q: Vector3 = w.arret.pos if w.arret != null else w.n.global_position; var dd: Vector3 = Vector3(m.crowd._at(m.crowd.paths[w.path], w.s)[1].x, -0.15, m.crowd._at(m.crowd.paths[w.path], w.s)[1].y).normalized() if w.path >= 0 else Vector3.BACK; var sd := dd.cross(Vector3.UP).normalized(); c.fov = 45.0; m.body.visible = false
			if int(age * 30.0) % 10 == 0: print("AB surf lean ", snappedf(w.lean, 0.01), " v ", snappedf(w.vel.length(), 0.1), " frein ", snappedf(w.frein, 0.01), " gerbe ", m.crowd.gerbe.emitting, " ", snappedf(m.crowd.gerbe.amount_ratio, 0.01), " few ", m.crowd.few, " a ", snappedf(m.crowd.gerbe.global_position.distance_to(w.pos), 0.1))
			var o: Vector3 = -dd * 4.2 + sd * 1.0 + Vector3(0, 1.7, 0); if "face" in k: o = dd * 4.4 + sd * 1.5 + Vector3(0, 0.9, 0)
			elif "pied" in k: o = -dd * 2.2 + sd * 1.0 + Vector3(0, 0.8, 0)
			elif "cote" in k: o = dd * 0.5 + sd * 4.4 + Vector3(0, 1.2, 0)
			elif "assis" in k: o = dd * 3.6 - sd * w.cote * 2.0 + Vector3(0, 1.3, 0)
			var e := q + o; e.y = maxf(e.y, m.core.height(e.x, e.z) + 0.6); c.look_at_from_position(e, q + Vector3(0, 0.75, 0)); m.terrain.update(c.position); m.rocks.suit(c.position); RenderingServer.global_shader_parameter_set("g_eye", c.position); return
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
			if k[0] == "b": v = Vector3(sin(m._cap_moy), 0, cos(m._cap_moy)); p.y -= m.core.bump(p.x, p.z) * 0.8
			var bz := v.normalized(); var bx := bz.cross(Vector3.UP).normalized(); c.fov = 45.0
			if k == "contre": var d := Vector3(m.sun.global_basis.z.x, 0, m.sun.global_basis.z.z).normalized(); c.fov = 62.0; c.look_at_from_position(p + Vector3(0, 2.6, 0) - d * 5.0, p + Vector3(0, 1.8, 0) + d * 20.0)
			else:
				var o: Dictionary = {"bface": bz * 5.2 + Vector3(0, 0.7, 0), "bdos": -bz * 4.6 + Vector3(0, 2.4, 0), "bcote": bx * 4.6 + bz * 0.3 + Vector3(0, 0.9, 0), "dos": -bz * 3.6 + bx * 0.5 + Vector3(0, 1.9, 0), "cote": bx * 3.0 - bz * 0.3 + Vector3(0, 0.9, 0), "face": bz * 3.4 + bx * 1.6 + Vector3(0, 1.0, 0), "haut": -bz * 5.5 + Vector3(0, 4.6, 0), "tete": bz * 1.3 + bx * 0.7 + Vector3(0, 1.45, 0), "pieds": -bz * 1.7 + bx * 1.3 + Vector3(0, 0.9, 0),
					"casque": bz * 1.35 + bx * 0.95 + Vector3(0, 1.62, 0), "nuque": -bz * 1.5 + bx * 0.7 + Vector3(0, 1.75, 0), "gants": bz * 1.5 + bx * 0.6 + Vector3(0, 1.1, 0), "chaussures": bz * 0.95 + bx * 1.25 + Vector3(0, 0.62, 0), "souffle": bz * 1.0 + bx * 2.6 + Vector3(0, 1.45, 0)}
				var a: Dictionary = {"haut": -bz * 1.5, "tete": Vector3(0, 1.25, 0), "pieds": Vector3(0, 0.1, 0), "casque": bz * 0.2 + Vector3(0, 1.42, 0), "nuque": Vector3(0, 1.38, 0), "gants": bz * 0.3 + bx * 0.1 + Vector3(0, 0.85, 0), "chaussures": bz * 0.1 + Vector3(0, 0.16, 0), "souffle": bz * 0.35 + Vector3(0, 1.3, 0)}
				if k in ["casque", "nuque", "gants", "chaussures"]: c.fov = 32.0
				c.look_at_from_position(p + o[k], p + (a[k] if a.has(k) else Vector3(0, 0.6, 0)))
		m.terrain.update(c.position); m.rocks.suit(c.position); RenderingServer.global_shader_parameter_set("g_eye", c.position)
func touche(n: String, v: float) -> void:
	if v > 0.02: Input.action_press(n, v)
	else: Input.action_release(n)
func _initialize() -> void:
	var a := OS.get_cmdline_user_args(); var m = load("res://main.tscn").instantiate(); root.add_child(m); await process_frame
	m.menu.opts.quality = 3 if "--q3" in a else 2; m._apply_options(); m.menu.close(); m._first_run = false; m.rocks.finish(); var s: Skier = m.skier; var c = m.core
	var ui := "--ui" in a; var net := "--net" in a      # --net : les 14 images d'avant sont peintes en entier (FSR 2 se sert des précédentes) ; --fsr=1..3
	var oe := Oeil.new(); oe.m = m; oe.process_priority = 1000; root.add_child(oe)
	if not ui: for l in m.get_children(): if l is CanvasLayer and l != m.aisance.get("_toile"): l.visible = false
	for i in 20: await process_frame
	for v in a[1].split(";", false):
		var nom := v.get_slice(":", 0); var o := v.get_slice(":", 1).split(","); var x := float(o[0]); var z := float(o[1]); var mood := int(o[3]); var tt := float(o[4]); var k: String = o[5]
		var mode: String = o[6] if o.size() > 6 else "virages"; var vit := float(o[7]) if o.size() > 7 else 12.0; var nb := int(o[8]) if o.size() > 8 else 1; var pas := int(o[9]) if o.size() > 9 else 3
		if o[3].contains("."): m.args["heure"] = float(o[3]); m._heure_de = -1; mood = 0
		m.menu.opts.mood = mood; m._apply_options(); m.aisance.coupe(true)
		var cap := float(o[2]); if cap > 90.0: var n0: Vector3 = c.normal(x, z, 10.0); cap = atan2(n0.x, n0.z)
		if absf(cap) > 7.0: cap = deg_to_rad(cap)
		m.cam_mode = 2 if k == "fps" else 0; oe.k = k; oe.cap = cap; oe.tilt = float(o[10]) if o.size() > 10 else 0.0
		m._depart(Vector3(x, 0, z), cap); s.vel = Vector3(sin(cap), 0, cos(cap)) * (0.0 if mode == "arret" else vit); oe.p0 = Vector3(x, m._ground(x, z), z); m._snap_view()
		var P = Pil.new(s, c); P.part(cap); P.vmax = vit
		var n := int(tt * 30.0); var vp: Viewport = m.aisance.vue(); var e0 := vp.scaling_3d_scale; var tombe := false; var air := 0; var sol := 0
		for i in n + nb * pas:
			var t := i / 30.0
			if i == maxi(0, n - 24): m.aisance.coupe(false); vp.scaling_3d_scale = 0.25
			if net and i == n - 14: vp.scaling_3d_scale = e0
			var reste := i - n
			var prend := reste >= 0 and reste % pas == 0
			if prend: vp.scaling_3d_scale = e0
			elif i > n and not net: vp.scaling_3d_scale = 0.25
			var err := wrapf(s.yaw - cap, -PI, PI); var want := 0.6 * sin(t * TAU / 2.8) if mode in ["virages"] else 0.0
			var st := clampf((err - want) * 1.8, -0.9, 0.9) if mode != "arret" else 0.0
			if mode in ["saut", "salto", "vrille"] and not s.grounded: st = 1.0 if mode == "vrille" else 0.0; air += 1
			var fr := 0.0
			if mode == "bosses": var q: Array = P.touches(1.0 / 30.0); P.st = m._steer; st = q[0]; fr = q[1]
			if mode == "balance": st = signf(sin(t * PI / 0.85)); fr = clampf((s.speed() - vit) / 2.0, 0.0, 1.0)
			touche("right", st); touche("left", -st)
			touche("tuck", 1.0 if (mode in ["schuss"]) or (mode == "salto" and not s.grounded) else 0.0)
			touche("jump", 1.0 if mode in ["saut", "salto", "vrille"] and i < n and s.grounded and i > 6 else 0.0)
			if mode == "rejeu":
				if air > 20 and s.grounded and not m.rejeu.on(): sol += 1; if sol == 30: m.rejeu.entre(); m.rejeu.lent = true; m.rejeu.t = maxf(m.rejeu.debut, m.rejeu.fin - 2.6)
			if mode == "rejeu" and (sol > 0 or m.rejeu.on()): touche("jump", 0.0)
			elif mode in ["grab", "rejeu"]: air = air + 1 if not s.grounded else (air if mode == "rejeu" and air > 20 else 0); touche("jump", 1.0 if (air > 3 if not s.grounded else Vector2(s.pos.x - x, s.pos.z - z).length() > 20.0) else 0.0)      # partir 34 m avant un tremplin
			touche("brake", 1.0 if mode == "frein" and i > n - 15 or mode == "stop" else fr)
			if mode == "chute" and not tombe and i >= n - 12: tombe = true; s._crash("essai", s.vel)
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
