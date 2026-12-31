extends SceneTree
# jour.gd : l'heure qui avance en remontant. Aux heures pleines, la lumière est exactement celle de l'ambiance choisie ; entre deux, aucun saut ; un nouveau matin ne vient qu'à un départ ; réglage « Fixe », nuit et « Mer de nuages » : rien ne bouge. Les images d'ombres changent de contenu en route : sans saut non plus.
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
## les deux images disent-elles la même ombre à l'heure commune ? (couleur c)
func pareil(a: Array, b: Array, c: int) -> float:
	var d := 0.0
	for k in 3:
		for n in 4000: var x := randi() % (a[k] as Image).get_width(); var y := randi() % (a[k] as Image).get_height(); d = maxf(d, absf(a[k].get_pixel(x, y)[c] - b[k].get_pixel(x, y)[c]))
	return d
func _initialize() -> void:
	m = load("res://main.tscn").instantiate(); root.add_child(m); await process_frame; m.menu.close(); m.set_process(false); var fixe := []; var nom: Array = Mood.NAMES
	for i in nom.size(): regle(i, 0); m._avance_heure(5000.0, true); fixe.append(etat()); dit(Mood.jeu == Mood.JEU[i], "%s, %s : ombres du jeu %d" % [nom[i], Mood.en_clair(m.heure()), Mood.jeu])
	dit(m._heure < 0.0, "fixe : l'heure ne bouge pas")
	for i in [3, 6, 7]: regle(i, 1); m._avance_heure(5000.0); dit(ecart(etat(), fixe[i]) < 0.0001 and m._heure < 0.0, nom[i] + " : fixe")
	for i in Mood.SUITE: regle(3, 1); regle(i, 1); var e := ecart(etat(), fixe[i]); dit(e < 0.001 and m.heure() == Mood.HEURES[i], "%s : même lumière au départ (écart %.4f)" % [nom[i], e])
	var o: Array = Mood._origine; var mat := Mood._lit(0); var jr := Mood._lit(1); dit(pareil(mat, jr, 1) == 0.0, "midi : mêmes ombres des deux côtés"); dit(pareil(jr, o, 0) == 0.0, "grand bleu : mêmes ombres des deux côtés")
	regle(3, 1); regle(4, 1); var av := etat(); var saut := 0.0; var pas := 0; var vus := {}; var faux := 0
	for k in 4300:
		m._avance_heure(2.0); var b := etat(); var e := ecart(av, b); if e > 0.0: pas += 1; saut = maxf(saut, e)
		av = b; vus[Mood.jeu] = true; if k % 50 == 0: OS.delay_msec(3)
		if Mood._tache < 0 and Mood.jeu != int(Mood.M[Mood.MELE].jeu): faux += 1
		for i in Mood.SUITE: if absf(m._heure - Mood.HEURES[i]) < 0.0011 and ecart(b, fixe[i]) > 0.03: dit(false, "%s : lumière différente en passant (%.3f)" % [nom[i], ecart(b, fixe[i])])
	dit(vus.size() == 3 and faux < 3, "les trois jeux d'ombres se relaient (%d retards)" % faux); dit(ecart(etat(), fixe[2]) < 0.01, "8600 m de montée : crépuscule (%s, écart %.4f)" % [Mood.en_clair(m._heure), ecart(etat(), fixe[2])]); dit(saut < 0.03, "plus grand pas de lumière %.4f, %d pas" % [saut, pas])
	m._avance_heure(1000.0); dit(m._heure > m.SOIR and ecart(etat(), fixe[2]) < 0.01, "assis, le soir dure (%s)" % Mood.en_clair(m.heure())); m.menu.opts.volume = 0.5; m._apply_options(); dit(m._heure > m.SOIR, "changer un autre réglage garde l'heure")
	var i := 0; while m.lifts[i].has("line"): i += 1
	m._spawn_at_lift(i); m._beau(m._q.neige > 2); dit(m._heure == 9.5 and ecart(etat(), fixe[4]) < 0.001 and Mood.jeu == 0, "un départ : nouveau matin (%s)" % Mood.en_clair(m._heure))
	m._spawn_at_lift(i); dit(m._heure > 9.5, "touche E : l'heure avance (%s : %s)" % [m.lifts[i].name, Mood.en_clair(m._heure)])
	var t := Time.get_ticks_usec(); for k in 50: m._avance_heure(6.0)
	dit(true, "un pas coûte %.2f ms" % ((Time.get_ticks_usec() - t) / 50000.0)); t = Time.get_ticks_usec(); Mood.ombres(1); dit(true, "changer d'ombres d'un coup : %.0f ms" % ((Time.get_ticks_usec() - t) / 1000.0))
	t = Time.get_ticks_usec(); Mood.ombres(0, false); var t1 := Time.get_ticks_usec() - t; while not WorkerThreadPool.is_task_completed(Mood._tache): OS.delay_msec(2)
	t = Time.get_ticks_usec(); Mood.ombres(0, false); dit(Mood.jeu == 0, "en route : %.1f ms puis %.1f ms" % [t1 / 1000.0, (Time.get_ticks_usec() - t) / 1000.0]); print("JOUR bilan : %d défauts" % bad); quit()
