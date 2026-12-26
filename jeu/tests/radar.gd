extends SceneTree
# radar.gd : radar du Kilomètre Lancé. Descentes d'un robot : vitesse affichée comparée à la vraie, passages qui ne comptent pas (chute, départ entre les lignes, trop lent, à côté), record gardé et relu, tableau solide.
const P := [Vector2(3061,3747), Vector2(2996,3685), Vector2(2946,3599), Vector2(2884,3444), Vector2(2816,3245), Vector2(2764,3072)]
var m; var bad := 0
func dit(ok: bool, t: String) -> void: bad += int(not ok); print("RADAR %s%s" % [t, "" if ok else "   DÉFAUT"])
## du point k jusqu'à z = fin ; rend [mesures, vitesse moyenne vraie entre les lignes]
func descend(k: int, v0: float, groupe: bool, elan := 1.0, cote := 0.0, chute := false) -> Array:
	var s: Skier = m.skier; var d: Vector2 = (P[k + 1] - P[k]).normalized(); var w := Vector2(-d.y, d.x) * cote; s.place(P[k].x + w.x, P[k].y + w.y, atan2(d.x, d.y)); s.vel = Vector3(d.x, -0.6, d.y).normalized() * v0; var out := []; var i := k + 1; var som := 0.0; var n := 0; m.radar._prev = Vector2.INF
	for q in 120 * 60:
		s.elan_k = elan; var h := Vector2(s.pos.x, s.pos.z)
		while i < P.size() - 1 and P[i].distance_to(h - w) < 25.0: i += 1
		var c: Vector2 = P[i] + w - h; var e := wrapf(atan2(c.x, c.y) - s.yaw, -PI, PI); var av := (h - Radar.HAUT).dot(Radar.SENS)
		s.step(1.0 / 120.0, {"steer": clampf(-e * 2.5, -1, 1), "tuck": 1.0 if groupe and absf(e) < 0.25 else 0.0, "brake": 0.0 if groupe or s.speed() < 11.0 else 1.0, "push": 1.0 if s.speed() < 4.0 else 0.0, "jump": false, "flip": 0.0})
		if chute and av > 40.0: s.crash("essai") if s.has_method("crash") else s._crash("essai"); chute = false
		if av >= 0.0 and av < Radar.LONG: som += s.vel.length(); n += 1
		var r: Dictionary = m.radar.step(1.0 / 120.0, s); if not r.is_empty(): out.append(r)
		if av > Radar.LONG + 60.0 or (s.crash_t > 0.0 and av > 0.0 and q % 240 == 239): break
	return [out, som / maxi(1, n) * 3.6]
func _initialize() -> void:
	if OS.get_environment("XDG_DATA_HOME") == "": print("XDG_DATA_HOME absent : refusé"); quit(); return
	DirAccess.remove_absolute(Radar.SAVE); m = load("res://main.tscn").instantiate(); root.add_child(m); await process_frame; m.menu.close(); m.set_process(false); var r: Radar = m.radar; r.save = true; r.record = 0.0
	var a := descend(0, 1.0, true); dit(a[0].size() == 1 and absf(a[0][0].v - a[1]) < 1.5 and a[0][0].v >= 140.0 and a[0][0].record, "groupé du haut : %s, vraie moyenne %.1f" % [a[0], a[1]]); var v1: float = r.record
	a = descend(2, 8.0, true); dit(a[0].size() == 1 and not a[0][0].record and r.record == v1, "départ plus bas : %s" % [a[0]])
	a = descend(0, 1.0, true, 1.25); dit(a[0].size() == 1 and a[0][0].v >= 165.0 and a[0][0].record, "avec 25 %% d'élan : %s" % [a[0]]); v1 = r.record
	r.essai = true; a = descend(0, 1.0, true, 1.3); dit(a[0].size() == 1 and not a[0][0].record and r.record == v1, "élan libre, record non gardé : %s" % [a[0]]); r.essai = false
	a = descend(2, 8.0, false); dit(a[0].is_empty(), "au pas de promenade : %s" % [a[0]])
	a = descend(2, 8.0, true, 1.0, 45.0); dit(a[0].is_empty(), "45 m à côté : %s" % [a[0]])
	a = descend(2, 8.0, true, 1.0, 0.0, true); dit(a[0].is_empty(), "chute entre les lignes : %s" % [a[0]])
	r._prev = Vector2.INF; m.skier.place(2838.0, 3310.0, PI + 0.3); m.skier.vel = Vector3(-0.3, -0.5, -0.9) * 30.0; var o := []
	for q in 400: m.skier.step(1.0 / 120.0, {"steer": 0.0, "tuck": 1.0, "brake": 0.0, "push": 0.0, "jump": false, "flip": 0.0}); var x := r.step(1.0 / 120.0, m.skier); if not x.is_empty(): o.append(x)
	dit(o.is_empty(), "parti entre les lignes : %s" % [o])
	var lu := Radar.new(m.core, m.station, m.font_bold); dit(absf(lu.record - v1) < 0.02, "relu : %.2f pour %.2f" % [lu.record, v1]); lu.free()
	# droit dans le tableau : il arrête
	var w := Vector2(-Radar.SENS.y, Radar.SENS.x); var t: Vector2 = Radar.HAUT + Radar.SENS * (Radar.LONG + Radar.TABLEAU[0]) + w * Radar.TABLEAU[1]; var h: Vector2 = t - Radar.SENS * 12.0; m.skier.place(h.x, h.y, atan2(Radar.SENS.x, Radar.SENS.y)); m.skier.vel = Vector3(Radar.SENS.x, -0.4, Radar.SENS.y) * 14.0; var tombe := false
	for q in 240: m.skier.step(1.0 / 120.0, {"steer": 0.0, "tuck": 0.0, "brake": 0.0, "push": 0.0, "jump": false, "flip": 0.0}); tombe = tombe or m.skier.crash_t > 0.0 or m.skier.wobble > 0.0
	dit(tombe, "droit dans le tableau : arrêté %s" % tombe)
	m._figure("", 0); m._radar({"v": 151.3, "avant": 140.0, "record": true}); dit(m.hud_fig.text == "151,3 km/h" and m.hud_sous.text == "Record", "affichage : %s / %s" % [m.hud_fig.text, m.hud_sous.text])
	print("RADAR bilan : %d défauts" % bad); quit()
