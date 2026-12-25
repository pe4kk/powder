extends SceneTree
# regard.gd : la souris tourne la caméra sans clic, un frôlement ne compte pas, elle revient seule derrière le skieur ; les quatre réglages ; à l'arrêt, le regard reste ; mur derrière : on voit toujours le skieur
var bad := 0; var m
func ok(b: bool, t: String) -> void: print("REGARD %s %s" % ["ok " if b else "NON", t]); bad += int(not b)
func passe(sec: float) -> void: for i in roundi(sec * 60.0): m._souris(1.0 / 60.0)
func bouge(n: int, v: Vector2) -> void: for i in n: var e := InputEventMouseMotion.new(); e.relative = v; m._unhandled_input(e); m._souris(1.0 / 60.0)
func _initialize() -> void:
	m = load("res://main.tscn").instantiate(); root.add_child(m); await process_frame; m.menu.close(); m.set_process(false); m.map_view.visible = false; m._restart(true); m.menu.opts.souris = 0
	var s: Skier = m.skier; s.vel = Vector3(0, 0, 12); m._regard_t = 9.0; m._prise_t = 0.0
	bouge(6, Vector2(1, 0)); ok(m.look_off == Vector2.ZERO, "frôlement ignoré"); passe(1.0)
	bouge(20, Vector2(20, 0)); var x: float = m.look_off.x; ok(x < -0.6, "sans clic : tourne de %.0f°" % rad_to_deg(x)); passe(1.0); ok(absf(m.look_off.x - x) < 0.02, "une seconde après, il regarde encore"); passe(2.5); ok(absf(m.look_off.x) < 0.05, "puis revient seule derrière (%.1f°)" % rad_to_deg(m.look_off.x))
	s.vel = Vector3.ZERO; bouge(20, Vector2(20, 0)); passe(8.0); ok(m.look_off.x < -0.6, "à l'arrêt, le regard reste"); s.vel = Vector3(0, 0, 12); passe(2.5); ok(absf(m.look_off.x) < 0.1, "il repart : elle se remet derrière")
	m.menu.opts.souris = 1; m.look_off = Vector2.ZERO; passe(1.0); bouge(20, Vector2(20, 0)); ok(m.look_off.x > x * 0.6 and m.look_off.x < -0.2, "doucement : %.0f°" % rad_to_deg(m.look_off.x)); passe(3.5)
	for k in [2, 3]: m.menu.opts.souris = k; m.look_off = Vector2.ZERO; bouge(20, Vector2(20, 0)); ok(m.look_off == Vector2.ZERO, "réglage %d : la souris seule ne fait rien" % k)
	m.menu.opts.souris = 0; m.menu.open("pause"); bouge(20, Vector2(20, 0)); ok(m.look_off == Vector2.ZERO, "menu ouvert : rien ne bouge"); m.menu.close()
	print("REGARD bilan : %d défauts" % bad); quit()
