extends SceneTree
# empreintes.gd : les traces se voient-elles ? 1) sur piste, juste après la poudreuse ; 2) chute en poudreuse : creux profond, long, gardé quand on s'éloigne et retrouvé quand on revient ; 3) chute sur piste : une simple marque.
# Sans écran (tests/banc.sh empreintes), contrôle ce qui est noté. Avec un écran (. tests/env.sh; ecran -s res://tests/empreintes.gd), relit aussi l'image des creux et la neige affichée.
var m; var s: Skier; var c: HeightField; var bad := 0; var vu := DisplayServer.get_name() != "headless"
func _ok(b: bool, t: String) -> void: print("EMPREINTES %s %s" % ["ok " if b else "NON", t]); if not b: bad += 1
func _part(x: float, z: float, v: float) -> void: var n: Vector3 = c.normal(x, z); m._depart(Vector3(x, 0, z), atan2(n.x, n.z)); s.vel = Vector3(n.x, 0, n.z).normalized() * v; m._snap_view()
func _image(virage := 0.0) -> void:
	for q in 4:
		var n: Vector3 = c.normal(s.pos.x, s.pos.z); var err := wrapf(s.yaw - atan2(n.x, n.z), -PI, PI); s.step(1.0 / 120.0, {"steer": clampf((err - virage) * 1.6, -0.8, 0.8), "tuck": 0.0, "push": 0.0, "brake": 0.0, "jump": false})
	s.events.clear(); m._sync_view(1.0); m._update_body(1.0 / 30.0); m._update_camera(1.0 / 30.0, false); m._update_snow_fx(); m.terrain.update(m.camera.position); await process_frame
	if vu: await RenderingServer.frame_post_draw
## creux dans l'image, en mètres, au plus profond autour de p (d mètres)
func _creux(p: Vector2, d: float) -> float:
	var im: Image = m.vive.vp.get_texture().get_image(); var u := NeigeVive.PX / NeigeVive.FEN; var o := 0.0; var k := int(d * u)
	for j in range(-k, k + 1, 3): for i in range(-k, k + 1, 3): o = maxf(o, im.get_pixel(posmod(int(p.x * u) + i, NeigeVive.PX), posmod(int(p.y * u) + j, NeigeVive.PX)).r * 0.5)
	return o
func _initialize() -> void:
	m = load("res://main.tscn").instantiate(); root.add_child(m); await process_frame; m.menu.close(); m.set_process(false); m.set_physics_process(false); m._first_run = false; s = m.skier; c = m.core; m.rocks.finish(); var t: Tracks = m.tracks
	if vu: root.scaling_3d_scale = 0.25
	for l in m.get_children(): if l is CanvasLayer: l.visible = false
	# 1) piste, le carré de neige vive encore ouvert (comme après un passage en poudreuse) : nos traces doivent rester
	_part(843, -112, 13.0); m.vive._repos = 0.0; var n0 := t._batches.size() * Tracks.BATCH + t._n; var pts := []
	for i in 75:
		m.vive._repos = minf(m.vive._repos, 1.0); await _image(0.5 * signf(sin(i / 30.0 * TAU / 2.6)))
		if s.grounded: pts.append((m.body.skis[0].global_transform * Vector3(0, 0, -0.3) as Vector3))
	var lon := 0.0
	for g in t._seg.values(): lon = maxf(lon, g.l[2])
	_ok(m.vive.actif and t._batches.size() * Tracks.BATCH + t._n - n0 > 24, "piste : %d segments de trace, carré de neige vive ouvert" % (t._batches.size() * Tracks.BATCH + t._n - n0)); _ok(lon < 1.05 and lon >= 1.0, "piste : traces notées « sur piste » (%.2f), donc jamais effacées par le carré" % lon)
	if vu:      # contraste entre la trace et la neige à 25 cm, à quelques mètres derrière : la caméra se place au-dessus
		root.scaling_3d_scale = 1.0; m.body.visible = false; m.spray.visible = false; var cam: Camera3D = m.camera; var somme := 0.0; var nb := 0
		for r in [9, 14]:
			var p: Vector3 = pts[-r]; p.y = c.height(p.x, p.z); cam.fov = 40.0; cam.look_at_from_position(p + Vector3(0, 3.0, 0.01), p); await process_frame; await RenderingServer.frame_post_draw; var im := root.get_texture().get_image()
			var dir: Vector3 = (pts[-r + 2] - pts[-r - 2]).normalized(); var x := dir.cross(Vector3.UP).normalized()
			var lu := func(w: float) -> float:
				var a := 0.0
				for k in range(-6, 7): var q := p + dir * k * 0.05 + x * w; q.y = c.height(q.x, q.z) + 0.03; var e := cam.unproject_position(q) * Vector2(im.get_size()) / root.get_visible_rect().size; a += im.get_pixel(clampi(int(e.x), 0, im.get_width() - 1), clampi(int(e.y), 0, im.get_height() - 1)).get_luminance() / 13.0
				return a
			var sombre := 9.0; var haut := 0.0
			for w in range(-8, 9): var a: float = lu.call(w * 0.01); sombre = minf(sombre, a); haut = maxf(haut, a)
			var nu: float = 0.5 * (lu.call(0.45) + lu.call(-0.5)); somme += maxf(nu - sombre, haut - nu) / nu; nb += 1
		_ok(somme / nb > 0.025, "piste : la trace se détache de %.1f %% de la neige à côté, dans le carré" % (somme / nb * 100.0)); m.body.visible = true; m.spray.visible = true; root.scaling_3d_scale = 0.25
	# 2) chute à 60 km/h en pleine poudreuse
	_part(330, 760, 17.0)
	for i in 20: await _image()
	var dep := Vector2(s.pos.x, s.pos.z); s._crash("essai"); var fin := 0.0; var bas := 0.0; var chem := []; var total := 0.0
	for i in 240:
		await _image()
		if s.doll == null: break
		if not s.rising: total = m.vive.creuse_t; chem.append(Vector2(s.pos.x, s.pos.z)); bas = maxf(bas, s.pos.distance_to(m.body.global_position) if s.doll.t > 0.5 else 0.0)
	var lieu: Vector2 = chem[-1]; var long := dep.distance_to(lieu); var boite := Rect2(lieu, Vector2.ZERO)
	for e in m.vive._notes: boite = boite.merge(e[1]) if (e[1] as Rect2).size.x > 0.0 else boite
	_ok(total > 4.0, "chute en poudreuse : %.0f m de tassement cumulé sur %.0f m de glissade" % [total, long]); _ok(boite.size.length() > long * 0.5, "chute : creux notés sur %.0f m" % boite.size.length())
	var ch := 0
	for p in m.wake._parts: if p.visible: ch += 1
	_ok(ch > 0, "chute : le sillon du corps se voit aussi de loin (%d morceaux)" % ch)
	if vu:
		fin = _creux(lieu, 0.7); _ok(fin > 0.12, "chute : creux de %.0f cm sous le corps" % (fin * 100.0)); var mi := lieu
		for q: Vector2 in chem: if q.distance_to(lieu) < 6.0: mi = q; break
		fin = _creux(mi, 0.6); _ok(fin > 0.10, "chute : sillon de %.0f cm, %.0f m plus haut" % [fin * 100.0, mi.distance_to(lieu)])
	# on s'en va à 60 m, on revient : tout y est encore
	s.place(lieu.x + 60.0, lieu.y, 0.0); m._snap_view(); m.vive.coupe()
	for i in 10: await _image()
	if vu: fin = _creux(lieu, 0.7)
	s.place(lieu.x + 5.0, lieu.y, 0.0); m._snap_view(); m.vive.coupe()
	for i in 10: await _image()
	_ok(m.vive.actif and m.vive._pres, "revenu à côté : la neige vive se rouvre")
	if vu: var de := _creux(lieu, 0.7); _ok(de > 0.12, "revenu à côté : le creux y est encore, %.0f cm (loin de là : %.0f)" % [de * 100.0, fin * 100.0])
	# 3) chute sur piste damée
	_part(843, -112, 13.0)
	for i in 20: await _image()
	var d3 := Vector2(s.pos.x, s.pos.z); s._crash("essai")
	for i in 60: await _image()
	# par mètre glissé : sur la neige dure on glisse plus loin, la marque est plus longue mais jamais plus profonde
	var dur: float = m.vive.creuse_t / maxf(1.0, d3.distance_to(Vector2(s.pos.x, s.pos.z))); var mou := total / maxf(1.0, long); _ok(dur > 0.0 and dur < mou * 0.25, "chute sur piste : une simple marque, %.2f par mètre contre %.2f en poudreuse" % [dur, mou])
	if vu: fin = _creux(Vector2(s.pos.x, s.pos.z), 0.8); _ok(fin < 0.04, "chute sur piste : creux de %.1f cm au plus" % (fin * 100.0))
	print("EMPREINTES bilan : %d défauts" % bad); quit()
