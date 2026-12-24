extends SceneTree
# foule.gd [--duree=150] [--qualite=0..3] [--trace] : suit tous les gens (skieurs, passants, gens à l'arrêt) à côté d'un joueur qui descend ou qui attend,
# et compte ceux qui apparaissent ou disparaissent sous ses yeux : dans le champ, à moins de 250 m, sans relief devant.
#   net : d'un coup ; fondu : en une seconde ou plus. Compte aussi les sauts sur place, les gens figés sur une piste, et ceux qui sont dans un mur.
const DT := 1.0 / 30.0
const LOIN := 250.0
var m; var c: Crowd; var hf: HeightField; var eye := Vector3.ZERO; var face := Vector3.FORWARD
func champ(p: Vector3) -> bool:      # image 16/9, 70° de haut
	var d := p - eye; var l := d.length(); if l > LOIN: return false
	if l < 2.0: return true
	var r := face.cross(Vector3.UP).normalized(); var u := r.cross(face); var z := d.dot(face)
	return z > 0.1 and absf(d.dot(r)) < z * 1.245 and absf(d.dot(u)) < z * 0.70
func voit(p: Vector3) -> bool:       # rien du relief entre l'œil et le buste
	if not champ(p): return false
	var q := p + Vector3(0, 1.3, 0); var n := clampi(int(eye.distance_to(q) / 5.0), 2, 50)
	for i in range(1, n): var a := eye.lerp(q, float(i) / n); if hf.height(a.x, a.z) > a.y: return false
	return m.station.hit(Vector2(p.x, p.z), 0.0, p.y + 1.0).is_empty()
## tous les gens dessinés : [clef, place, part visible 0..1]
func gens() -> Array:
	if c.has_method("presents"): return c.presents()
	var o := []
	for i in c.who.size(): if c.who[i].n.visible: o.append([i, c.who[i].n.global_position, 1.0])
	return o
var trace := false
func dis(t: String) -> void:
	if trace: print(t)
func qui(c: Crowd, k) -> String:
	for u in c.passants.actifs: if u.id == k: return "passant %s, file %d, but %s" % [u.etat, u.file, u.chez]
	for w in c.who: if w.cle == k: return "skieur ch %d %s, reste %.1f m, frein %.2f, bout %s" % [w.path, c.paths[w.path].name, c.paths[w.path].len - w.s, w.frein, c.paths[w.path].bout]
	return "?"
func _initialize() -> void:
	m = load("res://main.tscn").instantiate(); root.add_child(m); await process_frame; m.set_process(false); m.set_physics_process(false); m.menu.close(); c = m.crowd; hf = m.core
	if m.args.has("qualite"): m.menu.opts.quality = int(m.args.qualite); m._apply_options()
	var dur := float(m.args.get("duree", "150")); var tot := {}; trace = m.args.has("trace")
	for lieu in [["descente", "Belvédère"], ["descente", "Cachette"], ["descente", "Grands Mélèzes"], ["descente", "Aiguille Rouge"], ["descente", "Route des Lys"], ["arret", "Mont-Blanc"], ["arret", "Arpette"], ["arret", "Vagère"], ["arret", "Grand Col"], ["slalom", "Cachette"]]:
		var vus := {}; var r := {"net -": 0, "net +": 0, "fondu -": 0, "fondu +": 0, "saut": 0, "figé": 0, "mur": 0}; var p: Crowd.Path = null; var s := 60.0; var me := Vector3.ZERO; var f := Vector2(0, 1); c.quiet = false; var morts := {}; var nes := {}; var maxi_ := 0; var arrets := {}; var murs := {}; var debut := 0
		if lieu[0] != "arret":
			for q in c.paths: if q.name == lieu[1] and (p == null or q.len > p.len): p = q
		else:
			for l in m.lifts: if l.name == lieu[1]: me = Vector3(l.bottom.x, 0, l.bottom.y); f = (Vector2(l.top) - Vector2(l.bottom)).normalized()
			me += Vector3(f.x, 0, f.y) * 26.0
		for i in int(dur / DT):
			var t := i * DT
			if p != null:
				var v := 0.0 if fmod(t, 40.0) > 32.0 or lieu[0] == "slalom" else 13.0      # descend, s'arrête huit secondes, repart
				s += v * DT; if s > p.len - 30.0: s = 60.0; debut = i; vus = {}; morts = {}; nes = {}; arrets = {}; c.update(0.0, Vector3(c._pt(p, s).x, 0, c._pt(p, s).y))
				var a := c._pt(p, s); f = (c._pt(p, s + 25.0) - a).normalized(); me = Vector3(a.x, 0, a.y)
				if lieu[0] == "slalom" and i == int(20.0 / DT): c.quiet = true
			me.y = hf.height(me.x, me.z); var yaw := atan2(f.x, f.y)
			if p == null: yaw += t * 0.12                       # à l'arrêt, il regarde tout autour
			face = Vector3(sin(yaw), -0.16, cos(yaw)).normalized(); eye = me - Vector3(sin(yaw), 0, cos(yaw)) * 6.0 + Vector3(0, 3.4, 0); eye.y = maxf(eye.y, hf.height(eye.x, eye.z) + 1.0)
			if "regard" in c: c.regard = [eye, face]
			c.update(DT if i > 0 else 0.0, me); m.station._t += DT
			if i == 0: for k in 40: c.update(0.0, me)
			var la := {}
			for g in gens():
				if g[2] <= 0.0: continue
				la[g[0]] = g; var av = vus.get(g[0])
				if i - debut < 60: continue
				if av == null or av[2] <= 0.02:
					if voit(g[1]):
						nes[g[0]] = 1
						if g[2] > 0.25: r["net +"] += 1; dis("   + %s à %.0f m, t %.1f" % [g[0], eye.distance_to(g[1]), t])
						else: r["fondu +"] += 1
				elif (av[1] as Vector3).distance_to(g[1]) > 2.5:
					if voit(av[1]) and av[2] > 0.25: r["net -"] += 1; r["saut"] += 1; dis("   saut %s de %.0f m, t %.1f" % [g[0], (av[1] as Vector3).distance_to(g[1]), t])
					if voit(g[1]) and g[2] > 0.25: r["net +"] += 1
			for k in vus:
				if la.has(k) or i - debut < 60 or not voit(vus[k][1]): continue
				if vus[k][2] > 0.25: r["net -"] += 1; dis("   - %s à %.0f m, t %.1f" % [k, eye.distance_to(vus[k][1]), t])
				else: r["fondu -"] += 1
			if i % 30 == 0:
				for k in la:
					var q: Vector3 = la[k][1]; if murs.has(k) or q.distance_to(eye) > LOIN: continue
					var b: Array = m.solids.wall(Vector2(q.x, q.z), 0.1, q.y + 0.5, q.y + 1.5)
					if not b.is_empty() and b[2] != "Table !": murs[k] = 1; r["mur"] += 1; dis("   dans un mur : %s %s %s %s" % [k, q, b[2], qui(c, k)])      # (assis à une table : c'est voulu)
				for w in c.who:                                  # à l'arrêt plus de 5 s au beau milieu d'une piste
					if w.path < 0 or w.fall > 0.0 or not w.n.visible: arrets.erase(w); continue
					var a0 = arrets.get(w); if a0 == null or a0[0].distance_to(w.pos) > 1.0: arrets[w] = [w.pos, 0]
					else: a0[1] += 1; if a0[1] == 6 and _milieu(w) and w.pos.distance_to(me) > 12.0: r["figé"] += 1; dis("   figé %s" % w.pos)
			maxi_ = maxi(maxi_, la.values().filter(func(g): return (g[1] as Vector3).distance_to(me) < LOIN).size()); vus = la
		print("FOULE %-9s %-16s %3.0f s | d'un coup : %3d disparus %3d apparus | en fondu : %3d et %3d | sauts %d, figés %d, dans un mur %d | %d à moins de 250 m" % [lieu[0], lieu[1], dur, r["net -"], r["net +"], r["fondu -"], r["fondu +"], r["saut"], r["figé"], r["mur"], maxi_])
		for k in r: tot[k] = tot.get(k, 0) + r[k]
	print("FOULE TOTAL %.0f min : %s" % [dur * 10.0 / 60.0, tot]); quit()
func _milieu(w) -> bool:
	var q := Vector2(w.pos.x, w.pos.z); var a: Array = c._at(c.paths[w.path], w.s); var n := Vector2(-a[1].y, a[1].x)
	return absf((q - a[0]).dot(n)) < 4.0 and m.mask.piste(q.x, q.y) > 0.9 and m.mask.piste(q.x + n.x * 5.0, q.y + n.y * 5.0) > 0.9 and m.mask.piste(q.x - n.x * 5.0, q.y - n.y * 5.0) > 0.9
