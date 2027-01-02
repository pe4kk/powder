extends SceneTree
# atelier.gd SORTIE (une ambiance avec un point, « 13.5 », est une heure) : le jeu reste ouvert en Ultra et refait des images sur demande, sans le relancer (un lancement coûte deux minutes). Commande : écrire dans SORTIE/ordre des lignes « nom:x,z,cap,ambiance,hauteur,montée » ; les shaders nommés par --relis=a,b sont relus à chaque ordre, et « scans » relit les rochers scannés. « fin » ferme. Se ferme seul après 15 minutes sans ordre.
#   RES=1280x800 SCRIPT=atelier tests/vues.sh /tmp/a -- --relis=scan
class Oeil extends Node:
	var m; var e := Vector3.ZERO; var vers := Vector3.BACK
	func _process(_d: float) -> void: var c: Camera3D = m.camera; m.body.visible = false; c.fov = 60.0; c.look_at_from_position(e, e + vers * 10.0); m.terrain.update(e); m.rocks.suit(e); RenderingServer.global_shader_parameter_set("g_eye", e)
func _peint() -> float:
	var o := 0.0
	for t in DirAccess.get_directories_at("/proc/self/task"):
		var n := FileAccess.open("/proc/self/task/%s/comm" % t, FileAccess.READ); if n == null or not n.get_line().begins_with("llvmpipe-"): continue
		var f := FileAccess.open("/proc/self/task/%s/schedstat" % t, FileAccess.READ); if f != null: o += float(f.get_line().get_slice(" ", 0)) / 1e6
	return o
func _initialize() -> void:
	var a := OS.get_cmdline_user_args(); var m = load("res://main.tscn").instantiate(); root.add_child(m); await process_frame
	m.menu.opts.quality = 3; m._apply_options(); m.menu.close(); m._first_run = false; m.rocks.finish(); m.body.visible = false
	for l in m.get_children(): if l is CanvasLayer and l != m.aisance.get("_toile"): l.visible = false
	var vp: Viewport = m.aisance.vue(); var e0 := vp.scaling_3d_scale; var vide := Time.get_ticks_msec(); var o: String = a[0]; var oe := Oeil.new(); oe.m = m; oe.process_priority = 1000; root.add_child(oe); print("AB pret")
	while Time.get_ticks_msec() - vide < 900000:
		if not FileAccess.file_exists(o + "/ordre"): OS.delay_msec(300); continue
		var t := FileAccess.get_file_as_string(o + "/ordre"); DirAccess.remove_absolute(o + "/ordre"); vide = Time.get_ticks_msec()
		for b in a: if b.begins_with("--relis="): for n in b.get_slice("=", 1).split(","): var sh: Shader = load("res://shaders/%s.gdshader" % n); sh.code = FileAccess.get_file_as_string("res://shaders/%s.gdshader" % n)
		for v in t.split("\n", false):
			if v == "fin": quit(); return
			if v == "cout":      # dernière vue, nouveaux et anciens rochers tour à tour (lancer avec --sans_scans) : temps de peinture au plus court
				var mini_ := [1e9, 1e9]; vp.scaling_3d_scale = e0; var tri := [0, 0]
				for tour in 3: for k in 2:
					if k == 0: m.rocks._habille(true)
					else: m.rocks.accorde.callv(m.rocks._regle)
					for i in 5: var t0 := _peint(); await RenderingServer.frame_post_draw; await process_frame; if i > 1: mini_[k] = minf(mini_[k], _peint() - t0)
					tri[k] = RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)
				print("AB cout scannés %d ms, anciens %d ms (%+d %%), triangles %d contre %d" % [mini_[0], mini_[1], (mini_[0] / mini_[1] - 1.0) * 100.0, tri[0], tri[1]]); vp.scaling_3d_scale = 0.25; m.rocks._habille(true); continue
			if v == "scans": m.rocks.relit_scans(); continue
			var q := v.get_slice(":", 1).split(","); var x := float(q[0]); var z := float(q[1]); var cap := float(q[2])
			if q[3].contains("."): m.args["heure"] = float(q[3]); m._heure_de = -1; m.menu.opts.mood = 0
			else: m.args.erase("heure"); m.menu.opts.mood = int(q[3])
			m._apply_options(); m.aisance.coupe(true)
			m._depart(Vector3(x, 0, z), cap); m.skier.vel = Vector3.ZERO; m._snap_view(); vp.scaling_3d_scale = 0.25; oe.e = Vector3(x, m._ground(x, z) + float(q[4]), z); oe.vers = Vector3(sin(cap), tan(deg_to_rad(float(q[5]))), cos(cap))
			for i in 26:
				if i == 8: m.aisance.coupe(false)
				if i == 25: vp.scaling_3d_scale = e0
				await process_frame
			await RenderingServer.frame_post_draw; root.get_texture().get_image().save_jpg("%s/%s.jpg" % [o, v.get_slice(":", 0)], 0.93); vp.scaling_3d_scale = 0.25; print("AB ", v.get_slice(":", 0), " ", (Time.get_ticks_msec() - vide) / 1000, " s, triangles ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME))
	quit()
