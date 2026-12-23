## Bouquetins, chamois, renards et lièvres (tools/make_betes.py, shaders/bete.gdshader) : sabots sur la neige, à l'arrêt comme en fuite.
## Ils broutent, lèvent la tête vers le skieur qui approche, puis détalent en contournant sapins, rochers et bâtiments, et s'arrêtent plus loin.
class_name Betes
extends Node3D

## pattes au repos, comme dans make_betes.py : h hanche, k genou, f sabot (a avant, b arrière) ; duty : part de la foulée au sol ; e : longueur d'un appui (m) ; v : vitesse de fuite ; t : taille
const SORTES := {
	"Bouquetin": {"ha": Vector3(0.112, 0.60, 0.40), "ka": Vector3(0.108, 0.315, 0.415), "fa": Vector3(0.108, 0, 0.395), "hb": Vector3(0.112, 0.63, -0.42), "kb": Vector3(0.108, 0.345, -0.555), "fb": Vector3(0.108, 0, -0.50), "duty": 0.24, "emax": 0.50, "leve": 0.24, "bond": 0.08, "nuque": Vector3(0, 0.82, 0.42), "broute": 1.20, "v": 7.5, "t": 1.0, "peur": 26.0},
	"Renard": {"ha": Vector3(0.050, 0.28, 0.175), "ka": Vector3(0.048, 0.150, 0.180), "fa": Vector3(0.048, 0, 0.175), "hb": Vector3(0.052, 0.30, -0.205), "kb": Vector3(0.048, 0.165, -0.275), "fb": Vector3(0.048, 0, -0.245), "duty": 0.14, "emax": 0.26, "leve": 0.11, "bond": 0.055, "nuque": Vector3(0, 0.37, 0.19), "broute": 0.85, "v": 8.0, "t": 1.05, "peur": 24.0},
	"Lievre": {"ha": Vector3(0.036, 0.165, 0.095), "ka": Vector3(0.034, 0.090, 0.085), "fa": Vector3(0.034, 0, 0.105), "hb": Vector3(0.052, 0.185, -0.105), "kb": Vector3(0.050, 0.085, -0.170), "fb": Vector3(0.050, 0, -0.120), "duty": 0.10, "emax": 0.19, "leve": 0.07, "bond": 0.085, "off": Vector4(0.45, 0.56, 0.0, 0.04), "nuque": Vector3(0, 0.23, 0.08), "broute": 0.35, "v": 9.0, "t": 1.0, "peur": 18.0}}
const LOIN := {"Bouquetin": 420.0, "Chamois": 420.0, "Renard": 260.0, "Lievre": 200.0}
const REACTION := 11.0           # changement de vitesse (m/s²)
var hf: HeightField
var forest: Forest
var rocks: Rocks
var solids: Solids
var mask: Mask
var troupes := []                # {c, mm, l : bêtes}
var _kit := {}
var _mats := {}
var _t := 0.0

static func est(nom: String) -> bool: return nom.get_slice("_", 0) in ["Bouquetin", "Chamois", "Renard", "Lievre"]

func _init(h: HeightField) -> void:
	hf = h; var g: Node3D = load("res://models/betes.glb").instantiate()
	for mi in g.find_children("*", "MeshInstance3D", true, false): _kit[String(mi.name)] = mi.mesh
	g.free()
	for s in SORTES:
		var m := ShaderMaterial.new(); m.shader = load("res://shaders/bete.gdshader")
		for k in ["ha", "ka", "fa", "hb", "kb", "fb", "duty", "emax", "leve", "bond", "nuque", "broute", "off"]: if SORTES[s].has(k): m.set_shader_parameter(k, SORTES[s][k])
		_mats[s] = m

## liste : [modèle, x, z, cap, taille] (data/monde.json)
func ajoute(liste: Array) -> void:
	var par_modele := {}
	for q in liste:
		var b: String = q[0].get_slice("_", 0); var modele := "Etagne" if b == "Bouquetin" and (q[0].ends_with("_1") or q[4] < 0.75) else b
		if not par_modele.has(modele): par_modele[modele] = []
		par_modele[modele].append(q)
	var membres := []
	for modele in par_modele:
		var l: Array = par_modele[modele]; var b: String = l[0][0].get_slice("_", 0); var sorte: String = "Bouquetin" if b in ["Bouquetin", "Chamois"] else b; var c := Vector3(l[0][1], hf.height(l[0][1], l[0][2]), l[0][2])
		var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_custom_data = true; mm.mesh = _kit[modele]; mm.instance_count = l.size()
		var mi := MultiMeshInstance3D.new(); mi.multimesh = mm; mi.material_override = _mats[sorte]; mi.position = c; mi.visibility_range_end = LOIN[b]; mi.custom_aabb = AABB(Vector3(-190, -120, -190), Vector3(380, 240, 380)); add_child(mi)      # elles courent hors de leur boîte d'origine
		for i in l.size():
			var q: Array = l[i]; membres.append({"mm": mm, "i": i, "c": c, "k": b, "o": SORTES[sorte], "s": float(q[4]) * SORTES[sorte].t * (0.84 if b == "Chamois" else 1.0), "p": Vector3(q[1], 0, q[2]), "home": Vector2(q[1], q[2]), "yaw": float(q[3]), "cap": float(q[3]), "v": 0.0, "ph": fmod((q[1] + q[2]) * 0.37, 1.0), "bas": 0.0, "vu": 0.0, "fuite": 0.0, "alerte": -1.0, "choix": 0.0})
	var o := Vector3.ZERO
	for b in membres: o += b.p / membres.size()
	troupes.append({"c": Vector2(o.x, o.z), "l": membres})

## une fois tout le décor en place : personne dans un sapin, un rocher, un mur
func installe(f: Forest, r: Rocks, s: Solids, m: Mask) -> void:
	forest = f; rocks = r; solids = s; mask = m
	for t in troupes:
		for b in t.l:
			var p := Vector2(b.p.x, b.p.z); var best := p; var ok := false
			for k in 160:
				var q := p + Vector2.from_angle(k * 2.4) * sqrt(k) * 1.1
				if not libre(q.x, q.y, 0.9 * b.s, 0.80): continue
				ok = true
				for a in t.l: if a.has("la") and Vector2(a.p.x, a.p.z).distance_to(q) < 1.3 * maxf(a.s, b.s) + 0.3: ok = false; break
				if ok: best = q; break
			b.p = Vector3(best.x, 0, best.y); b.home = best; b.la = ok; _pose(b)

## la place est-elle libre pour une bête de demi-longueur r ? raide : pente la plus forte (composante verticale de la normale)
func libre(x: float, z: float, r: float, raide := 0.62) -> bool:
	if not hf.inside(x, z, Skier.EDGE + 5.0) or mask.building(x, z) > 0.05 or hf.normal(x, z).y < raide: return false
	var t := forest.nearest(x, z, 4.0); if t.i >= 0 and t.d < t.rad + r * 0.8: return false
	var y := hf.height(x, z)
	if not solids.near(x, z): return true
	return rocks.probe(Vector3(x, y + 0.45, z), r + 0.15) == Vector3.ZERO and rocks.top(x, z, y + 3.0) < y + 0.03 and rocks.heap(x, z) < y + 0.12 and solids.cliff(x, z) < y + 0.05 and solids.wall(Vector2(x, z), r + 0.2, y + 0.1, y + 1.5).is_empty()

func step(dt: float, p: Vector3, v: Vector3 = Vector3.ZERO) -> void:
	_t += dt; var at := Vector2(p.x, p.z)
	for t in troupes:
		if absf(t.c.x - at.x) > 330.0 or absf(t.c.y - at.y) > 330.0: continue
		for b in t.l: _vit(b, dt, p, v)

func _vit(b: Dictionary, dt: float, p: Vector3, v: Vector3) -> void:
	var o := Vector2(b.p.x - p.x, b.p.z - p.z); var d := o.length()
	if b.fuite <= 0.0 and b.v <= 0.0:
		if d > 150.0: return
		var peur: float = b.o.peur + 0.35 * v.length()
		if d < peur and b.alerte < 0.0: b.alerte = 0.10 + 0.45 * fmod(b.ph * 7.0, 1.0) * clampf(d / peur, 0.3, 1.0)
		if b.alerte >= 0.0:
			b.alerte -= dt
			if b.alerte < 0.0: b.alerte = -1.0; b.fuite = 4.0 + 2.0 * fmod(b.ph * 5.0, 1.0); b.cap = b.yaw; b.choix = 0.0
		# tête : elle broute par moments, se redresse et suit le skieur des yeux dès qu'il approche
		var eveil: bool = d < b.o.peur * 2.4; var bas: float = smoothstep(-0.1, 0.35, sin(_t * 0.23 + b.ph * 6.28) + 0.25 * sin(_t * 0.61 + b.ph * 17.0)) if not eveil else 0.0
		var vu: float = clampf(wrapf(atan2(-o.x, -o.y) - b.yaw, -PI, PI), -1.15, 1.15) if eveil else 0.35 * sin(_t * 0.4 + b.ph * 11.0) * (1.0 - bas)
		b.bas = move_toward(b.bas, bas, dt * (3.0 if eveil else 0.9)); b.vu = lerpf(b.vu, vu, 1.0 - exp(-dt * 4.0)); _pose(b); return
	b.fuite = maxf(0.0, b.fuite - dt); b.bas = move_toward(b.bas, 0.0, dt * 5.0); b.vu = move_toward(b.vu, 0.0, dt * 6.0)
	if b.fuite > 0.0 and b.fuite < 0.8 and d < b.o.peur * 1.3: b.fuite = 1.2                      # il est encore sur ses talons
	b.choix -= dt
	if b.choix <= 0.0: b.choix = 0.18; b.cap = _cherche(b, o / maxf(d, 0.01))
	b.yaw += clampf(wrapf(b.cap - b.yaw, -PI, PI), -5.0 * dt, 5.0 * dt)
	var vise: float = b.o.v * sqrt(b.s) * clampf(1.25 - absf(wrapf(b.cap - b.yaw, -PI, PI)), 0.25, 1.0) if b.fuite > 0.0 else 0.0
	b.v = move_toward(b.v, vise, dt * (REACTION if vise > b.v else REACTION * 0.6))
	var q := Vector3(b.p.x + sin(b.yaw) * b.v * dt, 0, b.p.z + cos(b.yaw) * b.v * dt)
	if libre(q.x, q.z, 0.35 * b.s, 0.45): b.p = q
	elif b.v > 0.0: b.v = maxf(0.0, b.v - 40.0 * dt); b.choix = minf(b.choix, 0.03)                 # il pile, puis repart d'un autre côté
	if b.v > 0.0: b.ph = fmod(b.ph + b.v * dt * b.o.duty / (_appui(b) * b.s), 1.0)
	_pose(b)

func _appui(b: Dictionary) -> float: return b.o.emax * maxf(0.02, minf(1.0, b.v / 2.5))

## meilleur cap : loin du skieur, sans détour brusque, passage libre devant, pas droit dans la pente
func _cherche(b: Dictionary, loin: Vector2) -> float:
	var best := -1e9; var cap: float = b.cap; var y := hf.height(b.p.x, b.p.z); var chez := Vector2(b.p.x, b.p.z) - (b.home as Vector2)
	for k in 9:
		var a: float = b.yaw + (k - 4) * 0.55; var d := Vector2(sin(a), cos(a)); var s := d.dot(loin) * 1.2 - absf(k - 4) * 0.07 - d.dot(chez) * maxf(0.0, chez.length() - 90.0) * 0.03
		for m: float in [1.2, 3.0, 5.5, 9.0]:
			if not libre(b.p.x + d.x * m, b.p.z + d.y * m, 0.55 * b.s): s -= 6.0 / m; break
		s -= absf(hf.height(b.p.x + d.x * 9.0, b.p.z + d.y * 9.0) - y) / 9.0 * 0.9
		if s > best: best = s; cap = a
	return cap

## corps au-dessus de ses quatre sabots : hauteur moyenne et pente sous eux
func _pose(b: Dictionary) -> void:
	var s: float = b.s; var f := Vector2(sin(b.yaw), cos(b.yaw)); var l := Vector2(f.y, -f.x); var xs: float = b.o.fa.x * s; var za: float = b.o.fa.z * s; var zb: float = b.o.fb.z * s; var at := Vector2(b.p.x, b.p.z)
	var h := func(x: float, z: float) -> float: var q := at + l * x + f * z; return hf.height(q.x, q.y)
	var ag: float = h.call(xs, za); var ad: float = h.call(-xs, za); var bg: float = h.call(xs, zb); var bd: float = h.call(-xs, zb)
	var gz := clampf((ag + ad - bg - bd) * 0.5 / (za - zb), -1.2, 1.2); var gx := clampf((ag - ad + bg - bd) * 0.25 / xs, -1.2, 1.2); b.gx = gx; b.gz = gz; b.p.y = (ag + ad + bg + bd) * 0.25 - gz * (za + zb) * 0.5 - 0.015
	var mm: MultiMesh = b.mm; mm.set_instance_transform(b.i, Transform3D(Basis(Vector3.UP, b.yaw).scaled(Vector3.ONE * s), b.p - b.c))
	mm.set_instance_custom_data(b.i, Color(floorf(b.bas * 16.0) + minf(b.ph, 0.999), _appui(b) if b.v > 0.0 else -2.0 - b.vu, gx, gz))
