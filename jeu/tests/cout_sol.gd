extends SceneTree
# coût du dessin du sol : même scène figée, ancien et nouveau terrain.gdshader en alternance, minimum gardé (carte graphique ou rendu logiciel). Arguments, après -- : un mot sans effet, l'ancien shader en un seul fichier texte (cristal.gdshaderinc recopié à la place de son #include, sinon les deux partagent le nouveau), puis "x,z,cap,qualité;…" (qualité : 2 Haute, 1 Moyenne, 0 Légère)
func _initialize() -> void:
	var a := OS.get_cmdline_user_args(); var m = load("res://main.tscn").instantiate(); root.add_child(m); await process_frame; var vieux := FileAccess.get_file_as_string(a[1]); var neuf: String = load("res://shaders/terrain.gdshader").code
	for v in a[2].split(";", false):
		var o := v.split(","); m.menu.opts.quality = int(o[3]); m.menu.opts.mood = 0; m._apply_options(); m.menu.close(); m._first_run = false; m.rocks.finish()
		m.set_process(true); m._depart(Vector3(float(o[0]), 0, float(o[1])), float(o[2])); m.skier.vel = Vector3.ZERO; for i in 10: await process_frame
		m.set_process(false); m.aisance.mesure(true); var t = m.terrain; var sh := []
		for c: String in [vieux, neuf]: var s := Shader.new(); s.code = c; var w := Shader.new(); w.code = c.replace("shader_type spatial;", "shader_type spatial;\n#define VIVE"); sh.append([s, w])
		var mini_ := [INF, INF]; var tous := [[], []]
		for tour in 9:
			for k in 2:
				for x in t.mats: x.shader = sh[k][0]
				t.vive.shader = sh[k][1]
				for i in 3: await process_frame
				await RenderingServer.frame_post_draw; var c: float = m.aisance.carte()
				if tour > 0: mini_[k] = minf(mini_[k], c); tous[k].append(c)
		for k in 2: tous[k].sort()
		print("PERF %s avant %.0f apres %.0f ms : %+.1f %% (mediane %+.1f %%)" % [v, mini_[0], mini_[1], (mini_[1] / mini_[0] - 1) * 100, (tous[1][4] / tous[0][4] - 1) * 100])
	quit()
