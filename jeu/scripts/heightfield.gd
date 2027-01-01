## Champ de hauteur régulier (X = est, Z = sud), lu depuis un fichier float32 brut, ou depuis quatre quarts (chemin avec %d : nord-ouest, nord-est, sud-ouest, sud-est).
class_name HeightField
extends RefCounted

var data: PackedFloat32Array
var n: int
var half: float
var cell: float
var texture: ImageTexture

var cx: float                    # centre du carré
var cz: float

func _init(path: String, size: int, half_size: float, center := Vector2.ZERO, formes := "") -> void:
	n = size; cx = center.x; cz = center.y
	half = half_size
	cell = 2.0 * half / n
	var bytes := PackedByteArray()
	if path.contains("%d"):
		var q := 4096 if n == Annexe.N else n; var row := q * 2      # avec l'annexe, les quatre quarts ne font que le premier domaine
		for b in 2:
			var l := FileAccess.get_file_as_bytes(path % (b * 2)); var r := FileAccess.get_file_as_bytes(path % (b * 2 + 1))
			for j in q / 2: bytes.append_array(l.slice(j * row, (j + 1) * row)); bytes.append_array(r.slice(j * row, (j + 1) * row))
	else: bytes = FileAccess.get_file_as_bytes(path)
	if size == Annexe.N: bytes = Annexe.relief(bytes)
	data = bytes.to_float32_array()
	if formes != "" and FileAccess.file_exists(formes):
		for f in JSON.parse_string(FileAccess.get_file_as_string(formes)): rampe(f)
		bytes = data.to_byte_array()
	var img := Image.create_from_data(n, n, false, Image.FORMAT_RF, bytes)
	texture = ImageTexture.create_from_image(img)

## rampe de neige posée sur le relief (data/rampes.json, tools dans tests/rampes.gd) : x, z = milieu de la lèvre, cap, y = hauteur de la lèvre, pente = sa montée, l = demi-largeur, L = longueur
func rampe(f: Dictionary) -> Dictionary:
	var d := Vector2(sin(f.cap), cos(f.cap)); var w := Vector2(-d.y, d.x); var o := Vector2(f.x, f.z); var r := int(ceil((f.L + 4.0) / cell)) + 1; var avant := {}
	var i0 := roundi((o.x - cx + half) / cell - 0.5); var j0 := roundi((o.y - cz + half) / cell - 0.5)
	for j in range(maxi(0, j0 - r), mini(n, j0 + r + 1)):
		for i in range(maxi(0, i0 - r), mini(n, i0 + r + 1)):
			var q := Vector2((i + 0.5) * cell - half + cx, (j + 0.5) * cell - half + cz) - o; var u := q.dot(d); var v := absf(q.dot(w))
			if u > 1.9 or u < -f.L or v > f.l + 2.6: continue
			var a: float = -u if u < 0.4 else 0.0      # derrière la lèvre : elle descend en se redressant ; devant : elle se casse
			var y: float = f.y - f.pente * a + f.pente / (2.0 * f.L) * a * a
			var k := j * n + i; var g := data[k]; var bord := (1.0 - smoothstep(0.4, 1.9, u)) * (1.0 - smoothstep(f.l - 0.4, f.l + 2.6, v))
			if y > g: avant[k] = g; data[k] = lerpf(g, y, bord)
	return avant

## calculs de chargement gardés d'un lancement à l'autre (user://), comme les sapins (forest.gd) : même clef -> même résultat, relu au lieu d'être refait ; fichier absent, coupé ou périmé : on recalcule
var _empreinte := 0
func empreinte() -> int:
	if _empreinte == 0: _empreinte = hash([hash(data), hash(_bd), hash(_bp), 0 if parc == null else hash(FileAccess.get_file_as_string("res://data/parc.json"))])      # tout ce que lit height() : le snowpark aussi
	return _empreinte
static func relis(nom: String, clef: String) -> Variant:
	var b := relis_brut(nom, clef); return null if b.is_empty() else bytes_to_var(b)
static func garde(nom: String, clef: String, v: Variant) -> void: garde_brut(nom, clef, var_to_bytes(v))
## la même chose en octets. Le contenu a sa somme de contrôle : un fichier abîmé au milieu, de la bonne longueur, serait sinon cru à chaque lancement (forêt ou rochers faux, pour toujours)
static func relis_brut(nom: String, clef: String) -> PackedByteArray:
	var f := FileAccess.open("user://" + nom, FileAccess.READ); if f == null or f.get_pascal_string() != clef: return PackedByteArray()
	var l := f.get_32(); var h := f.get_32(); if f.get_length() - f.get_position() != l: return PackedByteArray()
	var b := f.get_buffer(l); return b if hash(b) == h else PackedByteArray()
static func garde_brut(nom: String, clef: String, b: PackedByteArray) -> void:
	var t := PackedByteArray(); var u := clef.to_utf8_buffer(); t.resize(4); t.encode_u32(0, u.size()); t.append_array(u); var k := t.size(); t.resize(k + 8); t.encode_u32(k, b.size()); t.encode_u32(k + 4, hash(b)); t.append_array(b); pose("user://" + nom, t)
## écrit d'abord à côté, et ne prend la place de l'ancien que si tout y est : coupure, disque plein ou deuxième Powder ouvert (un nom par partie) ne laissent jamais un fichier à moitié écrit
static func pose(f: String, b: PackedByteArray) -> bool:
	var t := "%s.neuf%d" % [f, OS.get_process_id() % 8]; var w := FileAccess.open(t, FileAccess.WRITE); if w == null: return false
	var bon := w.store_buffer(b); w.flush(); bon = bon and w.get_error() == OK; w.close()
	if bon and FileAccess.get_size(t) == b.size() and DirAccess.rename_absolute(t, f) == OK: return true
	DirAccess.remove_absolute(t); return false

# petites formes de neige (bosses, aspérités et rebords des pistes) : relief ajouté à 1 m de résolution, valeurs aux mètres entiers comme les sommets
# du terrain affiché, seulement là où il y en a : des pages de 64 m rangées dans une planche (data/moguls.bin, tools/make_asperites.py), et un index
# sur 16 bits qui dit laquelle couvre chaque carré. Chaque page a 2 m de marge tout autour : l'image se lit sans jamais changer de page.
const BUMP := 1.6                # hauteur codée par la valeur 255
const PAGE := 64
const SIDE := PAGE + 4
var bumps: ImageTexture
var bump_index: ImageTexture
var bump_near: ImageTexture      # y a-t-il quelque chose par ici ? (carrés de 8 m)
var _bd: PackedByteArray
var _bw := 0                     # largeur de la planche
var _bn := 0                     # pages par côté
var _bp: PackedInt32Array        # premier octet utile de la page de chaque carré, ou -1

## en plus : les pages de l'annexe (tools/annexe.py), mises au bout de la même planche ; leurs places sont comptées depuis le coin de l'ensemble
func add_bumps(path: String, plus := "") -> void:
	var a := _pages(path); if a.is_empty(): return
	_bn = int(2.0 * half) / PAGE; var dec := 0 if plus == "" else _bn / 5; var idx := PackedByteArray(); idx.resize(_bn * _bn * 2); _bp.resize(_bn * _bn); _bp.fill(-1)
	var img: Image = a.img; var near: Image = a.near; var ou: Array = a.ou.map(func(q): return q + Vector2i(dec, 0)); var cols: int = a.cols; _bw = cols * SIDE
	if plus != "":
		var b := _pages(plus); var n0 := img.get_height() / SIDE * cols; var t := Image.create(_bw, img.get_height() + b.img.get_height(), false, Image.FORMAT_LA8); t.blit_rect(img, Rect2i(Vector2i.ZERO, img.get_size()), Vector2i.ZERO); t.blit_rect(b.img, Rect2i(Vector2i.ZERO, b.img.get_size()), Vector2i(0, img.get_height())); img = t
		while ou.size() < n0: ou.append(Vector2i(-1, -1))      # fin de la dernière rangée, vide
		ou.append_array(b.ou); var k := near.get_width() / 4; var r := b.near as Image; r.blit_rect(near, Rect2i(0, 0, k * 4, k * 4), Vector2i(k, 0)); near = r
	for i in ou.size():
		var q: Vector2i = ou[i]; if q.x < 0: continue
		var k := q.x + q.y * _bn; _bp[k] = ((i / cols * SIDE + 2) * _bw + i % cols * SIDE + 2) * 2; idx.encode_u16(k * 2, i + 1)
	_bd = img.get_data(); bumps = ImageTexture.create_from_image(img); bump_near = ImageTexture.create_from_image(near); bump_index = ImageTexture.create_from_image(Image.create_from_data(_bn, _bn, false, Image.FORMAT_RG8, idx))
func _pages(path: String) -> Dictionary:
	var f := FileAccess.open(path, FileAccess.READ)
	if f.get_buffer(4).get_string_from_ascii() != "BOS2": push_error("moguls.bin : lancer tools/make_asperites.py"); return {}
	var n_ := f.get_32(); var cols := f.get_32(); var ou := []; for i in n_: var x := f.get_16(); ou.append(Vector2i(x, f.get_16()))
	var img := Image.new(); img.load_png_from_buffer(f.get_buffer(f.get_32())); img.convert(Image.FORMAT_LA8); var near := Image.new(); near.load_png_from_buffer(f.get_buffer(f.get_32())); near.convert(Image.FORMAT_R8)
	return {"cols": cols, "ou": ou, "img": img, "near": near}

func _bump(x: float, z: float, ch: int) -> float:
	var fx := x - cx + half; var fz := z - cz + half
	if _bn == 0 or fx < 0.0 or fz < 0.0 or fx >= 2.0 * half or fz >= 2.0 * half: return 0.0
	var i := int(fx); var j := int(fz); var p := _bp[(j / PAGE) * _bn + i / PAGE]
	if p < 0: return 0.0
	var u := fx - i; var v := fz - j; var o := p + ((j % PAGE) * _bw + i % PAGE) * 2 + ch
	return lerpf(lerpf(_bd[o], _bd[o + 2], u), lerpf(_bd[o + _bw * 2], _bd[o + _bw * 2 + 2], u), v) / 255.0

## hauteur de la bosse seule (m), et présence d'un champ de bosses (0..1)
func bump(x: float, z: float) -> float: return _bump(x, z, 0) * BUMP
func bumpy(x: float, z: float) -> float: return _bump(x, z, 1)

func at(i: int, j: int) -> float:
	i = clampi(i, 0, n - 1)
	j = clampi(j, 0, n - 1)
	return data[j * n + i]

## interpolation bilinéaire (identique au filtrage de texture du rendu)
func height(x: float, z: float) -> float:
	if sous and tunnel.dedans(x, z): return tunnel.sol(x, z)
	var g := base(x, z) + _bump(x, z, 0) * BUMP
	return g if parc == null or not parc_box.has_point(Vector2(x, z)) else maxf(g, parc.h(x, z))
var parc: Parc                   # snowpark : ses tables font partie du sol
var parc_box := Rect2()
var tunnel: Tunnel               # mini tunnel de Combettes (tunnel.gd) : le sol y a deux étages
var sous := false                # le joueur est dessous : on lit le sol du tunnel, pas la piste qui passe par-dessus

## relief sans les bosses
func base(x: float, z: float) -> float:
	if sous and tunnel.dedans(x, z): return tunnel.sol(x, z)
	var fx := (x - cx + half) / cell - 0.5
	var fz := (z - cz + half) / cell - 0.5
	var i := floori(fx)
	var j := floori(fz)
	var u := fx - i
	var v := fz - j
	if i >= 0 and j >= 0 and i < n - 1 and j < n - 1:      # à l'intérieur : lecture directe
		var o := j * n + i
		return (data[o] * (1.0 - u) + data[o + 1] * u) * (1.0 - v) + (data[o + n] * (1.0 - u) + data[o + n + 1] * u) * v
	var a := at(i, j) * (1.0 - u) + at(i + 1, j) * u
	var b := at(i, j + 1) * (1.0 - u) + at(i + 1, j + 1) * u
	return a * (1.0 - v) + b * v

func normal(x: float, z: float, step := 1.5) -> Vector3:
	if parc != null and parc_box.has_point(Vector2(x, z)):
		var e := parc.normal(x, z, base(x, z))
		if e != Vector3.ZERO: return e
	var hl := height(x - step, z)
	var hr := height(x + step, z)
	var hd := height(x, z - step)
	var hu := height(x, z + step)
	return Vector3(hl - hr, 2.0 * step, hd - hu).normalized()

func base_normal(x: float, z: float, step := 1.5) -> Vector3:
	return Vector3(base(x - step, z) - base(x + step, z), 2.0 * step, base(x, z - step) - base(x, z + step)).normalized()

func inside(x: float, z: float, margin := 0.0) -> bool:
	return absf(x - cx) < half - margin and absf(z - cz) < half - margin

## distance au centre du carré, selon l'axe le plus éloigné (half = bord)
func reach(x: float, z: float) -> float: return maxf(absf(x - cx), absf(z - cz))
