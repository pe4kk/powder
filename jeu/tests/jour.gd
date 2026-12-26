extends SceneTree
# jour.gd : l'heure qui avance en remontant. Aux heures pleines, la lumière est exactement celle de l'ambiance choisie ; entre deux, aucun saut ; un nouveau matin ne vient qu'à un départ ; réglage « Fixe » et « Mer de nuages » : rien ne bouge.
var m; var bad := 0
func dit(ok: bool, t: String) -> void: bad += int(not ok); print("JOUR %s%s" % [t, "" if ok else "   DÉFAUT"])
func etat() -> Array:
	var e: Environment = m.env; var s: DirectionalLight3D = m.sun; var o := [s.basis.z, s.light_color, s.light_energy, e.tonemap_exposure, e.ambient_light_color, e.ambient_light_energy, e.adjustment_saturation, e.fog_light_color, e.fog_density * 1000.0]
	for k in ["zenith", "middle", "streak", "sol", "nues", "clair", "sombre"]: o.append(m.sky_mat.get_shader_parameter(k))
	o.append(m.terrain.material.get_shader_parameter("snow_sun")); return o
func ecart(a: Array, b: Array) -> float:
	var d := 0.0
	for i in a.size():
		if a[i] is float: d = maxf(d, absf(a[i] - b[i]))
		elif a[i] is Color: d = maxf(d, maxf(absf(a[i].r - b[i].r), maxf(absf(a[i].g - b[i].g), absf(a[i].b - b[i].b))))
		elif a[i] is Vector3: d = maxf(d, (a[i] - b[i]).length())
	return d
func regle(mood: int, jour: int) -> void: m.menu.opts.mood = mood; m.menu.opts.jour = jour; m._apply_options(); m._beau(m._q.neige > 2)
func _initialize() -> void:
	m = load("res://main.tscn").instantiate(); root.add_child(m); await process_frame; m.menu.close(); m.set_process(false); var fixe := []
	for i in 4: regle(i, 0); m._avance_heure(5000.0, true); fixe.append(etat())
	dit(m._heure < 0.0, "fixe : l'heure ne bouge pas"); regle(3, 1); m._avance_heure(5000.0); dit(ecart(etat(), fixe[3]) < 0.0001 and m._heure < 0.0, "mer de nuages : fixe")
	for i in 3: regle(3, 1); regle(i, 1); var e := ecart(etat(), fixe[i]); dit(e < 0.001, "%s : même lumière au départ (écart %.4f)" % [Mood.NAMES[i], e])
	regle(3, 1); regle(0, 1); var av := etat(); var saut := 0.0; var pas := 0
	for k in 1200: m._avance_heure(2.0); var b := etat(); var e := ecart(av, b); if e > 0.0: pas += 1; saut = maxf(saut, e); av = b
	dit(m._heure > 1.99 and ecart(etat(), fixe[2]) < 0.01, "2400 m de montée : crépuscule (%.2f, écart %.4f)" % [m._heure, ecart(etat(), fixe[2])]); dit(saut < 0.03, "plus grand pas de lumière %.4f, %d pas" % [saut, pas])
	m._avance_heure(1000.0); dit(m._heure > 2.6 and ecart(etat(), fixe[2]) < 0.01, "assis, le soir dure"); m.menu.opts.volume = 0.5; m._apply_options(); dit(m._heure > 2.6, "changer un autre réglage garde l'heure")
	var i := 0; while m.lifts[i].has("line"): i += 1
	m._spawn_at_lift(i); m._beau(m._q.neige > 2); dit(m._heure == 0.0 and ecart(etat(), fixe[0]) < 0.001, "un départ : nouveau matin (%.2f)" % m._heure)
	m._spawn_at_lift(i); dit(m._heure > 0.0, "touche E : l'heure avance (%s : %.2f)" % [m.lifts[i].name, m._heure])
	var t := Time.get_ticks_usec(); for k in 50: m._avance_heure(6.0)
	dit(true, "un pas coûte %.2f ms" % ((Time.get_ticks_usec() - t) / 50000.0)); print("JOUR bilan : %d défauts" % bad); quit()
