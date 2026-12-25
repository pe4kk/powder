extends SceneTree
# cadrage.gd [--part=i/n] : la caméra se place-t-elle bien toute seule ? Un robot descend les pistes, saute, tourne ; à chaque image : voit-on le skieur, l'endroit où il va, l'endroit où il va retomber ?
var m
func vu(p: Vector3, bord := 0.96) -> bool:      # dans l'image (à une marge près)
	var q: Vector3 = m.camera.global_transform.affine_inverse() * p; if q.z > -0.4: return false
	var h := tan(deg_to_rad(m.camera.fov) * 0.5); return absf(q.x / -q.z) < h * 16.0 / 9.0 * bord and absf(q.y / -q.z) < h * bord
func libre(p: Vector3) -> bool:                  # rien entre la caméra et ce point : ni relief, ni mur
	var c: Vector3 = m.camera.position
	for i in range(1, 12):
		var w := c.lerp(p, i / 12.0)
		if m.core.height(w.x, w.z) > w.y + 0.05: return false
		if not m.solids.wall(Vector2(w.x, w.z), 0.05, w.y - 0.05, w.y + 0.05).is_empty(): return false
	return true
func chute(s: Skier) -> Vector3:                 # où il va toucher la neige
	var q := s.pos; var v := s.vel
	for i in 240:
		v.y -= Skier.GV / 60.0; q += v / 60.0
		if q.y <= m.core.height(q.x, q.z): break
	return q
func _initialize() -> void:
	m = load("res://main.tscn").instantiate(); root.add_child(m); await process_frame; m.menu.close(); m.set_process(false); m.figures.save = false; m.monde.save = false; seed(4)
	var pt := String(m.args.get("part", "0/1")).split("/"); var o := {"sol": [0, 0, 0, 0.0, 0], "vol": [0, 0, 0, 0.0, 0], "virage": [0, 0, 0, 0.0, 0], "arret": [0, 0, 0, 0.0, 0]}; var lent := 0.0; var g := [0.0, 0.0]; var ng := 0; var pav := Vector3.ZERO; var dav := Vector3.ZERO; var pire := {}; var coupe := [0, 0]
	for li in m.chrono.lines.size():
		if li % int(pt[1]) != int(pt[0]): continue
		var l: Dictionary = m.chrono.lines[li]; var path: PackedVector2Array = l.p; var k: int = l.s0; var d := path[k + 1] - path[k]; var s: Skier = m.skier
		s.place(path[k].x, path[k].y, atan2(d.x, d.y)); s.vel = Vector3(sin(s.yaw), 0, cos(s.yaw)) * 6.0; m._snap_view(); m._update_camera(1.0, true); var cote := 1.0; var saute := 0.0; var st := 0.0; var arr := 0.0; dav = Vector3.ZERO
		for i in 60 * int(m.args.get("sec", "45")):
			var at := Vector2(s.pos.x, s.pos.z); var sp := s.speed()
			for j in range(k, mini(k + 14, path.size())): if path[j].distance_squared_to(at) < path[k].distance_squared_to(at): k = j
			if k > path.size() - 6: break
			var to := path[mini(k + maxi(2, int((6.0 + sp * 1.1) / 6.0)), path.size() - 1)] - at; var e := wrapf(atan2(s.vel.x, s.vel.z) - atan2(to.x, to.y), -PI, PI)
			if i % 90 == 0: cote = -cote
			var god := 0.45 * cote if int(i / 600) % 2 == 1 else 0.0      # une fois sur deux, de grands virages
			st = move_toward(st, clampf((e + god) * 2.5, -1.0, 1.0), 5.0 / 60.0); arr = 3.0 if i % 1500 == 1499 else arr - 1.0 / 60.0
			if s.grounded: saute = saute + 1.0 / 60.0 if i % 240 > 200 else 0.0
			for h in 2: s.step(1.0 / 120.0, {"steer": st if s.grounded else (1.0 if s.eta > 0.4 and i % 480 > 240 else 0.0), "tuck": 1.0 if sp < 16.0 and arr <= 0.0 else 0.0, "push": 1.0 if sp < 5.0 else 0.0, "brake": 1.0 if sp > 24.0 or arr > 0.0 or absf(e) > 0.9 else 0.0, "jump": saute > 0.0, "flip": 0.0})
			s.events.clear(); m._sync_view(1.0); m._update_body(1.0 / 60.0); m._update_camera(1.0 / 60.0, false)
			if s.crash_t > 0.0 or i < 60: dav = Vector3.ZERO; continue
			var v := Vector3(s.vel.x, 0, s.vel.z); var c: Dictionary = {}; var f: Vector3 = -m.camera.global_basis.z; var fh := Vector3(f.x, 0, f.z).normalized()
			var gen := "arret" if sp < 1.5 else "vol" if not s.grounded and s.air_time > 0.25 else "virage" if absf(st) > 0.45 else "sol"; var r: Array = o[gen]; r[0] += 1
			if gen == "arret":      # à l'arrêt : le bas de la pente devant soi, et non le travers
				var gx: float = m.core.height(s.pos.x - 6, s.pos.z) - m.core.height(s.pos.x + 6, s.pos.z); var gz: float = m.core.height(s.pos.x, s.pos.z - 6) - m.core.height(s.pos.x, s.pos.z + 6)
				if Vector2(gx, gz).length() > 1.2: r[3] += absf(rad_to_deg(fh.angle_to(Vector3(gx, 0, gz)))); r[2] += 1
				if not libre(s.pos + Vector3(0, 1.1, 0)): var q := "%s (%d, %d)" % [l.name, roundi(s.pos.x / 5) * 5, roundi(s.pos.z / 5) * 5]; pire[q] = pire.get(q, 0) + 1
			coupe[1] += 1; if not vu(s.pos + Vector3(0, 0.05, 0), 1.0): coupe[0] += 1      # les pieds hors de l'image
			if not vu(s.pos + Vector3(0, 0.9, 0)) or not libre(s.pos + Vector3(0, 1.1, 0)): r[1] += 1
			var but := chute(s) if gen == "vol" else s.pos + v * 1.6; if gen != "vol": but.y = m.core.height(but.x, but.z)
			if gen != "arret":
				if not vu(but + Vector3(0, 0.3, 0)): r[2] += 1
				elif gen == "vol" and not libre(but + Vector3(0, 0.5, 0)): r[4] += 1
				r[3] += absf(rad_to_deg(fh.angle_to(v)))
			if dav != Vector3.ZERO: var a := rad_to_deg(f.angle_to(dav)) * 60.0; g[0] += a; g[1] = maxf(g[1], a); ng += 1
			dav = f
	for k in o: var r: Array = o[k]; print("CADRAGE %-7s %6d images : skieur caché %.1f %%, là où il va hors de l'image %.1f %%, retombée cachée %.1f %%, écart moyen avec sa route %.0f°" % [k, r[0], 100.0 * r[1] / maxi(1, r[0]), 100.0 * r[2] / maxi(1, r[0]), 100.0 * r[4] / maxi(1, r[0]), r[3] / maxi(1, r[0])])
	print("CADRAGE à l'arrêt, caché : ", pire, " ; écart moyen avec le bas de la pente %.0f°" % (o.arret[3] / maxi(1, o.arret[2])))
	print("CADRAGE skieur coupé en bas de l'image : %.1f %%" % (100.0 * coupe[0] / maxi(1, coupe[1])))
	print("CADRAGE douceur : la caméra tourne de %.0f°/s en moyenne, %.0f°/s au plus" % [g[0] / maxi(1, ng), g[1]]); quit()
