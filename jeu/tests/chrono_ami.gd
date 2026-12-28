extends SceneTree
# chrono_ami.gd : en regardant un ami, on lit son chrono, pas le nôtre. Trois joueurs, vrais paquets : départ, temps qui file, chute, pause, arrivée, chrono arrêté ; et le nôtre, sur une vraie piste, tel que les autres le voient.
var mal := 0; var m; var b: Reseau; var d: Reseau; var c: SkierBody; var temps := 0.0; var pan := {}
const DT := 1.0 / 60.0
func ok(v: bool, t: String) -> void: print("CHRONO AMI %s  %s" % ["ok    " if v else "DÉFAUT", t]); mal += int(not v)
func pas(n: int, court := true) -> void:
	for i in n:
		if court and not pan.is_empty() and pan.time >= 0.0: temps += DT; pan.time = temps
		b.envoyer(DT, c, Vector3.ZERO); b.chrono(DT, pan); b.update(DT); d.envoyer(DT, c, Vector3.ZERO); d.update(DT); await process_frame; OS.delay_msec(1 if i % 3 == 0 else 0)
func lu() -> float: var q: PackedStringArray = m.hud_time.text.replace(",", ".").split(":"); return float(q[0]) * 60.0 + float(q[1]) if q.size() == 2 else float(q[0])
func _initialize() -> void:
	var img := ""; for a in OS.get_cmdline_user_args(): if a.begins_with("--image="): img = a.substr(8)
	Relais.coupe = true; MemoireNeige.coupe = true; m = load("res://main.tscn").instantiate(); root.add_child(m); await process_frame; await process_frame; m.menu.close(); m._first_run = false; m.monde.save = false; m.figures.save = false; m.chrono.save = false
	if img != "": RenderingServer.render_loop_enabled = false
	b = Reseau.new(); b.nom = "Léa"; root.add_child(b); d = Reseau.new(); d.nom = "Tom"; root.add_child(d); c = SkierBody.new(); root.add_child(c); c.visible = false
	var l: Dictionary = m.chrono.lines.filter(func(x): return x.name == "Cachette")[0]; var q: Vector2 = l.p[40]; c.position = Vector3(q.x, m.core.height(q.x, q.y), q.y); var s: Vector2 = l.p[43] - q; c.rotation.y = atan2(s.x, s.y); c.pose(0.2, 0, 0, 0, 0, 0, 0, 0, 0)
	m._se_presenter(); m.reseau.inviter(true); b.rejoindre_adresse("127.0.0.1", m.reseau._port); d.rejoindre_adresse("127.0.0.1", m.reseau._port); await pas(260); ok(m.reseau.amis.size() == 2 and d.amis.size() == 2, "trois joueurs réunis")
	var id: int = b.moi; var a: Reseau.Ami = m.reseau.amis[id]; m._regarder(id); await pas(30); ok(m.spect.on() and not m.hud_panel.visible, "Léa sans chrono : rien d'affiché")
	pan = {"title": "Cachette", "time": 0.0, "info": "Record 1:02,0", "hot": 0}; await pas(200)
	ok(m.hud_panel.visible and m.hud_title.text == "Cachette" and absf(lu() - temps) < 0.35, "elle s'élance : %s, %s lu, %.2f chez elle" % [m.hud_title.text, m.hud_time.text, temps])
	var av := -1.0; var recule := 0; var saut := 0.0
	for i in 240: await pas(1); var t: float = m.reseau.chrono_de(a).time; recule += int(t < av - 0.02); saut = maxf(saut, absf(t - av - DT) if av > 0.0 else 0.0); av = t
	ok(recule == 0 and saut < 0.12, "il file sans à-coup : %d reculs, saut au plus %.3f s" % [recule, saut])
	ok(absf(float(d.chrono_de(d.amis[id]).get("time", -9.0)) - temps) < 0.35, "un troisième joueur le reçoit aussi")
	if img != "": RenderingServer.render_loop_enabled = true; await pas(3); await RenderingServer.frame_post_draw; root.get_texture().get_image().save_png(img); RenderingServer.render_loop_enabled = false
	temps += 3.0; pan.info = "Chute : + 3 s"; pan.hot = -1; await pas(30); ok(m.hud_info.text == "Chute : + 3 s" and absf(lu() - temps) < 0.35, "chute : %s, %s" % [m.hud_info.text, m.hud_time.text])
	await pas(90, false); var p0 := lu(); await pas(120, false); ok(lu() == p0 and absf(p0 - temps) < 0.35, "en pause : le temps attend (%s)" % m.hud_time.text)
	pan = {"title": "Cachette  ·  arrivée", "time": 61.4, "info": "Médaille d'or\nÀ 1,2 s de ton record\nR : recommencer", "hot": 1}; await pas(60, false)
	ok(absf(lu() - 61.4) < 0.06 and m.hud_info.text == "Médaille d'or\nÀ 1,2 s de son record", "arrivée : %s, « %s »" % [m.hud_time.text, m.hud_info.text.replace("\n", " / ")])
	pan = {"title": "Cachette", "time": -1.0, "info": "Chrono arrêté : tu as quitté la piste", "hot": 0}; await pas(30, false); ok(not m.hud_time.visible and m.hud_info.text == "Chrono arrêté : sortie de piste", m.hud_info.text)
	pan = {}; await pas(30, false); ok(not m.hud_panel.visible, "plus de chrono : plus rien à l'écran")
	m.spect.sort(); m._start_race(l); m.skier.vel = Vector3(l.a[1].x, 0, l.a[1].y) * 14.0; for i in 40: await pas(10); if not m.chrono.live.is_empty() and m.chrono.live[-1].time > 1.5: break
	var vu: Dictionary = b.chrono_de(b.amis[1]); ok(not m.chrono.live.is_empty() and vu.get("title", "") == "Cachette" and absf(vu.time - m.chrono.live[-1].time) < 0.35 and m.hud_panel.visible and m.hud_title.text == "Cachette", "le nôtre, sur la vraie piste, vu par Léa : %s, %.2f pour %.2f" % [vu.get("title", ""), vu.get("time", -1.0), m.chrono.live[-1].time if not m.chrono.live.is_empty() else -1.0])
	print("CHRONO AMI bilan : %d défauts" % mal); quit()
