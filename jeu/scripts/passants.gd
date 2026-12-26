## Les gens à pied et à l'arrêt : passants, groupes qui discutent, terrasses, files de télésiège, skieurs qui déchaussent ou qui soufflent au bord d'une piste.
## Même corps que les autres skieurs (data/foule.bin) ; les mouvements sont lus par la carte graphique dans data/passants.bin (tools/make_passants.py) : quelqu'un d'immobile ne coûte rien au processeur.
## Où ils sont et par où ils passent : data/gens.json (tools/place_gens.gd). Créé et mis à jour par crowd.gd.
class_name Passants
extends Node3D

const PAS := 1.22                # mètres par cycle de marche (tools/bake_passants.gd, L_MARCHE)
const COTE := 0.46               # et de pas de côté
const PATINE := 0.95             # vitesse d'un pas glissé dans la file (m/s)
const RECUL := 0.30              # en déchaussant, il finit 30 cm derrière sa place
const PORTEE := 380.0            # au-delà, personne (raccourci avec le décor, voir _ech)
const FONDU := 1.4               # secondes pour apparaître ou s'effacer, quand il le faut sous les yeux du joueur
const SURF_RECUL := 0.36         # un snowboardeur finit 36 cm côté talons, un quart de tour plus loin (tools/bake_surf.gd)
static var clips := {}           # nom -> [première ligne, images, durée]
static var clips_surf := {}      # ceux des snowboardeurs (data/surf_mouv.bin) : mêmes noms, et assis_neige
static var _mod := [[], [], []]     # skieur, snowboardeur regular, goofy : trois maillages chacun
static var _mats := [[], [], []]
static var _fondus := [[], [], []]

class Un:
	var n: MeshInstance3D
	var pieces: Array = []       # ses trois maillages
	var i := 0                   # tenue
	var surf := 0                # snowboardeur : 1 regular, 2 goofy
	var assis := false           # il souffle assis dans la neige
	var id := 0
	var etat := "la"             # la, marche, arret, patine, attend, dechausse, siege, souffle, tombe
	var t := 0.0
	var pos := Vector3.ZERO
	var yaw := 0.0
	var vel := Vector3.ZERO
	var clip := ""
	var a := Vector4(0, 1, 1, 0)
	var b := Vector4(0, 1, 1, 0)
	var mele := 0.0
	var dmele := 0.0
	var tete := 0.0
	var tete_v := 0.0
	var curieux := true
	var f := 1.0                 # part visible
	var but := 1.0               # ce qu'elle doit devenir (0 : il s'en va)
	var fin := false             # une fois effacé, il est retiré
	var size := 1.0
	var spec = null              # d'où il vient (gens.json), null : un skieur arrivé en bas
	var fixe := ""               # ce qu'il fait quand rien ne le dérange
	var pts := PackedVector2Array()
	var cum := PackedFloat32Array()
	var tour := false            # chemin fermé
	var s := 0.0
	var v := 0.0
	var allure := 1.05
	var porte := false
	var halte := 20.0            # secondes avant la prochaine pause
	var cote := 0.0              # écart à son chemin, pour laisser passer
	var va := 0.0                # écart voulu, pour contourner quelqu'un d'arrêté
	var va_t := 0.0
	var file := -1
	var file_v := -1             # file pleine : il attend à côté
	var rang := 0
	var pente := 0.0             # pente du quai sous ses skis, mesurée une image sur quatre
	var pente_v := 0.0
	var pente_n := 0
	var ligne := {}
	var siege := -1
	var px := 0.0
	var fuite := Vector2.ZERO    # pas de côté en cours
	var fuite_t := 0.0
	var chez := Vector2.INF      # sa place, où il revient
	var cap := 0.0
	var skieur = null            # le skieur de crowd.gd qui souffle au bord et repartira
	var ft := 0.0
	var fv := Vector3.ZERO
	var calm := 0.0
	var side := 1.0
	var spin := 0.0
	var cool := 0.0
	var calme := false
	var du := 0.0                # temps pas encore calculé
	var skis := false            # skis aux pieds : posé sur la pente, pas debout à la verticale

var hf: HeightField
var station: Station
var crowd: Crowd
var gens := {}                   # data/gens.json
var actifs: Array[Un] = []
var heure := 0.0
var few := 1.0
var _specs := []                 # [place, sorte, données, déjà là]
var _files := {}                 # file -> [Un] dans l'ordre
var _rng := RandomNumberGenerator.new()
var _tour := 0
var _elan := Vector3.ZERO
var _me := Vector3.ZERO
var _n := 0
var _siege_t := {}

func _init(c: Crowd) -> void:
	crowd = c; hf = c.hf; station = c.station_; _rng.seed = 9; charge()
	gens = donnees(); var k := 0
	for g in gens.groupes: _specs.append([Vector2(g[0][0], g[0][1]), "groupe", g, []])
	for e in [["assis", "assis"], ["fixations", "chausse"], ["attente", "debout_skis"]]:
		for q in gens[e[0]]: _specs.append([Vector2(q[0], q[1]), e[1], q, []])
	for q in gens.boucles:
		var pts := PackedVector2Array(); for i in range(0, q.pts.size(), 2): pts.append(Vector2(q.pts[i], q.pts[i + 1]))
		q.p = pts; q.c = _cumul(pts, true); var box := Rect2(pts[0], Vector2.ZERO); for p in pts: box = box.expand(p)
		_specs.append([box.get_center(), "boucle", q, []])
	for i in gens.files.size(): var q: Array = gens.files[i].place[0]; _specs.append([Vector2(q[0], q[1]), "file", i, []]); _files[i] = []
	for s in _specs: k += 1; s.append(k)
	for q in 3:                                              # les matières jamais vues au départ prêtes d'avance : pas d'à-coup la première fois
		var mi := MeshInstance3D.new(); mi.mesh = (Crowd.corps_de(0) if q == 0 else _mod[0])[2]; mi.material_override = [Crowd.fondus()[2], _fondus[0][2], null][q]; mi.position = Vector3(0, -500, 0); mi.scale = Vector3.ONE * 0.01; mi.ignore_occlusion_culling = true; mi.extra_cull_margin = 16000.0
		if q < 2: mi.set_instance_shader_parameter("fondu", 0.5)
		_prets.append(mi); add_child(mi)
var _prets := []

static func charge() -> void:
	if _mod[0].is_empty(): _charge("res://data/passants.bin", clips, [0]); _charge("res://data/surf_mouv.bin", clips_surf, [1, 2])
static func _charge(nom: String, l: Dictionary, sortes: Array) -> void:
	var f := FileAccess.open(nom, FileAccess.READ); var skin := []
	for q in f.get_32(): var n := f.get_32(); skin.append([f.get_buffer(n * 4), f.get_buffer(n * 4)])
	var w := f.get_32(); var h := f.get_32(); var tex := ImageTexture.create_from_image(Image.create_from_data(w, h, false, Image.FORMAT_RGBAH, f.get_buffer(w * h * 8))); var j: Dictionary = JSON.parse_string(f.get_buffer(f.get_32()).get_string_from_utf8())
	for c in j.clips: l[c.nom] = [float(c.ligne), float(c.images), float(c.duree)]
	for e in sortes: _mod[e] = Crowd.load_models(skin, e); for q in 3:
		var m: ShaderMaterial = _mod[e][q].surface_get_material(0); m.set_shader_parameter("mouv", tex); m.set_shader_parameter("cou", Vector3(j.cou[0], j.cou[1], j.cou[2])); m.set_shader_parameter("nos", 4 if q == 0 else 2)
		var d: ShaderMaterial = m.duplicate(); d.shader = load("res://shaders/passants_fondu.gdshader"); _mats[e].append(m); _fondus[e].append(d)

## data/gens.json ; rien du tout avant le premier passage de tools/place_gens.gd
static func donnees() -> Dictionary:
	var o = JSON.parse_string(FileAccess.get_file_as_string("res://data/gens.json")) if FileAccess.file_exists("res://data/gens.json") else null
	return o if o != null else {"pistes": [], "files": [], "boucles": [], "groupes": [], "assis": [], "fixations": [], "attente": []}

static func _cumul(p: PackedVector2Array, tour: bool) -> PackedFloat32Array:
	var o := PackedFloat32Array([0.0])
	for i in range(1, p.size() + (1 if tour else 0)): o.append(o[-1] + p[i - 1].distance_to(p[i % p.size()]))
	return o

# ------------------------------------------------------------------ création, mouvements
func _ech() -> float: return crowd.who[0].n.visibility_range_end / Crowd.NEAR      # la qualité raccourcit les distances d'affichage (Aisance.reach)
func portee() -> float: return PORTEE * _ech()

func cree(i: int, pos: Vector3, yaw: float, clip: String, sec := false, surf := 0) -> Un:
	if i >= 24:                                              # pas deux fois la même tenue côte à côte
		var pris := {}
		for o in actifs: if o.pos.distance_squared_to(pos) < 400.0: pris[(o.i * 5 + o.i / 11) % Crowd.DRESS.size()] = 1
		for k in 11: if not pris.has(((i + k) * 5 + (i + k) / 11) % Crowd.DRESS.size()): i += k; break
	var u := Un.new(); u.i = i; u.surf = surf; _n += 1; u.id = crowd.nouveau(); u.n = Crowd.figure(i, 12.0, 40.0, PORTEE + 40.0, _mod[surf], surf); u.pieces = [u.n] + u.n.get_children(); var e := _ech()
	for q: MeshInstance3D in u.pieces: q.set_meta("fin", Vector2(q.visibility_range_begin, q.visibility_range_end)); q.visibility_range_begin *= e; q.visibility_range_end *= e
	u.size = 0.70 if i % 9 == 4 else 0.94 + 0.03 * (i * 7 % 5); u.pos = pos; u.yaw = yaw; u.cap = yaw; u.chez = Vector2(pos.x, pos.z); u.curieux = i % 4 != 3; add_child(u.n); actifs.append(u); joue(u, clip, 0.0)
	if not sec and crowd.vu(pos): u.f = 0.0; _voile(u)
	_pose(u); return u

func _ote(u: Un) -> void:
	for l in _files.values(): l.erase(u)
	if u.skieur != null: u.skieur.arret = null; u.skieur.path = -1
	u.n.queue_free(); actifs.erase(u)
	if u.spec != null: u.spec[3].erase(u)

static func _clip(u: Un, nom: String) -> Array: return clips[nom] if u.surf == 0 else clips_surf[nom if clips_surf.has(nom) else ("marche_porte" if nom == "marche" else "debout_porte")]
## comment il attend, skis ou planche aux pieds
func _repos(u: Un) -> String: return "assis_neige" if u.assis and u.file < 0 and u.file_v < 0 else "debout_skis"
func _met(u: Un, k: String, v) -> void: for q: MeshInstance3D in u.pieces: q.set_instance_shader_parameter(k, v)

## change de mouvement en douceur ; phase < 0 : au hasard ; tours : durée d'un tour (0 : celle du mouvement, négative : à l'envers)
func joue(u: Un, nom: String, fondu := 0.35, phase := -1.0, duree := 0.0) -> void:
	u.calme = false
	if u.clip == nom and duree == 0.0: return
	if u.dmele != 0.0: u.a = u.b; u.dmele = 0.0      # le précédent n'était pas fini : on part de lui
	var c := _clip(u, nom); var d: float = duree if duree != 0.0 else c[2]; var v := Vector4(c[0], c[1], d, fposmod((_rng.randf() if phase < 0.0 else phase) - heure / d, 1.0))
	u.clip = nom
	if fondu <= 0.0: u.a = v; u.mele = 0.0; _met(u, "clip_a", u.a)
	else: _met(u, "clip_a", u.a); u.b = v; u.mele = 0.0; u.dmele = 1.0 / fondu; _met(u, "clip_b", v)
	_geste(u)

func _geste(u: Un) -> void: _met(u, "geste", Vector4(smoothstep(0.0, 1.0, u.mele), u.tete, 0.0, 0.0))

## matière à trame, seulement le temps d'apparaître ou de s'effacer
func _voile(u: Un) -> void:
	var on := u.f < 1.0
	for q in 3: (u.pieces[q] as MeshInstance3D).material_override = _fondus[u.surf][q] if on else null
	if on: _met(u, "fondu", u.f)

func _sol(u: Un, x: float, z: float) -> float: return _sol_quai(x, z) if u.file >= 0 and crowd.solids != null else hf.height(x, z)
func _sol_quai(x: float, z: float) -> float: var y := hf.height(x, z); return maxf(y, crowd.solids.ground(x, z, y + 3.8)[0])

func _pose(u: Un) -> void:
	if u.etat == "siege": return
	var up := Vector3.UP; var f := Vector3(sin(u.yaw), 0, cos(u.yaw))
	if u.skis:
		if u.file >= 0:
			if u.pente_n % 4 == 0 or u.etat != "patine": u.pente_v = _sol(u, u.pos.x + f.x * 0.5, u.pos.z + f.z * 0.5) - _sol(u, u.pos.x - f.x * 0.5, u.pos.z - f.z * 0.5)
			u.pente = lerpf(u.pente, u.pente_v, 0.25) if u.pente_n > 0 and u.etat == "patine" else u.pente_v
			u.pente_n += 1; up = (Vector3(0, 1, 0) - f * u.pente).normalized()
		else: up = hf.normal(u.pos.x, u.pos.z, 1.0)
		f = (f - up * f.dot(up)).normalized()
	u.n.transform = Transform3D(Basis(up.cross(f), up, f).scaled_local(Vector3.ONE * u.size), u.pos + up * 0.005)

# ------------------------------------------------------------------ qui est là
func _voisins(me: Vector3, coupe: bool) -> void:
	var R := portee(); var q := Vector2(me.x, me.z); var n := _specs.size(); var part := n if coupe else ceili(n / (32.0 if crowd.pas > 0.05 else 12.0))      # un douzième des lieux par image (un trente-deuxième en Très légère), et une arrivée au plus
	for i in part:
		_tete_l = (_tete_l + 1) % n if n > 0 else 0; var s: Array = _specs[_tete_l]
		var renfort: bool = s[1] == "file" and _files[s[2]].size() < 2      # la file s'est vidée : d'autres arrivent, quand personne ne regarde
		if not s[3].is_empty() and not renfort: continue
		if (s[0] as Vector2).distance_squared_to(q) > pow(R + (45.0 if s[1] == "boucle" else 0.0) - 6.0, 2.0) or not _garde(s): continue
		if not coupe and (s[0] as Vector2).distance_squared_to(q) < pow(R - 25.0, 2.0) and crowd.vu(Vector3(s[0].x, hf.height(s[0].x, s[0].y), s[0].y)): continue
		_installe(s, coupe)
		if not coupe: break
	for i in range(actifs.size() - 1, -1, -1):
		if not coupe and (_tour + i) % 16 != 0: continue
		var u := actifs[i]; if u.but <= 0.0: continue
		var d := u.pos.distance_to(me)
		if u.spec != null and not _garde(u.spec) and not crowd.vu(u.pos): _parti(u)
		elif d > R + 2.0 and (d > R + 60.0 or u.spec == null or u.spec[1] != "boucle"): _parti(u)
		elif u.spec == null and u.skieur == null and u.etat in ["marche", "attend", "souffle", "siege", "arret"] and u.t > 3.0 and d > 30.0 and (not crowd.vu(u.pos) or u.etat == "souffle" and u.t > 30.0 and d > 110.0): _parti(u)      # il a fini sa journée : il s'en va quand personne ne regarde
var _tete_l := 0

## moins de monde quand la qualité baisse ; les files restent, plus courtes
func _garde(s: Array) -> bool: return few >= 1.0 or s[1] == "file" or hash(s[4]) % 100 < few * 100.0

func _parti(u: Un) -> void:
	if u.fin: return
	u.calme = false
	u.fin = true; u.but = 0.0
	if not crowd.vu(u.pos): u.f = 0.0

func _installe(s: Array, coupe: bool) -> void:
	match s[1]:
		"groupe":
			for i in s[2].size():
				var q: Array = s[2][i]; var u := cree(24 + s[4] * 3 + 4 * i, _la(q), q[2], "debout", coupe); u.fixe = "cause"; u.spec = s; u.t = _rng.randf() * 3.0; s[3].append(u)
		"boucle":
			var b: Dictionary = s[2]; var L: float = b.c[-1]
			for i in int(b.n):
				var u := cree(24 + s[4] * 3 + 4 * i, Vector3.ZERO, 0.0, "marche_porte" if b.porte == 1 and i == 0 else "marche", true, Crowd.surfeur(s[4]) if b.porte == 1 and i == 0 else 0); u.spec = s; u.porte = b.porte == 1 and i == 0; u.pts = b.p; u.cum = b.c; u.tour = true; u.etat = "marche"; u.allure = 0.98 + 0.05 * (s[4] % 4); u.v = u.allure; u.s = fposmod(heure * u.allure + s[4] * 17.0 + L * i / b.n, L); u.halte = _rng.randf_range(6.0, 40.0)
				_suit(u, 0.0); joue(u, u.clip, 0.0, -1.0, clips[u.clip][2] * 0.0 + PAS * u.size / u.v); s[3].append(u); _pose(u)
				if not coupe and crowd.vu(u.pos): u.f = 0.0; _voile(u)
		"file":
			var n := 1 + roundi((1 + _rng.randi() % 3) * few)
			for i in range(_files[s[2]].size(), mini(maxi(n, _files[s[2]].size() + 1), gens.files[s[2]].place.size())):
				var q: Array = gens.files[s[2]].place[i]
				if not coupe and occupe(_la(q), 1.2): break
				var u := cree(24 + s[4] * 3 + 4 * (_n % 5), _la(q), q[2], "debout_skis", coupe, Crowd.surfeur(s[4] * 5 + _n)); u.spec = s; u.skis = true; u.file = s[2]; u.rang = i; u.etat = "attend"; u.pos.y = _sol(u, u.pos.x, u.pos.z); _files[s[2]].append(u); s[3].append(u); _pose(u)
		_:
			var q: Array = s[2]; var assis: bool = s[1] == "assis"; var u := cree(24 + s[4] * 3, _la(q), q[2], (["assis", "assis_boit"][int(q[4])] if assis else s[1]), coupe, Crowd.surfeur(s[4]) if s[1] == "debout_skis" else 0); u.fixe = "assis" if assis else s[1]; u.spec = s; u.skis = not assis; s[3].append(u)
			if assis: u.pos.y = q[3] + 0.02; u.size = 1.0
			_pose(u)
func _la(q: Array) -> Vector3: return Vector3(q[0], hf.height(q[0], q[1]) - 0.01, q[1])

# ------------------------------------------------------------------ chaque image
func update(dt: float, me: Vector3, coupe: bool) -> void:
	station.avance = dt                                      # les sièges seront dessinés à cet instant-là
	heure += dt; _tour += 1; _elan = (me - _me) / dt if dt > 0.0 and me.distance_squared_to(_me) < 9.0 else Vector3.ZERO; _me = me
	for e in 3: for q in 3: _mats[e][q].set_shader_parameter("heure", heure); _fondus[e][q].set_shader_parameter("heure", heure)
	if not _prets.is_empty() and _tour > 30: for q in _prets: q.queue_free()
	if _tour > 30: _prets = []
	if coupe: for u: Un in actifs.duplicate(): if u.pos.distance_to(me) > portee() + 2.0 or u.spec == null: _ote(u)
	_voisins(me, coupe)
	_files_t -= dt
	if _files_t <= 0.0:                                      # six fois par seconde suffisent
		_files_t = 0.16
		for k in _files: if not _files[k].is_empty(): _file(k)
	var bouge := 2 if crowd.pas > 0.05 else 1
	for i in range(actifs.size() - 1, -1, -1):
		var u := actifs[i]
		if u.calme and (_tour + i) % 8 != 0: continue      # à l'arrêt, au loin : un coup d'œil de temps en temps
		var d2 := u.pos.distance_squared_to(me); u.t += dt * (8.0 if u.calme else 1.0)
		if u.f != u.but:
			u.f = move_toward(u.f, u.but, dt / FONDU); _voile(u)
		if u.f <= 0.0 and u.fin: _ote(u); continue
		if u.dmele > 0.0:
			u.mele += dt * u.dmele
			if u.mele >= 1.0: u.a = u.b; u.mele = 0.0; u.dmele = 0.0; _met(u, "clip_a", u.a)
			_geste(u)
		u.cool -= dt; u.calme = d2 > 900.0 and u.etat == "la" and u.fuite_t <= 0.0 and u.f == u.but and u.dmele == 0.0 and u.tete == 0.0
		if d2 < 196.0 or absf(u.tete) > 0.002: _regarde(u, dt, me, d2)
		if u.etat == "la" and u.fuite_t <= 0.0:              # sur place : tout est dans la carte graphique
			if u.fixe == "cause" and u.t > 0.0 and (_tour + i) % 8 == 0: _cause(u); u.calme = u.calme and u.dmele == 0.0
			if d2 < 36.0: _evite(u, me)
			continue
		if d2 > 3600.0 and u.etat != "siege" and (_tour + i) % (2 * bouge) != 0: u.du += dt; continue
		var plein := dt + u.du; u.du = 0.0; _vit(u, plein, me, d2)      # au-delà de 60 m : un calcul sur deux (sur quatre en Très légère), le temps manqué est rattrapé
	if not _retour.is_empty(): _reviens(dt)

func _vit(u: Un, dt: float, me: Vector3, d2: float) -> void:
	if u.fuite_t > 0.0: _pas_de_cote(u, dt, me); return
	match u.etat:
		"marche":
			if u.va_t > 0.0: u.va_t -= dt; u.cote = move_toward(u.cote, u.va, dt * 0.9)
			elif d2 < 100.0: _croise(u, dt, me)
			else: u.cote = move_toward(u.cote, 0.0, dt * 0.5)
			u.halte -= dt; _suit(u, dt); _pose(u)
			if u.halte <= 0.0 and (u.tour or u.spec == null) and absf(u.cote) < 0.05 and u.v > 0.5: _pause(u, _rng.randf_range(4.0, 11.0))
			if not u.tour and u.s >= u.cum[-1] - 0.05: _rejoint(u)
			if (_tour + u.id) % 8 < 2 and u.etat == "marche" and u.va_t <= 0.0: _derriere(u)
		"arret":
			if d2 < 36.0: _evite(u, me)
			if u.t > u.halte: _repart(u)
		"patine": _patine(u, dt)
		"dechausse":
			if u.t >= _clip(u, "dechausse")[2] - 0.03:
				if u.surf > 0: var st := 1.0 if u.surf == 1 else -1.0; u.pos += Vector3(cos(u.yaw), 0, -sin(u.yaw)) * st * SURF_RECUL * u.size; u.yaw -= st * PI / 2.0; u.cap = u.yaw
				else: u.pos -= Vector3(sin(u.yaw), 0, cos(u.yaw)) * RECUL * u.size
				u.pos.y = hf.height(u.pos.x, u.pos.z) - 0.01; u.skis = false; u.porte = true
				u.dmele = 0.0; u.clip = ""; joue(u, "debout_porte", 0.0, 0.0); _pose(u); u.etat = "arret"; u.t = 0.0; u.halte = 1.2; u.tour = true
		"siege": _monte(u, dt)
		"souffle":
			if u.skieur != null and u.t > u.halte and u.clip != "droit": joue(u, "droit", 1.0 if u.assis else 0.5, 0.0)
			if u.clip == "droit" and u.dmele == 0.0 and u.skieur != null: crowd.rends(u)
		"tombe": _tombe(u, dt)

## quelqu'un d'arrêté juste devant : il attend un peu, il ne passe pas au travers
func _derriere(u: Un) -> void:
	var f := Vector3(sin(u.yaw), 0, cos(u.yaw)); var droit := (_sur(u, u.s + 3.0) - _sur(u, u.s + 2.0)).normalized().dot(Vector2(f.x, f.z)) > 0.93
	for o in actifs:
		if o == u or o.pos.distance_squared_to(u.pos) > 4.0 or o.etat in ["siege", "tombe"]: continue
		var d := o.pos - u.pos; var dev := d.dot(f)
		if dev < 0.15 or absf(d.x * f.z - d.z * f.x) > 0.55: continue
		if o.etat != "marche":                               # il passe à côté, s'il y a la place
			if droit: for e in [-1.1, 1.1] if d.x * f.z - d.z * f.x > 0.0 else [1.1, -1.1]:
				var p: Vector3 = u.pos + d + Vector3(-f.z, 0, f.x) * float(e)
				if crowd.solids.wall(Vector2(p.x, p.z), 0.4, u.pos.y + 0.35, u.pos.y + 1.6).is_empty() and not occupe(p, 0.7, u): u.va = e; u.va_t = 3.2; return
			_pause(u, 2.5); return
		if cos(o.yaw - u.yaw) > 0.3 and o.v < u.v + 0.01 and dev < 1.2: _pause(u, 1.2); return

## avance sur son chemin : il ralentit dans les demi-tours, jamais plus vite que ses pieds
func _suit(u: Un, dt: float) -> void:
	var L := u.cum[-1]; var k := 1.0
	if absf(u.cote) > 0.05:                                  # décalé dans un virage : le tour est plus court ou plus long, les pieds suivent
		var m0 := _sur(u, u.s); var d0 := (m0 - _sur(u, u.s - 0.6)).normalized(); var d1 := (_sur(u, u.s + 0.6) - m0).normalized(); k = clampf(1.0 - d1.dot(Vector2(-d0.y, d0.x)) / 0.6 * u.cote, 0.45, 2.5)
	u.s += u.v * dt / k; u.s = fposmod(u.s, L) if u.tour else minf(u.s, L)
	var p := _sur(u, u.s); var d := _sur(u, u.s + 0.45) - _sur(u, u.s - 0.25); if d.length() < 0.01: d = Vector2(sin(u.yaw), cos(u.yaw))
	d = d.normalized(); p += Vector2(-d.y, d.x) * u.cote; var was := u.pos; var q := Vector2(was.x, was.z)
	if dt > 0.0: p = q + (p - q).limit_length(u.v * 1.25 * dt)      # virage en épingle : il coupe, sans bond
	u.pos = Vector3(p.x, hf.height(p.x, p.y) - 0.012, p.y); u.vel = (u.pos - was) / dt if dt > 0.0 else Vector3.ZERO
	var y := atan2(d.x, d.y); u.yaw = lerp_angle(u.yaw, y, minf(1.0, dt * 7.0)) if dt > 0.0 else y
func _sur(u: Un, s: float) -> Vector2:
	var L := u.cum[-1]; s = fposmod(s, L) if u.tour else clampf(s, 0.0, L); var i := clampi(u.cum.bsearch(s) - 1, 0, u.cum.size() - 2)
	return u.pts[i].lerp(u.pts[(i + 1) % u.pts.size()], (s - u.cum[i]) / maxf(0.001, u.cum[i + 1] - u.cum[i]))

func _pause(u: Un, sec: float) -> void:
	u.etat = "arret"; u.t = 0.0; u.halte = sec; u.v = 0.0; u.vel = Vector3.ZERO; joue(u, "debout_porte" if u.porte else "debout", 0.45)
func _repart(u: Un) -> void:
	if u.spec != null and u.spec[1] == "boucle":            # quelqu'un juste devant : il attend encore
		for o: Un in u.spec[3]: if o != u and fposmod(o.s - u.s, u.cum[-1]) < 2.2: u.t = u.halte - 1.0; return
	if u.pts.is_empty(): u.halte = 1e9; return
	if Vector2(u.pos.x, u.pos.z).distance_to(_sur(u, u.s)) > 0.5: _raccorde(u)
	u.etat = "marche"; u.t = 0.0; u.halte = _rng.randf_range(18.0, 60.0); u.v = u.allure; u.clip = ""; joue(u, "marche_porte" if u.porte else "marche", 0.4, 0.0, PAS * u.size / u.v)

## un skieur arrivé au bas de la piste rejoint à pied le chemin des passants, puis le suit
func _raccorde(u: Un) -> void:
	var a := Vector2(u.pos.x, u.pos.z); var b := _sur(u, u.s); u.set_meta("apres", [u.pts, u.cum, u.s, u.tour]); u.pts = PackedVector2Array([a, a.lerp(b, 0.5), b]); u.cum = _cumul(u.pts, false); u.s = 0.0; u.tour = false
func _rejoint(u: Un) -> void:
	if not u.has_meta("apres"): _pause(u, 1e9); return
	var a: Array = u.get_meta("apres"); u.remove_meta("apres"); u.pts = a[0]; u.cum = a[1]; u.s = a[2]; u.tour = a[3]

## conversation : l'un parle, les autres écoutent, puis la parole tourne
func _cause(u: Un) -> void:
	var g: Array = u.spec[3]; var n := g.size(); var k := g.find(u); var T := 7.0; var tour := int((heure + u.spec[4] * 3.7) / T); var qui := hash(tour * 31 + u.spec[4]) % maxi(1, n); var h := hash(tour * 17 + k * 5 + u.spec[4])
	var veut: String = "parle" if k == qui else (["ecoute", "rit", "debout", "ecoute"][h % 4] if n > 1 else "debout")
	if veut != u.clip: joue(u, veut, 0.7, 0.0 if veut in ["parle", "rit"] else -1.0); u.t = -0.3 * (h % 7)
	else: u.t = -1.0

## il suit des yeux celui qui passe tout près
func _regarde(u: Un, dt: float, me: Vector3, d2: float) -> void:
	var a := 0.0
	if d2 < 110.0 and u.curieux and u.etat != "dechausse" and u.etat != "tombe" and u.clip != "chausse":
		a = wrapf(atan2(me.x - u.pos.x, me.z - u.pos.z) - u.yaw + (0.0 if u.clip != "assis_neige" else PI / 2.0 if u.surf == 1 else -PI / 2.0), -PI, PI)
		a = 0.0 if absf(a) > 2.1 else clampf(a, -1.05, 1.05) * smoothstep(110.0, 60.0, d2)
	u.tete_v += ((a - u.tete) * 42.0 - u.tete_v * 12.0) * minf(dt, 0.05); var av := u.tete; u.tete += u.tete_v * minf(dt, 0.05)
	if a == 0.0 and absf(u.tete) < 0.003: u.tete = 0.0; u.tete_v = 0.0
	if absf(u.tete - av) > 0.0004 or u.tete == 0.0 and av != 0.0: _geste(u)

## quelqu'un lui fonce dessus : un ou deux pas de côté, puis il revient à sa place
func _evite(u: Un, me: Vector3) -> void:
	if u.skis or u.fixe == "assis" or u.fuite_t > 0.0 or u.clip == "chausse" or absf(me.y - u.pos.y) > 2.5: return
	var o := Vector2(u.pos.x - me.x, u.pos.z - me.z); var v := Vector2(_elan.x, _elan.z); var sp := v.length(); var d := o.length(); var c := Vector2.ZERO
	if sp > 0.6:
		var f := v / sp; var le := o.dot(f); var lat := f.cross(o)
		if le > 0.0 and le < 0.6 + sp * 1.3 and absf(lat) < 1.0: c = Vector2(-f.y, f.x) * (signf(lat) if absf(lat) > 0.05 else 1.0)
	if c == Vector2.ZERO and d < 0.95 and d > 0.01: c = o / d
	if c == Vector2.ZERO: return
	for e in [c, -c]:                                        # du côté libre
		var p: Vector2 = Vector2(u.pos.x, u.pos.z) + e * 1.1; var y := hf.height(p.x, p.y)
		if crowd.solids.wall(p, 0.4, y + 0.3, y + 1.6).is_empty() and absf(y - u.pos.y) < 0.5: u.fuite = e; u.fuite_t = 0.9; u.set_meta("vers", 1.0); _cap_cote(u); return

func _cap_cote(u: Un) -> void:                               # il pivote le moins possible pour partir de côté
	var a := atan2(u.fuite.x, u.fuite.y) - PI / 2.0; var g := wrapf(a - u.yaw, -PI, PI); var d := wrapf(a + PI - u.yaw, -PI, PI); var gauche := absf(g) <= absf(d)
	u.set_meta("cap", u.yaw + clampf(g if gauche else d, -0.9, 0.9)); var v := 1.25 if float(u.get_meta("vers")) > 0.0 else 0.6; u.clip = ""; joue(u, "ecart", 0.14, 0.0, (1.0 if gauche else -1.0) * COTE * u.size / v)
func _pas_de_cote(u: Un, dt: float, me: Vector3) -> void:
	var aller: bool = float(u.get_meta("vers")) > 0.0; u.fuite_t -= dt; u.yaw = lerp_angle(u.yaw, float(u.get_meta("cap")), minf(1.0, dt * 8.0))
	var p := Vector2(u.pos.x, u.pos.z) + u.fuite * (1.25 if aller else 0.6) * dt; u.pos = Vector3(p.x, hf.height(p.x, p.y) - 0.01, p.y); _pose(u)
	if u.fuite_t > 0.0: return
	u.fuite_t = 0.0; joue(u, "debout_porte" if u.porte else "debout", 0.3)
	if aller: u.etat = "la" if u.etat != "arret" else "arret"; u.t = -2.5; _retour[u.id] = [u, 2.6]
	else: u.yaw = lerp_angle(u.yaw, u.cap, 0.0)
var _retour := {}

## revenir à sa place une fois le joueur passé
func _reviens(dt: float) -> void:
	for k in _retour.keys():
		var u: Un = _retour[k][0]; _retour[k][1] -= dt
		if not actifs.has(u) or u.etat not in ["la", "arret"]: _retour.erase(k); continue
		if u.fuite_t > 0.0 or _retour[k][1] > 0.0: continue
		if u.pos.distance_to(_me) < 4.5: _retour[k][1] = 0.5; continue
		var d := u.chez - Vector2(u.pos.x, u.pos.z)
		if u.etat == "arret" or d.length() < 0.12:
			var e := wrapf(u.cap - u.yaw, -PI, PI) if u.etat == "la" else 0.0
			if absf(e) > 0.06:
				if u.clip != "pietine": joue(u, "pietine", 0.2, 0.0)
				u.yaw += clampf(e, -1.6 * dt, 1.6 * dt); _pose(u); continue
			if u.clip == "pietine": joue(u, "debout", 0.3)
			_retour.erase(k); continue
		u.fuite = d.normalized(); u.fuite_t = d.length() / 0.6; u.set_meta("vers", -1.0); _cap_cote(u); _retour[k][1] = 0.1

## un passant laisse passer le joueur : il se décale sur son chemin, ou s'arrête si c'est bouché
func _croise(u: Un, dt: float, me: Vector3) -> void:
	var f := Vector2(sin(u.yaw), cos(u.yaw)); var g := Vector2(-f.y, f.x); var c := _sur(u, u.s); var o := Vector2(me.x - u.pos.x, me.z - u.pos.z); var le := o.dot(f); var va := 0.0; var dg := _sur(u, u.s + 0.45) - _sur(u, u.s - 0.25); g = Vector2(-dg.y, dg.x).normalized()
	var v := Vector2(_elan.x, _elan.z); var t := 0.0 if v.length() < 0.5 else clampf(-(o.dot(v - f * u.v)) / maxf(0.1, (v - f * u.v).length_squared()), 0.0, 2.0); var pres := o + (v - f * u.v) * t      # au plus près, dans deux secondes au plus
	if (le > -0.4 and le < 4.0 or t > 0.0) and pres.length() < 1.15:
		var lat: float = (Vector2(me.x, me.z) + v * t - c).dot(g); va = lat - 1.25 if u.cote <= lat else lat + 1.25; va = clampf(va, -1.5, 1.5)
		var p: Vector2 = c + g * va; var y := hf.height(p.x, p.y)
		if not crowd.solids.wall(p, 0.35, y + 0.3, y + 1.6).is_empty() or absf(va - lat) < 0.9:
			if le > 0.0 and le < 1.6: _pause(u, 1.5); return
			va = u.cote
	u.cote = move_toward(u.cote, va, dt * (0.9 if va != 0.0 else 0.4))

# ------------------------------------------------------------------ file du télésiège
## la file avance d'une place quand le premier s'est assis ; elle laisse le quai au joueur s'il est tout près
var _files_t := 0.0
func _file(k: int) -> void:
	var q: Array = _files[k]; var f: Dictionary = gens.files[k]
	for i in q.size():
		var u: Un = q[i]
		if u.rang != i and u.etat == "attend" and u.t > 0.5 + 0.35 * i:
			_va(u, f.place[i], f.place[-1] if u.rang < 0 else []); u.rang = i      # un nouveau venu entre par le bout de la file
	if q.size() < f.place.size():                            # il y a de la place : celui qui attendait à côté vient
		for o in actifs: if o.file_v == k and o.etat == "souffle" and o.t > 1.0 and o.but > 0.0 and _degage(o.pos, _la(f.place[-1])): o.file_v = -1; o.file = k; o.rang = -1; o.etat = "attend"; o.t = 0.0; q.append(o); break
	var u: Un = q[0]
	if u.etat != "attend" or u.t < 2.0 or u.f < 1.0: return
	var o := Vector2(f.o[0], f.o[1]); var ax := Vector2(f.f[0], f.f[1]); var l: Dictionary = station.lines[int(f.l)]
	if Vector2(_me.x, _me.z).distance_to(o) < 16.0 or not station.nacelle.is_empty() and is_same(station.nacelle.l, l): return
	# le prochain siège vide : partir à temps pour être sur la ligne quand il arrive
	var but := o + ax * 1.0; var px := 0.0; var w := Vector2(ax.y, -ax.x)
	for n in int(l.places): var e := absf(station.place_x(l, n)); if e < 1.05: px = maxf(px, e)      # la place la plus au bord, encore au-dessus du quai
	if (Vector2(u.pos.x, u.pos.z) - but).dot(w) * px < 0.0: px = -px
	but += w * px; var trajet := Vector2(u.pos.x, u.pos.z).distance_to(but) / PATINE + 0.7; var s1 := _bout(l, but)
	for i in l.n:
		if i % 5 != 4 or station.prise(l, i): continue
		var e := fposmod(s1 - station.abscisse(l, i, s1), l.len) / float(l.speed)
		if e > trajet and e < trajet + 0.35: u.siege = i; u.px = px; u.ligne = l; q.remove_at(0); _va(u, [but.x, but.y, atan2(ax.x, ax.y)]); u.set_meta("s1", s1); return

func _bout(l: Dictionary, p: Vector2) -> float: var a: Vector3 = l.path[0]; var f := Vector2(l.knots[1].x - l.knots[0].x, l.knots[1].z - l.knots[0].z).normalized(); return maxf(0.2, (p - Vector2(a.x, a.z)).dot(f) - Station.PIEDS.z)

func _va(u: Un, place: Array, par := []) -> void:
	var a := Vector2(u.pos.x, u.pos.z); u.pts = PackedVector2Array([a, Vector2(place[0], place[1])]); if not par.is_empty() and par != place: u.pts.insert(1, Vector2(par[0], par[1]))
	u.cum = _cumul(u.pts, false); u.s = 0.0; u.cap = place[2]; u.etat = "patine"; u.t = 0.0; u.v = 0.0; joue(u, "patine", 0.3, 0.05)
func _patine(u: Un, dt: float) -> void:
	var L := u.cum[-1]; u.v = move_toward(u.v, minf(PATINE, 0.25 + (L - u.s) * 1.6), dt * 2.5); u.s = minf(L, u.s + u.v * dt); var p := _sur(u, u.s); var d := _sur(u, u.s + 0.35) - _sur(u, u.s - 0.15)
	u.pos = Vector3(p.x, 0, p.y); u.pos.y = _sol(u, p.x, p.y); u.yaw = lerp_angle(u.yaw, atan2(d.x, d.y) if L - u.s > 0.6 and L > 1.0 and d.length() > 0.05 else u.cap, minf(1.0, dt * 4.0)); u.vel = Vector3(sin(u.yaw), 0, cos(u.yaw)) * u.v; _pose(u)
	if u.siege >= 0:
		var s: float = u.get_meta("s1")
		if station.abscisse(u.ligne, u.siege, s) >= s and u.t > 0.5:
			if L - u.s < 0.5: u.etat = "siege"; u.t = 0.0; u.vel = Vector3.ZERO; joue(u, "siege", 0.3); u.ligne.get_or_add("pris", {})[u.siege] = u.px; u.set_meta("de", u.n.transform); return
			u.siege = -1; _files[u.file].push_front(u)      # raté : il attend le suivant
	if u.s >= L - 0.02 and absf(wrapf(u.cap - u.yaw, -PI, PI)) < 0.1 and u.siege < 0: u.etat = "attend" if u.file >= 0 else "souffle"; u.t = 0.0; u.vel = Vector3.ZERO; joue(u, _repos(u), 0.5 if not u.assis else 0.9)
	elif u.s >= L - 0.02 and u.clip == "patine": joue(u, _repos(u), 0.4)

## assis, il monte avec le siège ; loin d'ici, il n'est plus notre affaire
func _monte(u: Un, _dt: float) -> void:
	var l := u.ligne; var av: float = u.get_meta("s1"); var s := station.abscisse(l, u.siege, av); u.set_meta("s1", s)
	if not u.fin and (absf(s - av) > 8.0 or station.prise(l, u.siege, u.px)): _parti(u); if absf(s - av) > 8.0: u.f = 0.0; return      # un ami a pris sa place, ou l'heure des sièges vient d'être réglée
	var k := station._sur(l, s); var T := Transform3D(l.turn[k], station.cable(l, s)); var but := T * Transform3D(Basis.from_scale(Vector3.ONE * u.size), Vector3(u.px, Station.PIEDS.y, Station.PIEDS.z))
	var de: Transform3D = u.get_meta("de"); u.n.transform = de.interpolate_with(but, smoothstep(0.0, 0.45, u.t)) if u.t < 0.45 else but; u.pos = u.n.position
	if s > l.half - 12.0: _parti(u)                          # sous la gare d'arrivée
	if u.fin and u.f <= 0.0: u.ligne.pris.erase(u.siege)

# ------------------------------------------------------------------ arrivée des skieurs
## un skieur est au bout de son chemin : il devient un des nôtres, à la même place, dans la même pose
func accueille(w, but: String, id) -> Un:
	var u := cree(w.i, w.pos, w.yaw, "droit", true, w.surf); u.id = w.cle; u.size = w.size; u.skis = true; u.assis = w.surf > 0 and w.i % 2 == 0; u.f = w.f; u.but = 1.0; if u.f < 1.0: _voile(u)
	match but:
		"file":
			var q: Array = _files[int(id)]; var f: Dictionary = gens.files[int(id)]
			if (q.size() < f.place.size() and not _specs.filter(func(s): return s[1] == "file" and s[2] == int(id))[0][3].is_empty() or q.is_empty()) and _degage(u.pos, _la(f.place[-1])): u.file = int(id); u.rang = -1; q.append(u); u.etat = "attend"; u.t = 0.0; joue(u, "debout_skis", 0.5)
			else: u.etat = "souffle"; u.halte = 1e9; u.file_v = int(id); joue(u, "debout_skis", 0.6)
		"pied" when not occupe(w.pos, 1.0, u): var b: Dictionary = gens.boucles[int(id[0])]; u.pts = b.p; u.cum = b.c; u.s = b.c[int(id[1])]; u.tour = true; u.allure = 1.0; u.etat = "dechausse"; u.t = 0.0; joue(u, "dechausse", 0.4, 0.0)
		_: u.etat = "souffle"; u.halte = 1e9; joue(u, _repos(u), 1.0 if u.assis else 0.6)
	if u.etat == "souffle": _pousse(u)
	_pose(u); return u

## il s'arrête au bord de la piste, puis repartira
func souffle(w, sec: float) -> void:
	var u := cree(w.i, w.pos, w.yaw, "droit", true, w.surf); u.id = w.cle; u.size = w.size; u.skis = true; u.assis = w.surf > 0; u.skieur = w; w.arret = u; u.etat = "souffle"; u.halte = sec * (1.6 if u.assis else 1.0); joue(u, _repos(u), 1.0 if u.assis else 0.6); u.f = w.f; if u.f < 1.0: _voile(u)
	_pousse(u); _pose(u)

## quelqu'un (d'autre) à moins de r ?
func occupe(p: Vector3, r: float, sauf = null) -> bool:
	for u in actifs:
		if u == sauf: continue
		if u.pos.distance_squared_to(p) < r * r or u.etat == "patine" and u.pts[-1].distance_squared_to(Vector2(p.x, p.z)) < r * r: return true      # là, ou en route pour y être
	return false
## rien sur la ligne droite de a à b ?
func _degage(a: Vector3, b: Vector3) -> bool:
	var n := maxi(1, ceili(a.distance_to(b) / 0.35))
	for i in range(1, n + 1):
		var p := a.lerp(b, float(i) / n); var y := _sol_quai(p.x, p.z)
		if not crowd.solids.wall(Vector2(p.x, p.z), 0.45, y + 0.35, y + 1.6).is_empty(): return false
	return true
func nombre(p: Vector2, r: float) -> int:
	var n := 0
	for u in actifs: if Vector2(u.pos.x, u.pos.z).distance_to(p) < r: n += 1
	return n
## arrivé trop près d'un autre : il glisse d'un pas ou deux jusqu'à une place libre
func _pousse(u: Un) -> void:
	var mur := not crowd.solids.wall(Vector2(u.pos.x, u.pos.z), 0.4, u.pos.y + 0.35, u.pos.y + 1.6).is_empty() or _sol_quai(u.pos.x, u.pos.z) > u.pos.y + 0.3; if not mur and not occupe(u.pos, 1.15, u): return
	var f := Vector3(sin(u.yaw), 0, cos(u.yaw)); var g := Vector3(f.z, 0, -f.x)
	for k in 88:                                             # de plus en plus loin, devant d'abord
		var a: float = [0.0, 0.5, -0.5, 1.0, -1.0, 1.6, -1.6, 0.0][k % 8]; var p := u.pos + (f * cos(a) + g * sin(a)) * (1.5 + 1.1 * (k / 8)); p.y = hf.height(p.x, p.z)
		if absf(p.y - u.pos.y) > 1.6 or _sol_quai(p.x, p.z) > p.y + 0.3 or occupe(p, 1.15, u) or not _degage(p if mur else u.pos, p): continue
		_va(u, [p.x, p.z, u.yaw]); return

# ------------------------------------------------------------------ chocs
func choc(p: Vector3, v: Vector3) -> Vector3:
	for u in actifs:
		if u.cool > 0.0 or u.etat == "siege" or u.fixe == "assis" or u.pos.distance_squared_to(p) > 9.0 or absf(u.pos.y - p.y) > 1.5: continue
		var o := Vector3(p.x - u.pos.x, 0, p.z - u.pos.z)
		if o.length() > 0.70: continue
		var n := o.normalized() if o.length() > 0.02 else -v.normalized(); var c: float = -(v - u.vel).dot(n)
		if c < 0.3: continue
		u.cool = 1.2; var dv := n * (c * 0.56)
		if u.etat == "tombe": u.fv -= dv
		elif c > 5.0:
			for l in _files.values(): l.erase(u)
			if u.skieur != null: u.skieur.arret = null; u.skieur.path = -1; u.skieur = null
			var f := Vector3(sin(u.yaw), 0, cos(u.yaw)); var left := Vector3(f.z, 0, -f.x); u.etat = "tombe"; u.ft = 0.0; u.calm = 0.0; u.fv = u.vel - dv; u.side = -1.0 if -n.dot(left) > 0.0 else 1.0; u.spin = clampf(-n.dot(f) * u.side * c * 0.16, -2.2, 2.2); u.fuite_t = 0.0; u.siege = -1; joue(u, "droit" if u.skis else "debout_porte" if u.porte else "debout", 0.25)
		else: u.pos -= n * 0.12; _pose(u)
		return dv
	return Vector3.ZERO

## même chute que les skieurs (Crowd._tumble) : il bascule, glisse, se relève, puis reprend ce qu'il faisait
func _tombe(u: Un, dt: float) -> void:
	u.ft += dt; var v := u.fv; var sp := v.length(); var up := hf.normal(u.pos.x, u.pos.z, 1.5); v += (Vector3(0, -9.81, 0) + up * (9.81 * up.y)) * dt; v -= up * v.dot(up); v *= maxf(0.0, 1.0 - (7.6 + 0.35 * sp) * dt / maxf(sp, 0.05))
	u.fv = v; u.pos += v * dt; u.pos.y = hf.height(u.pos.x, u.pos.z); u.spin *= exp(-dt * 1.8); u.yaw += u.spin * dt
	if v.length() < 0.6 or u.ft > 6.0: u.calm += dt
	var k := minf(1.0, u.ft / 0.38); k = k * k * (1.0 + 0.12 * sin(k * PI)); var out := smoothstep(0.7, 1.7, u.calm); k *= 1.0 - out; _pose(u)
	u.n.transform = Transform3D(u.n.basis.orthonormalized() * Basis(Vector3.BACK, u.side * 1.38 * k) * Basis.from_scale(Vector3.ONE * u.size), u.pos + up * (0.02 + 0.17 * k))
	if out < 1.0: return
	u.vel = Vector3.ZERO; u.t = 0.0; u.cap = u.yaw; u.chez = Vector2(u.pos.x, u.pos.z)
	if not u.pts.is_empty() and not u.skis: u.etat = "arret"; u.halte = 1.5; joue(u, "debout_porte" if u.porte else "debout", 0.4)
	elif u.skis: u.etat = "souffle"; u.halte = 1e9; joue(u, _repos(u), 0.5)
	else: u.etat = "la"; u.fixe = "seul"; joue(u, "debout", 0.5)
