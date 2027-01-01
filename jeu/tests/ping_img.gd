extends SceneTree
# ping_img.gd préfixe [jour,nuit,plan] (avec un écran, --fixed-fps 60) : la colonne de lumière et les épingles, la nôtre et celles de deux amis (fictifs, sans réseau)
var m; var pre := ""
func image(n: String) -> void:
	RenderingServer.render_loop_enabled = true; for i in 5: await process_frame
	await RenderingServer.frame_post_draw; root.get_texture().get_image().save_jpg("%s_%s.jpg" % [pre, n], 0.92); print("IMAGE ", n); RenderingServer.render_loop_enabled = false
func _initialize() -> void:
	var a := OS.get_cmdline_user_args(); pre = a[0]; var l := (a[1] if a.size() > 1 else "jour,nuit,plan").split(",")
	Relais.coupe = true; MemoireNeige.coupe = true; RenderingServer.render_loop_enabled = false; m = load("res://main.tscn").instantiate(); root.add_child(m); for i in 3: await process_frame
	m.menu.close(); m._first_run = false; m.monde.save = false; m.figures.save = false; m.chrono.save = false; var v: MapView = m.map_view; v.plan.wait()
	m._spawn_at(Vector2(3560, 3800)); for i in 40: await process_frame
	var f: Vector3 = m._foyer(); var av := Vector2(sin(m.skier.yaw), cos(m.skier.yaw)); var ici := Vector2(f.x, f.z); var g := av.orthogonal(); var pings := []
	v.ping = ici + av * 300.0 - g * 60.0; v.pingue.emit(); var k := 0
	for e in [["Léa", ici + av * 700.0 + g * 230.0], ["Tom", ici + av * 120.0 + g * 40.0]]: var r := Repere.new(m.police, Repere.AMIS[k]); k += 1; r.rang = k; r.nom = e[0]; m.ui.add_child(r); r.allume(m); r.pose(e[1], m._ground(e[1].x, e[1].y)); process_frame.connect(func(): r.suivre(m.camera, m._foyer(), not m.map_view.visible and not m.menu.visible, 0.1)); pings.append([r.at, r.col, r.nom])
	v.pings = pings; m.mini_map.pings = pings
	m.set_process(true); m.mini_map.queue_redraw()
	for n in l:
		if n == "plan": m._toggle_map(true); v.mpp = 2.0; v.refresh(); await process_frame
		else:
			m.menu.opts.mood = 6 if n == "nuit" else 0; m._regle_heure(); m._lumiere(); m._beau(m._q.neige > 2); for i in 30: await process_frame
		await image(n)
	quit()
