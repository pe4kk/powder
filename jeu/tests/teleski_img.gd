extends SceneTree
# teleski_img.gd -- sortie numéros (0,3…) : images des deux bouts des téléskis (à lancer avec un écran)
func _initialize() -> void:
	var a := OS.get_cmdline_user_args(); var m = load("res://main.tscn").instantiate(); root.add_child(m); await process_frame
	m.set_process(false); m.menu.close(); for c in m.get_children(): if c is CanvasLayer: c.visible = false
	var L: Array = m.station.lines.filter(func(l): return l.speed == 3.0)
	for i in a[1].split(","):
		var l: Dictionary = L[int(i)]
		for e in 2:
			var k: Vector3 = l.knots[0] if e == 0 else l.knots[-1]; var o: Vector3 = l.knots[1] if e == 0 else l.knots[-2]; var d := (o - k); d.y = 0; d = d.normalized(); var w := Vector3(d.z, 0, -d.x)
			m.skier.place(k.x + d.x * 3.0, k.z + d.z * 3.0, atan2(d.x, d.z)); m._snap_view(); m.camera.fov = 55.0; m.camera.position = k + w * 9.0 + d * 6.0 + Vector3(0, 0.6, 0); m.camera.position.y = maxf(m.camera.position.y, m.core.height(m.camera.position.x, m.camera.position.z) + 1.7); m.camera.look_at(k + Vector3(0, -1.0, 0))
			for q in 10: m.station.update(0.02, m.camera.position); m.terrain.update(m.camera.position); await process_frame
			await RenderingServer.frame_post_draw; root.get_texture().get_image().save_png("%s_%s_%d.png" % [a[0], i, e]); print("IMAGE ", i, " ", e)
	quit()
