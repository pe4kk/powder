extends SceneTree
# Un jeu entier (l'hôte) et un second réduit à ses remontées, son skieur et son réseau (deux montagnes entières prennent 3 Go), reliés par une fausse ligne (retard, gigue, paquets perdus), partis à des heures différentes : leurs sièges s'accordent-ils, et deux amis montent-ils côte à côte ?
var mal := 0; var t := 0.0; var A; var B; var ligne: Array = []; var retard := 0.09
func ok(c: bool, x: String) -> void: print("SIÈGE2 %s  %s" % ["ok    " if c else "DÉFAUT", x]); mal += int(not c)

class Leger extends Node3D:            # le second jeu : mêmes sièges, même skieur, même réseau, dans le même ordre que main.gd ; la montagne est celle du premier
	var station: Station; var skier: Skier; var body: SkierBody; var reseau := Reseau.new(); var solids: Solids; var v_pos := Vector3.ZERO; var acc := 0.0; var cache := false
	func _init(m) -> void:
		var f := {}; for k in m.features: f[k] = m.features[k] if k == "lifts" else []
		solids = Solids.new(m.core); station = Station.new(f, m.core, m.mid, m.mask, m.font_bold, solids); add_child(station); station.finish(); skier = Skier.new(m.core, m.mask, m.forest); skier.station = station; skier.solids = m.solids; skier.parc = m.parc
		body = SkierBody.new(); add_child(body); body.visible = false; add_child(reseau); reseau.nom = "Léa"; reseau.fiche = [3, 2, 1, 1, 5]; reseau.gare = station; station.cache = func(): return cache
		reseau.regle = func(h): station.regler(h)
		skier.place(377, 807, -1.75)
	func _sync_view(_u: float) -> void: v_pos = skier.pos
	func _process(dt: float) -> void:
		acc += dt
		while acc >= 1.0 / 120.0: station.avance = dt - acc + 1.0 / 120.0; skier.step(1.0 / 120.0, {"steer": 0.0, "tuck": 0.0, "brake": 0.0, "push": 0.0, "jump": false, "flip": 0.0}); acc -= 1.0 / 120.0
		skier.events.clear(); v_pos = skier.pos; body.global_transform = Transform3D(Basis(Vector3.UP, skier.yaw), v_pos)
		if not skier.assis.is_empty(): var q := skier.pose_assise(1.0); station.nacelle.T = q[0]; body.global_transform = Transform3D(q[2], q[1])
		station.update(dt, v_pos + Vector3(3, 2, 3)); reseau.update(dt); reseau.siege(skier); reseau.envoyer(dt, body, skier.vel); reseau.montrer(v_pos)

class Fil extends RefCounted:          # se manie comme ENet ; les deux bouts partagent le même temps simulé
	var jeu; var moi := 1; var autre: Fil; var transfer_mode := 0; var file: Array = []; var ordre := 0.0
	signal peer_disconnected(id: int)
	func poll() -> void: pass
	func get_connection_status() -> int: return MultiplayerPeer.CONNECTION_CONNECTED
	func get_unique_id() -> int: return moi
	func get_available_packet_count() -> int: return int(not file.is_empty() and file[0][0] <= jeu.t)
	func get_packet_peer() -> int: return autre.moi
	func get_packet() -> PackedByteArray: return file.pop_front()[1]
	func set_target_peer(_i: int) -> void: pass
	func put_packet(b: PackedByteArray) -> void:
		var sur := transfer_mode == MultiplayerPeer.TRANSFER_MODE_RELIABLE; if not sur and randf() < 0.06: return
		var q: float = maxf(autre.ordre, jeu.t + jeu.retard * (0.8 if moi == 1 else 1.2) + randf() * 0.05); autre.ordre = q; autre.file.append([q, b.duplicate()])
	func close() -> void: pass

func _relie() -> void:
	A.reseau.quitter(); B.reseau.quitter(); var f := Fil.new(); var g := Fil.new(); f.jeu = self; g.jeu = self; g.moi = 77; f.autre = g; g.autre = f
	A.reseau._pair = f; A.reseau.moi = 1; A.reseau.etat = "invite"; B.reseau._pair = g; B.reseau.etat = "rejoint"; B.reseau._attente = 12.0

var _av := {}
func _un(dt := 1.0 / 60.0) -> void:
	t += dt
	for m in [A, B]: m._process(dt)

func _asseoir(m, l: Dictionary, i: int, n: int, de := 0.0) -> bool:
	var st: Station = m.station; var s: Skier = m.skier; var x := st.abscisse(l, i, 0.0); x = fposmod(x, l.len); var d := (st.cable(l, x + 0.5) - st.cable(l, x - 0.5)).normalized(); var T := st.suspendu(l, x, atan2(d.x, d.z), 0.0)
	var q := T * (Station.PIEDS + Vector3(st.place_x(l, n) + de, 0.1, 0)); s.place(q.x, q.z, atan2(d.x, d.z)); s._take_off(); s.pos = q; s.vel = d * float(l.speed); s._rail_no = 0.0; m._sync_view(1.0)
	for k in 12: _un(); if not s.assis.is_empty(): return true
	return false
func _lig(m, no: int) -> Dictionary: return m.station.lines[no]
func _ami(m) -> Reseau.Ami: return m.reseau.amis.values()[0]
## écart entre l'ami tel qu'on le voit et sa place sur notre siège ; et sa vitesse d'une image à l'autre, comparée à celle du siège
func _colle(m, l: Dictionary, i: int, n: int) -> float:
	var st: Station = m.station; var T: Transform3D; for c in st.portes: if c.i == i: T = c.T
	return _ami(m).corps.global_position.distance_to(T * (Station.PIEDS + Vector3(st.place_x(l, n), 0, 0)))

func _initialize() -> void:
	Relais.coupe = true; seed(7); var sc = load("res://main.tscn"); A = sc.instantiate(); var vite := OS.get_cmdline_user_args().has("vite"); root.add_child(A); await process_frame; B = Leger.new(A); root.add_child(B); await process_frame
	for m in [A, B]: m.set_process(false)
	A.menu.close(); A._first_run = false; A.menu.opts.nom = "Zoé"
	var no := -1; for l in A.station.lines: if l.has("places") and l.places == 4 and l.half > 700.0 and no < 0: no = l.no
	var la := _lig(A, no); var lb := _lig(B, no); print("SIÈGE2         ligne %d, %d places, %d m" % [no, la.places, la.half]); A.station._t = 500.0; B.station._t = 137.0
	for i in 30: _un()
	# 1. heure commune
	_relie(); for i in 300: _un()
	ok(A.reseau.amis.size() == 1 and B.reseau.amis.size() == 1, "réunis"); ok(absf(A.station._t - B.station._t) > 100.0, "sièges visibles : pas de saut d'un coup")
	B.cache = true; for i in 5: _un()
	B.cache = false; ok(absf(A.station._t - B.station._t) < 0.15, "menu ouvert : l'heure est prise d'un coup, écart %.0f ms" % [(A.station._t - B.station._t) * 1000.0])
	var pire := 0.0; var der := 0.0
	for i in (400 if vite else 1200):
		if i == 300: B.station._t += 0.8
		var q: float = B.station._t; _un(); var v: float = (B.station._t - q) * 60.0; if i != 0: pire = maxf(pire, absf(v - 1.0))
		if i > 1080 or i > 200 and i < 300: der = maxf(der, absf(A.station._t - B.station._t))
	ok(der < 0.06 and pire < 0.101, "0,8 s de décalage rattrapée sans saut : vitesse des sièges changée de %.0f %% au plus ; ensuite %.0f ms d'écart (%.0f cm de câble), retard de la ligne 90 ms" % [pire * 100.0, der * 1000.0, der * 100.0 * la.speed])
	var tt: float = A.station._t; A.menu.open("amis"); for i in 60: _un()
	A.menu.close(); ok(absf(A.station._t - tt - 1.0) < 0.05, "le menu de l'hôte n'arrête pas les remontées de l'ami")
	# 2. l'un puis l'autre
	var i0 := -1; for i in la.n: if i % 2 == 0 and i % 5 != 4 and fposmod(A.station._t * la.speed + i * la.len / la.n, la.len) > 40.0 and fposmod(A.station._t * la.speed + i * la.len / la.n, la.len) < 40.0 + 6.0 * la.len / la.n: i0 = i
	ok(A.station.occupe(i0, la, 45.0) == 0 and B.station.occupe(i0, lb, 45.0) == 0, "à plusieurs, un siège sur deux part vide (siège %d)" % i0); ok(A.station.occupe(1, la, 5.0) == 2, "les autres gardent leurs passagers")
	A.station._depuis = -INF; var no3 := 1; var vo: Dictionary = B.station.voisin(9, lb, no3, 1); ok(B.station.occupe(no3, lb, vo.c.s) == 0, "un ami là où l'on voyait un passager : le passager s'efface"); B.station.voisin_part(9); ok(B.station.occupe(no3, lb, vo.c.s) == 2, "il s'en va : tout revient")
	for i in 60: _un()
	ok(_asseoir(A, la, i0, 1), "Zoé s'assoit, place 1"); print("SIÈGE2         ", A.skier.assis.i, " ", i0, " x ", A.skier.assis.x, " s ", A.skier.assis.s); for i in 60: _un()
	ok(B.station.prise(lb, i0, B.station.place_x(lb, 1)), "sa place est prise chez Léa"); var a: Reseau.Ami = _ami(B); ok(a.tenu >= 1.0, "chez Léa, Zoé est sur son siège")
	ok(_asseoir(B, lb, i0, 1, 0.12), "Léa vise la même place"); ok(absf(B.skier.assis.x - A.skier.assis.x) > 0.4, "elle reçoit celle d'à côté : places à %.2f m" % absf(B.skier.assis.x - A.skier.assis.x))
	for i in 60: _un()
	# 3. la montée, côte à côte
	var nb: int = roundi(B.skier.assis.x / 0.52 + 1.5); var e := 0.0; var saut := 0.0; var cote := [9.0, 0.0]; var pa := Vector3.INF; var va := Vector3.INF; var nus := 0; var rate := 0
	for k in 1200:
		if k == 500: retard = 0.35
		if k == 800: A.menu.open("amis")
		if k == 900: A.menu.close()
		_un(); e = maxf(e, maxf(_colle(A, la, i0, nb), _colle(B, lb, i0, 1))); rate += int(A.skier.assis.is_empty() or B.skier.assis.is_empty())
		for m in [A, B]: var d: float = _ami(m).corps.global_position.distance_to(m.v_pos); cote[0] = minf(cote[0], d); cote[1] = maxf(cote[1], d)
		var p: Vector3 = _ami(A).corps.global_position; var v := (p - pa) * 60.0 if pa != Vector3.INF else Vector3.INF
		if va != Vector3.INF: saut = maxf(saut, (v - va).length())
		va = v
		pa = p
	retard = 0.09; ok(rate == 0 and e < 0.03, "20 s de montée, retard jusqu'à 350 ms, menu ouvert en route : l'ami est à %.1f cm au plus de sa place" % (e * 100.0)); ok(cote[0] > 0.4 and cote[1] < 0.75, "côte à côte : %.2f à %.2f m" % cote); ok(saut < 0.6, "il monte sans à-coup : %.2f m/s de différence au plus entre deux images" % saut)
	ok(not A.crowd.passants.actifs.any(func(u): return u.etat == "siege" and u.siege == i0 and is_same(u.ligne, la) and not u.fin), "personne d'autre à leur place")
	var cam: Vector3 = A.camera.position; ok(A.solids.wall(Vector2(cam.x, cam.z), 0.2, cam.y - 0.2, cam.y + 0.2).is_empty(), "caméra dégagée, à %.1f m" % cam.distance_to(A.v_pos))
	# 4. Léa saute, Zoé reste, Léa revoit son saut pendant ce temps
	B.skier._descend(true); var g := 0.0; var pb: Vector3 = _ami(A).corps.global_position
	for k in 90: _un(); var p: Vector3 = _ami(A).corps.global_position; g = maxf(g, p.distance_to(pb) * 60.0); pb = p
	ok(_ami(A).siege.is_empty() and not A.station.prise(la, i0, A.station.place_x(la, nb)), "place rendue"); ok(g < 25.0, "elle quitte le siège sans se téléporter : %.0f m/s au plus" % g); ok(not A.skier.assis.is_empty() and _colle(B, lb, i0, 1) < 0.03, "Zoé continue")
	# rejeu pendant la montée : elle reste sur son siège, et l'ami ne voit rien d'autre
	for k in 120: _un()
	ok(A.rejeu.entre(), "Zoé revoit son départ, assise"); var w := 0.0; for k in 60: _un(); w = maxf(w, _colle(B, lb, i0, 1))
	ok(A.rejeu.on() and w < 0.03 and not A.skier.assis.is_empty(), "pendant ce temps, elle monte toujours chez Léa"); A.rejeu.sort(); _un()
	# 5. un nouveau venu la trouve assise
	_relie(); B.station._t = A.station._t + 0.5; for i in 200: _un()
	ok(B.reseau.amis.size() == 1 and not _ami(B).siege.is_empty() and _colle(B, lb, i0, 1) < 0.03, "arrivé en cours de route, on la trouve bien assise")
	A.skier._descend(true); for i in 60: _un()
	# 6. au même instant, à la même place
	for i in 300: _un()
	A.station._depuis = -INF; B.station._depuis = -INF; var i1 := -1; for i in la.n: var x := fposmod(A.station._t * la.speed + i * la.len / la.n, la.len); if i % 2 == 0 and i % 5 != 4 and x > 30.0 and x < 30.0 + 6.0 * la.len / la.n: i1 = i
	var r := [false, false]; var stA: Station = A.station
	for m in [A, B]:
		var l: Dictionary = _lig(m, no); var x := fposmod(m.station._t * l.speed + i1 * l.len / l.n, l.len); var d: Vector3 = (stA.cable(l, x + 0.5) - stA.cable(l, x - 0.5)).normalized(); var q: Vector3 = m.station.suspendu(l, x, atan2(d.x, d.z), 0.0) * (Station.PIEDS + Vector3(stA.place_x(l, 2), 0.1, 0))
		m.skier.place(q.x, q.z, atan2(d.x, d.z)); m.skier._take_off(); m.skier.pos = q; m.skier.vel = d * float(l.speed); m.skier._rail_no = 0.0; m._sync_view(1.0)
	for i in 5: _un()
	r = [not A.skier.assis.is_empty(), not B.skier.assis.is_empty()]; var memes: bool = r[0] and r[1] and absf(A.skier.assis.x - B.skier.assis.x) < 0.1; for i in 90: _un()
	print("SIÈGE2         ", [A, B].map(func(m): return [m.skier.assis.get("i"), m.skier.assis.get("x"), m.skier.assis.get("s"), m.station.voisins.map(func(v): return [v.id, v.c.i, v.x, v.part]), m.skier.pos, m.skier.grounded, m.skier.crash_msg]))
	ok(memes, "assis au même instant, à la même place"); ok(not A.skier.assis.is_empty() and not B.skier.assis.is_empty() and absf(A.skier.assis.x - B.skier.assis.x) > 0.4 and A.skier.assis.i == B.skier.assis.i, "une demi-seconde plus tard, chacun la sienne, même siège")
	# 7. en haut
	if A.skier.assis.is_empty() or B.skier.assis.is_empty(): print("SIÈGE2 bilan : %d défauts" % mal); quit(); return
	var av: float = (la.half - 40.0 - A.skier.assis.s) / la.speed; for m in [A, B]: m.station._t += av; m.skier.assis.s = la.half - 40.0; m.skier.assis.s0 = la.half - 40.0
	for i in 900: _un(); if A.skier.assis.is_empty() and B.skier.assis.is_empty() and A.station.voisins.is_empty() and B.station.voisins.is_empty(): break
	ok(A.skier.assis.is_empty() and B.skier.assis.is_empty() and A.station.portes.is_empty() and B.station.portes.is_empty(), "en haut, les deux se lèvent et les places sont rendues"); ok(A.skier.pos.distance_to(B.skier.pos) < 12.0, "ensemble : à %.1f m" % A.skier.pos.distance_to(B.skier.pos))
	# 8. paquets faux
	for k in 400:
		var b: PackedByteArray = B.reseau._paquet([8, 9, 10].pick_random(), 77); b.resize([5, 8, 13, 21].pick_random()); for j in range(5, b.size()): b[j] = randi() % 256
		B.reseau._dire(b, 0); if k % 20 == 0: _un()
	for i in 30: _un()
	ok(absf(A.station._t - B.station._t) < 30.0 and is_finite(B.station._t), "paquets abîmés : rien ne casse"); B.reseau.quitter(); A.reseau.quitter(); _un(); ok(A.station.voisins.is_empty() and not A.station.plusieurs, "séparés : seul comme avant")
	print("SIÈGE2 bilan : %d défauts" % mal); quit()
