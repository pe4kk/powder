extends SceneTree
# dans_bois.gd [--vise=40] [--nb=80] [--departs=fichier] : peut-on skier dans la forêt serrée, hors des couloirs ? Un skieur au clavier (touches tout ou rien, 0,2 s de réaction) descend dans la pente et choisit lui-même son passage entre les troncs, sur 200 m.
# --departs : les mêmes départs d'un essai à l'autre (écrits s'ils n'existent pas). À comparer avec --sans_bois ou --bois=fichier.
var m
func libre(s: Skier, veut: float, loin: float) -> float:      # le passage le plus long, sans trop s'écarter ni de la pente ni de la course en cours ; il regarde aussi la largeur
	var va := atan2(s.vel.x, s.vel.z) if s.speed() > 3.0 else veut
	var de := Vector2(s.pos.x, s.pos.z); var mieux := veut; var top := -1.0
	for k: int in [0, 1, -1, 2, -2, 3, -3, 4, -4, 5, -5, 6, -6]:
		var c := veut + k * 0.16; var d := Vector2(sin(c), cos(c)); var l := 0.0; var serre := 0.0
		while l < loin:
			var p := de + d * (l + 1.5); var a: Dictionary = s.forest.nearest(p.x, p.y, 4.0); if a.i >= 0 and a.d < 1.1: break
			if a.i >= 0 and a.d < 2.0: serre += (2.0 - a.d) * (1.0 - l / loin)
			var r: Dictionary = s.rocks.nearest(p.x, p.y, 6.0); if r.i >= 0 and r.d < r.rad + 0.8: break
			l += 1.5
		var note := l - absf(k) * 0.5 - absf(wrapf(c - va, -PI, PI)) * 7.0 - serre * 2.0; if note > top: top = note; mieux = c
	return mieux
func _initialize() -> void:
	m = load("res://main.tscn").instantiate(); root.add_child(m); await process_frame
	m.set_process(false); m.menu.close(); var s: Skier = m.skier; var vise := 40.0; var nb := 80; var fic := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--vise="): vise = float(a.get_slice("=", 1))
		if a.begins_with("--nb="): nb = int(a.get_slice("=", 1))
		if a.begins_with("--departs="): fic = a.get_slice("=", 1)
	var D := []
	if fic != "" and FileAccess.file_exists(fic): D = JSON.parse_string(FileAccess.get_file_as_string(fic))
	else:
		var g := RandomNumberGenerator.new(); g.seed = 5; var voies: Dictionary = s.forest._paths()
		while D.size() < nb:
			var i := g.randi() % s.forest.count; var p := Vector2(s.forest.xs[i], s.forest.zs[i]); var n: Vector3 = m.core.normal(p.x, p.y, 12.0); var v := Vector2(n.x, n.z); var pente := v.length() / n.y; if pente < 0.25 or pente > 0.6: continue
			var bon := true; v = v.normalized()
			for l in [0.0, 50.0, 100.0, 150.0]: var q: Vector2 = p + v * l; bon = bon and s.forest.serre(q.x, q.y) > 0.9 and not voies.has(Vector2i(floori(q.x / 6.0), floori(q.y / 6.0)))
			if bon: D.append([p.x + 1.7, p.y + 1.7])
		if fic != "": FileAccess.open(fic, FileAccess.WRITE).store_string(JSON.stringify(D))
	var chutes := 0; var frole := 0; var km := 0.0; var bloque := 0; var vs := 0.0; var n := 0; var nets := 0; var ou := []
	for d in D:
		var nn: Vector3 = m.core.normal(d[0], d[1], 12.0); s.place(d[0], d[1], atan2(nn.x, nn.z)); s.events.clear(); var c := libre(s, s.yaw, 24.0); s.yaw = c; s.vel = Vector3(sin(c), 0, cos(c)) * 5.0
		var q := []; var key := 0; var dn := false; var st := 0.0; var net := true; var lent := 0.0; var fait := 0.0
		for i in 60 * 60:
			if i % 6 == 0:
				nn = m.core.normal(s.pos.x, s.pos.z, 12.0); c = libre(s, atan2(nn.x, nn.z), 12.0 + s.speed() * 1.3); var e := wrapf((atan2(s.vel.x, s.vel.z) if s.speed() > 3.0 else s.yaw) - c, -PI, PI)
				q.append([int(signf(e)) if absf(e) > 0.08 else 0, s.speed() * 3.6 > vise]); if q.size() > 2: var z: Array = q.pop_front(); key = z[0]; dn = z[1]
			st = m.fleche(st, float(key), float(dn), s, 1.0, 1.0 / 60.0)
			for h in 2: s.step(1.0 / 120.0, {"steer": st, "tuck": 0.0, "push": 1.0 if s.speed() < 4.0 else 0.0, "brake": 1.0 if dn else 0.0, "jump": false})
			fait += s.speed() / 60.0; vs += s.speed() * 3.6; n += 1; lent = lent + 1.0 / 60.0 if s.speed() < 1.5 else 0.0
			if s.events.has("branch"): frole += 1
			if s.events.has("crash"): chutes += 1; net = false; ou.append(Vector2i(int(s.pos.x), int(s.pos.z))); break
			if lent > 4.0: bloque += 1; net = false; break
			s.events.clear(); if fait > 200.0: break
		km += fait / 1000.0; if net: nets += 1
	print("DANS LES BOIS à %d km/h : %d descentes sur %d sans accroc, %.1f chutes par km, %d bloqué, %d branches par km, moyenne %d km/h" % [vise, nets, D.size(), chutes / km, bloque, frole / km, vs / n])
	if m.args.has("detail"): print(ou)
	quit()
