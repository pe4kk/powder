extends SceneTree
# trous.gd : un morceau de sol que l'on devrait voir manque-t-il à l'image ? (le sol « clignotait » l'espace d'une image, signalé le 2026-12-28)
# Vraie boucle du jeu, sans écran ; à chaque image, juste avant qu'elle soit peinte, chaque bloc de sol caché est rejugé à sa place du moment.
#   DUREE=100 tests/banc.sh trous [--ips=20]
func _initialize() -> void:
	var m = load("res://main.tscn").instantiate(); root.add_child(m); await process_frame
	m.menu.close(); m._first_run = false; m.rocks.finish(); var ips := float(m.args.get("ips", 20)); var q: Masquage = m.masquage; var s: Skier = m.skier
	var trous := 0; var images := 0; var blocs := 0; var caches := 0; var bouge := 0; var pire := 0.0; var fond := []
	for d in [[690, 390, -1.0], [154, -1345, 0.0], [2900, 1900, -1.2], [711, 700, -0.8], [1500, 300, -1.4], [-900, 1200, -1.0]]:
		m._depart(Vector3(d[0], 0, d[1]), d[2]); s.vel = Vector3(sin(d[2]), 0, cos(d[2])) * 20.0; m._snap_view(); Input.action_press("tuck")
		for i in 200:
			await process_frame; images += 1      # le signal arrive avant les _process de cette image ; la précédente est finie : c'est elle que l'on juge
			if q._job >= 0: WorkerThreadPool.wait_for_task_completion(q._job); q._job = -1; q._applique()
			var c: Vector3 = m.camera.global_position; var l := []; var boites := PackedFloat32Array(); var ids := PackedInt32Array()
			for b: MeshInstance3D in q._places:
				blocs += 1
				if q._caches[q._rang[b]] == 0: continue
				if not b.is_visible_in_tree(): continue
				caches += 1; if b.position != q._places[b]: bouge += 1
				var g := b.global_transform * Masquage.boite(b); var o := g.get_center(); l.append(b); ids.append(ids.size()); boites.append_array(PackedFloat32Array([o.x, o.z, Vector2(g.size.x, g.size.z).length() * 0.5, g.position.y, g.end.y, 9000.0]))
			var r := Masquage.juge(m.core, c, q._cap(), boites, ids); var ici := 0
			for k in l.size():
				if r[k] == 0 and l[k].position != q._places[l[k]] and m.camera.is_position_in_frustum(Vector3(boites[k * 6], m.core.height(boites[k * 6], boites[k * 6 + 1]), boites[k * 6 + 1])): ici += 1; pire = maxf(pire, boites[k * 6 + 2] * 2.0)
			if ici > 0: trous += 1
		Input.action_release("tuck")
	print("TROUS bilan : %d images avec un trou possible sur %d (bloc de %d m au plus) ; blocs cachés déplacés sans être remontrés : %d sur %d" % [trous, images, pire, bouge, blocs]); quit()
