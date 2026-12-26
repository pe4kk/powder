class_name Reliefs extends Node3D
## Relief des bâtiments proches : murs épais percés de vraies fenêtres, volets, appuis, linteaux, chevrons, balcons travaillés, bourrelet de neige et stalactites au bord des toits, neige au pied des murs.
## Le mur ordinaire (Station._shapes) reste derrière et porte la vitre. Construit par carrés de CASE mètres autour de la caméra, sur un autre cœur ; relief.gdshader l'aplatit en douceur avant la limite.
## Affichage seulement : on skie et on se cogne toujours sur le mur ordinaire.
const CASE := 32.0
const EP := 0.16                  # épaisseur du mur en relief ; socle et planchers dépassent un peu plus
const PIED := 0.25
const SOL := 0.34
const FIN := 46.0                 # portée des petits détails
const OMBRE := 34.0               # le relief ne fait de l'ombre que jusque-là ; plus loin, celle des murs et des balcons ordinaires suffit
const PORTEE := [0.0, 0.0, 45.0, 68.0]      # selon le réglage « Neige et matières »
const NEIGE := Color(1, 1, 1, 1.0)
var portee := 0.0
var mats: Array[ShaderMaterial] = []      # murs et balcons ordinaires : ils creusent leurs fenêtres eux-mêmes hors de la portée
var _st: Station
var _mat: ShaderMaterial
var _cases := {}                  # case -> façades, bords de toit, balcons
var _la := {}                     # case -> ses maillages : gros œuvre, puis détails
var _job := -1
var _k := Vector2i.ZERO
var _res := []
var cadre: Callable               # (noeud, ajouté) : masquage

func _init(st: Station, morceaux: Array, wm: ShaderMaterial) -> void:
	_st = st; _mat = wm.duplicate(); _mat.shader = load("res://shaders/relief.gdshader"); name = "Reliefs"
	for m: Array in morceaux:
		var c: Vector2 = m[1]; var k := Vector2i(floori(c.x / CASE), floori(c.y / CASE))
		if not _cases.has(k): _cases[k] = []
		_cases[k].append(m)

## tirage entier, le même que hachi() de facade.gdshaderinc
static func hachi(x: int, y: int, z: int, k: int) -> float:
	var h := ((x * 73856093) ^ (y * 19349663) ^ (z * 83492791) ^ (k * 2654435761)) & 0xffffffff; h ^= h >> 13; h = (h * 1274126177) & 0xffffffff; h ^= h >> 16; return float(h & 65535) / 65535.0

## tout ce que building.gdshader déduit du numéro de façade ; à changer dans les deux
static func facade(fac: int, L: float, genre: int, xr: float, yr: float, pente: float) -> Dictionary:
	var bat := fac / 32; var style := hachi(bat, 1, 0, 1); var tir := hachi(bat, 2, 0, 1); var mod_ := genre == 0; var cha := genre == 2
	var hx := 0.56 if cha else 0.62; var n := floori(L / (lerpf(2.4, 3.1, style) if cha else lerpf(2.7, 4.4, style)) + (0.3 if mod_ else 0.02))      # travées ; les volets s'en vont si la façade est trop étroite pour eux
	if n == 0 and L > (1.9 if mod_ else hx * 2.0 + 0.5): n = 1
	var larg := L / maxi(n, 1); if mod_: hx = larg * 0.5 - 0.24
	var avec := not mod_ and larg >= hx * 4.0 + 0.16; var dem := hx * 2.0 + 0.08 if avec else hx + 0.2
	var lg := 2 if style < 0.4 else (3 if style < 0.7 else 5)
	return {"fac": fac, "L": L, "genre": genre, "xr": xr, "yr": yr, "s": pente, "style": style, "tir": tir, "larg": larg, "hx": hx, "dem": dem, "n": n, "avec": avec, "deb": 0.0, "lg": lg, "part": lerpf(0.45, 0.8, fposmod(style * 7.0, 1.0)),
		"hp": 0.75 if mod_ else (0.8 if cha and tir < 0.45 else 2.9)}
static func toit(f: Dictionary, x: float) -> float: return f.yr - f.s * absf(x - f.xr)
static func decale(f: Dictionary, fl: int) -> int: return (fl % 2) * (f.lg / 2) if f.style < 0.55 else 0
static func balcon(f: Dictionary, gx: int, fl: int) -> bool: return fl >= 1 and hachi(gx, fl, f.fac, 5) <= f.part
## fenêtre de la travée i à l'étage fl : [bas, haut, porte] ou []
static func baie(f: Dictionary, i: int, fl: int) -> Array:
	var m: bool = f.genre == 0
	if i < 0 or i >= f.n or hachi(i, fl, f.fac, 3) < (0.05 if m else 0.12): return []
	var porte: bool = m and fl > 0 or balcon(f, (i + decale(f, fl)) / f.lg, fl); var y1 := 2.36 if m else 2.12; var xc: float = f.deb + (i + 0.5) * f.larg
	if minf(toit(f, xc - f.dem), toit(f, xc + f.dem)) < fl * 2.9 + y1 + 0.45: return []
	return [(0.26 if m else 0.16) if porte else 0.92, y1, porte]

func regle(q: int) -> void:
	portee = PORTEE[q]
	for m in mats + [_mat]: m.set_shader_parameter("relief", portee)
	if portee <= 0.0: vide()
	if _st.decor != null: _st.decor.regle(q)

func vide() -> void:
	for k in _la: _jette(_la[k])
	_la.clear()

func _jette(l: Array) -> void:
	for m: MeshInstance3D in l:
		if cadre.is_valid(): cadre.call(m, false)
		m.queue_free()

func _loin(k: Vector2i, p: Vector2) -> float: return p.distance_to(p.clamp(Vector2(k) * CASE, Vector2(k) * CASE + Vector2(CASE, CASE)))

## une case à la fois, la plus proche d'abord
func suit(oeil: Vector3) -> void:
	if _job >= 0:
		if not WorkerThreadPool.is_task_completed(_job): return
		WorkerThreadPool.wait_for_task_completion(_job); _job = -1; _pose()
	if portee <= 0.0: return
	var p := Vector2(oeil.x, oeil.z)
	for k in _la:
		if _la[k].is_empty(): continue
		var o := GeometryInstance3D.SHADOW_CASTING_SETTING_ON if _loin(k, p) < OMBRE else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; if _la[k][0].cast_shadow != o: _la[k][0].cast_shadow = o
	var r := portee + 14.0; var best := r; var bk := Vector2i.ZERO; var c := Vector2i(floori(p.x / CASE), floori(p.y / CASE)); var w := ceili(r / CASE)
	for i in range(-w, w + 1):
		for j in range(-w, w + 1):
			var k := c + Vector2i(i, j)
			if _cases.has(k) and not _la.has(k): var d := _loin(k, p); if d < best: best = d; bk = k
	if best < r: _k = bk; _job = WorkerThreadPool.add_task(_fait, true)
	else:
		for k in _la: if _loin(k, p) > portee + 36.0: _jette(_la[k]); _la.erase(k); break

func _fait() -> void: _res = [Lot.new(_st, _k, false).tout(_cases[_k]), Lot.new(_st, _k, true).tout(_cases[_k])]
func _pose() -> void:
	var l := []
	for i in 2:
		if _res[i].is_empty(): continue
		var me := ArrayMesh.new(); me.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, _res[i], [], {}, (Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT) | (Mesh.ARRAY_CUSTOM_RGB_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT))
		var m := MeshInstance3D.new(); m.mesh = me; m.material_override = _mat; m.position = Lot.origine(_k); m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(m); l.append(m)
		if i == 1 or l.size() == 1 and _res[0].is_empty(): m.visibility_range_end = FIN      # petits bois, barres de volets, stalactites
		if cadre.is_valid(): cadre.call(m, true)
	_la[_k] = l; _res = []
## tout de suite, pour les images et les essais
func maintenant(oeil: Vector3) -> int:
	for i in 400:
		suit(oeil)
		if _job < 0: break
		WorkerThreadPool.wait_for_task_completion(_job); _job = -1; _pose()
	var t := 0
	for k in _la: for m in _la[k]: t += (m.mesh as ArrayMesh).surface_get_array_index_len(0) / 3
	return t
func _exit_tree() -> void: if _job >= 0: WorkerThreadPool.wait_for_task_completion(_job); _job = -1

## la construction d'une case ; repère d'une façade : x le long du mur, y au-dessus du pied, z vers l'extérieur
class Lot:
	var st: Station
	var or_: Vector3
	var V := PackedVector3Array(); var N := PackedVector3Array(); var C := PackedColorArray(); var U := PackedVector2Array(); var U2 := PackedVector2Array(); var A0 := PackedFloat32Array(); var A1 := PackedFloat32Array(); var I := PackedInt32Array()
	var O: Vector3; var X: Vector3; var Z: Vector3      # façade en cours
	var L := 0.0; var t0 := 0.0; var t1 := 0.0          # sa longueur, et l'allongement aux coins par mètre d'épaisseur
	var fin := false; var d := false      # on construit les détails (fin) ou le gros œuvre ; ce qui se pose en ce moment
	var c0 := [0.0, 0.0, 0.0, 0.0]; var u2 := Vector2.ZERO
	static func origine(k: Vector2i) -> Vector3: return Vector3((k.x + 0.5) * CASE, 0, (k.y + 0.5) * CASE)
	func _init(s: Station, k: Vector2i, f: bool) -> void: st = s; or_ = origine(k); fin = f
	func tout(l: Array) -> Array:
		for m: Array in l:
			match m[0]:
				"mur": _mur(m[2], m[3], m[4])
				"bord": _bord(m[2], m[3], m[4])
				"balcon": _balcon(m[2])
		if V.is_empty(): return []
		var a := []; a.resize(Mesh.ARRAY_MAX); a[Mesh.ARRAY_VERTEX] = V; a[Mesh.ARRAY_NORMAL] = N; a[Mesh.ARRAY_COLOR] = C; a[Mesh.ARRAY_TEX_UV] = U; a[Mesh.ARRAY_TEX_UV2] = U2; a[Mesh.ARRAY_CUSTOM0] = A0; a[Mesh.ARRAY_CUSTOM1] = A1; a[Mesh.ARRAY_INDEX] = I; return a

	func _pt(x: float, y: float, z: float, n: Vector3, c: Color, uv: Vector2, plat := Vector3.INF) -> void:
		var e := x
		if x < 0.001: e = x - z * t0
		elif x > L - 0.001: e = x + z * t1
		var p := O + X * e + Z * z; p.y += y; V.append(p); N.append(n); C.append(c); U.append(uv); U2.append(u2); A0.append(c0[0]); A0.append(c0[1]); A0.append(c0[2]); A0.append(c0[3])
		var d := X * (e - x) + Z * z if plat == Vector3.INF else plat
		A1.append(d.x); A1.append(d.y); A1.append(d.z)
	func _indices(n: Vector3) -> void:      # quatre derniers points, face avant vers n
		var b := V.size() - 4; var g := (V[b + 1] - V[b]).cross(V[b + 2] - V[b]); if g.length_squared() < 1e-12: g = (V[b + 2] - V[b]).cross(V[b + 3] - V[b])
		if g.dot(n) < 0.0: I.append_array([b, b + 1, b + 2, b, b + 2, b + 3])
		else: I.append_array([b, b + 2, b + 1, b, b + 3, b + 2])
	## face du mur, quatre points [x, y] à la même épaisseur
	func _face(xa: float, xb: float, ya0: float, yb0: float, ya1: float, yb1: float, z: float, c: Color) -> void:
		if d != fin: return
		_pt(xa, ya0, z, Z, c, Vector2(xa, ya0)); _pt(xb, yb0, z, Z, c, Vector2(xb, yb0)); _pt(xb, yb1, z, Z, c, Vector2(xb, yb1)); _pt(xa, ya1, z, Z, c, Vector2(xa, ya1)); _indices(Z)
	## dessus (haut 1) ou dessous (−1) entre deux épaisseurs
	func _plat(xa: float, xb: float, y: float, za: float, zb: float, haut: float, c: Color) -> void:
		if d != fin: return
		var n := Vector3(0, haut, 0); _pt(xa, y, za, n, c, Vector2(za, xa)); _pt(xb, y, za, n, c, Vector2(za, xb)); _pt(xb, y, zb, n, c, Vector2(zb, xb)); _pt(xa, y, zb, n, c, Vector2(zb, xa)); _indices(n)
	func _joue(x: float, ya: float, yb: float, za: float, zb: float, sens: float, c: Color) -> void:
		if d != fin: return
		var n := X * sens; _pt(x, ya, za, n, c, Vector2(za, ya)); _pt(x, ya, zb, n, c, Vector2(zb, ya)); _pt(x, yb, zb, n, c, Vector2(zb, yb)); _pt(x, yb, za, n, c, Vector2(za, yb)); _indices(n)
	## boîte posée sur le mur ; f : faces en plus du devant (h dessus, b dessous, j joues) ; couche : planches couchées
	func _boite(xa: float, xb: float, ya: float, yb: float, za: float, zb: float, c: Color, f := "hbj", couche := false) -> void:
		if d != fin: return
		_pt(xa, ya, zb, Z, c, Vector2(ya, xa) if couche else Vector2(xa, ya)); _pt(xb, ya, zb, Z, c, Vector2(ya, xb) if couche else Vector2(xb, ya)); _pt(xb, yb, zb, Z, c, Vector2(yb, xb) if couche else Vector2(xb, yb)); _pt(xa, yb, zb, Z, c, Vector2(yb, xa) if couche else Vector2(xa, yb)); _indices(Z)
		if "h" in f: _plat(xa, xb, yb, za, zb, 1.0, c)
		if "b" in f: _plat(xa, xb, ya, za, zb, -1.0, c)
		if "j" in f: _joue(xa, ya, yb, za, zb, -1.0, c); _joue(xb, ya, yb, za, zb, 1.0, c)
	func _plan(f: Dictionary) -> void:
		O = f.o - or_; X = f.x; Z = f.z; L = f.L; t0 = f.t0; t1 = f.t1; u2 = Vector2(f.fac, f.n); c0 = [f.L, f.xr, f.yr, f.s]
	func _sol(x: float, z: float) -> float: var p := O + or_ + X * x + Z * z; return st._ground(p.x, p.z) - O.y

	## morceau de façade, des travées ia à ib (non comprise) ; il porte aussi les marges s'il touche un bout
	func _mur(f: Dictionary, ia: int, ib: int) -> void:
		_plan(f); var m: bool = f.genre == 0; var cha: bool = f.genre == 2; var cols := []      # colonnes : [de, à, travée]
		if ia == 0 and f.deb > 0.01 or f.n == 0: cols.append([0.0, f.deb if f.n > 0 else L, -1])
		for i in range(ia, ib): cols.append([maxf(0.0, f.deb + i * f.larg), minf(L, f.deb + (i + 1) * f.larg), i])
		if ib == f.n and f.n > 0 and f.deb > 0.01: cols.append([L - f.deb, L, -1])
		var h: Dictionary = f.h; var xa0: float = cols[0][0]; var xb0: float = cols[-1][1]; var mi: Vector3 = O + or_ + X * (xa0 + xb0) * 0.5 + Z * 0.6
		for g in st._polys.get(Vector2i(floori(mi.x / 24.0), floori(mi.z / 24.0)), []): if g != h and Geometry2D.is_point_in_polygon(Vector2(mi.x, mi.z), g.poly) and st._roof(g, Vector2(mi.x, mi.z)) > O.y + f.yr - 1.0: return      # mur commun à deux immeubles
		var c: Color = f.col; var bois := Color(0.16, 0.090, 0.052) if not cha else Color(c.r * 0.72, c.g * 0.72, c.b * 0.72); var tir: float = f.tir; var hx: float = f.hx
		var volc := Color(0.17, 0.095, 0.055) if tir < 0.35 else (Color(0.075, 0.12, 0.085) if tir < 0.6 else (Color(0.24, 0.055, 0.040) if tir < 0.8 else Color(0.27, 0.19, 0.12)))
		var pierre := Color(0.30, 0.285, 0.265, 0.9); var enduit := Color(c.r * 0.85, c.g * 0.85, c.b * 0.85, 0.9)
		for q: Array in cols:
			var xa: float = q[0]; var xb: float = q[1]; var i: int = q[2]
			if xb - xa < 0.005: continue
			var bas := maxf(-1.0, minf(_sol(xa, 0.4), _sol(xb, 0.4)) - 0.4); var haut := maxf(Reliefs.toit(f, xa), Reliefs.toit(f, xb)); if f.xr > xa and f.xr < xb: haut = f.yr
			var fl := maxi(0, floori(bas / 2.9)); var ze := 0.0; var dessous := bas
			while dessous < haut - 0.02:
				var yp := fl * 2.9; var rangs := []      # [haut du rang, épaisseur, fenêtre ?]
				if fl == 0 and f.hp < 2.0: rangs = [[f.hp, PIED, false], [2.9, EP, true]]
				elif fl == 0: rangs = [[2.9, PIED, true]]
				elif m: rangs = [[yp + 0.24, SOL, false], [yp + 2.9, EP, true]]
				else: rangs = [[yp + 2.9, EP, true]]
				for r: Array in rangs:
					var y1: float = r[0]; var z: float = r[1]
					if y1 <= dessous + 0.001: ze = z; continue
					if z > ze and ze > 0.0: _plat(xa, xb, dessous, EP, z, -1.0, pierre)
					elif z < ze: _plat(xa, xb, dessous + 0.045, z - 0.02, ze + 0.015, 1.0, NEIGE); _boite(xa, xb, dessous - 0.01, dessous + 0.045, z, ze + 0.015, NEIGE, "")
					ze = z; var b: Array = Reliefs.baie(f, i, fl) if r[2] else []
					if b.is_empty() or yp + b[1] < bas + 0.3: _rang(f, xa, xb, dessous, y1, z, c)
					else:
						var xc: float = f.deb + (i + 0.5) * f.larg; var w0 := yp + float(b[0]); var w1 := yp + float(b[1])
						_rang(f, xa, xc - hx, dessous, y1, z, c); _rang(f, xc + hx, xb, dessous, y1, z, c); _rang(f, xc - hx, xc + hx, w1, y1, z, c); if w0 > dessous: _rang(f, xc - hx, xc + hx, dessous, w0, z, c)
						_fenetre(f, i, fl, xc, w0, w1, b[2], z, volc, bois, pierre if z == PIED and not m else (enduit if f.genre == 1 else Color(bois.r, bois.g, bois.b, 0.9)))
					dessous = y1
				fl += 1
			if i >= 0 and m and f.style > 0.45 and i > 0:      # refends entre les travées
				var hr := minf(Reliefs.toit(f, xa - 0.1), Reliefs.toit(f, xa + 0.1)); if hr > 3.2: _boite(xa - 0.08, xa + 0.08, maxf(2.9, bas), hr, EP, EP + 0.24, bois, "j")
		if cha:      # poteaux d'angle
			for e: Array in [[0.0, 0.20, t0, ia == 0], [L - 0.20, L, t1, ib == f.n]]:
				if e[3] and e[2] > 0.3: _boite(e[0], e[1], maxf(f.hp, _sol(e[0], 0.4) - 0.3), Reliefs.toit(f, e[0] + 0.1), EP, EP + 0.06, bois, "j")
		if not m: _chevrons(f, xa0, xb0, bois)
		_congere(f, xa0, xb0)

	## pan de mur sans ouverture, coupé par le toit
	func _rang(f: Dictionary, xa: float, xb: float, ya: float, yb: float, z: float, c: Color) -> void:
		if xb - xa < 0.005: return
		var ra := Reliefs.toit(f, xa); var rb := Reliefs.toit(f, xb)
		if minf(ra, rb) < yb and f.xr > xa + 0.05 and f.xr < xb - 0.05: _rang(f, xa, f.xr, ya, yb, z, c); _rang(f, f.xr, xb, ya, yb, z, c); return
		if maxf(ra, rb) <= ya: return
		_face(xa, xb, ya, ya, maxf(ya, minf(yb, ra)), maxf(ya, minf(yb, rb)), z, c)

	func _fenetre(f: Dictionary, i: int, fl: int, xc: float, y0: float, y1: float, porte: bool, z: float, volc: Color, bois: Color, tab: Color) -> void:
		var hx: float = f.hx; var m: bool = f.genre == 0; var a := xc - hx; var b := xc + hx; var h := Reliefs.hachi(i, fl, f.fac, 7)
		_plat(a, b, y1, 0.0, z, -1.0, tab); _joue(a, y0, y1, 0.0, z, 1.0, tab); _joue(b, y0, y1, 0.0, z, -1.0, tab); _plat(a, b, y0, 0.0, z, 1.0, tab)
		d = true; var cad := Color(0.115, 0.066, 0.038) if m else Color(0.20, 0.115, 0.065)
		for x: float in ([-hx * 0.33, hx * 0.33] if m else [0.0]): _boite(xc + x - 0.035, xc + x + 0.035, y0, y1, 0.0, 0.055, cad, "j")      # montants
		if m: _boite(a, b, y1 - 0.09, y1, 0.0, 0.05, cad, "b", true); _boite(a, b, y0, y0 + 0.08, 0.0, 0.05, cad, "h", true); d = false; return
		if not porte: _boite(a, b, y0 + (y1 - y0) * 0.58 - 0.02, y0 + (y1 - y0) * 0.58 + 0.02, 0.0, 0.045, cad, "hb", true)
		_boite(a - 0.16, b + 0.16, y1 + 0.01, y1 + 0.17, z, z + 0.045, bois, "hbj", true)      # linteau
		d = false
		if not porte:      # appui, sa neige en coussin
			_boite(a - 0.10, b + 0.10, y0 - 0.07, y0, 0.0, z + 0.09, Color(0.36, 0.345, 0.32, 0.9) if f.genre == 1 or z == PIED else bois, "hbj", true)
			if h > 0.25: var e := 0.05 + 0.09 * h; _boite(a - 0.05, b + 0.05, y0, y0 + e, 0.02, z + 0.05, NEIGE, "j"); d = true; _coussin(a - 0.05, b + 0.05, y0 + e, z + 0.05, 0.02); d = false
		for s: float in ([-1.0, 1.0] if f.avec else []):      # volets : planches, deux barres
			var v := xc + s * (hx * 1.5 + 0.05); var va := v - hx * 0.5; var vb := v + hx * 0.5
			if vb <= 0.0 or va >= L: continue
			_boite(va, vb, y0 - 0.03, y1 + 0.03, z, z + 0.05, volc); d = true
			for t: float in [0.18, 0.78]: var y := lerpf(y0, y1, t); _boite(va + 0.04, vb - 0.04, y - 0.045, y + 0.045, z + 0.05, z + 0.078, volc * 0.88 + Color(0, 0, 0, 0.12), "hb", true)
			d = false
	## arrondi de neige : du bord avant vers le mur
	func _coussin(xa: float, xb: float, y: float, z: float, zi: float) -> void:
		if d != fin: return
		var n := (Z + Vector3.UP * 1.6).normalized(); var ha := y + 0.035
		_pt(xa, y, z, Z * 0.7 + Vector3.UP * 0.7, NEIGE, Vector2.ZERO); _pt(xb, y, z, Z * 0.7 + Vector3.UP * 0.7, NEIGE, Vector2.ZERO); _pt(xb - 0.03, ha, lerpf(z, zi, 0.5), Vector3.UP, NEIGE, Vector2.ZERO); _pt(xa + 0.03, ha, lerpf(z, zi, 0.5), Vector3.UP, NEIGE, Vector2.ZERO); _indices(n)
		_plat(xa + 0.03, xb - 0.03, ha, zi, lerpf(z, zi, 0.5), 1.0, NEIGE)

	## bouts de chevrons sous l'avant-toit ; plus gros et plus espacés sous les pignons (pannes)
	func _chevrons(f: Dictionary, xa: float, xb: float, bois: Color) -> void:
		if fin: return
		var h: Dictionary = f.h; var pignon: bool = f.s > 0.05; var pas := 1.9 if pignon else 0.85; var l := 0.10 if pignon else 0.06; var e := 0.24 if pignon else 0.16; var cb := Color(bois.r * 0.85, bois.g * 0.85, bois.b * 0.85)
		var i := ceili(xa / pas); var o := O + or_
		while i * pas < xb:
			var x := i * pas; i += 1
			if x < 0.15 or x > L - 0.15: continue
			var a := o + X * x + Z * 0.10; var b := o + X * x + Z * 0.80; var ya := st._roof(h, Vector2(a.x, a.z)) - 0.63 - O.y; var yb := st._roof(h, Vector2(b.x, b.z)) - 0.63 - O.y
			for s: float in [-1.0, 1.0]:
				var n := X * s; var xx := x + s * l; _pt(xx, ya - e, 0.10, n, cb, Vector2(ya - e, 0.0)); _pt(xx, yb - e, 0.80, n, cb, Vector2(ya - e, 0.7)); _pt(xx, yb, 0.80, n, cb, Vector2(ya, 0.7)); _pt(xx, ya, 0.10, n, cb, Vector2(ya, 0.0)); _indices(n)
			_boite(x - l, x + l, yb - e, yb, 0.0, 0.80, cb, "")
			_pt(x - l, ya - e, 0.10, Vector3.DOWN, cb, Vector2(-l, 0.0)); _pt(x + l, ya - e, 0.10, Vector3.DOWN, cb, Vector2(l, 0.0)); _pt(x + l, yb - e, 0.80, Vector3.DOWN, cb, Vector2(l, 0.7)); _pt(x - l, yb - e, 0.80, Vector3.DOWN, cb, Vector2(-l, 0.7)); _indices(Vector3.DOWN)

	## neige accumulée au pied du mur ; sa hauteur suit le terrain (_tas), pas la façade : elle tourne les coins sans marche ni fente
	const TAS := [[0.0, 1.0, 0.30], [0.13, 0.86, 0.55], [0.32, 0.55, 0.85], [0.58, 0.24, 0.62], [0.88, 0.06, 0.30], [1.14, -0.10, 0.10]]      # [distance au mur, part de la hauteur, inclinaison de la normale]
	static func _onde2(p: Vector2) -> float: var i := floori(p.x); var j := floori(p.y); var u := p.x - i; var v := p.y - j; u = u * u * (3.0 - 2.0 * u); v = v * v * (3.0 - 2.0 * v); return lerpf(lerpf(Reliefs.hachi(i, j, 7, 13), Reliefs.hachi(i + 1, j, 7, 13), u), lerpf(Reliefs.hachi(i, j + 1, 7, 13), Reliefs.hachi(i + 1, j + 1, 7, 13), u), v)
	func _congere(f: Dictionary, xa: float, xb: float) -> void:
		if fin: return
		var n := maxi(1, roundi((xb - xa) / 0.8)); var av := []; var o := O + or_; var da := Z
		for i in n + 1:
			var x := lerpf(xa, xb, float(i) / n); var m := o + X * x; var w := Vector2(m.x, m.z); var h := 0.10 + 0.50 * smoothstep(0.15, 0.85, _onde2(w * 0.23) * 0.65 + _onde2(w * 0.9) * 0.35); var large := 0.75 + 0.55 * _onde2(w * 0.37 + Vector2(40, 0)); var p := []; var db := (Z - X * t0).normalized() if x < 0.001 else ((Z + X * t1).normalized() if x > L - 0.001 else Z)      # aux coins, la pente regarde entre les deux murs : aucune cassure de lumière
			for e: Array in TAS: var z: float = PIED - 0.02 + float(e[0]) * large; var c := w + Vector2(X.x, X.z) * ((-z * t0 if x < 0.001 else 0.0) + (z * t1 if x > L - 0.001 else 0.0)) + Vector2(Z.x, Z.z) * z; p.append(Vector3(x, st._ground(c.x, c.y) - O.y + h * float(e[1]) + (0.04 * (_onde2(c * 2.1) - 0.5) if e[1] > 0.0 else 0.0), z))
			if i > 0 and p[0].y > -1.0 and absf(p[0].y - av[0].y) < 1.2 and p[0].y < f.yr:
				for j in TAS.size() - 1:
					var a: Vector3 = av[j]; var b: Vector3 = p[j]; var c: Vector3 = p[j + 1]; var d: Vector3 = av[j + 1]; var na := (Vector3.UP + da * float(TAS[j][2])).normalized(); var nb := (Vector3.UP + db * float(TAS[j][2])).normalized(); var nc := (Vector3.UP + db * float(TAS[j + 1][2])).normalized(); var nd := (Vector3.UP + da * float(TAS[j + 1][2])).normalized(); var ba := Vector3(0, h + 0.2, 0)
					_pt(a.x, a.y, a.z, na, NEIGE, Vector2.ZERO, ba); _pt(b.x, b.y, b.z, nb, NEIGE, Vector2.ZERO, ba); _pt(c.x, c.y, c.z, nc, NEIGE, Vector2.ZERO, ba); _pt(d.x, d.y, d.z, nd, NEIGE, Vector2.ZERO, ba); _indices(Vector3.UP)
			av = p; da = db

	## bord de toit : bourrelet de neige irrégulier qui déborde, stalactites sous les égouts
	func _bord(f: Dictionary, xa: float, xb: float) -> void:
		O = f.o - or_; X = f.x; Z = f.z; L = f.L; t0 = f.t0; t1 = f.t1; u2 = Vector2.ZERO; c0 = [0.0, 0.0, 0.0, 0.0]
		var h: Dictionary = f.h; var n := maxi(1, roundi((xb - xa) / 0.7)); var av := []; var c := Color(Station.NEIGE_TOIT.r, Station.NEIGE_TOIT.g, Station.NEIGE_TOIT.b, 0.95); var o := O + or_
		var nor := [Vector3.UP, (Vector3.UP + Z * 0.35).normalized(), (Vector3.UP * 0.55 + Z).normalized(), (Z - Vector3.UP * 0.35).normalized(), (Z * 0.3 - Vector3.UP).normalized()]
		for i in (0 if fin else n + 1):
			var x := lerpf(xa, xb, float(i) / n); var g := _onde(x * 0.45 + f.fac * 7.7) * 0.7 + _onde(x * 1.7 + f.fac * 3.1) * 0.3; var p := []; var d := []
			for e: Array in [[-0.46, 0.655, -0.45, 0.65], [-0.17, 0.655 + 0.10 * g, -0.40, 0.62], [0.05 + 0.13 * g, 0.50 + 0.07 * g, 0.0, 0.47], [0.09 + 0.17 * g, 0.31 - 0.06 * g, 0.0, 0.34], [0.01, 0.20, 0.0, 0.26]]:
				var w := o + X * x + Z * float(e[0]); var y := st._roof(h, Vector2(w.x, w.z)) - 0.65 - O.y; p.append(Vector3(x, y + float(e[1]), e[0])); d.append(Z * (float(e[0]) - float(e[2])) + Vector3.UP * (float(e[1]) - float(e[3])))
			if i > 0:
				for j in 4: var q := [[av[0][j], av[1][j], j], [p[j], d[j], j], [p[j + 1], d[j + 1], j + 1], [av[0][j + 1], av[1][j + 1], j + 1]]; for k: Array in q: _pt(k[0].x, k[0].y, k[0].z, nor[k[2]], c, Vector2.ZERO, k[1])
				#  (les quatre faces sont indexées une à une, plus bas)
				for j in 4: _indices_de(V.size() - 16 + j * 4, nor[j] + nor[j + 1])
			av = [p, d]
		if not f.egout or not fin: return
		var k0 := ceili(xa / 0.24)
		while k0 * 0.24 < xb:
			var x := k0 * 0.24 + 0.1 * Reliefs.hachi(k0, 1, f.fac, 11); k0 += 1; var g := _onde(x * 0.33 + f.fac * 5.3)
			if g < 0.45 or Reliefs.hachi(k0, 2, f.fac, 11) > 0.75 or x > L - 0.3 or x < 0.3: continue
			var l := (0.10 + 0.75 * pow(Reliefs.hachi(k0, 3, f.fac, 11), 2.0)) * smoothstep(0.45, 0.8, g) + 0.06; var r := 0.018 + 0.03 * l; var w := o + X * x + Z * 0.02; var y := st._roof(h, Vector2(w.x, w.z)) - 0.65 - O.y + 0.24; var gl := Color(0.62, 0.74, 0.82, 0.85)
			var pts := [Vector2(-r, 0.02 - r * 0.6), Vector2(r, 0.02 - r * 0.6), Vector2(0.0, 0.02 + r)]
			for j in 3:
				var a: Vector2 = pts[j]; var b: Vector2 = pts[(j + 1) % 3]; var s := (a + b) * 0.5 - Vector2(0, 0.02); var no := (X * s.x + Z * s.y).normalized(); var ba := Vector3(0, -l, 0)
				_pt(x + a.x, y, a.y, no, gl, Vector2.ZERO, Vector3.ZERO); _pt(x + b.x, y, b.y, no, gl, Vector2.ZERO, Vector3.ZERO); _pt(x, y - l, 0.02, no, gl, Vector2.ZERO, ba); _pt(x, y - l, 0.02, no, gl, Vector2.ZERO, ba); _indices(no)
	func _indices_de(b: int, n: Vector3) -> void:
		var g := (V[b + 1] - V[b]).cross(V[b + 2] - V[b])
		if g.dot(n) < 0.0: I.append_array([b, b + 1, b + 2, b, b + 2, b + 3])
		else: I.append_array([b, b + 2, b + 1, b, b + 3, b + 2])
	static func _onde(x: float) -> float: var i := floori(x); var t := x - i; t = t * t * (3.0 - 2.0 * t); return lerpf(Reliefs.hachi(i, 0, 5, 13), Reliefs.hachi(i + 1, 0, 5, 13), t)

	## balcon : lisses, poteaux et corbeaux dans les villages, lames debout sur les immeubles
	func _balcon(f: Dictionary) -> void:
		O = f.o - or_; X = f.x; Z = f.z; L = f.L; t0 = 0.0; t1 = 0.0; u2 = Vector2.ZERO; c0 = [0.0, 0.0, 0.0, 0.0]; var w: Color = f.bois; var s := Color(w.r * 0.8, w.g * 0.8, w.b * 0.8); var x := 0.0
		if f.genre == 0:
			d = true; var n := maxi(2, roundi(L / 0.24)); for i in n: x = (i + 0.5) * L / n; _boite(x - 0.075, x + 0.075, -0.07, 0.94, 1.05, 1.085, w, "j")
		else:
			_boite(0.0, L, 0.84, 0.97, 1.0, 1.11, s, "hbj", true); _boite(0.0, L, 0.12, 0.22, 1.05, 1.10, s, "hb", true)
			var n := maxi(1, roundi(L / 1.6))
			for i in n + 1: x = clampf(i * L / n, 0.06, L - 0.06); _boite(x - 0.055, x + 0.055, -0.12, 0.97, 1.0, 1.13, s, "bj"); _boite(x - 0.075, x + 0.075, -0.30, -0.10, EP, 0.98, s, "bj"); _boite(x - 0.06, x + 0.06, -0.62, -0.30, EP, 0.42, s, "bj")
		d = false
