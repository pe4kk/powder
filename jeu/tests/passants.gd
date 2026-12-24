extends SceneTree
# passants.gd : les gens de la station marchent sans glisser ni traverser quoi que ce soit, se poussent, tombent et se relèvent, la file avance et monte.
var mal := 0
func dit(ok: bool, t: String) -> void: print("PASSANTS ", "ok     " if ok else "DÉFAUT ", t); if not ok: mal += 1
func _initialize() -> void:
	var m = load("res://main.tscn").instantiate(); root.add_child(m); await process_frame; m.menu.close(); m.set_process(false); m.set_physics_process(false)
	var c: Crowd = m.crowd; var pa: Passants = c.passants; const DT := 1.0 / 30.0; var pire := 0.0; var trop := 0.0; var murs := 0; var pas := 0; var monte := {}; var arrives := {}; var pres := 0; var qui := ""; var glisses := 0
	for f in pa.gens.files:                                  # deux minutes devant chaque file, le joueur à 30 m
		var me := Vector3(f.o[0] - f.f[0] * 30.0, 0, f.o[1] - f.f[1] * 30.0); me.y = m.core.height(me.x, me.z); c.regard = [me + Vector3(0, 3, 0), Vector3(f.f[0], 0, f.f[1])]; c.update(0.0, me); var av := {}
		for i in 3600:
			c.update(DT, me); m.station._t += DT
			var la := {}
			for u in pa.actifs: la[u.id] = 1
			for k in av.keys(): if not la.has(k): av.erase(k)
			for u in pa.actifs:
				if u.etat == "siege": monte[u.id] = 1; continue
				if u.etat == "dechausse": arrives[u.id] = 1
				if u.pos.distance_squared_to(me) > 3600.0: av.erase(u.id); continue
				if av.has(u.id):
					var d := Vector2(u.pos.x - av[u.id].x, u.pos.z - av[u.id].z).length()
					if u.etat == "marche": pas += 1; pire = maxf(pire, absf(d / DT - u.v)) if u.t > 1.0 else pire; if u.t > 1.0 and absf(d / DT - u.v) > 0.45 and glisses < 12: glisses += 1; print("   glisse : ligne ", f.l, " ", u.pos, " écart ", snappedf(d, 0.01), " spec ", u.spec != null, " s ", snappedf(u.s, 0.1), "/", snappedf(u.cum[-1], 0.1), " cote ", snappedf(u.cote, 0.01), " apres ", u.has_meta("apres"))
					elif u.etat != "tombe": trop = maxf(trop, d)
				av[u.id] = u.pos
				if i % 15 == 0 and u.fixe != "assis" and not m.solids.wall(Vector2(u.pos.x, u.pos.z), 0.12, u.pos.y + 0.5, u.pos.y + 1.5).is_empty(): murs += 1; qui = "%s %s %s" % [u.etat, u.pos, m.solids.wall(Vector2(u.pos.x, u.pos.z), 0.12, u.pos.y + 0.5, u.pos.y + 1.5)[2]]
			if i % 30 == 0:
				for a in pa.actifs: for b in pa.actifs: if a.id < b.id and a.etat not in ["siege", "patine"] and b.etat not in ["siege", "patine"] and a.pos.distance_squared_to(b.pos) < 0.09: pres += 1; if pres % 40 == 1: print(f.l, "   l'un dans l'autre : ", a.etat, " ", a.fixe, " / ", b.etat, " ", b.fixe, " ", a.pos)
	dit(pas > 1000 and pire < 0.6, "marche : %d pas mesurés, écart au plus %.2f m/s entre les pieds et le sol" % [pas, pire]); dit(trop < 0.12, "à l'arrêt ou dans la file, aucun saut (%.2f m au plus en une image)" % trop)
	dit(murs == 0, "dans un mur : %d %s" % [murs, qui]); dit(monte.size() > 20, "montés sur un siège depuis la file : %d en %d min" % [monte.size(), pa.gens.files.size() * 2]); dit(pres < 60, "l'un dans l'autre : %d s cumulées" % pres); print("   déchaussent en bas : ", arrives.size())
	# quelqu'un qui discute : on lui frôle l'épaule, puis on lui rentre dedans
	var g: Array = pa.gens.groupes[0]; var p := Vector3(g[0][0], 0, g[0][1]); p.y = m.core.height(p.x, p.z); c.regard = [p + Vector3(5, 3, 0), Vector3(-1, 0, 0)]; c.update(0.0, p + Vector3(12, 0, 0)); var u: Passants.Un = pa.actifs.filter(func(q): return q.fixe == "cause" and q.pos.distance_to(p) < 0.5)[0]; var chez := u.pos; var loin := 0.0; var f := Vector3(sin(u.yaw), 0, cos(u.yaw)); var tete := 0.0; u.curieux = true
	for i in 90: c.update(DT, p + f * 4.0 + Vector3(f.z, 0, -f.x) * 2.5); tete = maxf(tete, absf(u.tete))
	dit(tete > 0.25, "il tourne la tête vers le joueur (%.2f rad)" % tete)
	for i in 60: c.update(DT, p + f * (4.0 - i * 0.133)); loin = maxf(loin, u.pos.distance_to(chez))
	dit(loin > 0.6, "on lui fonce dessus : il s'écarte de %.2f m" % loin)
	for i in 420: c.update(DT, p + Vector3(14, 0, 0))
	dit(u.pos.distance_to(chez) < 0.2 and u.etat == "la", "il revient à sa place (%.2f m)" % u.pos.distance_to(chez))
	u.cool = 0.0; var dv := c.bump(u.pos + Vector3(0.4, 0, 0), Vector3(-12, 0, 0)); dit(dv.x > 3.0 and u.etat == "tombe", "choc à 12 m/s : le joueur perd %.1f m/s, l'autre tombe" % dv.x)
	for i in 300: c.update(DT, p + Vector3(14, 0, 0))
	dit(u.etat != "tombe" and u.n.basis.y.normalized().y > 0.95, "il se relève"); print("PASSANTS bilan : %d défauts" % mal); quit()
