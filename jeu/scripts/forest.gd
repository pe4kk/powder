## Forêt : 48 600 sapins aux positions réelles (relevé IGN : MNS − MNT), à facettes (tools/make_nature.py) ;
## quatre niveaux de détail par carré (de près : tools/make_sapins.py ; de loin : scripts/sapin_loin.gd), plus deux niveaux très détaillés autour du skieur.
class_name Forest
extends Node3D

## Forêt au loin : 0 comme relevée, 1 un peu plus dense, 2 nettement plus dense. Ne change rien à moins de 300 m : ni les arbres qu'on touche, ni leur collision.
const DENSE := 0
const EXTRA := [0, 1, 2]            # sapins d'appoint essayés autour de chaque vrai sapin (voir _fill)
const LARGE := [0.0, 0.16, 0.34]    # élargissement des silhouettes au plus loin
const SHADE := [0.0, 0.38, 0.66]    # ombre du sous-bois au loin (sous_bois, dans terrain.gdshader)
var woods: ImageTexture             # voir _init
static var dense := DENSE           # --foret=0..2 : pour comparer

var xs := PackedFloat32Array()
var zs := PackedFloat32Array()
var hs := PackedFloat32Array()
var bs := PackedFloat32Array()      # hauteur relevée par l'IGN, avant grandit() : elle donne la largeur
var rs := PackedFloat32Array()
var count := 0
var _releves := 1 << 30            # les arbres suivants ne sont pas relevés : ils complètent les bois serrés (et la moitié la plus basse des cimes : au loin, elle ne se voit pas)
var _grid := {}
var _hf: HeightField
const GCELL := 8.0
var _tiles := {}                    # carré de 128 m -> {a, b : rangs de ses sapins, runs : morceaux par coin et par espèce, mi : niveau « loin »}
var _faded := []
var _shaking := []
var _mat: ShaderMaterial
var _fade: ShaderMaterial
var _near := []                     # par espèce : cinq multimesh autour du skieur (voir _pick)
var _near_mat := []
var cast_mat: ShaderMaterial
var _detail := true                 # la famille choisie a des modèles de près
var R1 := 24.0                      # modèle très détaillé en deçà, moyen jusqu'à R2 (0 : pas de très détaillé)
var R2 := 60.0
const SP := 4
const CAP := 256
var RS := 999.0                    # au-delà, l'ombre d'un arbre de près vient du modèle « tuile », moins ajouré (qualité, voir reach)
var sun: DirectionalLight3D
## Très légère : l'ombre s'arrête à 50 m, mais chaque carré de 64 m qui en approchait y passait en entier (90 000 triangles en forêt). Seuls les arbres dont l'ombre peut
## tomber dans ces 50 m la projettent, un par un, avec le modèle « tuile ».
const OMBRE := 52.0
var _nu := false                    # « Très légère »
var _peu_vu := false                # sapins à facettes relevés tôt par leur silhouette : celle-ci est allégée
var solo := false                   # et la famille choisie a des modèles de près
var _ombre_mat: ShaderMaterial
const FADE := """uniform vec3 eye;
uniform vec3 focus;
void fragment() {
	vec3 w = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz - eye; vec3 d = focus - eye; float l = length(d); d /= l; float a = dot(w, d);
	if (!IN_SHADOW_PASS && a < l + 0.4 && v_h < 1.02 * (1.0 - smoothstep(0.9, 2.1, length(w - d * a)))) discard;"""
# rameaux tout proches : le bord des palmes est découpé en aiguilles (UV : mètres le long du rameau et en travers, voir tools/make_sapins.py)
const NEEDLES := """if (UV.x > -1.0) { float ph = (UV.x - UV.y * 1.1) / 0.021, fw = max(fwidth(ph), 0.001), t = abs(fract(ph) - 0.5) * 2.0, cut = mix(0.66, 1.05, smoothstep(0.12, 0.42, fw)); if (UV.y > 0.007 && t > cut) discard; }"""

# ombre des arbres proches : la place des sommets de sapin.gdshader, rien d'autre
const PLIE := ["//INCLURE", "#include \"res://shaders/branches.gdshaderinc\"", "//BRANCHES", "VERTEX = branches(MODEL_MATRIX, VERTEX);"]
const CAST := """shader_type spatial;
#include "res://shaders/branches.gdshaderinc"
#include "res://shaders/bois.gdshaderinc"
global uniform vec3 g_eye;
uniform float r_out = 60.0;
void vertex() {
	VERTEX = bois_ombre(VERTEX, bois_nu(INSTANCE_CUSTOM.a));
	vec2 off = (MODEL_MATRIX * vec4(VERTEX.x, 0.0, VERTEX.z, 0.0)).xz; VERTEX.y += dot(INSTANCE_CUSTOM.gb, off) / length(MODEL_MATRIX[1].xyz) * (1.0 - smoothstep(0.055, 0.075, VERTEX.y));
	VERTEX = branches(MODEL_MATRIX, VERTEX); if (distance(MODEL_MATRIX[3].xz, g_eye.xz) >= r_out) VERTEX = vec3(0.0);
}"""

func _init(path: String, hf: HeightField, mask: Mask) -> void:
	for a in OS.get_cmdline_user_args(): if a.begins_with("--foret="): dense = clampi(int(a.get_slice("=", 1)), 0, 2)
	var raw := Annexe.floats(path.get_file(), 3)
	raw.append_array(Annexe.floats("groves.f32", 3))      # bosquets d'altitude (tools/place_rocks.py)
	for a in OS.get_cmdline_user_args(): if a.begins_with("--serre="): _mask = mask; raw = _serre_bois(raw, Array(a.get_slice("=", 1).split(",")).map(func(v): return float(v)))
	var bois := "res://data/bois.f32"      # --bois=fichier : une autre densité, pour comparer
	for a in OS.get_cmdline_user_args(): if a.begins_with("--bois="): bois = a.get_slice("=", 1)
	if not OS.get_cmdline_user_args().has("--sans_bois"): var l := FileAccess.get_file_as_bytes(bois).to_float32_array(); _releves = raw.size() / 3 + int(l[0] * 0.5); raw.append_array(l.slice(3))      # forêt serrée comme en vrai (tools/make_bois.py)
	count = raw.size() / 3; _releves = mini(_releves, count)
	xs.resize(count); zs.resize(count); hs.resize(count); bs.resize(count); rs.resize(count)
	for i in count:
		xs[i] = raw[i * 3]; zs[i] = raw[i * 3 + 1]; bs[i] = minf(raw[i * 3 + 2], 30.0); hs[i] = grandit(bs[i])
		rs[i] = clampf(bs[i] * 0.14, 0.35, 1.3)          # tronc et branches basses serrées : là, on ne passe pas
		var k := Vector2i(floori(xs[i] / GCELL), floori(zs[i] / GCELL))
		if not _grid.has(k): _grid[k] = PackedInt32Array()
		_grid[k].append(i)
	_hf = hf; _mask = mask
	# sapins par carré de 32 m, étalés sur quatre carrés : l'ombre du sous-bois au loin (terrain.gdshader) suit les vrais arbres, pas le masque
	var wood := PackedFloat32Array(); var nw := Annexe.N / 16; wood.resize(nw * nw)
	for i in count:
		var fx := clampf((xs[i] - hf.cx + hf.half) / 32.0 - 0.5, 0.0, nw - 2.0); var fz := clampf((zs[i] - hf.cz + hf.half) / 32.0 - 0.5, 0.0, nw - 2.0); var c := int(fx); var j := int(fz); fx -= c; fz -= j; var o := j * nw + c
		wood[o] += (1.0 - fx) * (1.0 - fz); wood[o + 1] += fx * (1.0 - fz); wood[o + nw] += (1.0 - fx) * fz; wood[o + nw + 1] += fx * fz
	_serres = wood; woods = ImageTexture.create_from_image(Image.create_from_data(nw, nw, false, Image.FORMAT_RF, wood.to_byte_array()))

## Essai (--serre=x,z,rayon[,pas]) : la forêt aussi serrée qu'aux Arcs, autour d'un seul endroit. Le relevé ne garde que les cimes les plus hautes : un arbre pour 120 m2, contre un pour 25 environ sur les photos.
## De vrais arbres, qu'on touche ; rien sur les pistes, les couloirs, les itinéraires, les remontées, les sauts ni près des bâtiments. Tirage fixe : la même forêt chez tous les joueurs.
func _serre_bois(raw: PackedFloat32Array, o: Array) -> PackedFloat32Array:
	var c := Vector2(o[0], o[1]); var R: float = o[2]; var pas: float = o[3] if o.size() > 3 else 4.8; var keep := _paths(); var g := {}; var n0 := raw.size() / 3
	var range_ := func(i: int) -> void:
		var k := Vector2i(floori(raw[i * 3] / 8.0), floori(raw[i * 3 + 1] / 8.0)); if not g.has(k): g[k] = []
		g[k].append(i)
	for i in n0: if absf(raw[i * 3] - c.x) < R + 24.0 and absf(raw[i * 3 + 1] - c.y) < R + 24.0: range_.call(i)
	var r := RandomNumberGenerator.new(); r.seed = 7; var n := int(R / pas)
	for a in range(-n, n + 1):
		for b in range(-n, n + 1):
			var p := c + Vector2(a + r.randf_range(-0.45, 0.45), b + r.randf_range(-0.45, 0.45)) * pas; var t := r.randf(); var u := r.randf(); var f := _mask.forest(p.x, p.y)
			if p.distance_to(c) > R or t > smoothstep(0.22, 0.62, f) or keep.has(Vector2i(floori(p.x / 6.0), floori(p.y / 6.0))): continue
			var libre := true
			for q in [Vector2.ZERO, Vector2(4, 0), Vector2(-4, 0), Vector2(0, 4), Vector2(0, -4)]: if _mask.piste(p.x + q.x, p.y + q.y) > 0.05 or _mask.building(p.x + q.x * 1.8, p.y + q.y * 1.8) > 0.05: libre = false; break
			if not libre: continue
			var haut := 0.0; var poids := 0.0; var k := Vector2i(floori(p.x / 8.0), floori(p.y / 8.0))
			for i in range(k.x - 2, k.x + 3): for j in range(k.y - 2, k.y + 3): for id in g.get(Vector2i(i, j), []):
				var d := Vector2(raw[id * 3], raw[id * 3 + 1]).distance_to(p); if d < 3.4: libre = false
				if id < n0: var w := 1.0 / (d + 2.0); haut += raw[id * 3 + 2] * w; poids += w
			if not libre or poids == 0.0: continue
			raw.append_array([p.x, p.y, haut / poids * (lerpf(0.72, 1.02, u) if u > 0.3 else lerpf(0.25, 0.65, u / 0.3))]); range_.call(raw.size() / 3 - 1)      # surtout des arbres mûrs, un peu de jeunes dessous
	return raw

## Le relevé de l'IGN (un point tous les 2 m) rabote les cimes, et les arbres paraissaient petits à côté du skieur : les grands gagnent jusqu'à 38 % de hauteur (médiane 19 -> 26 m, les plus hauts 41 ; un quart jusqu'à la 0.9.3), les petits de moins de 5 m rien.
## Leur largeur grandit deux fois moins (un dixième) : la place entre eux reste la même
static func grandit(h: float) -> float: return h * (1.0 + 0.38 * smoothstep(5.0, 16.0, h))

## sapin le plus « pénétré » autour d'un point
func nearest(x: float, z: float, r: float) -> Dictionary:
	var best := -1
	var bd := r
	var brad := 0.0
	var bscore := INF
	for i in range(floori((x - r - 3.0) / GCELL), floori((x + r + 3.0) / GCELL) + 1):
		for j in range(floori((z - r - 3.0) / GCELL), floori((z + r + 3.0) / GCELL) + 1):
			var a: PackedInt32Array = _grid.get(Vector2i(i, j), PackedInt32Array())
			for id in a:
				var d := Vector2(xs[id] - x, zs[id] - z).length()
				var score := d - rs[id]
				if score < bscore:
					bscore = score; best = id; bd = d; brad = rs[id]
	return {"i": best, "d": bd, "rad": brad}

## sapins dont le pied est à moins de r (large) d'un point
func around(p: Vector2, r: float) -> PackedInt32Array:
	var out := PackedInt32Array()
	for i in range(floori((p.x - r) / GCELL), floori((p.x + r) / GCELL) + 1):
		for j in range(floori((p.y - r) / GCELL), floori((p.y + r) / GCELL) + 1):
			if _grid.has(Vector2i(i, j)): out.append_array(_grid[Vector2i(i, j)])
	return out

## ce point est-il à l'ombre d'un arbre proche ? (1 : plein soleil)
func sunlit(p: Vector3, sun: Vector3) -> float:
	var f := Vector2(sun.x, sun.z); var up := sun.y / maxf(0.05, f.length()); f = f.normalized(); var lit := 1.0
	for id in around(Vector2(p.x, p.z) + f * 18.0, 22.0):
		var o := Vector2(xs[id] - p.x, zs[id] - p.z); var a := o.dot(f)
		if a < 0.0: continue
		var k := (p.y + a * up - _hf.height(xs[id], zs[id])) / hs[id]      # hauteur où le rayon croise l'arbre
		if k < 1.0: lit = minf(lit, smoothstep(0.6, 1.5, absf(o.cross(f)) / maxf(0.3, hs[id] * 0.17 * (1.0 - k))))
	return lit

## les ombres portées s'arrêtent avant les sapins de loin (Très légère) : ne pas les y chercher au pixel, l'image est la même
var _far_base: Shader
var _far_nu: Shader
var _sans_ombre := false
func sans_ombre(on: bool) -> void:
	if vrai: on = false
	if on == _sans_ombre: return
	_sans_ombre = on; if on and _far_nu == null: _far_nu = Shader.new(); _far_nu.code = _far_base.code.replace("shader_type spatial;", "shader_type spatial;\nrender_mode shadows_disabled;")
	if not vrai: for m in _far_mat: m.shader = _far_nu if on else _far_base

## réglage « Sapins » : -1, les quatre essences mêlées ; sinon une seule partout, avec exactement les mêmes modèles, images de loin et collisions que mêlées
const ESSENCES := ["Variés", "Épicéas", "Épicéas enneigés", "Pins cembro", "Mélèzes"]
var essence := -1
func choisit(e: int) -> void: if e != essence: essence = e; restyle(_famille)
## la même liste de modèles (groupes de quatre essences), chaque place prise par l'essence choisie
func assortis(l: Array) -> Array: return l if essence < 0 else range(l.size()).map(func(i): return l[i / SP * SP + essence])
func _un(v: Vector4) -> Vector4: return v if essence < 0 else Vector4.ONE * v[essence]

## change la famille d'arbres sans rien reconstruire (trois niveaux de détail x quatre espèces, puis les deux niveaux de près)
func restyle(meshes: Array) -> void:
	_famille = meshes; var real := meshes.size() > SP * 3      # familles d'origine : elles gardent leurs modèles
	_habille(vrais and real); if vrai: meshes = _arbres
	meshes = assortis(meshes); _meshes = meshes
	for m in [_mat, _fade, _plain, _near_mat[0], _near_mat[1]] + _far_mat + ([jeune] if jeune != null else []): m.set_shader_parameter("essence", essence)
	for l in 3:
		if vrai: Arbres.carre(_far_mesh[l]); _far_mat[l].set_shader_parameter("large", 0.20 if _releves < count else LARGE[dense]); continue
		_fuse(assortis(SapinLoin.models(3 if l == 0 and _peu_vu else l)) if real else meshes.slice(SP * mini(l + 1, 2), SP * mini(l + 2, 3)), _far_mesh[l], _far_mat[l])
		_far_mat[l].set_shader_parameter("w_near", _un(W_NEAR) if real else Vector4.ONE); _far_mat[l].set_shader_parameter("blanc", _un(BLANC) if real else Vector4.ZERO); _far_mat[l].set_shader_parameter("large", 0.24 if _releves < count else LARGE[dense])      # sapins à facettes : moins d'arbres au fond, un peu plus larges
	for t in _open.values():
		for e in t.groups: e.mm.mesh = meshes[e.sp]
	_detail = meshes.size() > SP * 3; solo = _nu and _detail; _cast_t = 0.0; var fins := silhouettes(3) if solo and not vrai else []      # Très légère : l'ombre vient d'une silhouette de 50 facettes, dix fois moins que le modèle « tuile »
	for i in SP:
		_near_mi[i * 5 + 3].material_override = _ombre_mat if solo else _near_mat[1]
		for q in 5:
			if _detail:
				var me: Mesh = meshes[SP * [4, 4, 4, 5 if vrai else 0, 3][q] + i]; var weld: Mesh = me.shadow_mesh if me is ArrayMesh and not vrai and (q in [1, 2] or q == 3 and solo) else null      # en réaliste, q = 3 est l'ombre en triangles pleins
				_near[i * 5 + q].mesh = fins[i] if q == 3 and not fins.is_empty() else weld if weld != null else me
			else: _near[i * 5 + q].visible_instance_count = 0; _near_mi[i * 5 + q].visible = false
	for m in [_mat, _fade]: (m as ShaderMaterial).set_shader_parameter("r_in", R2 if _detail else 0.0)
	for i in _near_was.size(): _near_was[i] = PackedInt32Array()
	_last_eye = Vector3(1e6, 0, 0); _more = true
	for o in _open.values(): o.near = true
	_allege_ombres()

## arbres réalistes (qualité Haute, voir arbres.gd) ou sapins à facettes : mêmes places, mêmes niveaux, mais d'autres matières. De loin, une image par arbre ;
## l'ombre vient de losanges pleins, un groupe par morceau de carré, sauf tout près (RS) où l'arbre projette ses vraies aiguilles.
var vrais := false                  # voulu (réglage)
var vrai := false                   # en place
var _famille := []
var _arbres := []
var _habits := {}                   # shaders des deux familles
var _ombre_vraie: ShaderMaterial
var jeune: ShaderMaterial           # petits sapins du bord des pistes (station.gd)
var simple := false                 # bords francs (sans lissage 4X)
var _simple := false
func _habille(on: bool) -> void:
	if on == vrai and simple == _simple: return
	var change := on != vrai; vrai = on; _simple = simple; var mats := [_mat, _fade, _plain, _near_mat[0], _near_mat[1]]
	if on and _arbres.is_empty():
		_arbres = Arbres.modeles(); _habits = {false: mats.map(func(m): return m.shader), true: null, "plein": Arbres.shaders(), "simple": Arbres.shaders(true)}; for m in mats: Arbres.matiere(m)
		_habits.loin = {false: _far_base, "plein": Arbres.shader_loin(false), "simple": Arbres.shader_loin(true)}; for m in _far_mat: Arbres.matiere_loin(m)
		_ombre_vraie = ShaderMaterial.new(); _ombre_vraie.shader = Shader.new(); _ombre_vraie.shader.code = Arbres.OMBRE
		jeune = ShaderMaterial.new(); jeune.set_shader_parameter("sun_core", _mat.get_shader_parameter("sun_core")); Arbres.matiere(jeune)
	if _habits.is_empty(): return
	var h: Variant = false if not on else "simple" if simple else "plein"; for i in 5: mats[i].shader = _habits[h][i]
	for l in 3: _far_mat[l].shader = _habits.loin[h] if l < 2 or not on else _nu_loin(_habits.loin[h])      # le fond commence après la dernière ombre portée (420 m) : sans cela, chaque point va la chercher pour rien
	if _sans_ombre: _sans_ombre = false; sans_ombre(not on)
	if on: jeune.shader = _habits[h][5]
	if not change: return
	for i in SP: for q in [1, 2]: _near_mi[i * 5 + q].material_override = _near_mat[1] if on else cast_mat
	for t in _open.values(): for g in t.groups: _ote(g)
	_open.clear(); _growing.clear(); _faded.clear(); _shaking.clear(); _more = true

var _nus := {}
func _nu_loin(s: Shader) -> Shader:
	if not _nus.has(s): _nus[s] = Shader.new(); _nus[s].code = s.code.replace("render_mode ", "render_mode shadows_disabled, ")
	return _nus[s]

var masque: Masquage               # ce que la montagne cache
func confie(m: Masquage) -> void:
	masque = m
	for t in _tiles.values():
		for g in [t.mi, t.far, t.back]: m.ajoute(g)
	for o in _open.values():
		for g in o.groups: m.ajoute(g.mi)
func _ote(g: Dictionary) -> void:
	if masque != null: masque.retire(g.mi)
	g.mi.queue_free(); if g.om != null: g.om.queue_free()

## quatre modèles dans une table lue par le shader (sapin_loin.gdshader) : un carré de forêt = un appel de dessin
func _fuse(four: Array, out: ArrayMesh, mat: ShaderMaterial) -> void:
	var arrs := four.map(func(m): return (m as Mesh).surface_get_arrays(0)); var n := 0; var box := AABB()
	for k in SP: n = maxi(n, arrs[k][Mesh.ARRAY_VERTEX].size()); box = four[k].get_aabb() if k == 0 else box.merge(four[k].get_aabb())
	var t := PackedFloat32Array(); t.resize(n * SP * 8)
	for k in SP:
		var v: PackedVector3Array = arrs[k][Mesh.ARRAY_VERTEX]; var nr: PackedVector3Array = arrs[k][Mesh.ARRAY_NORMAL]; var c: PackedColorArray = arrs[k][Mesh.ARRAY_COLOR]
		for i in v.size():
			var o := (k * 2 * n + i) * 4; var q := o + n * 4
			t[o] = v[i].x; t[o + 1] = v[i].y; t[o + 2] = v[i].z; t[o + 3] = c[i].r8 + c[i].g8 * 256 + c[i].b8 * 65536
			t[q] = nr[i].x; t[q + 1] = nr[i].y; t[q + 2] = nr[i].z
	mat.set_shader_parameter("table", ImageTexture.create_from_image(Image.create_from_data(n, SP * 2, false, Image.FORMAT_RGBAF, t.to_byte_array())))
	var arr := []; arr.resize(Mesh.ARRAY_MAX); var p := PackedVector3Array(); p.resize(n); arr[Mesh.ARRAY_VERTEX] = p
	out.clear_surfaces(); out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr); var side := box.size * Vector3(0.25, 0.0, 0.25); out.custom_aabb = AABB(box.position - side, box.size + side * 2.0)      # place pour l'élargissement

## place, forme et teinte d'un sapin
func _tree_xf(id: int) -> Transform3D:
	var o := _rank[id] * 16
	return Transform3D(Vector3(_buf[o], _buf[o + 4], _buf[o + 8]), Vector3(_buf[o + 1], _buf[o + 5], _buf[o + 9]), Vector3(_buf[o + 2], _buf[o + 6], _buf[o + 10]), Vector3(_buf[o + 3], _buf[o + 7], _buf[o + 11]))

## arbres très détaillés autour de l'œil : choisis dès que l'œil a bougé de 3 m ou tourné de 12°.
## Par espèce, cinq groupes : 0 moyen vu, sans ombre ; 1 son ombre ; 2 ombre d'un arbre hors champ ; 3 ombre au modèle « tuile » (au-delà de RS) ; 4 très détaillé.
## Les ombres 1 et 2 passent par la forme soudée du même modèle (trois fois moins de sommets) et par un shader sans pixels à trier : même ombre, moins cher.
## Un arbre hors champ dont l'ombre ne peut pas entrer dans l'image n'est pas envoyé du tout.
const PAS_VUE := 1.5                # le tri se refait tous les 1,5 m : plus il est frais, moins il faut de marge, donc d'arbres détaillés envoyés pour rien (marge = demi-fondu 5 m + PAS_VUE + 0,5)
func _pick(eye: Vector3, dir: Vector3) -> void:
	if _more or Vector2(eye.x - _at.x, eye.z - _at.y).length_squared() > 36.0: _stream(eye); _suit_doubles(eye)
	var m2 := 7.0; var pres2 := (R2 + m2) * (R2 + m2); var long := 0.0 if sun == null else clampf(14.0 * Vector2(sun.global_basis.z.x, sun.global_basis.z.z).length() / maxf(0.05, sun.global_basis.z.y), 0.0, 90.0)      # longueur de l'ombre d'un sapin
	var far := R2 + m2 if not solo else OMBRE + long; var far2 := far * far; var m1 := 7.0 if vrai else 6.0; var near2 := (R1 + m1) * (R1 + m1) if R1 > 0.0 else -1.0; var trop2 := maxf(0.0, R1 - 7.0) * maxf(0.0, R1 - 7.0) if vrai and R1 > 0.0 else -1.0; var cast2 := (RS + 7.0) * (RS + 7.0) if vrai else RS * RS; var half := _hf.half
	# champ de vision vu de dessus, élargi de 15° et de M mètres : f.q > -M et |r.q| < T f.q + M
	const M := 7.5
	var flat := Vector2(dir.x, dir.z); var c := flat.length(); var f := flat / maxf(c, 0.001); var tv := 1.0; var th := 1.8; var cam := get_viewport().get_camera_3d() if is_inside_tree() else null
	if cam != null: tv = tan(deg_to_rad(cam.fov) * 0.5); var sz := get_viewport().get_visible_rect().size; th = tv * sz.x / maxf(1.0, sz.y)
	var open := c - absf(dir.y) * tv; var ang := atan(th / open) + 0.26 if open > 0.15 else PI
	var all := ang > 1.45; var T := tan(minf(ang, 1.45))
	var l := Vector2.ZERO if sun == null else -Vector2(sun.global_basis.z.x, sun.global_basis.z.z).normalized()      # sens des ombres
	var b0 := l.dot(f); var b1 := T * b0 - (l.y * f.x - l.x * f.y); var b2 := T * b0 + (l.y * f.x - l.x * f.y)
	_casters(eye, f, 1e9 if all else T, l)
	if not _detail: return      # familles sans modèles de près : les carrés, eux, gardent des ombres à jour
	for ids in _near_ids: ids.clear()
	for tz in range(floori((eye.z - _hf.cz - far + half) / TILE), floori((eye.z - _hf.cz + far + half) / TILE) + 1):
		for tx in range(floori((eye.x - _hf.cx - far + half) / TILE), floori((eye.x - _hf.cx + far + half) / TILE) + 1):
			var t: Dictionary = _tiles.get(Vector2i(tx, tz), NONE)
			for g: PackedInt32Array in t.get("runs", []):      # [espèce, premier, dernier + 1, x, z] par coin de carré
				var bx := g[3]; var bz := g[4]
				if bx > eye.x + far or bx + SUB < eye.x - far or bz > eye.z + far or bz + SUB < eye.z - far: continue
				var s := g[0] * 5
				for k in range(g[1], g[2]):
					var ox := _px[k] - eye.x; var oz := _pz[k] - eye.z; var d2 := ox * ox + oz * oz
					if d2 > far2: continue
					var a := ox * f.x + oz * f.y; var w := oz * f.x - ox * f.y; var porte := not vrai or d2 < cast2
					if solo:
						var t2 := clampf(-ox * l.x - oz * l.y, 0.0, long); var qx := ox + l.x * t2; var qz := oz + l.y * t2; porte = qx * qx + qz * qz < OMBRE * OMBRE
						if d2 > pres2 and not porte: continue
					if all or (a > -M and absf(w) < T * maxf(a, 0.0) + M):
						if d2 < near2: _near_ids[s + 4].append(k)
						if d2 <= pres2 and d2 > trop2: _near_ids[s].append(k)
						if porte: _near_ids[s + (1 if d2 < cast2 and not (vrai and solo) else 3)].append(k)
						continue
					if not porte: continue
					if l != Vector2.ZERO:                     # demi-droite d'ombre contre les trois bords du champ
						var lo := 0.0; var hi := 1e9; var p0 := a + M; var p1 := T * a - w + M; var p2 := T * a + w + M
						if p0 < 0.0: lo = maxf(lo, -p0 / b0) if b0 > 0.0 else 1e10
						elif b0 < 0.0: hi = minf(hi, -p0 / b0)
						if p1 < 0.0: lo = maxf(lo, -p1 / b1) if b1 > 0.0 else 1e10
						elif b1 < 0.0: hi = minf(hi, -p1 / b1)
						if p2 < 0.0: lo = maxf(lo, -p2 / b2) if b2 > 0.0 else 1e10
						elif b2 < 0.0: hi = minf(hi, -p2 / b2)
						if lo > hi: continue
					_near_ids[s + (2 if d2 < cast2 and not (vrai and solo) else 3)].append(k)
	for q in _near_ids.size():
		var ids := _near_ids[q]; var n := mini(ids.size(), CAP); var mm: MultiMesh = _near[q]
		if n == 0:
			if mm.visible_instance_count != 0: mm.visible_instance_count = 0; _near_was[q] = PackedInt32Array()
			_near_mi[q].visible = false; continue      # vide mais visible, Godot l'enverrait quand même à la carte
		if ids == _near_was[q]: continue      # mêmes arbres qu'au choix précédent
		_near_was[q] = ids.duplicate()
		var b := PackedFloat32Array(); var lo := Vector3(INF, INF, INF); var hi := -lo
		for k in n:
			var o := ids[k] * 16; b.append_array(_buf.slice(o, o + 16))
			var p := Vector3(_buf[o + 3], _buf[o + 7], _buf[o + 11]); lo = lo.min(p); hi = hi.max(p + Vector3(0, _buf[o + 5], 0))
		b.resize(CAP * 16); mm.buffer = b; mm.visible_instance_count = n; _near_mi[q].visible = true
		for z in _shaking:      # un arbre en train de se balancer garde sa pose
			var r := ids.find(z.r)
			if r >= 0 and r < n and z.has("now"): mm.set_instance_transform(r, z.now)
		_near_mi[q].custom_aabb = AABB(lo, hi - lo).grow(REACH)

## carrés dont l'ombre ne peut pas tomber dans le champ : ils ne la projettent plus (Godot les gardait dans les quatre passes d'ombre dès qu'ils étaient du côté du soleil)
func _casters(eye: Vector3, f: Vector2, T: float, l: Vector2) -> void:
	if l == Vector2.ZERO: return
	if l.distance_squared_to(_sun_way) > 1e-6: _sun_way = l; _reach.clear(); _cast_t = 0.0
	if _cast_at.distance_squared_to(eye) < 64.0 and _cast_dir.dot(f) > 0.978 and _cast_t == T: return
	_cast_at = eye; _cast_dir = f; _cast_t = T
	const M := 110.0                    # demi-diagonale d'un carré, plus de la marge
	var G := M * sqrt(1.0 + T * T)
	var b0 := l.dot(f); var b1 := T * b0 - (l.y * f.x - l.x * f.y); var b2 := T * b0 + (l.y * f.x - l.x * f.y); var c := _tile_of(eye.x, eye.z); var half := _hf.half
	for tz in range(c.y - 5, c.y + 6):
		for tx in range(c.x - 5, c.x + 6):
			var k := Vector2i(tx, tz); var t: Dictionary = _tiles.get(k, NONE)
			if not t.has("mi"): continue
			var ox := (tx + 0.5) * TILE - half + _hf.cx - eye.x; var oz := (tz + 0.5) * TILE - half + _hf.cz - eye.z; var on := not solo
			if on and T < 1e8:
				if not _reach.has(k): _reach[k] = _shadow_reach(k, l)
				var a := ox * f.x + oz * f.y; var w := oz * f.x - ox * f.y; var lo := 0.0; var hi: float = _reach[k]; var p0 := a + M; var p1 := T * a - w + G; var p2 := T * a + w + G
				if p0 < 0.0: lo = maxf(lo, -p0 / b0) if b0 > 0.0 else 1e10
				elif b0 < 0.0: hi = minf(hi, -p0 / b0)
				if p1 < 0.0: lo = maxf(lo, -p1 / b1) if b1 > 0.0 else 1e10
				elif b1 < 0.0: hi = minf(hi, -p1 / b1)
				if p2 < 0.0: lo = maxf(lo, -p2 / b2) if b2 > 0.0 else 1e10
				elif b2 < 0.0: hi = minf(hi, -p2 / b2)
				on = lo <= hi
			if t.on == on: continue
			t.on = on; var how := _porte(t); t.mi.cast_shadow = how; for x in _doubles.get(k, []): x.visible = on
			if _open.has(k):
				for g in _open[k].groups:
					if g.om != null: g.om.visible = on
					else: g.mi.cast_shadow = how

## jusqu'où peut aller l'ombre des arbres d'un carré : dès que le rayon rasant passe sous le point le plus bas du terrain, il n'y a plus rien à ombrer
func _shadow_reach(k: Vector2i, l: Vector2) -> float:
	var sl := sun.global_basis.z; var fall := sl.y / maxf(0.01, Vector2(sl.x, sl.z).length()); var top: float = _tiles[k].top; var n := int(_hf.half * 2.0 / 64.0)
	if _low.is_empty():
		_low.resize(n * n)
		for j in n: for i in n: _low[j * n + i] = _hf.base((i + 0.5) * 64.0 - _hf.half + _hf.cx, (j + 0.5) * 64.0 - _hf.half + _hf.cz)
	var d := 0.0
	while d < 700.0:
		var cx := floori(k.x * 2.0 + 0.5 + l.x * d / 64.0); var cz := floori(k.y * 2.0 + 0.5 + l.y * d / 64.0); var low := INF
		for j in range(maxi(cz - 1, 0), mini(cz + 3, n)):
			for i in range(maxi(cx - 1, 0), mini(cx + 3, n)): low = minf(low, _low[j * n + i])
		if top - maxf(0.0, d - 91.0) * fall < low - 30.0: return d      # 30 m : marge pour le relief entre deux points
		d += 32.0
	return d

## niveau « tuile » (moins de 200 m) : créé à l'approche, rendu au loin ; un seul groupe par image (see_through), sauf urgence
func _stream(eye: Vector3) -> void:
	var half := _hf.half; var e := Vector2(eye.x - _hf.cx + half, eye.z - _hf.cz + half); _at = Vector2(eye.x, eye.z); _more = false
	for r in 4:      # d'abord ce qui se voit déjà
		for tz in range(floori(e.y / TILE) - r, floori(e.y / TILE) + r + 1):
			for tx in range(floori(e.x / TILE) - r, floori(e.x / TILE) + r + 1):
				if maxi(absi(tx - floori(e.x / TILE)), absi(tz - floori(e.y / TILE))) != r: continue
				var key := Vector2i(tx, tz)
				if not _tiles.has(key): continue
				var d := e.distance_to(Vector2(tx + 0.5, tz + 0.5) * TILE)
				if d > SHOW0 + 150.0: continue
				if not _open.has(key): _open[key] = {"groups": [], "near": true}
				if d < SHOW0 + 92.0: _grow(key, 99)
				elif not _growing.has(key) and _open[key].groups.size() < _tiles[key].runs.size(): _growing.append(key)
	for key in _open.keys():
		var c := Vector2(key.x + 0.5, key.y + 0.5) * TILE
		if e.distance_to(c) > SHOW0 + 230.0:
			for g in _open[key].groups: _ote(g)
			_open.erase(key); continue
		# le tramage qui passe la main aux arbres détaillés ne sert qu'aux carrés proches ; ailleurs, le même shader sans discard
		var near := _detail and e.distance_to(c) < R2 + 12.0 + TILE * 0.71; var o: Dictionary = _open[key]
		if not near and not o.near: continue
		o.near = near
		for g in o.groups:
			var b: Rect2 = g.box; var q := Vector2(clampf(eye.x, b.position.x, b.end.x), clampf(eye.z, b.position.y, b.end.y))
			g.near = near and q.distance_squared_to(_at) < (R2 + 12.0) * (R2 + 12.0)
			var m: Material = _fade if g.faded else (_mat if g.near else _plain)
			if g.mi.material_override != m: g.mi.material_override = m

func _grow(key: Vector2i, n: int) -> void:
	var t: Dictionary = _tiles[key]; var groups: Array = _open[key].groups
	for k in range(groups.size(), mini(groups.size() + n, t.runs.size())):
		var g: PackedInt32Array = t.runs[k]
		var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_custom_data = true; mm.mesh = _meshes[g[0]]; mm.instance_count = g[2] - g[1]
		mm.set_instance_transform(0, Transform3D()); mm.buffer = _buf.slice(g[1] * 16, g[2] * 16)      # premier appel : garde une copie côté processeur (secousses sans relire la carte)
		var mi := MultiMeshInstance3D.new(); mi.multimesh = mm; mi.material_override = _plain; mi.cast_shadow = _porte(t); add_child(mi)
		var om: MultiMeshInstance3D = null
		if vrai:      # la relève se fait arbre par arbre, dans les shaders
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; mi.visibility_range_end = SHOW0 + 80.0; om = MultiMeshInstance3D.new(); om.multimesh = MultiMesh.new(); om.multimesh.transform_format = MultiMesh.TRANSFORM_3D; om.multimesh.use_custom_data = true
			om.multimesh.mesh = _meshes[SP * 5 + g[0]]; om.multimesh.instance_count = mm.instance_count; om.multimesh.buffer = _buf.slice(g[1] * 16, g[2] * 16); om.material_override = _ombre_vraie; om.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY; om.visibility_range_end = SHOW0 + 80.0; om.visible = t.on; add_child(om)
		else: RenderingServer.instance_set_visibility_parent(mi.get_instance(), t.mi.get_instance())      # visible exactement quand le niveau suivant se cache
		if masque != null: masque.ajoute(mi)
		groups.append({"om": om, "mm": mm, "mi": mi, "sp": g[0], "a": g[1], "b": g[2], "box": Rect2(g[3], g[4], SUB, SUB), "near": false, "faded": false})

## tronc et feuillage tels qu'ils sont dessinés (mesurés sur les modèles), pour la collision. Hauteurs de 0 à 1, largeurs dans l'unité du modèle.
const TRONC := [0.040, 0.005]                     # rayon au pied, à la cime
const FEUILLE := [[0.27, 0.29, 0.25, 0.23, 0.20, 0.17, 0.145, 0.115, 0.08, 0.035, 0.0], [0.25, 0.25, 0.24, 0.21, 0.19, 0.165, 0.14, 0.12, 0.08, 0.04, 0.0], [0.0, 0.19, 0.26, 0.31, 0.32, 0.31, 0.28, 0.235, 0.22, 0.13, 0.0], [0.0, 0.33, 0.29, 0.27, 0.23, 0.20, 0.18, 0.13, 0.09, 0.06, 0.0]]      # par essence, tous les dixièmes
const DENSE_F := [0.9, 1.0, 1.0, 0.6]             # le mélèze n'a pas d'aiguilles en hiver
## [rayon du tronc à cette altitude (0 : au-dessus de la cime), part du feuillage traversée de 0 à 1] pour un corps debout en p
func touche(i: int, p: Vector3, debout := true) -> Vector2:
	var k := _rank[i] * 16; var h := _buf[k + 5]; var y := (p.y - _buf[k + 7]) / h; var nu := floorf(absf(_buf[k + 15]) * 0.5) / 30.0
	if y > 1.0: return Vector2.ZERO
	var w := sqrt(_buf[k] * _buf[k] + _buf[k + 8] * _buf[k + 8]); var l := Vector2(p.x - _buf[k + 3], p.z - _buf[k + 11]).length(); var sp := essence if essence >= 0 else (1 if _buf[k + 12] < 0.0 else 0) + (2 if _buf[k + 15] < 0.0 else 0); var f := 0.0
	for q in [0.5, 1.3] if debout else [0.0]:
		var ym: float = (y + q / h - nu) / (1.0 - nu); if ym < 0.0: continue
		var u := clampf(ym, 0.0, 1.0) * 10.0; var a := mini(int(u), 9); var r: float = lerpf(FEUILLE[sp][a], FEUILLE[sp][a + 1], u - a) * w * (1.0 - 0.55 * nu)
		if l < r: var e := 1.0 - l / r; f += e * (0.4 + 0.6 * e)
	return Vector2(lerpf(TRONC[0], TRONC[1], clampf(y, 0.0, 1.0)) * w, f * DENSE_F[sp] * (0.5 if debout else 1.0))

## le skieur avance dans le feuillage : son chemin est gardé 2,7 s, les shaders y plient puis relâchent les branches (branches.gdshaderinc)
const PAS := 24
var _pas := []                      # [place, âge, sens, rattaché au précédent (plus vieux)], du plus récent au plus vieux
var _allure := 0.0
var _sens := Vector3.ZERO
var _dedans := false
func passe(p: Vector3, v: Vector3, dt: float) -> void:
	_allure = v.length(); if _allure > 0.8: _sens = v / _allure
	for e in _pas: e[1] += dt
	while not _pas.is_empty() and _pas[-1][1] > 2.7: _pas.pop_back()
	var dans := false
	if p.distance_squared_to(_last_eye) < 1600.0:
		for i in around(Vector2(p.x, p.z), 6.5):
			var k := _rank[i] * 16; var d2 := Vector2(p.x - _buf[k + 3], p.z - _buf[k + 11]).length_squared(); var r := _buf[k + 5] * 0.22 + 1.2
			if d2 < r * r and p.y < _buf[k + 7] + _buf[k + 5]: dans = true; break
	if dans:
		if not _dedans: _pas.push_front([p, 0.0, _sens, false]); _pas.push_front([p, 0.0, _sens, true])
		else:
			_pas[0] = [p, 0.0, _sens, _pas[0][3]]      # tête : là où il est
			if _pas.size() > 1 and p.distance_to(_pas[1][0]) > maxf(0.6, _allure * 0.12): _pas.push_front([p, 0.0, _sens, true])
		if _pas.size() > PAS: _pas.resize(PAS)
	_dedans = dans and not _pas.is_empty()
	if _pas.is_empty() and _pas_mis == 0: return
	_pas_mis = _pas.size(); var a := PackedVector4Array(); var b := PackedVector4Array(); a.resize(PAS); b.resize(PAS); var lo := Vector3(INF, INF, INF); var hi := -lo
	for i in _pas_mis:
		var e: Array = _pas[i]; var c: Vector3 = e[0]; var s: Vector3 = e[2]; lo = lo.min(c); hi = hi.max(c)
		a[i] = Vector4(c.x, c.y, c.z, e[1]); b[i] = Vector4(s.x, s.y, s.z, 1.0 if i > 0 and _pas[i - 1][3] else 0.0)      # dans le shader, un point se rattache au plus récent qui le suit
	var zone := Vector4((lo.x + hi.x) * 0.5, (lo.z + hi.z) * 0.5, Vector2(hi.x - lo.x, hi.z - lo.z).length() * 0.5, hi.y) if _pas_mis > 0 else Vector4.ZERO
	for m: ShaderMaterial in [_fade, _near_mat[0], _near_mat[1], cast_mat, _ombre_mat]:
		m.set_shader_parameter("pas_n", _pas_mis)
		if _pas_mis > 0: m.set_shader_parameter("pas_a", a); m.set_shader_parameter("pas_b", b); m.set_shader_parameter("pas_zone", zone)
var _pas_mis := 0

## secoue un sapin : il ploie dans le sens du choc puis se balance
func shake(i: int, dir: Vector2, force: float) -> void:
	for s in _shaking:
		if s.i == i: s.a = maxf(s.a, force); s.t = 0.0; return
	if i >= _rank.size(): return
	var k := _rank[i]; var t0 := _tree_xf(i)
	for g in _open.get(_tile_of(xs[i], zs[i]), {"groups": []}).groups:
		if k >= g.a and k < g.b: _shaking.append({"i": i, "r": k, "mm": g.mm, "k": k - g.a, "t0": t0, "a": force, "t": 0.0, "ax": Vector3(dir.y, 0, -dir.x)}); return

func frame(dt: float) -> void:
	for n in range(_shaking.size() - 1, -1, -1):
		var s: Dictionary = _shaking[n]; s.t += dt
		var a: float = s.a * 0.075 * exp(-s.t * 2.2) * sin(s.t * (5.0 + 40.0 / maxf(4.0, hs[s.i])) + 0.6) * minf(1.0, s.t * 12.0); var t: Transform3D = s.t0
		if s.t > 2.6: a = 0.0; _shaking.remove_at(n)
		var now := Transform3D(Basis(s.ax, a) * t.basis, t.origin)
		s.now = now
		if is_instance_valid(s.mm): s.mm.set_instance_transform(s.k, now)
		for q in _near_ids.size():
			var r := _near_was[q].find(s.r)
			if r >= 0 and r < CAP: _near[q].set_instance_transform(r, now)

func _tile_of(x: float, z: float) -> Vector2i:
	var n := int(2.0 * _hf.half / TILE) - 1
	return Vector2i(clampi(floori((x - _hf.cx + _hf.half) / TILE), 0, n), clampi(floori((z - _hf.cz + _hf.half) / TILE), 0, n))

## les branches entre la caméra et le skieur s'effacent ; réservé aux carrés de forêt où ils se trouvent (le reste garde le shader simple)
var perce := true                   # Réglages → « Voir à travers les arbres » ; Non : seules les branches collées à l'œil (à peine plus d'un mètre) s'effacent, on traverse le feuillage pour de bon
func see_through(eye: Vector3, focus: Vector3) -> void:
	if sous != null: sous.suit(eye)
	if _fade == null: return
	RenderingServer.global_shader_parameter_set("g_eye", eye); var vu := focus + (eye - focus).limit_length(0.7) * clampf(_allure * 0.25 - 0.4, 0.0, 1.0)      # en marche, les branches qu'il touche restent visibles ; à l'arrêt, elles s'effacent pour qu'on le voie
	if not perce: focus = eye + (focus - eye).normalized() * 0.8; vu = focus
	for m in _eye_mats: m.set_shader_parameter("eye", eye); m.set_shader_parameter("focus", vu)
	var cam := get_viewport().get_camera_3d(); var dir := -cam.global_basis.z if cam != null else (focus - eye).normalized()
	if not _growing.is_empty():
		var key: Vector2i = _growing[0]
		if _open.has(key): _grow(key, 1)
		if not _open.has(key) or _open[key].groups.size() == _tiles[key].runs.size(): _growing.pop_front()
	if sun != null and not sun.global_basis.z.is_equal_approx(_last_sun): _last_sun = sun.global_basis.z; _reach.clear(); _cast_t = 0.0; _more = true      # l'ambiance a changé
	if _more or _last_eye.distance_squared_to(eye) > PAS_VUE * PAS_VUE or _last_dir.dot(dir) < 0.978 or absf(_last_fov - (cam.fov if cam != null else 0.0)) > 6.0: _last_eye = eye; _last_dir = dir; _last_fov = cam.fov if cam != null else 0.0; _pick(eye, dir)
	var a := Vector2(minf(eye.x, focus.x), minf(eye.z, focus.z)) - Vector2(5, 5); var b := Vector2(maxf(eye.x, focus.x), maxf(eye.z, focus.z)) + Vector2(5, 5)
	var box := Rect2(a, b - a); var k0 := _tile_of(a.x, a.y); var k1 := _tile_of(b.x, b.y)
	for g in _faded:
		if not is_instance_valid(g.mi): continue
		if not box.intersects(g.box): g.faded = false; g.mi.material_override = _mat if g.near else _plain
	_faded.clear()
	for z in range(k0.y, k1.y + 1):
		for x in range(k0.x, k1.x + 1):
			for g in _open.get(Vector2i(x, z), NONE).groups:
				if not box.intersects(g.box): continue
				if not g.faded: g.faded = true; g.mi.material_override = _fade
				_faded.append(g)

const NONE := {"groups": []}
const TILE := 128.0
const SUB := 64.0                   # le niveau « tuile » est découpé plus fin : moins d'arbres hors champ et dans les passes d'ombre
var SHOW0 := 200.0                   # portée du niveau « tuile » (voir reach)
const REACH := 14.0                 # demi-largeur d'un grand arbre, avec de la marge
var _buf := PackedFloat32Array()    # 16 nombres par sapin (repère, teinte), rangés par carré de 512 m, de 128 m, de SUB, puis par espèce
var _px := PackedFloat32Array()
var _pz := PackedFloat32Array()
var _rank := PackedInt32Array()     # numéro du sapin -> rang dans _buf
var _open := {}                     # carrés dont le niveau « tuile » existe
var _meshes := []
var _near_mi := []
var _near_ids: Array[PackedInt32Array] = []
var _near_was: Array[PackedInt32Array] = []
var _plain: ShaderMaterial
var _far_all := []                  # [multimesh de loin, nombre de vrais sapins]
var _far_mesh: Array[ArrayMesh] = []
var _far_mat: Array[ShaderMaterial] = []
var _eye_mats := []
var _sun_way := Vector2.ZERO
var _reach := {}
var _cast_at := Vector3(1e6, 0, 0)
var _cast_dir := Vector2.ZERO
var _cast_t := 0.0
var _low := PackedFloat32Array()    # altitude d'un point tous les 64 m (portée des ombres)
var _at := Vector2(1e6, 0)          # endroit du dernier _stream
var _more := true                   # tout revoir au prochain choix
var _growing := []                  # carrés en cours de création
var _last_eye := Vector3(1e6, 0, 0)
var _last_dir := Vector3.ZERO
var _last_fov := 0.0
var _last_sun := Vector3.ZERO
func build(base: Material, meshes: Array) -> void:
	_mat = base.duplicate(); _mat.shader = load("res://shaders/sapin.gdshader"); _mat.set_shader_parameter("ample", 0.14 if dense > 0 else 0.0)
	_fade = _mat.duplicate(); var sh := Shader.new(); sh.code = _mat.shader.code.replace("void fragment() {", FADE).replace(PLIE[0], PLIE[1]).replace(PLIE[2], PLIE[3]); _fade.shader = sh
	_plain = _mat.duplicate(); var sp := Shader.new(); sp.code = _mat.shader.code.replace("if (v_h >= v_show.x || v_h < v_show.y) VERTEX = vec3(0.0);", ""); _plain.shader = sp
	_eye_mats = [_fade]
	for l in 2:
		var m: ShaderMaterial = _fade.duplicate(); m.set_shader_parameter("r_in", 0.0 if l == 0 else R1); m.set_shader_parameter("r_out", R1 if l == 0 else R2); m.set_shader_parameter("shadow_all", float(l)); if l == 0: var near := Shader.new(); near.code = sh.code.replace("//AIGUILLES", NEEDLES); m.shader = near
		_near_mat.append(m); _eye_mats.append(m)
	cast_mat = ShaderMaterial.new(); cast_mat.shader = Shader.new(); cast_mat.shader.code = CAST; cast_mat.set_shader_parameter("r_out", R2); _ombre_mat = cast_mat.duplicate(); _ombre_mat.set_shader_parameter("r_out", 1e6)
	for i in SP:
		for q in 5:
			var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_custom_data = true; mm.instance_count = CAP; mm.set_instance_transform(0, Transform3D()); mm.visible_instance_count = 0
			var mi := MultiMeshInstance3D.new(); mi.multimesh = mm; mi.material_override = cast_mat if q in [1, 2] else _near_mat[0 if q == 4 else 1]
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY if q in [1, 2, 3] else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(mi)
			_near.append(mm); _near_mi.append(mi); _near_ids.append(PackedInt32Array()); _near_was.append(PackedInt32Array())
	var far := ShaderMaterial.new(); far.shader = load("res://shaders/sapin_loin.gdshader"); far.set_shader_parameter("sun_core", base.get_shader_parameter("sun_core"))
	_far_base = far.shader; for l in 3: _far_mesh.append(ArrayMesh.new()); _far_mat.append(far.duplicate())
	_meshes = meshes; _layout(); _fill(); restyle(meshes)
	# très loin : carrés de 256 m, puis fond par carrés de 512 m : bien moins d'appels de dessin ; un niveau s'affiche quand le suivant se cache : ni trou ni doublon
	var big := {}
	for l in [2, 1]:
		for k: Vector2i in _tiles:
			var t: Dictionary = _tiles[k]; var g := Vector3i(k.x >> l, k.y >> l, l)
			if not big.has(g): big[g] = []
			big[g].append(t)
	for g: Vector3i in big: big[g] = _far_group(big[g], g.z, 560.0 if g.z == 1 else BACK, BACK + SIDE * 2.0 if g.z == 1 else 3200.0)
	for g: Vector3i in big:
		if g.z == 1: RenderingServer.instance_set_visibility_parent(big[g].get_instance(), big[Vector3i(g.x >> 1, g.y >> 1, 2)].get_instance())
	for k: Vector2i in _tiles:
		var t: Dictionary = _tiles[k]; t.far = big[Vector3i(k.x >> 1, k.y >> 1, 1)]; t.back = big[Vector3i(k.x >> 2, k.y >> 2, 2)]
		t.mi = _far_group([t], 0, SHOW0, 560.0 + SIDE); RenderingServer.instance_set_visibility_parent(t.mi.get_instance(), t.far.get_instance())
	_tris.clear()

## qualité Ultra : les arbres proches portent leur neige en paquets, sur le tronc et à leur pied
var _belles := []
var _peu := false
func _ultra_met(u: Array, place: Array, peu: bool) -> void:      # en Haute : de près et à moyenne distance seulement ; ombres et fond gardent les arbres ordinaires, deux fois plus légers
	for i in u.size():
		if i < 8 or not peu: _arbres[place[i]] = u[i]
func ultra(on: bool, peu := false) -> void:
	if not vrai or on == not _belles.is_empty() and (not on or peu == _peu): return
	_peu = peu
	const PLACE := [12, 13, 14, 15, 16, 17, 18, 19, 20, 21, 22, 23, 0, 1, 2, 3]      # près, moyen, ombre, tuile
	if on and not _belles.is_empty(): for i in _belles.size(): _arbres[PLACE[i]] = _belles[i]      # de Haute à Ultra, ou l'inverse : on repart des arbres ordinaires
	if on: _belles = PLACE.map(func(i): return _arbres[i]); var u := Arbres.ultra(); _ultra_met(u, PLACE, peu)
	else:
		for i in _belles.size(): _arbres[PLACE[i]] = _belles[i]
		_belles = []
	for m in [_mat, _fade, _plain, _near_mat[0], _near_mat[1], jeune] + _far_mat: m.set_shader_parameter("plaques", 0.0 if on else 1.0)
	restyle(_famille)

## les quatre silhouettes de loin, à la largeur du sapin vu de près, pour porter l'ombre des petits sapins du bord des pistes
func silhouettes(l := 0) -> Array:
	return assortis(range(SP).map(func(i):
		var a: Array = SapinLoin.models(l)[i].surface_get_arrays(0); var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]; for k in v.size(): v[k] *= Vector3(W_NEAR[i], 1.0, W_NEAR[i])
		a[Mesh.ARRAY_VERTEX] = v; var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a); return m))
## Moyenne et Légère : au-delà du modèle de près, l'ombre d'un sapin vient de sa silhouette de loin (119 triangles au lieu de 520 à 1 770), les quatre essences d'un morceau de carré en un seul appel de dessin.
## Même place, même largeur qu'à la relève du niveau « loin » (W_NEAR), donc la même ombre au sol ; seulement jusqu'à la portée des ombres (OMBRE_LOIN lit la table de sapin_loin.gdshader).
const OMBRE_LOIN := """shader_type spatial;
#include "res://shaders/bois.gdshaderinc"
global uniform vec3 g_eye;
uniform sampler2D table : filter_nearest, repeat_disable;
uniform vec4 w_near = vec4(1.0);
uniform float large = 0.0;
uniform float r_tile = 200.0;
uniform float r_pres = 60.0;
void vertex() {
	int sp = (INSTANCE_CUSTOM.r < 0.0 ? 1 : 0) + (INSTANCE_CUSTOM.a < 0.0 ? 2 : 0); vec3 o = MODEL_MATRIX[3].xyz; float d = distance(o.xz, g_eye.xz);
	float wide = mix(w_near[sp], 1.0, smoothstep(r_tile, r_tile + 260.0, d)) * (1.0 + large * smoothstep(250.0, 1900.0, d));
	VERTEX = d < r_pres ? vec3(0.0) : bois_facette(texelFetch(table, ivec2(VERTEX_ID, sp * 2), 0).xyz * vec3(wide, 1.0, wide), bois_nu(INSTANCE_CUSTOM.a), VERTEX_ID < 9);
	if (VERTEX.y < 0.075) { vec2 off = (MODEL_MATRIX * vec4(VERTEX.x, 0.0, VERTEX.z, 0.0)).xz; VERTEX.y += dot(INSTANCE_CUSTOM.gb, off) / length(MODEL_MATRIX[1].xyz) * (1.0 - smoothstep(0.055, 0.075, VERTEX.y)); }
}"""
var portee_ombres := 0.0            # réglage « Ombres » : distance de la dernière ombre (main.gd)
func ombres(portee: float) -> void:
	if portee == portee_ombres: return
	portee_ombres = portee; _more = true; _allege_ombres()
var _legeres := false               # en place
var _mat_ombre: ShaderMaterial
var _doubles := {}                  # carré -> morceaux qui portent l'ombre
func _allege_ombres() -> void:
	var on := _nu == false and not vrai and _detail and portee_ombres > 0.0
	if _mat_ombre == null: _mat_ombre = ShaderMaterial.new(); _mat_ombre.shader = Shader.new(); _mat_ombre.shader.code = OMBRE_LOIN
	if on: for k in ["table", "w_near", "large", "r_tile"]: _mat_ombre.set_shader_parameter(k, _far_mat[0].get_shader_parameter(k))
	_mat_ombre.set_shader_parameter("r_pres", R2)
	if on == _legeres: return
	_legeres = on; _cast_t = 0.0; _more = true
	for l in _doubles.values(): for x in l: x.queue_free()
	_doubles.clear()
	for t in _tiles.values(): t.mi.cast_shadow = _porte(t)
	for k in _open: for g in _open[k].groups: if g.om == null: g.mi.cast_shadow = _porte(_tiles[k])
func _porte(t: Dictionary) -> int: return GeometryInstance3D.SHADOW_CASTING_SETTING_ON if t.on and not _legeres else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
## les doubles des carrés à portée d'ombre : créés à l'approche, quelques-uns à la fois, rendus au loin
func _suit_doubles(eye: Vector3) -> void:
	if not _legeres: return
	var c := _tile_of(eye.x, eye.z); var bout := portee_ombres + 40.0; var n := ceili(bout / TILE) + 1; var garde := {}
	for tz in range(c.y - n, c.y + n + 1):
		for tx in range(c.x - n, c.x + n + 1):
			var k := Vector2i(tx, tz); if not _tiles.has(k): continue
			var a := Vector2(tx * TILE - _hf.half + _hf.cx, tz * TILE - _hf.half + _hf.cz); var d := Vector2(clampf(eye.x, a.x, a.x + TILE), clampf(eye.z, a.y, a.y + TILE)).distance_to(Vector2(eye.x, eye.z))
			if d < bout + 60.0: garde[k] = true
			if d > bout or _doubles.has(k): continue
			var t: Dictionary = _tiles[k]; var l := []; var i := 0
			while i < t.runs.size():      # un morceau de 64 m : toutes ses essences se suivent dans _buf
				var j := i; while j + 1 < t.runs.size() and t.runs[j + 1][3] == t.runs[i][3] and t.runs[j + 1][4] == t.runs[i][4]: j += 1
				var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_custom_data = true; mm.mesh = _far_mesh[0]; mm.instance_count = t.runs[j][2] - t.runs[i][1]; mm.buffer = _buf.slice(t.runs[i][1] * 16, t.runs[j][2] * 16)
				var mi := MultiMeshInstance3D.new(); mi.multimesh = mm; mi.material_override = _mat_ombre; mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY; mi.visible = t.on; add_child(mi); l.append(mi); i = j + 1
			_doubles[k] = l
	for k in _doubles.keys(): if not garde.has(k): for x in _doubles[k]: x.queue_free(); _doubles.erase(k)

const BACK := 1400.0                # début du niveau « fond »
const BLANC := Vector4(0.30, 0.62, 0.18, 0.08)      # neige ajoutée là où le niveau « loin » relève la « tuile » : mesuré de côté, 30, 59, 23 et 15 % de l'arbre est blanc de près, 12 à 15 % sur les modèles de loin
const W_NEAR := Vector4(0.68, 0.74, 1.00, 0.36)      # largeur du niveau « loin » à 200 m, là où il relève la « tuile », plus ajourée
const SIDE := 100.0                 # écart entre le centre d'un carré de 128 m et celui du carré de 256 m qui le remplace, avec de la marge
## distances des niveaux de détail, en mètres (qualité) : très détaillé, moyen, tuile, loin, très loin ; puis ombres simplifiées
func reach(d: Array) -> void:
	var v: bool = d.size() > 6; if d[0] == R1 and d[1] == R2 and d[2] == SHOW0 and d[5] == RS and v == vrais and simple == _simple: return
	vrais = v; R1 = d[0]; R2 = d[1]; SHOW0 = d[2]; RS = d[5]
	var back: float = BACK * d[3] / 560.0
	for t in _tiles.values(): t.mi.visibility_range_begin = 0.0 if v else d[2]; t.mi.visibility_range_end = d[3] + SIDE; t.far.visibility_range_begin = d[3]; t.far.visibility_range_end = back + SIDE * 2.0; t.back.visibility_range_begin = back; t.back.visibility_range_end = d[4]
	for m in _far_mat: m.set_shader_parameter("r_tile", SHOW0)
	var bare: bool = d[0] == 0.0      # « Très légère » : des silhouettes plus larges, et au loin seulement les cimes relevées, sans les arbres de complément (make_bois.py)
	for n in _far_all: n[0].visible_instance_count = n[1] if not v else -1
	_near_mat[0].set_shader_parameter("r_out", R1); _near_mat[1].set_shader_parameter("r_in", R1); _near_mat[1].set_shader_parameter("r_out", R2); cast_mat.set_shader_parameter("r_out", R2)
	_nu = bare; _peu_vu = not v and d[2] < 125.0; restyle(_famille)
	for m in [_mat, _fade, _plain] + _far_mat + ([_ombre_vraie] if _ombre_vraie != null else []): m.set_shader_parameter("r_loin", SHOW0)
	if _ombre_vraie != null: _ombre_vraie.set_shader_parameter("r_pres", RS)
	for m in _near_mat: m.set_shader_parameter("r_ombre", RS)

## tous les arbres de quelques carrés, toutes espèces, en un seul groupe : d'abord les arbres relevés, puis, au premier niveau seulement, ceux de complément ; à la fin, les sapins d'appoint
var _tris := {}                     # carré -> [arbres relevés, les autres], le temps de tout construire
func _tri(t: Dictionary) -> Array:
	if _tris.has(t.k): return _tris[t.k]
	var a := PackedFloat32Array(); var b := PackedFloat32Array()
	if _releves >= count: a = _buf.slice(t.a * 16, t.b * 16)
	else: for g: PackedInt32Array in t.runs: var n := g[5]; a.append_array(_buf.slice(g[1] * 16, n * 16)); if n < g[2]: b.append_array(_buf.slice(n * 16, g[2] * 16))
	_tris[t.k] = [a, b]; return _tris[t.k]
func _far_group(l_: Array, l: int, from: float, to: float) -> MultiMeshInstance3D:
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_custom_data = true; mm.mesh = _far_mesh[l]; var buf := PackedFloat32Array(); var reste := PackedFloat32Array()
	for t in l_:
		var q := _tri(t); buf.append_array(q[0]); if l == 0: reste.append_array(q[1])      # au-delà, le complément ne se verrait pas
		reste.append_array(_add.slice(_add_at[t.a] * 16, _add_at[t.b] * 16))
	var n := buf.size() / 16; buf.append_array(reste); mm.instance_count = buf.size() / 16; mm.buffer = buf; _far_all.append([mm, n if l > 0 else -1])
	var mi := MultiMeshInstance3D.new(); mi.multimesh = mm; mi.material_override = _far_mat[l]; mi.visibility_range_begin = from; mi.visibility_range_end = to
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if l == 0 else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(mi)
	return mi

## rang d'un carré de 128 m dans celui de 512 m : par quatre voisins, pour que le niveau « très loin » les dessine ensemble
func _nest(t: Vector2i) -> int: return (t.y & 2) * 4 + (t.x & 2) * 2 + (t.y & 1) * 2 + (t.x & 1)

## range les sapins par carrés et calcule une fois pour toutes leur place et leur teinte (gardé dans user:// : 0,6 s au premier lancement seulement)
func _layout() -> void:
	var hf := _hf; var half := hf.half; var n := int(2.0 * half / TILE); var m := int(TILE / SUB)
	var key := "%d %d %d %d" % [LAYOUT, count, hash(xs) ^ hash(zs) * 31 ^ hash(hs) * 961, hf.empreinte()]; var order: PackedInt64Array; var lu := HeightField.relis_brut(CACHE, key)
	if lu.size() == count * 72: order = lu.slice(0, count * 8).to_int64_array(); _buf = lu.slice(count * 8).to_float32_array()
	if _buf.size() != count * 16:
		order.resize(count); var ys := PackedFloat32Array(); ys.resize(count)
		for i in count:
			var x := xs[i]; var z := zs[i]; ys[i] = hf.height(x, z)
			# quatre essences mêlées : épicéa poudré, épicéa chargé, pin cembro (plus haut), mélèze (par taches claires)
			var up := clampf((ys[i] - 1500.0) / 700.0, 0.0, 1.0); var spot := 0.5 + 0.5 * sin(x * 0.021 + 1.7 * sin(z * 0.013)) * sin(z * 0.024)
			var w0 := 0.29; var w1 := w0 + 0.31 - 0.08 * up; var w2 := w1 + 0.14 + 0.18 * up; var w3 := w2 + 0.10 + 0.26 * spot
			var q := float((i * 2654435761) % 1000) / 1000.0 * w3; var sp := 0 if q < w0 else (1 if q < w1 else (2 if q < w2 else 3))
			var t := _tile_of(x, z); var ux := clampi(floori((x - hf.cx + half - t.x * TILE) / SUB), 0, m - 1); var uz := clampi(floori((z - hf.cz + half - t.y * TILE) / SUB), 0, m - 1)
			order[i] = ((((((t.y / 4) * 1024 + t.x / 4) * 16 + _nest(t)) * 16 + uz * 4 + ux) * 4 + sp) << 24) + i
		order.sort(); _buf.resize(count * 16)
		for r in count:
			var id := order[r] & 0xffffff; var sp := (order[r] >> 24) & 3; var x := xs[id]; var z := zs[id]; var h := hs[id]; var o := r * 16
			var w := sqrt(bs[id] * h) * 0.56 * (0.88 + float((id * 7919) % 100) / 100.0 * 0.30); var b := _penche(id, h) * Basis(Vector3.UP, fmod(id * 2.399, TAU)).scaled(Vector3(w, h, w))
			_buf[o] = b.x.x; _buf[o + 1] = b.y.x; _buf[o + 2] = b.z.x; _buf[o + 3] = x; _buf[o + 4] = b.x.y; _buf[o + 5] = b.y.y; _buf[o + 6] = b.z.y; _buf[o + 7] = ys[id] - 0.4; _buf[o + 8] = b.x.z; _buf[o + 9] = b.y.z; _buf[o + 10] = b.z.z; _buf[o + 11] = z
			# teinte ; pente du terrain au pied ; nuance de vert. Les signes de la première et de la dernière disent l'espèce aux modèles de loin
			_buf[o + 12] = (0.82 + float((id * 104729) % 100) / 100.0 * 0.32) * (-1.0 if sp & 1 else 1.0)
			_buf[o + 13] = clampf((hf.height(x + 1.5, z) - hf.height(x - 1.5, z)) / 3.0, -1.0, 1.0); _buf[o + 14] = clampf((hf.height(x, z + 1.5) - hf.height(x, z - 1.5)) / 3.0, -1.0, 1.0)
			_buf[o + 15] = (0.95 + float((id * 13) % 10) / 90.0 + 2.0 * _nu_rang(id)) * (-1.0 if sp & 2 else 1.0)
		lu = order.to_byte_array(); lu.append_array(_buf.to_byte_array()); HeightField.garde_brut(CACHE, key, lu)
	_rank.resize(count); _px.resize(count); _pz.resize(count); var last := -1; var t := {}
	for r in count:
		var e := order[r]; _rank[e & 0xffffff] = r; _px[r] = _buf[r * 16 + 3]; _pz[r] = _buf[r * 16 + 11]
		var tall := _buf[r * 16 + 7] + _buf[r * 16 + 5]
		var g := e >> 24
		if g == last:
			t.top = maxf(t.top, tall); if (e & 0xffffff) >= _releves and t.runs[-1][5] < 0: t.runs[-1][5] = r
			continue
		if last >= 0: t.runs[-1][2] = r; if t.runs[-1][5] < 0: t.runs[-1][5] = r
		if g >> 6 != last >> 6 or last < 0:
			if last >= 0: t.b = r
			var q := g >> 6; var k := Vector2i(((q >> 4) & 1023) * 4 + ((q >> 1) & 2) + (q & 1), (q >> 14) * 4 + ((q >> 2) & 2) + ((q >> 1) & 1)); t = {"a": r, "b": count, "runs": [], "mi": null, "on": true, "top": -INF}; _tiles[k] = t; t.k = k
		t.top = maxf(t.top, tall)
		t.runs.append(PackedInt32Array([g & 3, r, count, roundi(t.k.x * TILE - half + hf.cx + ((g >> 2) & 3) * SUB), roundi(t.k.y * TILE - half + hf.cz + ((g >> 4) & 3) * SUB), r if (e & 0xffffff) >= _releves else -1])); last = g
	if last >= 0 and t.runs[-1][5] < 0: t.runs[-1][5] = count
## aucun arbre n'est tout à fait droit : un degré ou deux, plutôt sous le vent ; un sur douze penche pour de bon (4 à 6°), jamais les plus grands. Le pied, donc la collision, ne bouge pas
static func _penche(id: int, h: float) -> Basis:
	var u := float((id * 48271) % 997) / 997.0; var v := float((id * 31337) % 991) / 991.0; var a := atan2(0.50, 0.86) + (v - 0.5) * 4.6
	return Basis(Vector3(sin(a), 0, -cos(a)), deg_to_rad(0.3 + 1.5 * u * u if u < 0.92 else lerpf(5.6, 2.5, smoothstep(9.0, 20.0, h))))
## bois serré : rang de 0 à 15 du bas de tronc nu (shaders/bois.gdshaderinc) ; rien en lisière, sur un arbre seul ou un jeune
var _serres := PackedFloat32Array()
func _nu_rang(id: int) -> int:
	const nw := Annexe.N / 16; var fx := clampf((xs[id] - _hf.cx + _hf.half) / 32.0 - 0.5, 0.0, nw - 2.0); var fz := clampf((zs[id] - _hf.cz + _hf.half) / 32.0 - 0.5, 0.0, nw - 2.0); var c := int(fx); var j := int(fz); fx -= c; fz -= j; var o := j * nw + c
	var d := lerpf(lerpf(_serres[o], _serres[o + 1], fx), lerpf(_serres[o + nw], _serres[o + nw + 1], fx), fz); var u := float((id * 7907) % 101) / 100.0
	return roundi(15.0 * smoothstep(7.0, 15.0, d) * smoothstep(8.0, 16.0, hs[id]) * lerpf(0.35, 0.95, u))
func serre(x: float, z: float) -> float:      # 0 : lisière ou clairière, 1 : bois serré
	var c := clampi(int((x - _hf.cx + _hf.half) / 32.0), 0, Annexe.N / 16 - 1); var j := clampi(int((z - _hf.cz + _hf.half) / 32.0), 0, Annexe.N / 16 - 1); return smoothstep(5.0, 14.0, _serres[j * (Annexe.N / 16) + c])
var sous: SousBois                  # arbustes, brindilles et troncs couchés (sous_bois.gd), Haute et Ultra
func sous_bois(p: float, neige: ShaderMaterial, sol: ShaderMaterial) -> void:
	if sous == null and p > 0.0: sous = SousBois.new(self); add_child(sous)
	if sous != null: sous.regle(p, neige, sol)
func matieres_sous() -> Array: return [sous._mat] if sous != null else []
const CACHE := "foret.bin"
const LAYOUT := 6                   # à augmenter si ce calcul change

# --- sapins d'appoint : purement visuels, dessinés seulement par les niveaux de loin (sapin_loin.gdshader les fait pousser entre 305 et 715 m de l'œil)
var _mask: Mask
var _add := PackedFloat32Array()    # même forme que _buf, rangés comme leurs voisins
var _add_at := PackedInt32Array()   # rang d'un vrai sapin -> nombre d'appoints avant lui
const ADD_CACHE := "foret_loin.bin"
const ADD_LAYOUT := 5               # à augmenter si ce calcul change

## Le relevé compte 47 sapins par hectare en pleine forêt : la neige se voit entre eux. On resserre donc les groupes, autour des vrais sapins seulement :
## clairières et lisières gardent leur dessin. Rien sur une piste, un couloir, un itinéraire, un saut, sous une remontée ou contre un bâtiment.
func _fill() -> void:
	_add_at.resize(count + 1); _add_at.fill(0)
	if EXTRA[dense] == 0: return
	var key := "%d %d %d %d %d" % [ADD_LAYOUT, dense, count, hash(_buf), hash(_mask.px)]; var lu := HeightField.relis_brut(ADD_CACHE, key); var la := (count + 1) * 4
	if lu.size() >= la and (lu.size() - la) % 64 == 0: _add_at = lu.slice(0, la).to_int32_array(); _add = lu.slice(la).to_float32_array(); return
	var keep := _paths(); var n := 0; _add_at.resize(count + 1); _add.resize(count * EXTRA[dense] * 16)
	for r in count:
		_add_at[r] = n; var o := r * 16; var x := _buf[o + 3]; var z := _buf[o + 11]; var h := _buf[o + 5]
		for k in EXTRA[dense]:
			var u := fposmod(r * 0.754877666 + k * 0.381966 + 0.13, 1.0); var v := fposmod(r * 0.569840296 + k * 0.618034 + 0.71, 1.0); var w := fposmod(r * 0.6180339887 + k * 0.29 + 0.37, 1.0)
			var a := u * TAU; var d: float = 3.6 + (3.4 + 1.6 * k) * v; var px: float = x + cos(a) * d; var pz: float = z + sin(a) * d
			var c := _mask.forest(px, pz)
			if c < 0.55 or w > smoothstep(0.50, 0.98, c) * (0.80 + 0.35 * sin(px * 0.017 + 2.0 * sin(pz * 0.011)) * sin(pz * 0.019)): continue      # moins vers les lisières, et par taches
			var free := not keep.has(Vector2i(floori(px / 6.0), floori(pz / 6.0)))
			for q in 4 if free else 0:
				var ax: float = px + [7.0, -7.0, 0.0, 0.0][q]; var az: float = pz + [0.0, 0.0, 7.0, -7.0][q]
				if _mask.piste(ax, az) > 0.02 or _mask.building(ax, az) > 0.05: free = false; break
			if not free or _mask.piste(px, pz) > 0.02 or _mask.building(px, pz) > 0.02: continue
			var tall := h * (0.62 + 0.42 * fposmod(w * 7.3 + u * 3.1, 1.0)); var wide := tall * 0.52 * (0.90 + 0.28 * v); var p := n * 16; var b := a * 5.0; var sp := int(v * 97.0) % 3      # ni plus ni moins de mélèzes : l'appoint reste sombre
			_add[p] = cos(b) * wide; _add[p + 1] = 0.0; _add[p + 2] = sin(b) * wide; _add[p + 3] = px; _add[p + 4] = 0.0; _add[p + 5] = tall; _add[p + 6] = 0.0; _add[p + 7] = _hf.base(px, pz) - 0.5
			_add[p + 8] = -sin(b) * wide; _add[p + 9] = 0.0; _add[p + 10] = cos(b) * wide; _add[p + 11] = pz
			_add[p + 12] = (0.80 + 0.30 * u + 2.0 * (1 + int(w * 41.0) % 7)) * (-1.0 if sp & 1 else 1.0); _add[p + 13] = _buf[o + 13]; _add[p + 14] = _buf[o + 14]; _add[p + 15] = (0.95 + 0.1 * v) * (-1.0 if sp & 2 else 1.0); n += 1
	_add_at[count] = n; _add.resize(n * 16)
	lu = _add_at.to_byte_array(); lu.append_array(_add.to_byte_array()); HeightField.garde_brut(ADD_CACHE, key, lu)

## carrés de 6 m à laisser vides : couloirs, itinéraires, remontées, sauts (les pistes et leurs abords se lisent dans le masque)
func _paths() -> Dictionary:
	var out := {}; var lines := []; var read := func(p: String): return Annexe.json(p.get_basename())
	for q in read.call("couloirs.json") + read.call("itineraires.json"): lines.append([q.pts, 10.0])
	var fe: Dictionary = read.call("features.json")
	for q in fe.lifts + fe.funiculars: lines.append([q.pts, 8.0])
	for q in read.call("sauts.json") + read.call("kickers.json"): lines.append([[[q.x, q.z], [q.x + sin(q.yaw) * 30.0, q.z + cos(q.yaw) * 30.0]], 9.0])
	for l in lines:
		var pts: Array = l[0]; var w: float = l[1]; var s := ceili(w / 6.0)
		for i in pts.size() - 1:
			var a := Vector2(pts[i][0], pts[i][1]); var b := Vector2(pts[i + 1][0], pts[i + 1][1]); var m := maxi(1, ceili(a.distance_to(b) / 5.0))
			for j in m + 1:
				var p := a.lerp(b, float(j) / m); var k := Vector2i(floori(p.x / 6.0), floori(p.y / 6.0))
				for y in range(-s, s + 1): for x in range(-s, s + 1):
					if (Vector2(k.x + x + 0.5, k.y + y + 0.5) * 6.0).distance_to(p) < w + 4.0: out[k + Vector2i(x, y)] = true
	return out
