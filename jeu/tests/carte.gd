extends SceneTree
# carte.gd : temps de calcul du plan ouvert (ms par image, moyenne et pire) : immobile, glisser, survol, molette, à quatre zooms
var m; var v: MapView
func _motion(p: Vector2) -> void: var e := InputEventMouseMotion.new(); e.position = p; e.button_mask = 1 if v._drag else 0; v._gui_input(e)
func _button(p: Vector2, b: int, down: bool) -> void: var e := InputEventMouseButton.new(); e.position = p; e.button_index = b; e.pressed = down; v._gui_input(e)
func _frames(n: int, f: Callable) -> String:
	var l := []
	for i in n: var t := Time.get_ticks_usec(); f.call(i); await process_frame; l.append((Time.get_ticks_usec() - t) / 1000.0)
	l.sort(); return "%5.1f (pire %5.1f)" % [l.reduce(func(a, b): return a + b, 0.0) / n, l[-1]]
func _initialize() -> void:
	m = load("res://main.tscn").instantiate(); root.add_child(m); await process_frame; m.menu.close(); v = m.map_view; v.plan.wait()
	for i in 10: await process_frame
	m._toggle_map(true); await process_frame; var c := v.size / 2.0
	for z in [14.0, 6.0, 3.2, 1.2]:
		v.center = v.mid; v.mpp = z; v._frame(); v.refresh()
		for i in 20: await process_frame
		var still := await _frames(40, func(_i): pass)
		_button(c, 1, true); var drag := await _frames(60, func(i): _motion(c + Vector2(260.0 * sin(i * 0.11), 170.0 * sin(i * 0.07)))); v._moved = true; _button(c, 1, false)
		var over := await _frames(40, func(i): _motion(c + Vector2(260.0 * sin(i * 0.11), 170.0 * sin(i * 0.07))))
		var wheel := await _frames(16, func(i): _button(c, 4 if i % 4 < 2 else 5, true))
		print("CARTE %4.1f m/px : immobile %s | glisser %s | survol %s | molette %s" % [z, still, drag, over, wheel])
	quit()
