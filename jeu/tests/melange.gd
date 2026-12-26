extends SceneTree
# melange.gd [--graine=n] [--sec=55] : les nouveautés ensemble, au hasard : qualités changées en route, rejeu, menu, plan, téléportations, heure, chutes, câbles, sièges, ambiances.
# Après chaque geste : le skieur existe, un seul corps est montré, l'habit correspond à la qualité, le rejeu rend tout, rien n'est infini.
var mal := {}; var m; var s: Skier; var fil := []; var gestes := 0
func ok(c: bool, t: String) -> void: if not c: mal[t] = mal.get(t, 0) + 1; if mal[t] == 1: print("MÉLANGE DÉFAUT ", t, " | derniers gestes : ", fil.slice(-6))
func touche(a: String) -> void: Input.action_press(a); await process_frame; Input.action_release(a); await process_frame
func images(n: int) -> void: for i in n: await process_frame
# Léa, l'amie : elle descend une piste et envoie ses poses, comme un second jeu
var lea: Reseau; var ls: Skier; var lc: SkierBody; var ln := 0
func _lea() -> void:
	if lea == null: return
	ln += 1; if ln % 1500 == 0 or ls.crash_t > 0.0: var l: Dictionary = m.chrono.lines.pick_random(); ls.place(l.p[2].x, l.p[2].y, atan2(l.p[3].x - l.p[2].x, l.p[3].y - l.p[2].y))
	for j in 2: ls.step(1.0 / 120.0, {"steer": sin(ln * 0.05) * 0.4, "tuck": 0.0, "brake": 0.0, "push": 0.0, "jump": ln % 200 < 20})
	ls.events.clear(); lc.global_transform = Transform3D(Basis(Vector3.UP, ls.heading()), ls.pos); lea.envoyer(1.0 / 60.0, lc, ls.vel); lea.update(1.0 / 60.0)
func habit(b: SkierBody, qui: String) -> void:
	ok(b._pieces[0].mesh == SkierBody._maille("Ski"), qui + " : skis d'une autre qualité")
	ok(b._allege == SkierBody.compact, qui + " : corps compact d'une autre qualité")
	for nm in b._wear: ok(b._wear[nm].shader == SkierBody._tissu(), qui + " : tissu d'une autre qualité"); break
	if qui != "amie": ok(b._casque_fin == SkierBody._fin, qui + " : casque d'une autre qualité")
	for i in 2: ok(b.poles[i].transform.is_finite() and b.skis[i].transform.is_finite(), qui + " : matériel infini")
func juge() -> void:
	var r: Rejeu = m.rejeu; ok(s.pos.is_finite() and s.vel.is_finite() and m.camera.global_transform.is_finite(), "place ou caméra infinie")
	ok(s.vel.length() < 75.0, "vitesse folle"); ok(m.camera.position.y > m.core.height(m.camera.position.x, m.camera.position.z) - 0.3, "caméra sous la neige")
	if r.on(): ok(r.acteur.visible and not m.body.visible, "rejeu : deux corps ou aucun"); habit(r.acteur, "rejeu")
	else: ok(r.acteur == null or not r.acteur.visible, "corps du rejeu resté"); ok(m.body.visible or m.cam_mode == 2 or m.menu.visible or m.map_view.visible, "skieur invisible"); ok(not m.menu.visible or m.ui != null, "interface")
	for a in m.reseau.amis.values(): if a.fiche.size() > 1: habit(a.corps, "amie")
	if m.spect.on(): ok(m.spect.ami() != null and m.camera.position.distance_to(m.spect.ami().pos) < 25.0, "spectateur loin de l'amie"); ok(not r.on(), "spectateur et rejeu ensemble")
	habit(m.body, "skieur"); ok(m.vent == null or m.vent.is_inside_tree(), "vent")
func _initialize() -> void:
	Relais.coupe = true; m = load("res://main.tscn").instantiate(); root.add_child(m); await process_frame; m.menu.close(); m._first_run = false; m.monde.save = false; s = m.skier; seed(int(m.args.get("graine", "1")))
	var fin := Time.get_ticks_msec() + int(float(m.args.get("sec", "55")) * 1000.0); var fils := []
	for k in m.station.cables: for c in m.station.cables[k]: if not c.has("arc") and c.b - c.a > 40.0 and not fils.has(c): fils.append(c)
	var L := ["qualité", "qualité", "rejeu", "rejeu", "menu", "plan", "ailleurs", "chute", "câble", "siège", "ambiance", "saut", "caméra", "surf", "glisse", "remplace", "spectateur", "spectateur", "retrouve"]
	lea = Reseau.new(); lea.fiche = [3, 2, 1, 1, 5]; lea.nom = "Léa"; root.add_child(lea); ls = Skier.new(m.core, m.mask, m.forest); ls.station = m.station; ls.solids = m.solids; ls.parc = m.parc; lc = SkierBody.new(); root.add_child(lc); lc.visible = false; ls.place(377, 807, -1.75)
	m._se_presenter(); m.reseau.inviter(true); m.reseau.code = "S222-62JE"; await process_frame; lea.rejoindre_adresse("127.0.0.1", m.reseau._port); process_frame.connect(_lea); await images(120); m.menu.close(); print("MÉLANGE amies : ", m.reseau.amis.size())
	while Time.get_ticks_msec() < fin:
		var g: String = L.pick_random(); fil.append(g); gestes += 1
		match g:
			"qualité": m.menu.opts.quality = randi_range(-1, 2); fil[-1] = "qualité %d" % m.menu.opts.quality; m._apply_options()
			"rejeu":
				await touche("revoir")
				if m.rejeu.on():
					var p := s.pos; var v := s.vel; await images(randi_range(1, 50)); var x: String = ["menu", "plan", "quit", "revoir", "reset", "qualité", "caméra", "fin", "ambiance"].pick_random(); fil.append("pendant le rejeu : " + x); juge()
					match x:
						"menu": m.menu.open("pause"); await images(3); ok(not m.rejeu.on(), "menu ouvert, rejeu encore là"); m.menu.close()
						"plan": await touche("map"); if m.map_view.visible: await touche("map")
						"qualité": m.menu.opts.quality = randi_range(-1, 2); m._apply_options(); await images(3); m.rejeu.sort()
						"ambiance": m.menu.opts.mood = randi() % Mood.NAMES.size(); m._apply_options(); await images(3); m.rejeu.sort()
						"caméra": await touche("camera"); await images(10); juge(); await touche("jump"); await images(10); m.rejeu.sort()
						"fin": m.rejeu.t = m.rejeu.fin - 0.05; await images(12); ok(not m.rejeu.on(), "le rejeu ne finit pas"); if m.rejeu.on(): m.rejeu.sort()
						_: await touche(x)
					ok(not m.rejeu.on(), "rejeu pas quitté par " + x); if m.rejeu.on(): m.rejeu.sort()
					ok(s.pos.distance_to(p) < 3.0 + v.length() * 0.8, "place changée par le rejeu (%s)" % x)
			"menu": m.menu.open(["pause", "options", "image"].pick_random()); await images(4); m.menu.close()
			"plan": await touche("map"); await images(4); if m.map_view.visible: await touche("map")
			"ailleurs": var l: Dictionary = m.chrono.lines.pick_random(); var i := randi_range(2, l.p.size() - 4); m._depart(Vector3(l.p[i].x, 0, l.p[i].y), atan2(l.p[i + 1].x - l.p[i].x, l.p[i + 1].y - l.p[i].y)); s.vel = Vector3(sin(s.yaw), 0, cos(s.yaw)) * randf_range(0, 20)
			"chute": if s.crash_t <= 0.0 and s.assis.is_empty(): s._crash("essai", s.vel)
			"câble": var c: Dictionary = fils.pick_random(); var q := Parc.rail_at(c, lerpf(c.a, c.b, 0.2)); s._lache(); s.place(q.x, q.z, c.yaw); s._take_off(); s.pos = q + Vector3.UP * 1.5; s.vel = Vector3(c.f.x, 0, c.f.y) * 9.0; m._snap_view()
			"siège":
				var c: Dictionary = m.lifts.pick_random(); m._depart(Vector3(c.bot.x, 0, c.bot.y), 0.0) if c.has("bot") else null; m._ride()
			"ambiance": m.menu.opts.mood = randi() % Mood.NAMES.size(); m._apply_options()
			"saut": await touche("jump"); Input.action_press("jump"); await images(25); Input.action_release("jump")
			"caméra": await touche("camera")
			"surf":
				var w = m.crowd.who.filter(func(o): return o.surf > 0 and o.path >= 0 and o.n.visible); if not w.is_empty(): var o = w.pick_random(); s.place(o.pos.x + 1.5, o.pos.z + 3.0, atan2(o.vel.x, o.vel.z)); s.vel = o.vel * 1.4; m._snap_view()
			"spectateur":
				m.menu.opts.mood = randi() % Mood.NAMES.size(); m._apply_options(); m.spect.entre()
				if m.spect.on():
					await images(20); juge(); for q in ["revoir", "camera", "lift", "camera", "replace"]: await touche(q); await images(5); fil.append("en spectateur : " + q); juge()
					m.menu.opts.quality = randi_range(-1, 2); m._apply_options(); await images(5); juge(); await touche(["quit", "map", "reset", "spectateur"].pick_random()); await images(2); if m.map_view.visible: await touche("map")
					ok(not m.spect.on(), "spectateur pas quitté"); if m.spect.on(): m.spect.sort()
			"retrouve": s._lache(); s.place(ls.pos.x + 2.0, ls.pos.z + 2.0, ls.yaw); m._snap_view()
			"remplace": await touche("replace")
		for i in randi_range(5, 60):
			if i % 20 == 0: Input.action_press(["left", "right", "tuck"].pick_random(), 0.7)
			await process_frame
			if i % 20 == 12: for q in ["left", "right", "tuck"]: Input.action_release(q)
		for q in ["left", "right", "tuck"]: Input.action_release(q)
		juge()
	print("MÉLANGE bilan : %d gestes, %d sortes de défauts %s" % [gestes, mal.size(), mal]); quit()
