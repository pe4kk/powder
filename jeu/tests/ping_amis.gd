extends SceneTree
# ping_amis.gd : le ping d'un ami, par de vrais paquets (trois joueurs) : reçu, déplacé, enlevé, connu d'un nouveau venu, parti avec lui ; et la colonne de lumière. Images : ping_img.
var mal := 0; var m; var b: Reseau; var d: Reseau; var c: SkierBody; var pb := Vector2.INF; var pd := Vector2.INF; const DT := 1.0 / 60.0
func ok(v: bool, t: String) -> void: print("PING AMIS %s  %s" % ["ok    " if v else "DÉFAUT", t]); mal += int(not v)
func pas(n: int) -> void:
	for i in n:
		for e in [[b, pb], [d, pd]]: if e[0] != null: e[0].envoyer(DT, c, Vector3.ZERO); e[0].ping(e[1]); e[0].update(DT)
		await process_frame; OS.delay_msec(1 if i % 3 == 0 else 0)
func neuf(n: String) -> Reseau: var r := Reseau.new(); r.nom = n; root.add_child(r); r.rejoindre_adresse("127.0.0.1", m.reseau._port); return r
func _initialize() -> void:
	Relais.coupe = true; MemoireNeige.coupe = true; m = load("res://main.tscn").instantiate(); root.add_child(m); await process_frame; await process_frame; m.menu.close(); m._first_run = false; m.monde.save = false; m.figures.save = false; m.chrono.save = false
	c = SkierBody.new(); root.add_child(c); c.visible = false; c.position = Vector3(0, -3000, 0); var v: MapView = m.map_view
	m._spawn_at(Vector2(3560, 3800)); for i in 20: await process_frame
	var f: Vector3 = m._foyer(); var av := Vector2(sin(m.skier.yaw), cos(m.skier.yaw)); var ici := Vector2(f.x, f.z)
	m._se_presenter(); m.reseau.inviter(true); b = neuf("Léa"); await pas(160); ok(m.reseau.amis.size() == 1, "Léa est là"); ok(m.reperes.size() == 1 and not m.reperes.values()[0].actif(), "sans ping : rien")
	pb = ici + av * 420.0 + av.orthogonal() * 60.0; await pas(40); var r: Repere = m.reperes[b.moi]
	ok(r.at.distance_to(pb) < 0.1 and r.visible and r.nom == "Léa" and r.col != Repere.COL, "son ping arrive, avec son nom et sa couleur, à %s" % Repere.distance(r._dist)); ok(r.faisceau.visible and r.faisceau.position.distance_to(Vector3(pb.x, m._ground(pb.x, pb.y), pb.y)) < 0.2, "sa colonne de lumière est au sol, au même endroit")
	ok(v.pings.size() == 1 and m.mini_map.pings.size() == 1, "sur le plan et la petite carte"); ok(v.ping == Vector2.INF, "le nôtre n'a pas bougé")
	v.ping = ici + av * 300.0 - av.orthogonal() * 50.0; v.pingue.emit(); await pas(40); ok(b.amis[1].ping.distance_to(v.ping) < 0.1, "elle reçoit le nôtre")
	d = neuf("Tom"); await pas(200); ok(m.reperes.size() == 2 and d.amis.size() == 2 and d.amis[1].ping.distance_to(v.ping) < 0.1 and d.amis[b.moi].ping.distance_to(pb) < 0.1, "Tom arrive après : il connaît les deux pings")
	pd = ici - av * 500.0; await pas(40); ok(b.amis[d.moi].ping.distance_to(pd) < 0.1 and m.reperes[d.moi].at.distance_to(pd) < 0.1, "celui de Tom va partout"); ok(m.reperes[d.moi].col != r.col and m.reperes[d.moi].rang != r.rang, "chacun sa couleur et sa place")
	m.menu.open("pause"); await pas(3); ok(not r.visible and not r.faisceau.visible and not m.repere.faisceau.visible, "menu ouvert : tout est caché"); m.menu.close(); await pas(3); ok(r.faisceau.visible and m.repere.faisceau.visible, "menu fermé : revenu")
	m.ui.visible = false; await pas(1); ok(not m.repere.faisceau.visible, "affichage caché (revoir son saut) : la colonne aussi"); m.ui.visible = true
	pb += Vector2(80, 0); await pas(40); ok(r.at.distance_to(pb) < 0.1, "déplacé"); pb = Vector2.INF; await pas(40); ok(not r.actif() and not r.visible and not r.faisceau.visible and v.pings.size() == 1, "enlevé")
	var mauvais := b._paquet(Reseau.PING, b.moi); mauvais.resize(14); mauvais[5] = 1; mauvais.encode_float(6, NAN); mauvais.encode_float(10, 1e30); b._dire(mauvais, 0); await pas(30); ok(not r.actif(), "paquet absurde : ignoré")
	d.quitter(); d = null; await pas(40); ok(m.reperes.size() == 1 and v.pings.is_empty(), "Tom parti, son ping aussi"); b.quitter(); b = null; await pas(40); ok(m.reperes.is_empty() and m.repere.visible, "seul : il reste le nôtre")
	print("PING AMIS bilan : %d défauts" % mal); quit()
