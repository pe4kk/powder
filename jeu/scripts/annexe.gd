## L'annexe : Peisey-Vallandry et le haut du Ponturin, tout autour du premier domaine, rangés à part (data/annexe/, tools/annexe.py) et recollés ici au chargement.
## Les fichiers de data/ restent ceux du premier domaine (x et z de -2048 à 6144). Le jeu, lui, ne connaît que l'ensemble : milieu AT, demi-côté DEMI (les mêmes dans shaders/carte.gdshaderinc).
## Toute image qui couvre le domaine se lit par Annexe.tex() ou Annexe.image(), toute liste par Annexe.json() ou Annexe.floats(), jamais par load() : sinon il y manque Peisey.
class_name Annexe
extends RefCounted

const DOS := "res://data/annexe/"
const AT := Vector2(1024, 3072)
const DEMI := 5120.0
const VIEUX := Rect2(-2048, -2048, 8192, 8192)      # premier domaine
const XV := -1820.0                                 # en deçà, les arbres, rochers et parois d'origine ; au-delà, ceux de l'annexe
const ZV := 5720.0
static func rect() -> Rect2: return Rect2(AT - Vector2(DEMI, DEMI), Vector2(DEMI, DEMI) * 2.0)
static func vieux(x: float, z: float) -> bool: return x >= XV and z < ZV

# ---- lecture d'avance, sur les autres cœurs
static var _webp := {}       # nom -> image
static var _brut := {}       # nom -> octets
static var _tex := {}
static var _im := {}
static var _jobs := {}
static func prepare() -> void:
	if not _jobs.is_empty(): return
	for nom in ["core_mask_low_o", "core_mask_low_s", "core_tint_o", "core_tint_s", "sun_core_o", "sun_core_s", "glow_o", "glow_s", "paroi_bord_o", "paroi_bord_s"]: _webp[nom] = null; _jobs[nom] = WorkerThreadPool.add_task(func(): _pose(_webp, nom, _lis(nom)), true)
	for nom in ["relief", "groom"]: _brut[nom] = null; _jobs[nom] = WorkerThreadPool.add_task(func(): _pose(_brut, nom, _ouvre(DOS + nom + ".bin")), true)
static var _mu := Mutex.new()
static func _pose(d: Dictionary, k: String, v: Variant) -> void: _mu.lock(); d[k] = v; _mu.unlock()
static func _ouvre(p: String) -> PackedByteArray: var b := FileAccess.get_file_as_bytes(p); return b.slice(4).decompress(b.decode_u32(0), FileAccess.COMPRESSION_DEFLATE)
## images.bin : [nombre, puis nom, octets d'une image webp sans perte]… ; les images rares (Ultra, neige des pistes) ne sont ouvertes que le jour où on les demande
static func _lis(nom: String) -> Image:
	var f := FileAccess.open(DOS + "images.bin", FileAccess.READ); if f == null: return null
	for i in f.get_32():
		var n := f.get_buffer(f.get_32()).get_string_from_utf8(); var l := f.get_32()
		if n == nom: var im := Image.new(); im.load_webp_from_buffer(f.get_buffer(l)); return im
		f.seek(f.get_position() + l)
	return null
static func _attend(nom: String) -> void:
	prepare(); if _jobs.get(nom, -1) >= 0: WorkerThreadPool.wait_for_task_completion(_jobs[nom]); _jobs[nom] = -1

## image du domaine entier : celle du premier, entourée des deux morceaux de l'annexe (ouest, puis tout le sud)
static func image(nom: String, garde := false) -> Image:
	if _im.has(nom): return _im[nom]
	var a := (load("res://data/%s.png" % nom) as Texture2D).get_image(); if a.has_mipmaps(): a.clear_mipmaps()
	var o := colle(a, nom); if garde: _im[nom] = o
	return o
static func colle(a: Image, nom: String) -> Image:
	var n := a.get_width(); var q := n / 4; var o := Image.create(n + q, n + q, false, a.get_format()); o.blit_rect(a, Rect2i(0, 0, n, n), Vector2i(q, 0))
	for c in ["_o", "_s"]:
		_attend(nom + c); var b: Image = _webp.get(nom + c); if b == null: b = _lis(nom + c)
		if b == null: push_warning("annexe : " + nom + c + " manque"); continue
		if b.get_format() != a.get_format(): b = b.duplicate(); b.convert(a.get_format())
		o.blit_rect(b, Rect2i(Vector2i.ZERO, b.get_size()), Vector2i(0, 0 if c == "_o" else n))
	return o
static func tex(nom: String) -> ImageTexture:
	if not _tex.has(nom): _tex[nom] = ImageTexture.create_from_image(image(nom)); _im.erase(nom)
	return _tex[nom]
## à la fin du chargement : il ne reste que les textures
static func vide() -> void:
	for k in _jobs: _attend(k)
	_webp.clear(); _brut.clear(); _im.clear()
static func fin() -> void: vide(); _tex.clear(); _jobs.clear()

# ---- relief : deux bandes posées sur l'ancien (elles le mordent un peu : son bord avait été adouci)
const N := 5120
const OUEST := 1184          # mailles de 2 m, de x = -4096 à -1728
const SUD := 3840            # première ligne de la bande du sud (z = 5632)
static func relief(vieux_: PackedByteArray) -> PackedByteArray:
	_attend("relief"); var b: PackedByteArray = _brut.relief; var o := PackedByteArray(); var lo := OUEST * 4
	for j in SUD: o.append_array(b.slice(j * lo, (j + 1) * lo)); o.append_array(vieux_.slice((j * 4096 + OUEST - 1024) * 4, (j + 1) * 4096 * 4))
	o.append_array(b.slice(SUD * lo)); _brut.erase("relief"); return o
static func groom() -> PackedByteArray:
	_attend("groom"); var b: PackedByteArray = _brut.groom; var a := FileAccess.get_file_as_bytes("res://data/groom.f16"); var o := PackedByteArray()
	for j in 2048: o.append_array(b.slice(j * 2048, (j + 1) * 2048)); o.append_array(a.slice(j * 8192, (j + 1) * 8192))
	o.append_array(b.slice(2048 * 2048)); _brut.erase("groom"); return o

# ---- listes
static var _obj: Dictionary
static func objets() -> Dictionary:
	if _obj.is_empty(): _obj = JSON.parse_string(FileAccess.get_file_as_string(DOS + "objets.json"))
	return _obj
## data/NOM.json, avec ce que l'annexe y ajoute ; nouveau tableau ou dictionnaire à chaque appel
static func json(nom: String) -> Variant:
	var a: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/%s.json" % nom)); var b: Variant = objets().get(nom)
	if b is Array: a.append_array((b as Array).duplicate(true))
	elif b is Dictionary: for k in b: if a.get(k) is Array: a[k].append_array((b[k] as Array).duplicate(true))
	if nom == "features": var r := rect(); a.farBuildings = a.farBuildings.filter(func(q): return not r.has_point(Vector2(q.pts[0][0], q.pts[0][1])))      # ceux-là sont maintenant de vrais bâtiments
	return a
## data/NOM (flottants, par groupes de n, x et z en tête)
static func floats(nom: String, n: int) -> PackedFloat32Array:
	var a := FileAccess.get_file_as_bytes("res://data/" + nom).to_float32_array(); var o := PackedFloat32Array(); var d := 0; var k := 0
	while k < a.size():      # par morceaux entiers : rares sont ceux qu'on retire
		if not vieux(a[k], a[k + 1]): o.append_array(a.slice(d, k)); d = k + n
		k += n
	o.append_array(a.slice(d)); o.append_array(FileAccess.get_file_as_bytes(DOS + nom).to_float32_array()); return o

## parois des deux fichiers, par blocs de 256 m : [sommets autour de c, normales, c, distances aux bords libres (vide s'il faut les refaire)]
static func parois() -> Array:
	var o := []
	for dos in ["res://data/", DOS]:
		var f := FileAccess.open(dos + "cliffs.bin", FileAccess.READ); var q := 0; var bords := _ouvre(dos + "cliffs_bord.bin")      # tools/make_bords_parois.py
		var nb := f.get_32(); if bords.size() != (f.get_length() - 4 - nb * 16) / 6: bords = PackedByteArray(); push_warning(dos + "cliffs_bord.bin à refaire")
		for i in nb:
			var n := f.get_32(); var c := Vector3(f.get_float(), f.get_float(), f.get_float()); var v := f.get_buffer(n * 12).to_vector3_array(); var nn := f.get_buffer(n * 12).to_vector3_array(); var b := bords.slice(q, q + n * 4); q += n * 4
			if dos != DOS and (c.x < XV + 300.0 or c.z > ZV - 300.0):      # au bord de l'ancien domaine : les faces que l'annexe remplace s'en vont
				var v2 := PackedVector3Array(); var n2 := PackedVector3Array(); var b2 := PackedByteArray()
				for k in range(0, n, 3):
					var m := c + (v[k] + v[k + 1] + v[k + 2]) / 3.0
					if vieux(m.x, m.z): v2.append_array(v.slice(k, k + 3)); n2.append_array(nn.slice(k, k + 3)); b2.append_array(b.slice(k * 4, k * 4 + 12))
				v = v2; nn = n2; b = b2
			if not v.is_empty(): o.append([v, nn, c, b])
	return o
