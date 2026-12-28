extends SceneTree
# nouveau.gd : l'annonce d'une nouvelle version : dans le menu, puis une seule petite ligne en skiant ; rien si l'on est à jour, sans numéro ou sans réseau
var m; var mal := 0
func dit(ok: bool, t: String) -> void: mal += int(not ok); print("NOUVEAU %s  %s" % ["ok    " if ok else "DÉFAUT", t])
func _initialize() -> void:
	dit(Nouveau.apres("0.10.0", "0.9.9") and Nouveau.apres("1.0", "0.9.9") and not Nouveau.apres("0.2.2", "0.2.2") and not Nouveau.apres("0.2.1", "0.2.2"), "ordre des versions")
	dit(Nouveau.lit("{\"forme\":1,\"version\":\"0.2.3\",\"date\"") == "0.2.3" and Nouveau.lit("<html>404") == "", "lecture du début de la liste")
	# petit serveur local : la liste, puis une panne
	var srv := TCPServer.new(); srv.listen(18099, "127.0.0.1"); Relais.coupe = true; MemoireNeige.coupe = true
	ProjectSettings.set_setting("application/config/version", "0.2.2")
	m = load("res://main.tscn").instantiate(); root.add_child(m); await process_frame; m.slalom.save = false; m.chrono.save = false
	m.nouveau.queue_free(); var n := Nouveau.new("0.2.2", "http://127.0.0.1:18099/version.json"); var recu := [0]; n.trouve.connect(func(): recu[0] += 1; m.menu.nouvelle(); m._nouv = true); m.add_child(n); m.nouveau = n
	m._menu("home"); await process_frame; var focus := root.gui_get_focus_owner()
	for tour in 3:      # à jour, puis nouvelle version, puis la même encore
		n._t = 0.0; var ent := ""; var debut := Time.get_ticks_msec()
		while Time.get_ticks_msec() - debut < 4000:
			await process_frame
			if srv.is_connection_available():
				var c := srv.take_connection(); while c.get_available_bytes() == 0 and Time.get_ticks_msec() - debut < 4000: await process_frame; c.poll()
				ent = c.get_utf8_string(c.get_available_bytes()); var b := "{\"forme\":1,\"version\":\"%s\",\"date\":\"x\"}" % ("0.2.2" if tour == 0 else "0.2.3"); c.put_data(("HTTP/1.1 206 Partial Content\r\nContent-Length: %d\r\nConnection: close\r\n\r\n%s" % [b.length(), b]).to_ascii_buffer()); for i in 30: await process_frame; OS.delay_msec(5)
				c.disconnect_from_host(); break
		if tour == 0: dit("Range: bytes=0-199" in ent and recu[0] == 0 and Nouveau.version == "", "à jour : rien n'est dit")
		elif tour == 1: dit(recu[0] == 1 and "0.2.3 disponible" in m.menu._ver.text and root.gui_get_focus_owner() == focus, "menu : « %s », choix en cours gardé" % m.menu._ver.text)
		else: dit(recu[0] == 1, "la même version n'est annoncée qu'une fois")
	srv.stop(); n._t = 0.0; for i in 60: await process_frame; OS.delay_msec(5)
	dit(recu[0] == 1 and not m.menu._ver.text.contains("0.2.4"), "serveur absent : rien ne se passe")
	m._menu("resume"); m.menu.visible = false; m.skier.place(377, 807, -1.75); var vu := 0; var fois := 0; var avant := false
	for i in 1500: await process_frame; var la: bool = m.hud_piste.visible and "0.2.3 disponible" in m.hud_piste.text; vu += int(la); fois += int(la and not avant); avant = la
	dit(fois == 1 and vu > 200 and vu < 330, "en skiant : une seule fois, %.1f s" % (vu / 60.0))
	print("NOUVEAU bilan : %d défauts" % mal); quit()
