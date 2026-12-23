extends SceneTree
# betes_img.gd --sortie=préfixe [--sorte=Bouquetin] [--num=0] [--recul=5] [--pas=6] [--fuite=1.2] : animaux de profil ; l'arrêt, puis plusieurs instants de la course (tests/env.sh : ecran)
func _initialize() -> void:
	var m = load("res://main.tscn").instantiate(); root.add_child(m); await process_frame; m.set_process(false); m.set_physics_process(false); m.menu.close(); var B: Betes = m.monde.betes; var hf: HeightField = m.core; var a: Dictionary = m.args
	for c in m.get_children(): if c is CanvasLayer: c.visible = false
	var l := B.troupes.filter(func(t): return t.l[0].k == a.get("sorte", "Bouquetin")); var t: Dictionary = l[int(a.get("num", "0")) % l.size()]; var b: Dictionary = t.l[int(a.get("qui", "0")) % t.l.size()]; var k := 0; var rec := float(a.get("recul", "5")); var pre: String = a.get("sortie", "/tmp/bete")
	print("troupe de ", t.l.size(), " ", b.k, " en ", b.p, " taille ", b.s); m.body.visible = false; m.crowd.visible = false
	var temps := [0.0]; for i in int(a.get("pas", "5")): temps.append(float(a.get("fuite", "1.2")) + i * 0.055)
	var now := 0.0; var from: Vector3 = b.p - Vector3(sin(b.yaw), 0, cos(b.yaw)) * 15.0; m.skier.place(from.x, from.z, b.yaw)
	for q in temps:
		while now < q: B.step(1.0 / 120.0, m.skier.pos); now += 1.0 / 120.0; m.skier.pos = b.p - Vector3(sin(b.yaw), 0, cos(b.yaw)) * 12.0
		if q == 0.0: B.step(0.4, b.p + Vector3(sin(b.yaw + 0.9), 0, cos(b.yaw + 0.9)) * 45.0)
		var side := Vector3(cos(b.yaw), 0, -sin(b.yaw)); if a.has("face"): side = side.rotated(Vector3.UP, float(a.face))
		var c: Vector3 = b.p + side * rec * b.s; c.y = maxf(hf.height(c.x, c.z) + 0.5, b.p.y + 0.9 * b.s); m.camera.fov = 32.0; m.camera.position = c; m.camera.look_at(b.p + Vector3(0, 0.62 * b.s * (0.45 if b.k in ["Renard", "Lievre"] else 1.0), 0))
		m.terrain.update(c); m.forest.see_through(c, b.p); m.station.update(0.0, c)
		for i in 3: await process_frame
		root.get_texture().get_image().get_region(Rect2i(240, 60, 800, 600)).save_png("%s_%d.png" % [pre, k]); k += 1
	quit()
