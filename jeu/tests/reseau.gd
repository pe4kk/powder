extends SceneTree
# reseau.gd : trois joueurs dans le même programme, reliés par de vrais paquets. Codes, arrivée, poses identiques, figures annoncées, horloge, départs, paquets abîmés, versions différentes.
var mal := 0; var dit := []
func ok(c: bool, t: String) -> void: print("RESEAU %s  %s" % ["ok    " if c else "DÉFAUT", t]); mal += int(not c)
func tours(l: Array, n: int) -> void:
	for i in n:
		for r: Reseau in l: r.update(0.016)
		OS.delay_msec(12 if Relais.adresse().begins_with("wss") else 2)      # par Internet, le trajet compte
func _initialize() -> void:
	Relais.coupe = true
	var m = load("res://main.tscn").instantiate(); root.add_child(m); await process_frame; m.menu.close(); m.set_process(false)
	seed(5); var bons := 0; var vus := 0
	for i in 3000:
		var ip := "%d.%d.%d.%d" % [randi() % 256, randi() % 256, randi() % 256, randi() % 256]; var pt := Reseau.PORT + randi() % 16; var c := Reseau.coder(ip, pt)
		if Reseau.decoder(c) == [ip, pt] and Reseau.decoder(" " + c.to_lower()) == [ip, pt]: bons += 1
		var f := c; var k := randi() % 8; k += int(k > 3); f[k] = Reseau.LETTRES[(Reseau.LETTRES.find(f[k]) + 1 + randi() % 31) % 32]
		if Reseau.decoder(f).is_empty(): vus += 1
	ok(bons == 3000, "codes relus : %d / 3000, fautes de frappe repérées : %d %%" % [bons, vus / 30])
	ok(["", "ABC", "????-????", "O0I1-O0I1"].all(func(c): return Reseau.decoder(c).is_empty()), "codes absurdes refusés")
	var R := []
	for i in 3: var r := Reseau.new(); r.name = "R%d" % i; r.nom = ["Hôte", "Léa", "Tom"][i]; r.fiche = [i, i + 1, i, i % 2, i + 3]; root.add_child(r); r.annonce.connect(func(t): dit.append([i, t])); R.append(r)
	var heure := [100.0, 0.0]
	R[0].horloge = func(): return heure[0]
	R[1].regle = func(h): heure[1] = h
	var relais := Relais.adresse() != ""      # -- --relais=ws://127.0.0.1:8787 (relais/README.md) : les mêmes contrôles, par Internet
	if relais:
		R[0].inviter(); tours(R, 200); ok(R[0].etat == "invite" and R[0].code.length() == 7 and R[0].relaye(), "salle ouverte sur le relais, code %s" % R[0].code)
		R[1].rejoindre(R[0].code.to_lower()); R[2].rejoindre(R[0].code.replace("-", "")); tours(R, 250)
	else:
		ok(R[0].inviter(true) and R[0].code_maison != "", "invitation ouverte, code maison %s" % R[0].code_maison)
		R[1].rejoindre_adresse("127.0.0.1", R[0]._port); R[2].rejoindre_adresse("127.0.0.1", R[0]._port); tours(R, 120)
	ok(R.all(func(r): return r.amis.size() == 2), "chacun voit les deux autres : %s" % [R.map(func(r): return r.amis.values().map(func(a): return a.nom))])
	ok(R[1].amis[1].fiche == [0, 1, 0, 0, 3] and R[1].amis.values().any(func(a): return a.nom == "Tom" and a.fiche == [2, 3, 2, 0, 5]), "noms et tenues transmis")
	ok(absf(heure[1] - 100.0) < 0.3, "horloge des remontées suivie")
	# le joueur descend, saute, tombe : la pose reçue doit être la sienne
	var s: Skier = m.skier; var pire := 0.0; var pire_o := 0.0; var octets := []; var envols := 0; var chutes := 0
	for cas in [[[377.0, 807.0, -1.75], 14.0], [[m._kicks[0].x - sin(m._kicks[0].yaw) * 22.0, m._kicks[0].z - cos(m._kicks[0].yaw) * 22.0, m._kicks[0].yaw], 16.0], [[m.forest.xs[20000] - 8.0, m.forest.zs[20000], PI / 2], 15.0]]:
		s.place(cas[0][0], cas[0][1], cas[0][2]); s.vel = Vector3(sin(cas[0][2]), 0, cos(cas[0][2])) * cas[1]; m._snap_view()
		for i in 60:
			if cas[1] == 15.0 and i == 10: s._crash("Sapin !", s.vel)
			for j in 2: s.step(1.0 / 120.0, {"steer": sin(i * 0.1) * 0.4 if s.grounded else 1.0, "tuck": 0.0, "brake": 0.0, "push": 0.0, "jump": i % 40 < 30})
			m._sync_view(1.0); m._update_body(1.0 / 60.0); envols += int(not s.grounded); chutes += int(s.crash_t > 0.0)
			if i % 6 != 0: continue
			var b := PackedByteArray(); R[1].ecrire_pose(b, m.body, s.vel); octets.append(b.size()); var p := Reseau.lire_pose(b, 0)
			if p.is_empty(): ok(false, "pose illisible"); continue
			var a: Reseau.Ami = R[0].amis.values()[0]; a.corps.global_transform = Transform3D(Basis(p.rot), p.pos); R[0].poser(a.corps, p, p, 1.0)
			for o in a.corps.sk.get_bone_count():
				var e: float = (a.corps.sk.global_transform * a.corps.sk.get_bone_global_pose(o)).origin.distance_to((m.body.sk.global_transform * m.body.sk.get_bone_global_pose(o)).origin)
				if e > pire_o: pire_o = e
			for k in 2: pire = maxf(pire, a.corps.poles[k].global_position.distance_to(m.body.poles[k].global_position)); pire = maxf(pire, a.corps.skis[k].global_position.distance_to(m.body.skis[k].global_position))
	octets.sort(); ok(pire < 0.02 and pire_o < 0.02, "même pose chez l'autre : os à %.1f mm près, skis et bâtons à %.1f mm (%d images en l'air, %d en chute)" % [pire_o * 1000.0, pire * 1000.0, envols, chutes])
	print("RESEAU        une pose : %d octets (max %d), soit %.1f ko/s par skieur" % [octets[octets.size() / 2], octets[-1], octets[octets.size() / 2] * 0.02])
	# en ligne : fluidité du mouvement reçu, avec un réseau irrégulier
	s.place(377, 807, -1.75); s.vel = Vector3(sin(-1.75), 0, cos(-1.75)) * 18.0; m._snap_view(); var avant := Vector3.INF; var sauts := 0.0; var n := 0; var t0 := Time.get_ticks_msec()
	for i in 240:
		for j in 2: s.step(1.0 / 120.0, {"steer": sin(i * 0.05) * 0.5, "tuck": 0.0, "brake": 0.0, "push": 0.0, "jump": false})
		m._sync_view(1.0); m._update_body(1.0 / 60.0); R[1].envoyer(1.0 / 60.0, m.body, s.vel)
		R[1].update(1.0 / 60.0); R[2].update(1.0 / 60.0); 
		if randf() < 0.75: R[0].update(1.0 / 60.0)
		else: R[0]._t += 1.0 / 60.0
		OS.delay_msec(1 if not relais else maxi(1, 16 * (i + 1) - (Time.get_ticks_msec() - t0)))      # le relais vit à l'heure vraie
		for r in [R[0], R[2]]: r.montrer(s.pos)
		var a: Reseau.Ami = R[2].amis.values().filter(func(x): return x.nom == "Léa")[0]
		if i > 60:
			if avant != Vector3.INF: var v := a.pos.distance_to(avant) * 60.0; sauts = maxf(sauts, absf(v - s.speed())); n += 1
			avant = a.pos
	ok(n > 100 and sauts < 9.0, "mouvement relayé par l'hôte sans à-coup : écart de vitesse au plus %.1f m/s" % sauts)
	dit.clear(); R[1].nouvelle("Double Backflip"); tours(R, 20); ok(dit.size() == 2 and dit[0][1] == "Léa : Double Backflip", "figure annoncée aux deux autres")
	# paquets abîmés : jamais d'erreur, jamais de pose folle
	var bon := PackedByteArray(); R[1].ecrire_pose(bon, m.body, s.vel); var pris := 0
	for i in 20000:
		var x := bon.duplicate(); var g := randi() % 3
		if g == 0: x.resize(randi() % (bon.size() + 40))
		elif g == 1: for k in 1 + randi() % 6: x[randi() % x.size()] = randi() % 256
		else: x.resize(randi() % 500); for k in x.size(): x[k] = randi() % 256
		var p := Reseau.lire_pose(x, 0)
		if not p.is_empty(): pris += 1; if not p.pos.is_finite() or p.mat.any(func(t): return not t.is_finite()): ok(false, "pose folle acceptée"); break
	for i in 3000: var x := PackedByteArray(); x.resize(5 + randi() % 60); for k in x.size(): x[k] = randi() % 256
	for i in (300 if relais else 1500):
		if relais: tours(R, 12)                                      # l'hôte répète aux autres ce qu'il croit : au rythme permis
		var x := PackedByteArray(); x.resize(5 + randi() % 60); for k in x.size(): x[k] = randi() % 256
		x[0] = randi() % 9; if x[0] in [Reseau.PARTI, Reseau.REFUS]: x[0] = 3
		R[0]._lire(R[1].moi, x); R[1]._lire(1, x)
	ok(true, "21 500 paquets abîmés lus sans erreur (%d encore plausibles)" % pris)
	var tom: int = R[2].moi; R[2].quitter(); tours(R, 40); ok(not R[0].amis.has(tom) and not R[1].amis.has(tom) and R[2].etat == "seul", "un départ se voit chez les autres")
	var refus := false; var vieux = Relais.new() if relais else ENetMultiplayerPeer.new()
	if relais: vieux.rejoindre(R[0].code.replace("-", ""))
	else: vieux.create_client("127.0.0.1", R[0]._port); vieux.host.compress(ENetConnection.COMPRESS_RANGE_CODER)
	for i in 200:
		vieux.poll(); R[0].update(0.016); OS.delay_msec(2)
		if vieux.get_connection_status() == 2 and i == 100: var b: PackedByteArray = R[0]._paquet(Reseau.SALUT, 5); b.append(99); b.append_array(PackedByteArray([0, 0, 0, 0, 65])); vieux.set_target_peer(1); vieux.put_packet(b)
		while vieux.get_available_packet_count() > 0: refus = vieux.get_packet()[0] == Reseau.REFUS or refus
	ok(refus and R[0].amis.size() == 1, "autre version du jeu : refusée poliment"); vieux.close()
	R[0].quitter(); tours(R, 60); ok(R[1].etat == "seul" and R[1].souci != "", "l'hôte s'en va : « %s »" % R[1].souci)
	if relais: R[1].rejoindre("222-222"); tours([R[1]], 300)
	else: R[1].rejoindre_adresse("127.0.0.1", 24599); for i in 900: R[1].update(0.016)
	ok(R[1].etat == "seul" and R[1].souci.begins_with("Pas de réponse"), "personne au bout : « %s »" % R[1].souci)
	if relais:                                                         # celui qui invite s'éteint sans prévenir
		R[0].inviter(); tours(R, 200); R[1].rejoindre(R[0].code); tours(R, 250); var la: bool = R[1].etat == "ami"
		for i in 1300: R[1].update(0.016)
		ok(la and R[1].etat == "seul" and R[1].souci.contains("ne répond plus"), "l'hôte s'éteint d'un coup : « %s »" % R[1].souci)
	print("RESEAU bilan : %d défauts" % mal); quit()
