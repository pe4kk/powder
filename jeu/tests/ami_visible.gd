extends SceneTree
# ami_visible.gd : l'ami se voit-il vraiment à l'image ? Pour chaque réglage, l'image avec lui moins l'image sans lui. Avec un écran :
#   . tests/env.sh; xvfb-run … godot … -s tests/ami_visible.gd -- [--forme=0]
var m; var b: Reseau; var c: SkierBody; var s: Skier; var mal := 0
func _initialize() -> void:
	Relais.coupe = true; m = load("res://main.tscn").instantiate(); root.add_child(m); await process_frame; await process_frame
	b = Reseau.new(); b.fiche = [1, 2, 1, 1, 5]; b.nom = "Léa"; root.add_child(b); s = Skier.new(m.core, m.mask, m.forest); s.station = m.station; s.solids = m.solids; s.parc = m.parc; c = SkierBody.new(); root.add_child(c); c.visible = false
	m.menu.close(); var base: Dictionary = m.menu.opts.duplicate()
	for cas in [["Haute", {"quality": 3 - 1}, false], ["Haute, décor proche", {"quality": 2, "d_decor": 0}, false], ["Haute, décor proche, ami arrivé avant", {"quality": 2, "d_decor": 0}, true], ["Haute, tout bas", {"quality": 2, "d_decor": 0, "d_neige": 0, "d_ombres": 0, "d_effets": 0, "d_sapins": 0, "d_monde": 0, "d_bords": 1, "d_res": 1}, false], ["Haute, résolution basse", {"quality": 2, "d_res": 1}, false], ["Haute, FSR 2", {"quality": 2, "fsr": 1}, false], ["Moyenne", {"quality": 1}, false], ["Légère", {"quality": 0}, false], ["Très légère", {"quality": -1}, false], ["Ultra", {"quality": 3}, false]]:
		m.menu.opts = base.duplicate(); m.menu.opts.quality = 2; m._apply_options()
		if cas[2]: await joint()
		m.menu.opts.merge(cas[1], true); m._apply_options(); if not cas[2]: await joint()
		var n := await compte(); print("VISIBLE %s  %s : %d points" % ["ok    " if n > 300 else "DÉFAUT", cas[0], n]); mal += int(n <= 300); b.quitter(); m.reseau.quitter(); OS.delay_msec(300); await process_frame
	print("VISIBLE bilan : %d défauts" % mal); quit()
func joint() -> void:
	m._se_presenter(); m.reseau.inviter(true); b.rejoindre_adresse("127.0.0.1", m.reseau._port)
	m._spawn_at(Vector2(377, 807)); m._snap_view(); s.place(m.skier.pos.x - 5.0, m.skier.pos.z - 1.0, -1.75)
	for i in 120: await pas(false)
	for i in 6: await pas(true)
func pas(image: bool) -> void:
	c.global_transform = Transform3D(Basis(Vector3.UP, s.heading()), s.pos); c.pose(0.4, 0.1, 0.0, 1.0, 0.0, 0.0, 0.0, 0, 0.0); b.envoyer(1.0 / 60.0, c, s.vel); b.update(1.0 / 60.0); m._ensemble(1.0 / 60.0); OS.delay_msec(1)
	if image: await process_frame
func compte() -> int:
	var a: Reseau.Ami = m.reseau.amis.values()[0]; m.process_mode = Node.PROCESS_MODE_DISABLED; m.camera.look_at(a.pos + Vector3(0, 1, 0)); a.badge.visible = false
	for w in m.crowd.who: w.n.visible = false
	var i1 := await photo(); a.corps.visible = false; var i2 := await photo(); m.process_mode = Node.PROCESS_MODE_INHERIT; var n := 0
	for y in i1.get_height(): for x in i1.get_width(): var p := i1.get_pixel(x, y); var q := i2.get_pixel(x, y); n += int(absf(p.r - q.r) + absf(p.g - q.g) + absf(p.b - q.b) > 0.15)
	for o in OS.get_cmdline_user_args(): if o.begins_with("--image="): i1.save_png(o.substr(8) + "_%d.png" % Time.get_ticks_msec())
	return n
func photo() -> Image:
	for i in 3: await process_frame
	await RenderingServer.frame_post_draw; return root.get_texture().get_image()
