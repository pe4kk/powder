extends SceneTree
# ombres_qui.gd : qui remplit les images d'ombre ? Triangles redessinés dans toutes les passes, par sorte d'objet, les plus lourds d'abord (avec un écran ; petite image, compte exact).
#   . tests/env.sh; ecran --rendering-method forward_plus --resolution 320x180 --fixed-fps 30 -s tests/ombres_qui.gd -- [--qualite=2] [--lieu=x,z,cap] [--sous=station]
func _initialize() -> void:
	Relais.coupe = true; var m = load("res://main.tscn").instantiate(); root.add_child(m); await process_frame
	m.args["qualite"] = m.args.get("qualite", "2"); m.args["perf"] = "1"; m._apply_options(); m.menu.close(); m._first_run = false; m.rocks.finish()
	var o := String(m.args.get("lieu", "-560,-560,-2.6")).split_floats(","); RenderingServer.render_loop_enabled = false
	m._depart(Vector3(o[0], 0, o[1]), o[2]); m.skier.vel = Vector3.ZERO; m._snap_view(); for i in 20: await process_frame
	m.set_process(false); RenderingServer.render_loop_enabled = true; var vp: RID = m.aisance.vue().get_viewport_rid()
	var compte := func() -> int: return RenderingServer.viewport_get_render_info(vp, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_SHADOW, RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME)
	for i in 3: await RenderingServer.frame_post_draw
	var tout: int = compte.call(); var gr := {}; var r: Node = m.get(m.args.sous) if m.args.has("sous") else m
	for g: GeometryInstance3D in r.find_children("*", "GeometryInstance3D", true, false):
		if g.cast_shadow == 0 or not g.is_visible_in_tree() or g is GPUParticles3D or g is Label3D: continue
		var fa: Node = g; while fa.get_parent() != m: fa = fa.get_parent()
		var me: Mesh = g.multimesh.mesh if g is MultiMeshInstance3D and g.multimesh != null else (g.mesh if g is MeshInstance3D else null); if me == null: continue
		var cl := String(fa.get_script().resource_path.get_file() if fa.get_script() else fa.name) + ("" if not m.args.has("sous") else " %s %s fin %.0f" % [me.resource_path.get_file() if me.resource_path else "fusion", g.material_override.shader.resource_path.get_file() if g.material_override is ShaderMaterial and g.material_override.shader else "", g.visibility_range_end]); gr.get_or_add(cl, []).append(g)
	var l := []
	for k in gr:
		var et: Array = gr[k].map(func(g): return g.layers); for g in gr[k]: g.layers = 0
		await RenderingServer.frame_post_draw; await RenderingServer.frame_post_draw; l.append([tout - compte.call(), k, gr[k].size()]); for i in gr[k].size(): gr[k][i].layers = et[i]
	l.sort_custom(func(a, b): return a[0] > b[0]); print("OMBRES %d k en tout" % (tout / 1000)); for e in l.slice(0, 16): print("  %5d k  %s  x%d" % [e[0] / 1000, e[1], e[2]])
	quit()
