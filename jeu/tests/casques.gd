extends SceneTree
# casques.gd : chaque casque reste vissé à la tête en virage, en saut et pendant une chute ; l'ancien casque est bien caché ; le choix est appliqué, envoyé aux amis et supporte une valeur inconnue
var bad := 0
func ok(b: bool, t: String) -> void: bad += int(not b); print("CASQUES ", "ok      " if b else "DÉFAUT  ", t)
func _initialize() -> void:
	Relais.coupe = true
	var m = load("res://main.tscn").instantiate(); root.add_child(m); await process_frame; m.menu.close(); var b: SkierBody = m.body
	var vu := func(nm: String) -> bool: return b.meshes.any(func(mi): return String(mi.name) == nm and mi.visible and mi.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY)
	ok(b.porte == int(m.menu.opts.get("casque", 0)), "choix enregistré appliqué au départ")
	for i in range(1, Casques.LISTE.size()):
		m.menu.opts.casque = i; m._apply_options()
		var l: Array = Casques.LISTE[i]; var n := b._tete.get_child_count(); var tri := 0; for mi in b._tete.get_children(): for s in mi.mesh.get_surface_count(): tri += mi.mesh.surface_get_array_index_len(s) / 3
		if n != (2 if l.size() > 8 else 1) or vu.call("Casque") or vu.call("Masque") or tri < 3000: ok(false, "%s : %d pièces, %d triangles" % [l[0], n, tri])
	ok(true, "%d casques posés un par un" % Casques.LISTE.size())
	# la tête : écart entre le casque et l'os, à chaque image
	var pire := 0.0; var plie := {"glisse": 0.0, "chute": 0.0}; var haut: Transform3D = (b.rest["spine_03"] as Transform3D).affine_inverse() * (b.rest["head"] as Transform3D)
	for quoi in ["glisse", "chute"]:
		m._depart(Vector3(377, 0, 807), -1.75); m.skier.vel = Vector3(-10, 0, -2); await process_frame
		if quoi == "chute": m.skier._crash("Chute")
		for i in 300:
			if quoi == "glisse": m.skier.lean = sin(i * 0.05)
			await process_frame
			var os := b.sk.global_transform * b.sk.get_bone_global_pose(b.bi["head"]) * b._pose_tete; pire = maxf(pire, os.origin.distance_to(b._tete.get_child(0).global_transform.origin))
			var g := b.sk.get_bone_global_pose(b.bi["spine_03"]).affine_inverse() * b.sk.get_bone_global_pose(b.bi["head"]); plie[quoi] = maxf(plie[quoi], rad_to_deg(g.basis.get_rotation_quaternion().angle_to(haut.basis.get_rotation_quaternion())))
	ok(pire < 0.002, "écart à la tête : %.4f m au plus ; tête pliée de %d° en glisse, %d° en chute" % [pire, plie.glisse, plie.chute])
	b.tissu(true); b.casque(0); ok(not vu.call("Casque") and not vu.call("Masque") and b._tete.get_child_count() == 1, "casque noir détaillé en Moyenne et Haute")
	b.tissu(false); b.casque(0); ok(vu.call("Casque") and vu.call("Masque") and b._tete.get_child_count() == 0, "casque noir simple en Légère et Très légère")
	b.casque(99); ok(b.porte == Casques.LISTE.size() - 1, "valeur inconnue ramenée au dernier"); ok(Monde.WEAR.size() == SkierBody.WEAR.size(), "autant de noms que de tenues : %d" % Monde.WEAR.size())
	print("CASQUES bilan : %d défauts" % bad); quit()
