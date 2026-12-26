extends SceneTree
# cout_arbres.gd sortie "x,z,cap[,hauteur de l'œil];…" dossier : coût des arbres proches (Haute, avec écran), version du dossier (son arbres.bin et son arbre.gdshader,
# tirés d'un ancien commit par « git show » ; y recopier à la place de sa ligne #include le contenu de son arbre.gdshaderinc) et version actuelle en alternance dans le même programme, minimum de plusieurs images ; troisième temps : modèles de près remplacés par les moyens. Écrit aussi une image de chaque (_0 ancienne, _1 actuelle).
# godot --path . --resolution 1280x720 --fixed-fps 30 -s tests/cout_arbres.gd -- /tmp/c "141.3,-1310.7,-2.356,3.0;138,-1365,-2.56" /tmp/vieux
var V := ""
func vieux() -> Array:
	var f := FileAccess.open(V + "arbres.bin", FileAccess.READ); var o := []; o.resize(24)
	for sp in 4:
		for n in 4:
			var v := f.get_32(); var k := f.get_32(); var a := []; a.resize(Mesh.ARRAY_MAX); a[Mesh.ARRAY_VERTEX] = f.get_buffer(v * 12).to_vector3_array(); a[Mesh.ARRAY_NORMAL] = f.get_buffer(v * 12).to_vector3_array(); a[Mesh.ARRAY_TEX_UV] = f.get_buffer(v * 8).to_vector2_array()
			a[Mesh.ARRAY_COLOR] = f.get_buffer(v * 16).to_color_array(); a[Mesh.ARRAY_INDEX] = f.get_buffer(k * 4).to_int32_array(); var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a); o[[12, 16, 0, 20][n] + sp] = m
	return o
func _initialize() -> void:
	var a := OS.get_cmdline_user_args(); V = a[2].path_join(""); var m = load("res://main.tscn").instantiate(); root.add_child(m); await process_frame
	m.menu.opts.quality = 2; m._apply_options(); m.menu.close(); m._first_run = false; m.rocks.finish(); for i in 10: await process_frame
	var f: Forest = m.forest; var code := FileAccess.get_file_as_string(V + "arbre.gdshader")
	var old := {"m": vieux(), "s": ["#define RELAIS", "#define RELAIS\n#define FONDU", "#define RELAIS\n#define SEUL", "#define PRES\n#define FONDU", "#define FONDU"].map(func(d): var s := Shader.new(); s.code = code.replace("//DEFINIR", d); return s)}; var neuf := {"m": Arbres.modeles(), "s": f._habits["plein"]}
	for l in m.get_children(): if l is CanvasLayer and l != m.aisance.get("_toile"): l.visible = false
	for v in a[1].split(";", false):
		var p := v.split_floats(","); m._depart(Vector3(p[0], 0, p[1]), p[2]); m._snap_view(); for i in 5: await process_frame
		m.set_process(false); m.set_physics_process(false)
		if p.size() > 3: var o := Vector3(p[0], m.core.height(p[0], p[1]) + p[3], p[1]); m.camera.look_at_from_position(o, o + Vector3(sin(p[2]), 0.12, cos(p[2]))); m.camera.fov = 60.0; f.see_through(o, o + Vector3(sin(p[2]), 0, cos(p[2])) * 0.8)
		var best := [1e9, 1e9, 1e9]; var vp: Viewport = m.aisance.vue(); RenderingServer.viewport_set_measure_render_time(vp.get_viewport_rid(), true)
		for tour in 3:
			for q in 3:
				var g: Dictionary = [old, neuf, neuf][q]; var mats := [f._mat, f._fade, f._plain, f._near_mat[0], f._near_mat[1]]
				for i in 5: mats[i].shader = g.s[i]
				for i in 4:
					for k in 5: f._near[i * 5 + k].mesh = g.m[4 * [4, 4, 4, 5, 4 if q == 2 else 3][k] + i]
				await process_frame; await process_frame
				var t := cpu(); for r in 3: await process_frame; await RenderingServer.frame_post_draw
				best[q] = minf(best[q], (cpu() - t) / 3.0)
				if tour == 2: root.get_texture().get_image().save_jpg("%s_%d_%d.jpg" % [a[0], int(p[0]), q], 0.95)
		print("AB perf ", v, " avant %.0f ms, après %.0f ms, %+.1f %%, sans les modèles de près %.0f ms, arbres proches %d" % [best[0], best[1], 100.0 * (best[1] / best[0] - 1.0), best[2], range(4).reduce(func(s, i): return s + f._near[i * 5 + 4].visible_instance_count, 0)]); m.set_process(true); m.set_physics_process(true)
	quit()

## temps de calcul du programme sur tous les cœurs (ms) : les autres programmes de la machine ne le faussent pas
func cpu() -> float:
	var w := FileAccess.open("/proc/self/stat", FileAccess.READ).get_line().get_slice(") ", 1).split(" "); return (float(w[11]) + float(w[12])) * 10.0
