extends SceneTree
# rejeu.gd [corps|camera] [--part=i/n] : revoir son saut. Le corps rejoué est-il celui qu'on a vu, revient-on exactement où l'on était, la caméra traverse-t-elle quelque chose ?
var mal := 0; var m; var s: Skier
func ok(c: bool, t: String) -> void: print("REJEU %s  %s" % ["ok    " if c else "DÉFAUT", t]); mal += int(not c)
func _initialize() -> void:
	Relais.coupe = true; var a := OS.get_cmdline_user_args(); seed(4)
	m = load("res://main.tscn").instantiate(); root.add_child(m); await process_frame; m.menu.close(); s = m.skier; m._first_run = false
	if not a.has("camera"): await _corps()
	if not a.has("corps"): _camera()
	print("REJEU bilan : %d défauts" % mal); quit()

## tout ce que le joueur retrouvera : sa glisse, son corps, sa caméra, ses temps
func _tout() -> Dictionary:
	var o := {}
	for p in s.get_property_list(): if p.usage & PROPERTY_USAGE_SCRIPT_VARIABLE and not p.type in [TYPE_OBJECT] and not p.name in ["_need_release", "_jump_held", "events", "assis"]: var v = s.get(p.name); o[p.name] = v.duplicate(true) if v is Array or v is Dictionary else v
	o.corps = m.body.global_transform; o.cam = m.camera.global_transform; o.fov = m.camera.fov; o.run = m.run.duplicate(true); o.chrono = m.chrono.live.map(func(l): return l.get("time", 0.0)); o.acc = m.acc; o.v = m.v_pos; o.zoom = m.cam_zoom; o.look = m.look_off; o.vu = m.body.visible; o.ui = m.ui.visible; o.elan = s.elans.duplicate(true)
	for i in m.body.sk.get_bone_count(): o["os%d" % i] = m.body.sk.get_bone_pose_rotation(i)
	return o
func _points(b: SkierBody) -> PackedVector3Array:
	var o := PackedVector3Array()
	for i in b.sk.get_bone_count(): o.append((b.sk.global_transform * b.sk.get_bone_global_pose(i)).origin)
	for k in 2: o.append(b.poles[k].global_transform * Vector3(0, -1, 0)); o.append(b.skis[k].global_transform * Vector3(0, 0, 0.8)); o.append((b.skis[k].get_child(0) as Node3D).global_transform * Vector3(0, 0, 0.8)); o.append(b.cuffs[k].global_position)
	return o
func _corps() -> void:
	var couts := []
	for cas in ["saut droit", "salto", "vrille", "chute", "rien", "piste"]:
		var k: Dictionary = m._kicks[{"saut droit": 12, "salto": 12, "vrille": 40, "chute": 60}.get(cas, 20)]; var f := Vector3(sin(k.yaw), 0, cos(k.yaw)); var d := 34.0 if cas != "piste" else -8.0
		m._depart(Vector3(k.x - f.x * d, 0, k.z - f.z * d), k.yaw); s.vel = f * 15.0; var vrai := []; var saute := -1; var fini := 9999
		if cas == "piste": m._start_race(m.chrono.lines[0])
		for i in 420:
			var pres := Vector2(s.pos.x - k.x, s.pos.z - k.z).dot(Vector2(f.x, f.z))
			if cas in ["saut droit", "salto", "vrille", "chute"]:
				if s.grounded and saute < 0 and pres < -0.6 and pres > -14.0: Input.action_press("jump")
				if not s.grounded and saute < 0 and s.air_time > 0.05: saute = i; Input.action_release("jump")
				if saute >= 0 and i == saute + 6 and cas == "salto": Input.action_press("brake")
				if saute >= 0 and i == saute + 6 and cas == "vrille": Input.action_press("left")
				if saute >= 0 and (i == saute + 45 or s.grounded): Input.action_release("brake"); Input.action_release("left")
				if cas == "chute" and saute >= 0 and i == saute + 12: s._crash("Sapin !", s.vel)
				if saute >= 0 and s.grounded and s.crash_t <= 0.0 and fini > 900: fini = i + 50
			await process_frame
			vrai.append([m.rejeu._h, _points(m.body), m.body.viv.expire])
			if i >= fini or cas in ["rien", "piste"] and i > 200: break
		for q in ["jump", "brake", "left"]: Input.action_release(q)
		await process_frame; vrai.append([m.rejeu._h, _points(m.body), m.body.viv.expire])
		var avant := _tout(); var r: Rejeu = m.rejeu; var t0 := Time.get_ticks_usec(); Input.action_press("revoir"); await process_frame; Input.action_release("revoir"); var pret := (Time.get_ticks_usec() - t0) / 1000.0
		if not r.on(): ok(false, cas + " : le rejeu ne s'ouvre pas"); continue
		var pire := 0.0; var n := 0; var buee := 0.0; var ici := r.t
		for e in vrai:
			if e[0] < r.debut or e[0] > r.fin + 0.001: continue
			r.pose(e[0]); var p := _points(r.acteur); n += 1; buee = maxf(buee, absf(r.acteur.viv.expire - e[2]))
			for j in p.size(): pire = maxf(pire, p[j].distance_to(e[1][j]))
		r.pose(ici); ok(pire < 0.003 and n > 60, "%s : %d images rejouées, écart au plus %.2f mm ; %.1f s, dont le saut ; prêt en %d ms" % [cas, n, pire * 1000.0, r.fin - r.debut, pret])
		ok(r.fin - r.debut <= Rejeu.DUREE + 0.01 and (saute < 0 or range(r._nb).any(func(q): return r._im(q).fort and r._im(q).t >= r.debut)), cas + " : dix secondes au plus, le saut dedans")
		ok(buee < 0.01, cas + " : même respiration, écart au plus %.3f" % buee); var souffle := 0
		var g := 0; var vues := 0; var hors := 0; var tours := 0
		while r.on() and tours < 2400:
			tours += 1
			if tours % 45 == 0 and vues < 2: Input.action_press("camera"); vues += 1
			if tours == 60: Input.action_press("jump")
			if tours == 130: Input.action_press("jump")
			await process_frame; Input.action_release("camera"); Input.action_release("jump")
			if not r.on(): break
			souffle += int(m.buee.visible); g += int(r.gene(m.camera.position) != ""); var q: Vector3 = m.camera.global_transform.affine_inverse() * r.centre; hors += int(q.z > -1.0 or absf(q.y / q.z) > 0.36 or absf(q.x / q.z) > 0.64)
		ok(g == 0 and hors == 0 and tours < 2400, "%s : %d images filmées, trois vues, ralenti : caméra gênée %d, skieur hors cadre %d" % [cas, tours, g, hors])
		if cas == "rien": ok(souffle > 0, "rien : son souffle se voit dans le rejeu (%d images)" % souffle)
		m.set_process(false); var apres := _tout(); var faux := avant.keys().filter(func(c): return str(avant[c]) != str(apres[c])); ok(faux.is_empty() and m.camera.global_transform == avant.cam, cas + " : retour exactement où l'on était " + str(faux)); m.set_process(true)
		await process_frame; ok(s.pos.distance_to(avant.pos) < 0.3 + (avant.vel as Vector3).length() * 0.05 and m.ui.visible and m.body.visible and not r.acteur.visible, cas + " : la glisse reprend"); await process_frame
		t0 = Time.get_ticks_usec(); for i in 200: r._prends()
		couts.append((Time.get_ticks_usec() - t0) / 200.0); r.coupe()
	couts.sort(); print("REJEU         garder une image : %.0f µs (deux tiers des machines de test sont déjà occupées)" % couts[0])
	# refus et sorties
	var r: Rejeu = m.rejeu; r.coupe(); ok(not r.entre(), "rien à revoir : la touche ne fait rien"); s.place(377, 807, -1.75); s.vel = Vector3(sin(-1.75), 0, cos(-1.75)) * 12.0
	for i in 150: await process_frame
	m.menu.open("pause"); Input.action_press("revoir"); await process_frame; Input.action_release("revoir"); await process_frame; ok(not r.on(), "menu ouvert : la touche ne fait rien"); m.menu.close(); await process_frame
	for x in ["quit", "revoir", "reset"]:
		var p := s.pos; r.entre(); await process_frame; Input.action_press(x); await process_frame; Input.action_release(x); ok(not r.on() and not m.menu.visible and s.pos.distance_to(p) < 1.0, "%s : on quitte le rejeu, sans rien d'autre" % x); await process_frame
	s.place(1000, 1500, 0.0); await process_frame; await process_frame; ok(r._nb < 5, "téléporté : l'enregistrement repart de zéro")

func _camera() -> void:
	var part := String(m.args.get("part", "1/1")).split("/"); var fin := Time.get_ticks_msec() + int(float(m.args.get("sec", "80")) * 1000.0); m.set_process(false); var r: Rejeu = m.rejeu; seed(20 + int(part[0]))
	var n := [0, 0, 0]; var g := {}; var sauve := [0, 0, 0]; var cache := [0, 0, 0]; var sec := [0.0, 0.0, 0.0]; var scenes := 0; var temps := []; var traj := {}; var dist := [0.0, 0.0, 0.0]; var pires := []
	var lieux := []; for k in m._kicks: lieux.append([k.x, k.z, k.yaw])
	for l in m.chrono.lines: for q in range(4, l.p.size() - 30, 23): lieux.append([l.p[q].x, l.p[q].y, atan2(l.p[q + 1].x - l.p[q].x, l.p[q + 1].y - l.p[q].y)])
	for l in m.lifts: lieux.append([l.top.x + 14.0, l.top.y, randf() * TAU])
	for h in m.station._polys.values(): var c: Vector2 = h[0].c; lieux.append([c.x + 16.0, c.y, randf() * TAU])
	while Time.get_ticks_msec() < fin:
		var l: Array = lieux.pick_random(); if not m._is_free(Vector2(l[0], l[1]), 1.0): continue
		s.place(l[0], l[1], l[2]); s.vel = Vector3(sin(l[2]), 0, cos(l[2])) * randf_range(8.0, 22.0); m._snap_view(); r.coupe(); var vir := randf_range(-0.6, 0.6)
		for i in 300:
			for j in 2: s.step(1.0 / 120.0, {"steer": vir * sin(i * 0.04), "tuck": 0.0, "brake": 0.0, "push": 0.0, "jump": i % 100 > 40 and i % 100 < 70})
			m._sync_view(1.0); m._update_body(1.0 / 60.0); r.note(1.0 / 60.0); s.events.clear()
		var t0 := Time.get_ticks_usec(); if not r.entre(): continue
		temps.append((Time.get_ticks_usec() - t0) / 1000.0); scenes += 1
		for v in 3:
			r.vue = v; r._cadre(v); r.t = r.debut; r._i = 0; var av := Vector3.INF; var va := Vector3.INF; var plan := -1; var x := 0
			while r.t < r.fin:
				r.pose(r.t); r._filme(1.0 / 30.0, x == 0); x += 1; r.t += 1.0 / 30.0; n[v] += 1; var q: Vector3 = m.camera.position; var e := r.gene(q); dist[v] += q.distance_to(r.centre)
				if e != "": g["%d %s" % [v, e]] = g.get("%d %s" % [v, e], 0) + 1; if pires.size() < 5: pires.append([v, e, q.round()])
				cache[v] += int(r._masque(q, r.centre) >= 20.0)
				if av != Vector3.INF and plan == r._plan:
					var w := (q - av) * 30.0; var j := (w - va).length() if va != Vector3.INF else 0.0; sec[v] = maxf(sec[v], j); sauve[v] += int(j > 5.0); va = w
				else: va = Vector3.INF
				av = q; plan = r._plan
		r.sort()
	temps.sort(); ok(g.is_empty(), "%d scènes, %s images par vue : caméra dans quelque chose %s %s" % [scenes, n, g, pires])
	for v in 3: print("REJEU         vue %d : à %.1f m en moyenne, skieur caché par un mur ou un rocher %.1f %% du temps, à-coup le plus fort %.1f m/s d'une image à l'autre (plus de 5 : %d images)" % [v, dist[v] / maxi(1, n[v]), 100.0 * cache[v] / maxi(1, n[v]), sec[v], sauve[v]])
	print("REJEU         ouverture : %d ms en médiane, %d au pire" % [temps[temps.size() / 2], temps[-1]])
