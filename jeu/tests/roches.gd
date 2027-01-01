extends SceneTree
# roches.gd : ce qu'on touche est-il ce qu'on voit ? Distance entre la surface dessinée de chaque bloc et son volume de collision (rayon 1), pour les quatre finesses.
func _initialize() -> void:
	var m = load("res://main.tscn").instantiate(); root.add_child(m); await process_frame; m.set_process(false); var R: Rocks = m.rocks; R.finish(); if "--scans" in OS.get_cmdline_user_args(): R._habille(true)
	var pire := 0.0
	for e in 4: for k in 8:
		var f: PackedVector3Array = (R._scan if R.scans else R._modeles)[e][k].get_faces(); var l := []; var bord := Vector2(INF, -INF)
		for i in range(0, f.size(), 3):
			for w in [Vector3(0.334, 0.333, 0.333), Vector3(0.7, 0.2, 0.1), Vector3(0.1, 0.7, 0.2), Vector3(0.2, 0.1, 0.7)]:
				var p: Vector3 = f[i] * w.x + f[i + 1] * w.y + f[i + 2] * w.z; if p.y > 0.0: l.append(absf(R._sdf(k, p)))
		l.sort(); pire = maxf(pire, l[l.size() * 95 / 100] if e == 0 else 0.0)
		print("ROCHES finesse %d bloc %d : %d faces, écart médian %.3f, 95 %% %.3f, pire %.3f" % [e, k, f.size() / 3, l[l.size() / 2], l[l.size() * 95 / 100], l[-1]])
	var envers := 0      # un modèle retourné (faces vers le dedans) n'est plus dessiné que par éclats
	for e in 4: for k in 8:
		var f: PackedVector3Array = (R._scan if R.scans else R._modeles)[e][k].get_faces(); var vol := 0.0
		for i in range(0, f.size(), 3): vol += (f[i] - Vector3(0, 0.3, 0)).dot((f[i + 1] - Vector3(0, 0.3, 0)).cross(f[i + 2] - Vector3(0, 0.3, 0)))
		if vol > 0.0: envers += 1; print("ROCHES À L'ENVERS : finesse %d bloc %d" % [e, k])
	print("ROCHES bilan : ", "bon" if pire < 0.06 and envers == 0 else "À REVOIR", " (95 %% des points à moins de %.3f rayon)" % pire); quit()
