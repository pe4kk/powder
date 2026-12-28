extends SceneTree
# arbres_image.gd [--qualite=0] [--n=5] [--graine=3] [--v=45] [--image=/tmp/x] (avec un écran ; --rendering-method mobile pour Très légère) : chaque arbre que rien ne cache se voit-il vraiment à l'image ?
# On arrive à chaque endroit à pleine vitesse, on photographie ; à la fin, la forêt est cachée et l'on reprend les mêmes photos : là où un arbre devrait être, les deux doivent différer.
# Ne jamais cacher puis remontrer la forêt entre deux photos : Godot perd alors le fil des niveaux de détail, et des carrés entiers manquent.
func _initialize() -> void:
	Relais.coupe = true; MemoireNeige.coupe = true
	var m = load("res://main.tscn").instantiate(); root.add_child(m); await process_frame; await process_frame; m.menu.close(); m.set_process(false); m.set_physics_process(false); m.flakes.visible = false
	var f: Forest = m.forest; var ma: Masquage = m.masquage; var hf: HeightField = f._hf; var cam: Camera3D = m.camera; var r := RandomNumberGenerator.new(); r.seed = int(m.args.get("graine", "3")); var out := String(m.args.get("image", ""))
	var par := {}; var mal := 0; var tot := 0; var t0 := Time.get_ticks_msec(); var V := float(m.args.get("v", "45")); var dt := 0.05; var vues := []; var photo := []
	for essai in int(m.args.get("n", "5")):
		var l: Dictionary = {}; var a := 0
		for z in 600:
			l = m.chrono.lines[r.randi() % m.chrono.lines.size()]
			if l.p.size() < 60: continue
			a = r.randi_range(30, l.p.size() - 10); if _autour(f, l.p[a] + (l.p[a + 3] - l.p[a]).normalized() * 70.0, 50.0).size() > 60: break
		var pas := int(170.0 / (V * dt))
		for i in range(pas, -1, -1):
			var u := a - i * V * dt / 6.0; var k := int(u); var q: Vector2 = l.p[k].lerp(l.p[k + 1], u - k); var d: Vector2 = (l.p[k + 4] - l.p[k]).normalized(); var e := Vector3(q.x, hf.height(q.x, q.y) + 4.0 + 5.0 * (essai % 2), q.y)
			_oeil(m, f, e, d, hf); m.terrain.update(e); ma.suit(dt, Vector3(d.x, 0, d.y) * V); f.see_through(e, e + Vector3(d.x, -0.4, d.y) * 5.0); await RenderingServer.frame_post_draw
			if i == 0: vues.append([e, d]); photo.append(root.get_texture().get_image())
	f.visible = false
	for essai in vues.size():
		var e: Vector3 = vues[essai][0]; _oeil(m, f, e, vues[essai][1], hf); m.terrain.update(e); ma.maintenant()
		for z in 3: await RenderingServer.frame_post_draw
		var im := [photo[essai], root.get_texture().get_image()]; if out != "": im[0].save_png("%s_%d.png" % [out, essai]); im[1].save_png("%s_%d_sans.png" % [out, essai])      # la même vue sans forêt
		var ec := Vector2(im[0].get_size()); var vr := Vector2(root.get_visible_rect().size)
		for c in _autour(f, Vector2(e.x, e.z), 320.0):
			var dd := Vector2(f.xs[c] - e.x, f.zs[c] - e.z).length(); if dd < 9.0: continue
			var h := Vector3(f.xs[c], hf.height(f.xs[c], f.zs[c]) + f.hs[c] * 0.45, f.zs[c]); if not cam.is_position_in_frustum(h) or not _libre(hf, e, h): continue
			var p := cam.unproject_position(h) / vr * ec; if p.x < 3 or p.y < 3 or p.x > ec.x - 4 or p.y > ec.y - 4: continue
			var ecart := 0.0
			for dy in range(-2, 3): for dx in range(-2, 3): var x: Color = im[0].get_pixel(int(p.x) + dx, int(p.y) + dy); var y: Color = im[1].get_pixel(int(p.x) + dx, int(p.y) + dy); ecart = maxf(ecart, absf(x.r - y.r) + absf(x.g - y.g) + absf(x.b - y.b))
			var k := int(dd / 40.0) * 40; var b: Array = par.get_or_add(k, [0, 0]); b[0] += 1; tot += 1
			if ecart < 0.06: b[1] += 1; mal += 1; if dd < 250.0 and mal < 12: print("IMAGE absent : vue %d à %d m, pixel %s, arbre %d haut %.1f" % [essai, dd, Vector2i(p), c, f.hs[c]])
	var ks := par.keys(); ks.sort(); print("IMAGE par distance (arbres, absents) : ", ks.map(func(k): return "%d m : %d, %d" % [k, par[k][0], par[k][1]]))
	print("IMAGE bilan : %d absents sur %d en %d s, R %s" % [mal, tot, (Time.get_ticks_msec() - t0) / 1000, [f.R1, f.R2, f.SHOW0]]); quit()
func _oeil(m, _f: Forest, e: Vector3, d: Vector2, hf: HeightField) -> void:
	m.camera.global_position = e; m.camera.fov = 70.0; m.camera.look_at(Vector3(e.x + d.x * 40.0, hf.height(e.x + d.x * 40.0, e.z + d.y * 40.0) + 3.0, e.z + d.y * 40.0))
func _autour(f: Forest, c: Vector2, ray: float) -> Array:
	var o := []; var g := Forest.GCELL
	for i in range(floori((c.x - ray) / g), floori((c.x + ray) / g) + 1):
		for j in range(floori((c.y - ray) / g), floori((c.y + ray) / g) + 1): o.append_array(f._grid.get(Vector2i(i, j), PackedInt32Array()))
	return o
func _libre(hf: HeightField, e: Vector3, c: Vector3) -> bool:
	var l := e.distance_to(c); var s := 3.0
	while s < l - 3.0:
		var u := e.lerp(c, s / l); if hf.height(u.x, u.z) > u.y - 0.3: return false
		s += 1.5
	return true

