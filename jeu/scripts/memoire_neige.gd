## Mémoire de la neige : les traces de ski restent d'une partie à l'autre, et celles de tous ceux qui ont joué s'y ajoutent, même quand ils sont partis.
## Le domaine est découpé en 32 × 32 secteurs de 256 m. Chaque descente y laisse des « passages » de quelques kilo-octets, rangés sur le disque (user://neige/) et partagés par le relais (relais/neige.js).
## Un passage ne contient que la forme de la trace : ni nom, ni identifiant de joueur, ni adresse.
## Affichage : près du joueur seulement, avec les mêmes matières que les traces fraîches (tracks.gd sur piste, wake.gd en poudreuse), un maillage par morceau, calculé à part.
class_name MemoireNeige
extends Node3D

const COTE := 256.0
const NB := 32
const OX := -2048.0
const MARGE := 32.0                    # les places vont un peu au-delà du secteur
const TETE := 12                       # octets d'en-tête d'un passage : numéro u32, minutes depuis 2026 u32, points u16, 0
const PT := 14                         # octets par point
const MAX_PTS := 600
const PLEIN := 256 * 1024              # octets par secteur sur ce PC : au-delà, les plus vieux passages s'effacent
const RELAIS := 96 * 1024              # et sur le relais (relais/neige.js), qui en garde donc moins que nous
const LONG := 2.6                      # écart entre deux points, en ligne droite
const VOIR := 420.0
const COUVERT := 8                     # passages plus récents au même endroit (50 cm) à partir desquels un ancien n'est plus dessiné : il est dessous
const DOUX := 0.75                     # force des passages d'avance
const RUBAN := 80.0                    # côté d'un morceau de traces plates
const LAME := 64.0                     # côté d'un morceau de sillons
const DOSSIER := "user://neige/"
const PASSAGES := "res://data/passages.bin"      # quelques descentes entières sur chaque piste, reliées entre elles (tools/make_passages.py) : elles étaient là avant nous
const RESTE := [1.0, 0.7, 0.5, 0.35, 0.25, 0.18, 0.12, 0.1, 0.0]      # force d'un passage selon le nombre de plus récents posés exactement dessus
static var coupe := false              # essais automatiques : rien n'est lu ni gardé

var _livre: FileAccess
var actif := true                      # lit et garde sur le disque
var partage := true                    # Réglages → « Traces partagées »
var dense := 1.0                       # part des passages d'avance montrés (qualité) ; les vrais passages le sont toujours tous
var ami_depuis := 0                    # en partie à plusieurs : les traces plus récentes sont déjà dessinées en direct
var _core: HeightField
var _mt: Material
var _ms: Material
var _wake: Wake
var _sect := {}                        # secteur -> {p : [PackedByteArray], sale, ids : {}, lu}
var _vus := {}                         # secteur -> {n : [MeshInstance3D], sil : [[ArrayMesh, Rect2]]}
var _tache := -1
var _pret := {}                        # résultat du calcul en cours
var _ici := Vector2i(-99, -99)
var _cur := []                         # passage en cours : points bruts retenus
var _att := []                         # points en attente : au bout, ce qu'une ligne droite peut encore remplacer
var _cs := -1
var _fraiche := {}                     # numéro -> mètres de poudreuse parcourus à cet instant : déjà dessinés par tracks et wake
var _poudre := 0.0
var _envoi := PackedByteArray()        # passages à partager : secteur u16, puis le passage
var _t := 0.0
var _t_envoi := 0.0
var _req: HTTPRequest
var _quoi := ""
var _demande := []
var _su := {}                          # secteur -> instant de la dernière demande
var _panne := 0.0

func _init(core: HeightField, mt: Material, wake: Wake) -> void:
	_core = core; _mt = mt; _wake = wake; _ms = wake._mat; actif = not coupe

func _ready() -> void:
	_req = HTTPRequest.new(); _req.timeout = 20.0; _req.body_size_limit = 4 << 20; _req.use_threads = true; add_child(_req); _req.request_completed.connect(_recu)
	if actif:
		DirAccess.make_dir_recursive_absolute(DOSSIER); _envoi = FileAccess.get_file_as_bytes(DOSSIER + "envoi.bin") if FileAccess.file_exists(DOSSIER + "envoi.bin") else PackedByteArray()

func _exit_tree() -> void:
	if _tache >= 0: WorkerThreadPool.wait_for_task_completion(_tache); _tache = -1
	while not _arrives.is_empty(): _recoit()
	fini(); garde(true); if _ecrit >= 0: WorkerThreadPool.wait_for_task_completion(_ecrit); _ecrit = -1

static func secteur(x: float, z: float) -> int:
	var i := floori((x - OX) / COTE); var j := floori((z - OX) / COTE)
	if i >= 0 and j >= 0 and i < NB and j < NB: return j * NB + i
	return NB * NB + j * 40 + i + 8 if i >= -8 and j >= 0 and i < 32 and j < 40 else -1      # l'annexe (Peisey) : à la suite, sans changer les numéros d'avant ; gardés ici, pas encore partagés : le relais s'arrête à 1024
static func coin(s: int) -> Vector2:
	var q := s - NB * NB; return Vector2(s % NB, s / NB) * COTE + Vector2(OX, OX) if q < 0 else Vector2(q % 40 - 8, q / 40) * COTE + Vector2(OX, OX)
static func maintenant() -> int: return int((Time.get_unix_time_from_system() - 1767225600.0) / 60.0)

# ---------------------------------------------------------------- écrire
## à chaque image où les skis marquent. o : milieu des skis ; x : à droite, à plat ; e0, e1 : écart de chaque ski le long de x ; l : demi-largeur ; n : profondeur et bourrelets (neige_vive.gd), zéro sur piste ; deep : part de poudreuse
func note(o: Vector2, x: Vector2, e0: float, e1: float, l: float, n: Vector3, deep: float) -> void:
	if not actif: return
	var q := {"o": o, "h": _core.height(o.x, o.y), "x": x, "e": Vector2(e0, e1), "l": l, "n": n, "d": deep}
	if not _cur.is_empty():
		var der: Dictionary = _att[-1] if not _att.is_empty() else _cur[-1]; var pas: float = der.o.distance_to(o)
		if pas < 0.35: return
		if pas > 6.0: fini()
	var s := secteur(o.x, o.y)
	if s < 0: fini(); return
	if _cur.is_empty(): _cs = s; _cur = [q]; _att = []; return
	_poudre += (_att[-1] if not _att.is_empty() else _cur[-1]).o.distance_to(o) * float(deep > 0.05)
	if not _att.is_empty() and not _droit(_cur[-1], q): _cur.append(_att[-1]); _att = []
	_att.append(q)
	if s != _cs or _cur.size() >= MAX_PTS - 2:                         # un autre secteur : la suite reprend exactement là
		_cur.append(q); _att = []; _range(); _cs = s; _cur = [q]

## une ligne droite de a à b passe-t-elle à moins de 3 cm de tout ce qui est entre les deux ?
func _droit(a: Dictionary, b: Dictionary) -> bool:
	var v: Vector2 = b.o - a.o; var l2 := v.length_squared()
	if l2 > LONG * LONG or a.x.dot(b.x) < 0.985 or (a.e - b.e).length() > 0.07 or absf(a.l - b.l) > 0.02 or (a.n - b.n).length() > 0.05: return false
	for q in _att:
		var t: float = (q.o - a.o).dot(v) / l2
		if t < 0.0 or t > 1.0 or (a.o + v * t).distance_to(q.o) > 0.03 or absf(lerpf(a.h, b.h, t) - q.h) > 0.05: return false
	return true

## les skis ne marquent plus (saut, chute, arrêt du jeu)
func fini() -> void:
	if not _att.is_empty(): _cur.append(_att[-1])
	_range(); _cur = []; _att = []; _cs = -1

func _range() -> void:
	if _cur.size() < 2 or _cur[0].o.distance_to(_cur[-1].o) < 0.8: return
	var id := (randi() | 1); var b := PackedByteArray(); b.resize(TETE + _cur.size() * PT); b.encode_u32(0, id); b.encode_u32(4, maintenant()); b.encode_u16(8, _cur.size()); var k := TETE
	var a := coin(_cs) - Vector2(MARGE, MARGE); var ech := 65535.0 / (COTE + MARGE * 2.0)
	for q in _cur:
		b.encode_u16(k, clampi(roundi((q.o.x - a.x) * ech), 0, 65535)); b.encode_u16(k + 2, clampi(roundi((q.o.y - a.y) * ech), 0, 65535)); b.encode_u16(k + 4, roundi(fposmod(atan2(q.x.x, q.x.y), TAU) / TAU * 65535.0))
		b.encode_s8(k + 6, clampi(roundi(q.e.x / 0.012), -127, 127)); b.encode_s8(k + 7, clampi(roundi(q.e.y / 0.012), -127, 127)); b[k + 8] = clampi(roundi(q.l * 250.0), 0, 255); b[k + 9] = clampi(roundi(q.d * 255.0), 0, 255)
		b[k + 10] = clampi(roundi(q.n.x * 400.0), 0, 255); b[k + 11] = clampi(roundi(q.n.y * 500.0), 0, 255); b[k + 12] = clampi(roundi(q.n.z * 500.0), 0, 255); k += PT
	_fraiche[id] = _poudre; _ajoute(_cs, b)
	if partage and _cs < NB * NB and _envoi.size() < 400000: var c := PackedByteArray([0, 0]); c.encode_u16(0, _cs); _envoi.append_array(c); _envoi.append_array(b)

func _ajoute(s: int, b: PackedByteArray) -> bool:
	var e := _lis(s); var id := b.decode_u32(0)
	if e.ids.has(id): return false
	var k: int = e.p.size(); var t := b.decode_u32(4)
	while k > 0 and e.p[k - 1].decode_u32(4) > t: k -= 1               # à sa date : un vieux passage relu sur le relais ne doit pas en chasser un plus récent
	if k == 0 and e.taille + b.size() > PLEIN: return false
	e.p.insert(k, b); e.ids[id] = true; e.taille += b.size(); e.sale = true
	while e.taille > PLEIN: var v: PackedByteArray = e.p.pop_front(); e.taille -= v.size(); e.ids.erase(v.decode_u32(0))
	return true

## b : des passages à la suite ; tout ce qui n'a pas la bonne forme est ignoré (ils viennent d'Internet)
static func passages(b: PackedByteArray) -> Array:
	var o := []; var k := 0
	while k + TETE + PT * 2 <= b.size():
		var n := b.decode_u16(k + 8); var l := TETE + n * PT
		if n < 2 or n > MAX_PTS or k + l > b.size(): break
		o.append(b.slice(k, k + l)); k += l
	return o

func _lis(s: int) -> Dictionary:
	if _sect.has(s): return _sect[s]
	var e := {"p": [], "ids": {}, "taille": 0, "sale": false}; _sect[s] = e; var f := DOSSIER + "%d.bin" % s
	if _ecrit >= 0: WorkerThreadPool.wait_for_task_completion(_ecrit); _ecrit = -1      # peut-être ce secteur-là
	if actif and FileAccess.file_exists(f):
		for b in passages(FileAccess.get_file_as_bytes(f)): if not e.ids.has(b.decode_u32(0)): e.p.append(b); e.ids[b.decode_u32(0)] = true; e.taille += b.size()
		e.p.sort_custom(func(a, b): return a.decode_u32(4) < b.decode_u32(4))
	return e

## les passages d'avance d'un secteur : lus au moment de les dessiner, jamais gardés ni partagés
func _avance(s: int) -> Array:
	if dense < 0.5: return []
	if s >= NB * NB:
		if _livre2 == null: _livre2 = FileAccess.open(Annexe.DOS + "passages.bin", FileAccess.READ)
		return _tire(_livre2, s - NB * NB)
	if _livre == null: _livre = FileAccess.open(PASSAGES, FileAccess.READ)
	return _tire(_livre, s)
var _livre2: FileAccess
func _tire(l: FileAccess, s: int) -> Array:
	if l == null: return []
	l.seek(s * 12); var ou := l.get_32(); var n := l.get_32(); var brut := l.get_32()
	if n == 0: return []
	l.seek(ou); return passages(l.get_buffer(n).decompress(brut, FileAccess.COMPRESSION_DEFLATE))

var _ecrit := -1
var _rates := -1      # secteur qui n'a pas pu être écrit
## un secteur à la fois, sauf en quittant : jamais d'à-coup
func garde(tout := false) -> void:
	if not actif: return
	if not tout and _ecrit >= 0 and not WorkerThreadPool.is_task_completed(_ecrit): return
	if _ecrit >= 0: WorkerThreadPool.wait_for_task_completion(_ecrit); _ecrit = -1
	if _rates >= 0 and _sect.has(_rates): _sect[_rates].sale = true
	_rates = -1
	for s in _sect:
		var e: Dictionary = _sect[s]; if not e.sale: continue
		var b := PackedByteArray(); for p in e.p: b.append_array(p)
		e.sale = false
		if not tout: _ecrit = WorkerThreadPool.add_task(_depose.bind(s, b), false, "traces gardées"); return      # le disque (et l'antivirus) hors du fil du jeu
		_depose(s, b)
	if tout: _pose(DOSSIER + "envoi.bin", _envoi)
static func _pose(f: String, b: PackedByteArray) -> bool: return HeightField.pose(f, b)
func _depose(s: int, b: PackedByteArray) -> void:
	if not _pose(DOSSIER + "%d.bin" % s, b): _rates = s      # disque plein, fichier tenu par un autre programme : l'ancien reste, on réessaiera

# ---------------------------------------------------------------- montrer
func suit(p: Vector3, dt: float) -> void:
	_t += dt; _t_envoi += dt; _panne = maxf(0.0, _panne - dt)
	if _t > 8.0: _t = 0.0; garde()
	if not _arrives.is_empty(): _recoit()
	var c := Vector2i(floori((p.x - OX) / 64.0), floori((p.z - OX) / 64.0))
	if _tache >= 0:
		if not WorkerThreadPool.is_task_completed(_tache): return
		WorkerThreadPool.wait_for_task_completion(_tache); _tache = -1
	if not _pret.is_empty(): _montre(); return
	if c != _ici or Engine.get_process_frames() % 15 == 0: _ici = c; _cherche(Vector2(p.x, p.z))
	if partage and actif and _t_envoi > 5.0: _t_envoi = 0.0; _reseau(Vector2(p.x, p.z))

static func _loin(s: int, p: Vector2) -> float:
	var a := coin(s); return maxf(maxf(a.x - p.x, p.x - a.x - COTE), maxf(maxf(a.y - p.y, p.y - a.y - COTE), 0.0))

func _cherche(p: Vector2) -> void:
	for s in _vus.keys():
		if _loin(s, p) > VOIR + 80.0:
			for n in _vus[s].n: n.queue_free()
			_vus.erase(s)
	for s in _sect.keys(): if _loin(s, p) > 1500.0 and not _sect[s].sale: _sect.erase(s)
	var l := []
	for j in range(-2, 3): for i in range(-2, 3): var s := secteur(p.x + i * COTE, p.y + j * COTE); if s >= 0 and _loin(s, p) < VOIR and (not _vus.has(s) or _vus[s].get("vieux", false)): l.append(s)
	l.sort_custom(func(a, b): return _loin(a, p) < _loin(b, p))
	for s in l:      # les secteurs où personne n'est passé ne coûtent rien
		if _lis(s).p.is_empty() and _avance(s).is_empty() and not _vus.has(s): _vus[s] = {"n": [], "sil": []}
		else: _lance(s); return

func _lance(s: int) -> void:
	var l := []; var e := _lis(s); var mini_id: float = _poudre - Wake.KEEP * Wake.PART * Wake.PAS * 0.8
	for b: PackedByteArray in e.p:
		var id := b.decode_u32(0)
		if ami_depuis > 0 and b.decode_u32(4) >= ami_depuis: continue
		l.append([b, not _fraiche.has(id), not _fraiche.has(id) or _fraiche[id] < mini_id])      # à dessiner sur piste ; en poudreuse : la mémoire du jour (wake.gd) est courte
	var base := _avance(s).map(func(b): return [b, true, false, true]); if dense < 0.9: base = base.filter(func(e): return e[0].decode_u32(0) % 2 == 0)
	l = base + l
	if l.is_empty(): _pret = {"s": s, "l": []}; _montre(); return
	_pret = {"s": s}; _tache = WorkerThreadPool.add_task(_calcule.bind(_pret, l, _core), false, "traces")

## sur un autre fil : du plus récent au plus ancien. Un passage gardé se voit toujours en entier, sur piste comme en poudreuse (demandé le 2026-12-31) ; il ne s'arrête que là où COUVERT autres sont passés exactement au même endroit, sinon la neige virerait au noir
static func _calcule(o: Dictionary, l: Array, core: HeightField) -> void:
	var s: int = o.s; var a := coin(s) - Vector2(MARGE, MARGE); var ech := (COTE + MARGE * 2.0) / 65535.0; var cote := int((COTE + MARGE * 2.0) * 2.0); var foule := PackedByteArray(); foule.resize(cote * cote)
	var rubans := {}; var lames := {}
	for z in range(l.size() - 1, -1, -1):
		var b: PackedByteArray = l[z][0]; var n := b.decode_u16(8); var bords := []; var avant := {}; var cases := {}
		var avance: bool = l[z].size() > 3; var pv := Vector2.ZERO; var cache := false; var ou := Vector2i(-99, -99)
		for i in n:
			var k := TETE + i * PT; var p := a + Vector2(b.decode_u16(k), b.decode_u16(k + 2)) * ech; var g := b.decode_u16(k + 4) / 65535.0 * TAU; var x := Vector2(sin(g), cos(g)); var e := [b.decode_s8(k + 6) * 0.012, b.decode_s8(k + 7) * 0.012]; var la := b[k + 8] / 250.0; var deep := b[k + 9] / 255.0
			var couvre := COUVERT; var nb := 1 if i == 0 else clampi(ceili(p.distance_to(pv) * 2.0), 1, 14)
			for j in nb:                                               # tout ce que ce morceau traverse, pas seulement ses bouts
				var m := p if i == 0 else pv.lerp(p, float(j + 1) / nb); var c := clampi(int((m.y - a.y) * 2.0) * cote + int((m.x - a.x) * 2.0), 0, foule.size() - 1); cases[c] = true; couvre = mini(couvre, foule[c])
			pv = p; cache = couvre >= COUVERT                          # caché seulement s'il l'est d'un bout à l'autre
			var force: float = RESTE[mini(couvre, COUVERT)] * (0.85 if deep < 0.24 else 0.85 + 0.6 * deep)      # posé sur d'autres d'un bout à l'autre : il ne fait que les creuser un peu ; simplement croisé : rien ne change
			if avance: force = DOUX * (1.0 - smoothstep(0.05, 0.4, core.bumpy(p.x, p.y)))      # un peu effacée ; dans les bosses, rien
			if l[z][1]:                                                # rubans, par carrés de RUBAN m : la carte ne traite que ceux qui sont devant nous
				var pt := [PackedVector3Array(), PackedVector2Array(), PackedVector2Array()]; var lon := x * (1.0 + deep)
				for w in 2:
					var m: Vector2 = p + x * e[w]; var y0 := m - x * la; var y1 := m + x * la
					pt[0].append(Vector3(y0.x, core.height(y0.x, y0.y) + 0.03, y0.y)); pt[0].append(Vector3(y1.x, core.height(y1.x, y1.y) + 0.03, y1.y)); pt[1].append(Vector2(-1, force)); pt[1].append(Vector2(1, force)); pt[2].append(lon); pt[2].append(lon)
				if i > 0 and force > 0.0 and not cache:
					var cle := Vector2i(((p - a) / RUBAN).floor()); if not rubans.has(cle): rubans[cle] = [PackedVector3Array(), PackedVector2Array(), PackedVector2Array(), PackedInt32Array()]
					var ru: Array = rubans[cle]
					if cle != ou: for g2 in 3: ru[g2].append_array(bords[g2])
					var q: int = ru[0].size() - 4; for g2 in 3: ru[g2].append_array(pt[g2])
					ru[3].append_array(PackedInt32Array([q, q + 1, q + 4, q + 1, q + 5, q + 4, q + 2, q + 3, q + 6, q + 3, q + 7, q + 6])); ou = cle
				else: ou = Vector2i(-99, -99)
				bords = pt
			# sillon dans la poudreuse : les tranches de wake.gd
			var t := {}
			if l[z][2] and deep > 0.03 and not cache:
				t = {"p": p, "x": x, "s": Vector4(e[0], la, e[1], la), "k": Vector3(b[k + 10] / 400.0, b[k + 11] / 500.0, b[k + 12] / 500.0)}
				if t.k.x < 0.005: t = {}
			if not t.is_empty() and not avant.is_empty():
				var m: Vector2 = (p - Vector2(OX, OX)) / LAME; var cle := Vector2i(floori(m.x), floori(m.y))
				if not lames.has(cle): lames[cle] = [PackedVector3Array(), PackedFloat32Array(), PackedInt32Array()]
				_tranches(lames[cle], avant, t, i == 1 or avant.get("debut", false), core)
			elif not t.is_empty(): t["debut"] = true
			avant = t
		for c in cases: foule[c] = mini(foule[c] + 1, 200)
	var pretes := []                                                   # tout est rangé ici : l'image n'a plus qu'à envoyer un morceau à la fois
	for ru in rubans.values(): var arr := []; arr.resize(Mesh.ARRAY_MAX); arr[Mesh.ARRAY_VERTEX] = ru[0]; arr[Mesh.ARRAY_TEX_UV] = ru[1]; arr[Mesh.ARRAY_TEX_UV2] = ru[2]; arr[Mesh.ARRAY_INDEX] = ru[3]; pretes.append([false, arr])
	for e in lames.values():
		if e[2].is_empty(): continue
		var nv: int = e[0].size(); var u := PackedVector2Array(); var c0 := PackedFloat32Array(); var c1 := PackedFloat32Array(); u.resize(nv); c0.resize(nv * 4); c1.resize(nv * 4); var q: PackedFloat32Array = e[1]
		for i in nv: u[i] = Vector2(q[i * 10], 0.0)
		for i in nv * 4: c0[i] = q[(i >> 2) * 10 + 2 + (i & 3)]; c1[i] = q[(i >> 2) * 10 + 6 + (i & 3)]
		var arr := []; arr.resize(Mesh.ARRAY_MAX); arr[Mesh.ARRAY_VERTEX] = e[0]; arr[Mesh.ARRAY_TEX_UV] = u; arr[Mesh.ARRAY_CUSTOM0] = c0; arr[Mesh.ARRAY_CUSTOM1] = c1; arr[Mesh.ARRAY_INDEX] = e[2]; pretes.append([true, arr])
	o["l"] = pretes

static func _tranches(d: Array, a: Dictionary, b: Dictionary, debut: bool, core: HeightField) -> void:
	var nb := maxi(1, ceili(a.p.distance_to(b.p) / 1.3)); var base: int = d[0].size() / Wake.COLS
	for i in nb + 1:
		var t := float(i) / nb; var o: Vector2 = a.p.lerp(b.p, t); var x: Vector2 = a.x.lerp(b.x, t).normalized(); var s: Vector4 = a.s.lerp(b.s, t); var k: Vector3 = a.k.lerp(b.k, t); if debut and i == 0: k = Vector3.ZERO      # commence à fleur de neige
		var g0 := minf(s.x - s.y, s.z - s.w); var g1 := maxf(s.x + s.y, s.z + s.w); var c0 := 0.14 + 0.5 * k.y; var c1 := 0.14 + 0.5 * k.z; var j := 0
		for w: float in [g0 - c0 - 0.55, g0 - c0 - 0.16, g0 - c0, g0, (g0 + g1) * 0.5, g1, g1 + c1, g1 + c1 + 0.16, g1 + c1 + 0.55]:
			var q := o + x * w; d[0].append(Vector3(q.x, q.y, core.height(q.x, q.y) + 0.012 + (0.62 * (k.y if j < 4 else k.z) if j == 2 or j == 6 else 0.0))); j += 1
			d[1].append_array(PackedFloat32Array([w, 0.0, s.x, s.y, s.z, s.w, k.x, k.y, k.z, 0.0]))
		if i > 0: for c in Wake.COLS - 1: var v: int = (base + i - 1) * Wake.COLS + c; d[2].append_array(PackedInt32Array([v, v + 1, v + Wake.COLS, v + 1, v + Wake.COLS + 1, v + Wake.COLS]))

## un morceau par image ; les anciens ne partent que quand tous les nouveaux sont là
func _montre() -> void:
	if not _pret.has("n"): _pret["n"] = []; _pret["sil"] = []
	if not _pret.l.is_empty():
		var e: Array = _pret.l.pop_front(); var m := ArrayMesh.new()
		if e[0]:
			m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, e[1], [], {}, Wake.FORMAT); var b := m.get_aabb(); var n := _noeud(m, _ms)      # rangés x, z, hauteur
			n.custom_aabb = AABB(Vector3(b.position.x, b.position.z, b.position.y), Vector3(b.size.x, b.size.z, b.size.y)).grow(0.4); n.visibility_range_end = 220.0 + b.size.length() * 0.5; _pret.n.append(n); _pret.sil.append([m, Rect2(b.position.x, b.position.y, b.size.x, b.size.y)])
		else: m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, e[1]); var n := _noeud(m, _mt); n.set_instance_shader_parameter("mien", 1.0); n.visibility_range_end = Tracks.LOIN + m.get_aabb().size.length() * 0.5; _pret.n.append(n)
	if not _pret.l.is_empty(): return
	var s: int = _pret.s
	if _vus.has(s): for n in _vus[s].n: n.queue_free()
	for n in _pret.n: n.visible = true
	_vus[s] = {"n": _pret.n, "sil": _pret.sil}; _pret = {}

func _noeud(m: ArrayMesh, mat: Material) -> MeshInstance3D:
	var n := MeshInstance3D.new(); n.mesh = m; n.material_override = mat; n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; n.visible = false; add_child(n); return n

## sillons gardés qui touchent un carré du monde : la neige vive s'y recreuse
func autour(c: Vector2, d: float) -> Array:
	var o := []; var r := Rect2(c - Vector2(d, d), Vector2(d, d) * 2.0)
	for s in _vus: for e in _vus[s].sil: if r.intersects(e[1]): o.append(e[0])
	return o

func refais() -> void: for s in _vus: _vus[s]["vieux"] = true

# ---------------------------------------------------------------- partager
static func _adresse() -> String: var a := Relais.adresse(); return a.replace("wss://", "https://").replace("ws://", "http://") + "/neige" if a != "" else ""

func _reseau(p: Vector2) -> void:
	var u := _adresse()
	if u == "" or _quoi != "" or _panne > 0.0: return
	if _envoi.size() > 24000 or (_envoi.size() > 0 and Time.get_ticks_msec() - int(_su.get("envoi", -100000)) > 60000):      # un envoi par minute au plus, sauf grande descente
		var n := 0; var k := 0
		while k + 2 + TETE <= _envoi.size():
			var l := TETE + _envoi.decode_u16(k + 10) * PT + 2
			if k + l > _envoi.size() or k + l > 48000 or n >= 60: break
			k += l; n += 1
		if k == 0: _envoi.clear(); return
		_su["envoi"] = Time.get_ticks_msec(); _demande = [k]; _quoi = "envoi"
		if _req.request_raw(u, ["Content-Type: application/octet-stream"], HTTPClient.METHOD_POST, _envoi.slice(0, k)) != OK: _rate()
		return
	var l := []; var t := Time.get_ticks_msec()
	for j in range(-2, 3): for i in range(-2, 3): var s := secteur(p.x + i * COTE, p.y + j * COTE); if s >= 0 and s < NB * NB and _loin(s, p) < 500.0 and t - int(_su.get(s, -10000000)) > 600000: l.append(s)      # relu toutes les dix minutes
	l.sort_custom(func(a, b): return _loin(a, p) < _loin(b, p))
	if l.is_empty() or l.size() < 5 and _loin(l[0], p) > 200.0: return      # par paquets : quelques demandes par minute en pleine descente
	l = l.slice(0, 9); _demande = l; _quoi = "lecture"
	if _req.request(u + "?s=" + ",".join(PackedStringArray(l.map(func(s): return str(s))))) != OK: _rate()

func _rate() -> void: _quoi = ""; _panne = 120.0

func _recu(res: int, code: int, _h: PackedStringArray, b: PackedByteArray) -> void:
	var q := _quoi; _quoi = ""
	if q == "envoi" and code >= 400 and code < 429: _envoi = _envoi.slice(_demande[0]); return      # refusé pour de bon : ne pas le renvoyer sans fin
	if res != HTTPRequest.RESULT_SUCCESS or code != 200: _rate(); _panne = 20.0 if code == 429 else 120.0; return
	if q == "envoi": _envoi = _envoi.slice(_demande[0]); return
	for s in _demande: _su[s] = Time.get_ticks_msec()
	var k := 0      # rangés un secteur par image (_recoit) : neuf d'un coup figeaient l'image jusqu'à 0,2 s
	while k + 6 <= b.size():
		var s := b.decode_u16(k); var l := b.decode_u32(k + 2); k += 6
		if s >= NB * NB or l > RELAIS + 20000 or k + l > b.size(): return
		if l > 0: _arrives.append([s, b.slice(k, k + l)])
		k += l

var _arrives := []                     # [secteur, passages] venus du relais, pas encore rangés
func _recoit() -> void:
	var e: Array = _arrives.pop_front()
	if _fond(e[0], passages(e[1])) and _vus.has(e[0]): _vus[e[0]]["vieux"] = true

## beaucoup de passages d'un coup, même résultat que _ajoute un par un : un seul tri par date, et les plus vieux en trop partent ensemble
func _fond(s: int, neufs: Array) -> bool:
	var e := _lis(s); var avant: int = e.p.size()
	for b: PackedByteArray in neufs:
		var id := b.decode_u32(0); if e.ids.has(id): continue
		e.p.append(b); e.ids[id] = true; e.taille += b.size()
	if e.p.size() == avant: return false
	var clefs := PackedInt64Array(); clefs.resize(e.p.size())
	for i in e.p.size(): clefs[i] = (e.p[i].decode_u32(4) << 20) | i
	clefs.sort(); var o := 0; var garde_neuf := false; var p := []
	while e.taille > PLEIN: var v: PackedByteArray = e.p[clefs[o] & 0xFFFFF]; e.taille -= v.size(); e.ids.erase(v.decode_u32(0)); o += 1
	for i in range(o, clefs.size()): var j := clefs[i] & 0xFFFFF; p.append(e.p[j]); garde_neuf = garde_neuf or j >= avant
	e.p = p; e.sale = e.sale or garde_neuf; return garde_neuf
