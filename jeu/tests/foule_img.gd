extends SceneTree
# images des gens de la station. VUES = fichier, une vue par ligne : nom x z cap recul hauteur attente(s) images(nombre) pas(s) ; écrit OUTF_nom_000.png…
#   la caméra regarde (x, z) depuis « recul » mètres en arrière du cap ; le joueur reste derrière elle (ou en « jx jz » s'ils sont donnés) ; --fondu=0.5 : tous à moitié effacés
class Oeil extends Node:
	var m; var t := Transform3D(); var on := false; var la := Vector3.ZERO
	func _process(_d: float) -> void:
		if on: m.camera.global_transform = t; m.camera.fov = 50.0; m.skier.vel = Vector3.ZERO; m.skier.pos = la      # le joueur ne glisse pas dans l'image
func _initialize() -> void:
	var m = load("res://main.tscn").instantiate(); root.add_child(m); await process_frame; m.menu.close(); m._first_run = false; m._hint_t = 0.0
	if m.args.has("qualite"): m.menu.opts.quality = int(m.args.qualite); m._apply_options()
	var o := Oeil.new(); o.m = m; o.process_priority = 1000; root.add_child(o)
	for n in m.get_children(): if n is CanvasLayer: n.visible = false
	for l in FileAccess.get_file_as_string(OS.get_environment("VUES")).strip_edges().split("\n"):
		var a := l.split(" ", false); var p := Vector2(float(a[1]), float(a[2])); var y := deg_to_rad(float(a[3])); var f := Vector2(sin(y), cos(y)); var c := p - f * float(a[4]); var j := c - f * 5.0 if a.size() < 11 else Vector2(float(a[9]), float(a[10]))
		o.on = false; m._depart(Vector3(j.x, 0, j.y), y); o.la = m.skier.pos; var e := Vector3(c.x, m._ground(c.x, c.y) + float(a[5]), c.y); o.t = Transform3D(Basis(), e).looking_at(Vector3(p.x, m._ground(p.x, p.y) + 1.0, p.y)); o.on = true
		for i in 8: await process_frame
		for i in int(float(a[6]) / 0.05): m.station._t += 0.05; m.crowd.update(0.05, m.skier.pos)
		if m.args.has("fondu"): for u in m.crowd.passants.actifs: u.f = float(m.args.fondu); u.but = u.f; u.calme = false; m.crowd.passants._voile(u)      # tous à moitié effacés
		for i in 6: await process_frame
		for i in int(a[7]):
			for k in maxi(1, int(float(a[8]) * 30.0)): await process_frame
			await RenderingServer.frame_post_draw; root.get_texture().get_image().save_png("%s_%s_%03d.png" % [OS.get_environment("OUTF"), a[0], i])
		print("VUE ", a[0], " : ", m.crowd.passants.actifs.size(), " personnes")
	quit()
