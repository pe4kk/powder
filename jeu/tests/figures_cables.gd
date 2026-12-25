extends SceneTree
# figures_cables.gd : une figure qui finit sur un câble, un rail ou un box est comptée dès qu'on y est, un peu mieux payée que sur la neige, et donne de l'élan ; y monter sans figure ne compte pas de figure
var m; var s: Skier
const DT := 1.0 / 120.0
func _essai(r: Dictionary, haut: float, quoi: String) -> Dictionary:
	var fil: bool = r.has("line"); var u: float = lerpf(r.a, r.b, 0.15) if fil else r.a - 6.0; var q := Parc.rail_at(r, maxf(u, r.a)); var f := Vector3(r.f.x, 0, r.f.y)
	if not fil: q += f * (u - r.a)
	s._lache(); s.place(q.x, q.z, r.yaw); s._take_off(); s.pos = q + Vector3.UP * haut; s.vel = f * 9.0 + Vector3.UP * (5.5 if quoi == "salto" else 4.0); s._popped = true; s.big = true; s._elan = 1.0; s._prise = 1.0; s.events.clear(); s.jump_info = {}; s.elans = []; var o := {"j": {}, "monté": false, "chute": ""}
	for i in 120 * 5:
		var e := {"steer": 0.0, "tuck": 0.0, "brake": 0.0, "push": 0.0, "jump": false, "flip": 0.0}
		if quoi == "salto" and i > 3 and s._flips == 0.0: e.flip = -1.0
		if quoi == "360" and absf(s.spin) < 5.0: e.steer = 1.0
		if quoi == "grab" and i > 10 and i < 60: e.jump = true
		s.step(DT, e)
		if s.events.has("jumped") and s.riding: o.j = s.jump_info
		if s.riding: o["monté"] = true; break
		if s.events.has("crash"): o.chute = s.crash_msg; break
		if s.grounded: break
		s.events.clear()
	return o
func _initialize() -> void:
	Relais.coupe = true; m = load("res://main.tscn").instantiate(); root.add_child(m); await process_frame; m.set_process(false); m.set_physics_process(false); m.menu.close(); m.monde.save = false; s = m.skier; var bad := 0
	var fils := []; for k in m.station.cables: for r in m.station.cables[k]: if not r.has("arc") and r.b - r.a > 40.0 and not fils.has(r): fils.append(r)
	var rails := []; for r in m.parc.rails: if not rails.has(r): rails.append(r)
	for c in [["câbles", fils.slice(0, 24)], ["rails et box", rails]]:
		for quoi in ["rien", "360", "salto", "grab"]:
			var on := 0; var comptes := 0; var noms := {}; var ch := {}; var el := 0.0
			for r in c[1]:
				var o := _essai(r, 1.6 if c[0] == "câbles" else 1.8, quoi)
				if o.chute != "": ch[o.chute] = ch.get(o.chute, 0) + 1
				if not o["monté"]: continue
				on += 1
				if not o.j.is_empty(): comptes += 1; noms[o.j.trick.name] = noms.get(o.j.trick.name, 0) + 1; el = maxf(el, o.j.elan)
			var juste := comptes == 0 if quoi == "rien" else on == 0 or comptes >= on - 1; bad += int(not juste)
			print("CABLES %s %-12s %-5s : monté %d / %d, compté %d, élan jusqu'à %.1f %%  %s %s" % ["ok    " if juste else "DÉFAUT", c[0], quoi, on, c[1].size(), comptes, el * 100.0, noms, ch])
	print("CABLES bilan : %d défauts" % bad); quit()
