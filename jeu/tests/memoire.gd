extends SceneTree
# memoire.gd [adresse http du relais lancé sur place] : les traces gardées d'une partie à l'autre : même forme une fois relues, sillons retrouvés en poudreuse, fichiers abîmés ignorés, secteur plein ; avec un relais, un second joueur reçoit les traces du premier
var m; var s: Skier; var bad := 0
const DT := 1.0 / 60.0
func ok(b: bool, t: String) -> void: bad += int(not b); print("MEMOIRE ", "ok      " if b else "DÉFAUT  ", t)
func _efface() -> void: for f in DirAccess.get_files_at(MemoireNeige.DOSSIER): DirAccess.remove_absolute(MemoireNeige.DOSSIER + f)
func _neuve() -> MemoireNeige: var n := MemoireNeige.new(m.core, m.tracks.material, m.wake); n.actif = true; n.partage = false; root.add_child(n); return n
func _initialize() -> void:
	Relais.coupe = true; var a := OS.get_cmdline_user_args(); m = load("res://main.tscn").instantiate(); root.add_child(m); await process_frame; m.set_process(false); m.set_physics_process(false); m.menu.close(); m.monde.save = false; s = m.skier
	DirAccess.make_dir_recursive_absolute(MemoireNeige.DOSSIER); _efface(); m.memoire.actif = false
	var large := Vector2.ZERO                                             # une combe de poudreuse dégagée, 120 m de long
	for i in 6000:
		var q := Vector2(-1500.0 + fposmod(i * 617.0, 7000.0), -1500.0 + fposmod(i * 401.3, 7000.0)); var bon := true; var v := q
		for k in 14:
			var n: Vector3 = m.core.normal(v.x, v.y, 8.0); var pe := Vector2(n.x, n.z).length()
			if not m.core.inside(v.x, v.y, 90.0) or pe < 0.2 or pe > 0.5 or m.mask.piste(v.x, v.y) > 0.02 or m.core.bumpy(v.x, v.y) > 0.0 or m.mask.forest(v.x, v.y) > 0.3 or m.rocks.nearest(v.x, v.y, 9.0).i >= 0: bon = false; break
			v += Vector2(n.x, n.z).normalized() * 10.0
		if bon: large = q; break
	print("MEMOIRE poudreuse en ", large); var un := _neuve(); var vrai := []; var octets := 0
	for lieu in [["piste", Vector2(377, 807), Vector2(-1.75, 1)], ["poudreuse", large, Vector2.ZERO]]:      # deux descentes en virages
		m.memoire = un; un.fini(); var pe: Vector3 = m.core.normal(lieu[1].x, lieu[1].y, 8.0); var y := atan2(lieu[2].x, lieu[2].y) if lieu[2] != Vector2.ZERO else atan2(pe.x, pe.z); s.place(lieu[1].x, lieu[1].y, y); s.vel = Vector3(sin(y), 0, cos(y)) * 10.0; var l := []
		for i in 60 * 12:
			for k in 2: s.step(DT * 0.5, {"steer": 0.4 * signf(sin(i * DT * 2.6)), "tuck": 0.0, "brake": 0.0, "push": 1.0, "jump": false, "flip": 0.0})
			if s.events.has("crash"): print("MEMOIRE (chute à %.1f s : %s)" % [i * DT, s.crash_msg])
			s.events.clear(); m._sync_view(1.0); m._update_body(DT); m._update_snow_fx()
			if s.grounded and s.crash_t <= 0.0 and s.speed() > 1.0:
				for k in 2: var q: Vector3 = m.body.skis[k].global_position; l.append(Vector2(q.x, q.z))
		un.fini(); vrai.append(l)
	var pts := 0; for z in un._sect: for b in un._sect[z].p: octets += b.size(); pts += b.decode_u16(8)
	var long := 0.0; for l in vrai: for i in range(2, l.size(), 2): long += minf(l[i].distance_to(l[i - 2]), 1.0)
	print("MEMOIRE %d m de traces, %d points, %.1f Ko par kilomètre" % [long, pts, octets / 1024.0 / long * 1000.0]); un.garde(true); un.queue_free()
	# une autre partie : relue du disque
	var deux := _neuve(); m.wake.anciens = deux; var t0 := Time.get_ticks_usec(); var pire := 0
	for l in vrai:
		var c: Vector2 = l[l.size() / 2]
		var fin := Time.get_ticks_msec() + 5000
		while Time.get_ticks_msec() < fin:
			var u0 := Time.get_ticks_usec(); deux.suit(Vector3(c.x, 0, c.y), DT); pire = maxi(pire, Time.get_ticks_usec() - u0); await process_frame
		var sommets := PackedVector3Array(); var sil := 0
		for z in deux._vus:
			for n in deux._vus[z].n:
				if n.material_override == m.tracks.material: sommets.append_array((n.mesh as ArrayMesh).surface_get_arrays(0)[Mesh.ARRAY_VERTEX])
			sil += deux._vus[z].sil.size()
		var ec := []; var haut := 0.0
		for i in range(0, sommets.size(), 5): haut = maxf(haut, absf(sommets[i].y - 0.03 - m.core.height(sommets[i].x, sommets[i].z)))
		for i in range(0, l.size(), 7):      # chaque point suivi par un ski est-il sur une trace relue ?
			var d := INF; var p: Vector2 = l[i]
			for k in range(0, sommets.size() - 5, 4):
				for w in [0, 2]:
					if k + w + 5 >= sommets.size(): continue
					var g := sommets[k + w]; var h := sommets[k + w + 1]; var g2 := sommets[k + w + 4]; var h2 := sommets[k + w + 5]; var x := Vector2(g.x + h.x, g.z + h.z) * 0.5; var y := Vector2(g2.x + h2.x, g2.z + h2.z) * 0.5
					if x.distance_to(y) < 4.0: d = minf(d, Geometry2D.get_closest_point_to_segment(p, x, y).distance_to(p))
			if d < 3.0: ec.append(d)
		ec.sort(); var nom: String = ["piste", "poudreuse"][vrai.find(l)]
		ok(ec.size() > 40 and ec[int(ec.size() * 0.95)] < [0.12, 0.25][vrai.find(l)], "%s : relue à %.0f cm près (95 %% des points ; médiane %.0f cm, %d points, %d sommets)" % [nom, ec[int(ec.size() * 0.95)] * 100.0 if ec.size() else -1.0, ec[ec.size() / 2] * 100.0 if ec.size() else -1.0, ec.size(), sommets.size()])
		ok(haut < 0.01, nom + " : posée sur la neige")
		ok(nom == "piste" or sil > 0 and not m.wake.autour(c, 11.0).is_empty(), "%s : %d morceaux de sillons à recreuser" % [nom, sil])
	print("MEMOIRE au plus %.1f ms par image" % (pire / 1000.0)); ok(pire < 12000, "pas d'à-coup")
	# fichier abîmé, secteur plein
	var z0: int = deux._sect.keys()[0]; var f := MemoireNeige.DOSSIER + "%d.bin" % z0; var by := FileAccess.get_file_as_bytes(f); deux.queue_free()
	for t in [by.slice(0, by.size() / 2 + 3), PackedByteArray([1, 2, 3]), Crypto.new().generate_random_bytes(5000)]:
		MemoireNeige._pose(f, t); var x := _neuve(); x._lis(z0); x._lance(z0)
		if x._tache >= 0: WorkerThreadPool.wait_for_task_completion(x._tache); x._tache = -1; while not x._pret.is_empty(): x._montre()
		x.actif = false; x.queue_free()
	ok(true, "fichiers abîmés : lus sans erreur"); _efface()
	var p := _neuve(); p.actif = false; var modele := PackedByteArray(); modele.resize(12 + 14 * 600); modele.encode_u16(8, 600)
	for i in 600: modele.encode_u16(12 + i * 14, 5000 + i * 90); modele.encode_u16(14 + i * 14, 30000 + (i % 60) * 20); modele[12 + i * 14 + 8] = 20; modele[12 + i * 14 + 9] = 255; modele[12 + i * 14 + 10] = 60
	for i in 40: var b := modele.duplicate(); b.encode_u32(0, i + 1); p._ajoute(500, b)
	ok(p._sect[500].taille <= MemoireNeige.PLEIN and p._sect[500].ids.has(40) and not p._sect[500].ids.has(1), "secteur plein : les plus vieilles s'effacent")
	# rien ne s'efface : douze passages côte à côte sur une piste, qualité la plus basse ; chacun se voit d'un bout à l'autre
	var q := _neuve(); q.actif = false; q.dense = 0.3; var nb := 12
	for i in nb:
		var b := PackedByteArray(); b.resize(12 + 14 * 100); b.encode_u32(0, i + 1); b.encode_u32(4, i); b.encode_u16(8, 100)
		for j in 100: var z := 12 + j * 14; b.encode_u16(z, 20000 + i * 150); b.encode_u16(z + 2, 5000 + j * 500); b.encode_s8(z + 6, 12); b.encode_s8(z + 7, -12); b[z + 8] = 20
		q._ajoute(501, b)
	q._lance(501); WorkerThreadPool.wait_for_task_completion(q._tache); q._tache = -1; var vu := 0; var pale := 1.0
	while not q._pret.is_empty(): q._montre()
	for n in q._vus[501].n: vu += (n.mesh as ArrayMesh).surface_get_array_index_len(0) / 6; for u in (n.mesh as ArrayMesh).surface_get_arrays(0)[Mesh.ARRAY_TEX_UV]: pale = minf(pale, u.y)
	ok(vu == nb * 99 * 2 and pale > 0.8, "piste fréquentée, Très légère : %d morceaux de trace montrés sur %d, force %.2f au moins" % [vu, nb * 99 * 2, pale]); q.queue_free()
	# un vieux passage relu sur le relais ne chasse pas un plus récent
	var r := _neuve(); r.actif = false
	for i in 40: var b := modele.duplicate(); b.encode_u32(0, i + 1); b.encode_u32(4, 100 + i); r._ajoute(500, b)
	var vieux := modele.duplicate(); vieux.encode_u32(0, 999); vieux.encode_u32(4, 1); var avant: int = r._sect[500].p.size()
	ok(not r._ajoute(500, vieux) and r._sect[500].p.size() == avant and r._sect[500].ids.has(40), "secteur plein : un vieux passage relu n'en chasse aucun"); r.queue_free()
	var t1 := Time.get_ticks_msec(); p._lance(500); WorkerThreadPool.wait_for_task_completion(p._tache); p._tache = -1; var t2 := 0; var tri := 0
	while not p._pret.is_empty(): var t3 := Time.get_ticks_usec(); p._montre(); t2 = maxi(t2, Time.get_ticks_usec() - t3)
	for n in p._vus[500].n: tri += (n.mesh as ArrayMesh).surface_get_array_index_len(0) / 3
	print("MEMOIRE secteur plein : %d ms de calcul à part, %.1f ms au plus dans une image, %d triangles" % [Time.get_ticks_msec() - t1, t2 / 1000.0, tri]); p.queue_free()
	# deux joueurs, un relais
	if a.size() > 0:
		Relais.coupe = false; var j1 := _neuve(); j1.partage = true; var id := randi() | 1; var b := modele.slice(0, 12 + 14 * 50); b.encode_u16(8, 50); b.encode_u32(0, id); j1._envoi = PackedByteArray([200, 1]); j1._envoi.append_array(b)      # secteur 456
		for i in 500:
			j1._reseau(Vector2(0, 0)); await create_timer(0.05).timeout
			if j1._envoi.is_empty() and j1._quoi == "": break
		ok(j1._envoi.is_empty(), "envoyé au relais (reste %d octets, %s, panne %.0f)" % [j1._envoi.size(), j1._quoi, j1._panne]); j1.actif = false; j1.queue_free(); _efface()
		var j2 := _neuve(); j2.partage = true; var c := Vector2(MemoireNeige.OX + (456 % 32 + 0.5) * 256.0, MemoireNeige.OX + (456 / 32 + 0.5) * 256.0)
		for i in 500:
			j2._reseau(c); await create_timer(0.05).timeout
			if j2._su.has(456): break
		ok(j2._sect.has(456) and j2._sect[456].ids.has(id), "un autre joueur la reçoit (%d, %s, %s, panne %.0f)" % [id, j2._sect.get(456, {"ids": {}}).ids.keys(), j2._quoi, j2._panne]); j2.actif = false; j2.queue_free()
	_efface(); m.wake.anciens = null; print("MEMOIRE bilan : %d défauts" % bad); quit()
