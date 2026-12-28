extends SceneTree
# ami_tombe.gd : l'ami est tombé dans la poudreuse (et a mis pause) ; celui qui le regarde doit le voir couché dans un creux, pas enterré. Avec un écran et --image=chemin : une image.
var mal := 0
var m; var b: Reseau; var c: SkierBody
func ok(v: bool, t: String) -> void: print("AMI TOMBÉ %s  %s" % ["ok    " if v else "DÉFAUT", t]); mal += int(not v)
func pas(n: int) -> void: for i in n: b.envoyer(1.0 / 60.0, c, Vector3.ZERO); b.update(1.0 / 60.0); await process_frame; OS.delay_msec(1 if i % 4 == 0 else 0)
## hauteur du corps au-dessus de la neige intacte : tête, buste et bassin
func haut(l: Array[Vector3]) -> float: return [Ragdoll.HIP, Ragdoll.HIP_L, Ragdoll.SHO, Ragdoll.SHO_L, Ragdoll.HEAD].map(func(i): return l[i].y - m.core.height(l[i].x, l[i].z)).reduce(func(o, x): return o + x, 0.0) / 5.0
func _initialize() -> void:
	var img := ""; for a in OS.get_cmdline_user_args(): if a.begins_with("--image="): img = a.substr(8)
	Relais.coupe = true; m = load("res://main.tscn").instantiate(); root.add_child(m); await process_frame; await process_frame; m.menu.close(); m._first_run = false; var s: Skier = m.skier; m.monde.save = false; m.figures.save = false
	var ecran := DisplayServer.get_name() != "headless"; if ecran: RenderingServer.render_loop_enabled = false      # sans carte graphique, une image est très longue : on ne dessine que la fin
	b = Reseau.new(); b.nom = "Léa"; b.fiche = [3, 2, 1, 1, 5]; root.add_child(b); c = SkierBody.new(); root.add_child(c); c.visible = false
	# elle tombe, pour de vrai, dans la poudreuse ; on garde sa pose telle qu'elle partirait sur le réseau
	var n: Vector3 = m.core.normal(1240, 60); m._depart(Vector3(1240, 0, 60), atan2(n.x, n.z)); s.vel = Vector3(n.x, 0, n.z).normalized() * 12.0; m._snap_view(); for i in 20: await process_frame
	s._crash("essai"); for i in 400: await process_frame; if s.doll == null or s.rising or (i > 60 and s.speed() < 0.6): break
	ok(s.doll != null and not s.rising and m.mask.piste(s.pos.x, s.pos.z) < 0.1, "tombée hors piste"); ok(m._bas > 0.1, "couchée %d cm plus bas dans son creux, chez elle" % roundi(m._bas * 100)); var chez_elle: float = haut(m.body.points())
	var q := PackedByteArray([0, 0, 0, 0, 0]); m.reseau.ecrire_pose(q, m.body, Vector3.ZERO, m._bas); var p := Reseau.lire_pose(q, 5); b.poser(c, p, p, 1.0); c.global_transform = Transform3D(Basis(p.rot), p.pos)
	m._restart(true); m.skier.place(p.pos.x + 80.0, p.pos.z + 20.0, 0.0); m._snap_view()
	m._se_presenter(); m.reseau.inviter(true); b.rejoindre_adresse("127.0.0.1", m.reseau._port); await pas(200); var a: Reseau.Ami = m.reseau.amis.values()[0]
	var pose := haut(a.corps.points()); ok(pose > chez_elle + 0.08, "vue en passant : posée sur la neige (%+.2f m ; dans son creux %+.2f)" % [pose, chez_elle])
	if ecran: RenderingServer.render_loop_enabled = true; root.scaling_3d_scale = 0.25
	m._regarder(); await pas(90 if not ecran else 24); var vu := haut(a.corps.points())
	ok(m.spect.on() and m.vive.actif and m.vive.creuse_t > 0.2, "en la regardant : la neige se creuse sous elle (%.1f)" % m.vive.creuse_t); ok(absf(vu - chez_elle) < 0.06, "couchée dans ce creux comme chez elle (%+.2f et %+.2f m)" % [vu, chez_elle])
	if ecran:
		var im: Image = m.vive.vp.get_texture().get_image(); var u := NeigeVive.PX / NeigeVive.FEN; var f := 0.0; var h := (a.corps.points()[0])
		for i in range(-60, 61, 4): for j in range(-60, 61, 4): f = maxf(f, im.get_pixel(posmod(int(h.x * u) + i, NeigeVive.PX), posmod(int(h.z * u) + j, NeigeVive.PX)).r * 0.5)
		ok(f > 0.2, "creux dessiné : %d cm" % roundi(f * 100))
	if img != "": root.scaling_3d_scale = 1.0; await pas(3); await RenderingServer.frame_post_draw; root.get_texture().get_image().save_png(img)
	if ecran: RenderingServer.render_loop_enabled = false
	c.global_transform = Transform3D(Basis(Vector3.UP, 0.3), Vector3(p.pos.x, m.core.height(p.pos.x, p.pos.z), p.pos.z)); for i in c.sk.get_bone_count(): c.sk.reset_bone_pose(i)
	c.pose(0.2, 0, 0, 0, 0, 0, 0, 0, 0); await pas(60); ok(m._ami_bas < 0.02, "relevée : debout sur la neige"); m.spect.sort(); await pas(5); ok(not m.spect.on() and m.camera.position.distance_to(m.skier.pos) < 20.0, "retour à notre skieur")
	print("AMI TOMBÉ bilan : %d défauts" % mal); quit()
