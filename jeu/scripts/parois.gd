## Parois de près : chaque grand triangle de data/cliffs.bin, dans les environs, est redessiné par un carreau de mailles fines dont le relief (bancs, blocs, fissures) sort du triangle,
## et rentre sous la neige près des bords libres. Le relief grandit peu à peu en approchant (rocher.gdshader, CARREAU). La même formule sert à la physique : on skie sur ce qu'on voit.
class_name Parois
extends Node3D

const FINS := [12, 6, 3]            # mailles par côté de triangle
const PORTEE := [24.0, 60.0, 140.0]      # jusqu'où va chaque finesse (m) ; au-delà, les triangles nus
const CASES := [16.0, 16.0, 32.0]
const PAS := 8.0
const PARTS := 6                    # chaque finesse est coupée en parts autour de l'œil : la caméra laisse de côté celles qu'elle ne regarde pas
var mats: Array[ShaderMaterial] = []
var portee := [0.0, 0.0, 0.0]
var actif := false                  # faux en Très légère : triangles nus, à l'image comme pour les skis
var _hf: HeightField
var _mi: Array[MultiMeshInstance3D] = []
var _cases := {}                    # case de 16 m -> [carreaux, boîte de leurs milieux, boîte de leurs sommets] ; _gros : de 32 m
var _gros := {}
var _ou := Vector3(1e9, 0, 0)
var _job := -1
var _r: PackedByteArray             # relief à 50 cm, lissé : la glisse
var _b: PackedByteArray             # distance au bord libre

func _init(hf: HeightField, m: Array[ShaderMaterial], tri: Array) -> void:
	_hf = hf; mats = m
	var im: Image = (load("res://data/roche_relief.png") as Texture2D).get_image(); if im.is_compressed(): im.decompress()
	im.clear_mipmaps(); im.convert(Image.FORMAT_RGB8); im.resize(NR, NR, Image.INTERPOLATE_LANCZOS); _r = im.get_data()
	im = (load("res://data/paroi_bord.png") as Texture2D).get_image(); im.clear_mipmaps(); im.convert(Image.FORMAT_L8); _b = im.get_data()
	for k in 3:
		var me := _carreau(FINS[k])
		for i in PARTS:
			var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.mesh = me
			var mi := MultiMeshInstance3D.new(); mi.multimesh = mm; mi.material_override = mats[k]; mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; mi.visible = false; add_child(mi); _mi.append(mi)
	_job = WorkerThreadPool.add_task(_range.bind(tri), true)

func finish() -> void:
	if _job >= 0: WorkerThreadPool.wait_for_task_completion(_job); _job = -1

static func milieux(v: PackedVector3Array) -> PackedFloat32Array:
	var o := PackedFloat32Array(); o.resize(v.size() * 3)
	for t in range(0, v.size(), 3):
		var g := (v[t] + v[t + 1] + v[t + 2]) / 3.0
		for u in 3: var e := g - v[t + u]; var w := (t + u) * 3; o[w] = e.x; o[w + 1] = e.y; o[w + 2] = e.z
	return o

## finesses utiles selon la qualité ; 0 : aucune, les triangles nus
func regle(k: float) -> void:
	for i in 3: portee[i] = PORTEE[i] * (k if i > 0 else floorf(k))
	for i in 3: mats[i].set_shader_parameter("plage", Vector2(portee[i - 1] if i > 0 else 0.0, portee[i])); mats[i].set_shader_parameter("nu", portee[2]); mats[i].set_shader_parameter("maillon", [0.0, 0.0, 1.0][i]); mats[i].set_shader_parameter("tuile_lod", [1.7, 2.7, 3.7][i])
	_ou = Vector3(1e9, 0, 0); actif = k > 0.0; visible = actif

## triangle régulier de n mailles par côté ; UV : vers les deux voisins que la finesse suivante garde (0 : ce sommet y reste)
func _carreau(n: int) -> ArrayMesh:
	var v := PackedVector3Array(); var u := PackedVector2Array(); var ix := PackedInt32Array(); var no := {}
	for i in n + 1: for j in n + 1 - i:
		no[Vector2i(i, j)] = v.size(); v.append(Vector3(i, j, n - i - j) / n); var d := Vector2(i % 2, j % 2); if d == Vector2.ONE: d = Vector2(1, -1)
		u.append(d / n)
	for i in n: for j in n - i:
		var a: int = no[Vector2i(i, j)]; var b: int = no[Vector2i(i + 1, j)]; var c: int = no[Vector2i(i, j + 1)]; ix.append_array([a, b, c])
		if i + j < n - 1: ix.append_array([b, no[Vector2i(i + 1, j + 1)], c])
	var l := []; l.resize(Mesh.ARRAY_MAX); l[Mesh.ARRAY_VERTEX] = v; l[Mesh.ARRAY_TEX_UV] = u; l[Mesh.ARRAY_INDEX] = ix; var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, l); return m

## un carreau : ses trois sommets, autour d'une origine à l'écart de leur plan (sinon le repère ne s'inverse pas)
func _range(tri: Array) -> void:
	for e in tri:
		var v: PackedVector3Array = e[0]; var o: Vector3 = e[1]
		for t in range(0, v.size(), 3):
			var a := v[t] + o; var b := v[t + 1] + o; var c := v[t + 2] + o; var g := (a + b + c) / 3.0
			var q := PackedFloat32Array([a.x - g.x, b.x - g.x, c.x - g.x, g.x, a.y - g.y, b.y - g.y, c.y - g.y, g.y, a.z - g.z, b.z - g.z, c.z - g.z, g.z])
			for l in 2:
				var d: Dictionary = _cases if l == 0 else _gros; var k := Vector2i(floori(g.x / CASES[l * 2]), floori(g.z / CASES[l * 2]))
				if not d.has(k): d[k] = [PackedFloat32Array(), AABB(g, Vector3.ZERO), AABB(a, Vector3.ZERO)]
				var l0: Array = d[k]; l0[0].append_array(q); l0[1] = l0[1].expand(g); l0[2] = l0[2].expand(a).expand(b).expand(c)

func suit(oeil: Vector3) -> void:
	if portee[2] <= 0.0 or _job >= 0 or oeil.distance_squared_to(_ou) < PAS * PAS: return
	_ou = oeil; var p := Vector2(oeil.x, oeil.z)
	for i in 3:
		var s: float = CASES[i]; var d: Dictionary = _cases if i < 2 else _gros; var r: float = portee[i] + PAS; var r0: float = (portee[i - 1] if i > 0 else 0.0) - PAS
		var parts := []; var boites := []; for j in PARTS: parts.append(PackedFloat32Array()); boites.append(AABB())
		if portee[i] > 0.0:
			var c := Vector2i(floori(p.x / s), floori(p.y / s)); var n := ceili(r / s)
			for x in range(-n, n + 1): for z in range(-n, n + 1):
				var e: Array = d.get(c + Vector2i(x, z), []); if e.is_empty(): continue
				var b: AABB = e[1]; if oeil.distance_squared_to(oeil.clamp(b.position, b.end)) > r * r: continue      # tous trop loin d'ici au prochain passage
				var u := (oeil - b.position).abs().max((oeil - b.end).abs()); if r0 > 0.0 and u.length_squared() < r0 * r0: continue      # tous dans la finesse d'avant
				var j := clampi(int((atan2(x, z) + PI) / TAU * PARTS), 0, PARTS - 1); parts[j].append_array(e[0]); boites[j] = e[2] if boites[j].size == Vector3.ZERO else boites[j].merge(e[2])
		for j in PARTS:
			var mi := _mi[i * PARTS + j]; var l: PackedFloat32Array = parts[j]; var nb := l.size() / 12; mi.visible = nb > 0; if nb == 0: continue
			var mm := mi.multimesh; if mm.instance_count < nb: mm.instance_count = nb + 60
			l.resize(mm.instance_count * 12); mm.buffer = l; mm.visible_instance_count = nb; mm.custom_aabb = boites[j].grow(12.0)      # grow : le relief, et la neige affichée de loin qui porte la roche

# --- la même formule que paroi.gdshaderinc ; le relief fin y est lissé à 50 cm : les skis passent sur les fissures
const NR := 64
func _lit(u: float, v: float) -> Vector2:      # rouge et vert du relief, à cet endroit du carré
	u = fposmod(u, 1.0) * NR - 0.5; v = fposmod(v, 1.0) * NR - 0.5; var i := floori(u); var j := floori(v); u -= i; v -= j
	var a := posmod(j, NR) * NR; var b := posmod(j + 1, NR) * NR; var c := posmod(i, NR); var d := posmod(i + 1, NR); var p := (a + c) * 3; var q := (a + d) * 3; var r := (b + c) * 3; var s := (b + d) * 3
	return Vector2(lerpf(lerpf(_r[p], _r[q], u), lerpf(_r[r], _r[s], u), v), lerpf(lerpf(_r[p + 1], _r[q + 1], u), lerpf(_r[r + 1], _r[s + 1], u), v)) / 255.0
func bord(x: float, z: float) -> float:
	x = clampf((x + 2048.0) * 0.5 - 0.5, 0.0, 4094.9); z = clampf((z + 2048.0) * 0.5 - 0.5, 0.0, 4094.9); var i := int(x); var j := int(z); x -= i; z -= j; var o := j * 4096 + i
	return lerpf(lerpf(_b[o], _b[o + 1], x), lerpf(_b[o + 4096], _b[o + 4097], x), z) / 25.5 - 2.0
## de combien la roche dessinée dépasse son triangle à cet endroit (m, vers le haut) ; y : hauteur du triangle. La roche avance le long de la pente : on cherche le point du triangle qui arrive ici
func relief(x: float, z: float, y: float) -> float:
	var h := _hf.height(x, z); var n := Vector3(h - _hf.height(x + 6.0, z), 6.0, h - _hf.height(x, z + 6.0)).normalized(); var e := avance(x, y, z, n, h)
	if n.y < 0.95: for k in 3: e = lerpf(e, avance(x - n.x * e, y + (1.0 - n.y * n.y) / n.y * e, z - n.z * e, n, h + (1.0 - n.y * n.y) / n.y * e), 0.7)
	return e / maxf(n.y, 0.2)
func avance(x: float, y: float, z: float, n: Vector3, h: float) -> float:      # pa_relief
	var w := smoothstep(0.3, 0.7, n.x * n.x / (n.x * n.x + n.z * n.z + 1e-5)); var c := -y - x * 0.13 + z * 0.19
	var g := Vector2.ZERO; var f := Vector2.ZERO
	if w < 1.0: g += _lit(x / 113.0 + 0.3, c / 113.0 + 0.3) * (1.0 - w)
	if w > 0.0: g += _lit((z + 11.0) / 113.0 + 0.3, c / 113.0 + 0.3) * w
	c += (g.y - 0.5) * 2.5
	if w < 1.0: f += _lit(x / 32.0, c / 32.0) * (1.0 - w)
	if w > 0.0: f += _lit((z + 11.0) / 32.0, c / 32.0) * w
	var raide := 1.0 - smoothstep(0.36, 0.50, n.y); var a := lerpf(0.4 + 7.0 * f.y * f.y, 0.15 + 4.0 * f.y * f.y * n.y * n.y, raide)
	var e := (f.x - 0.55) * lerpf(0.55, 1.55, raide) + (g.x - 0.5) * lerpf(0.60, 1.10, raide) + lerpf(-0.04, 0.62, raide)
	e = lerpf(e, 0.10 + maxf(e, 0.0), raide) + clampf((h - y) * n.y, 0.0, 0.6) * raide - 1.2 * (1.0 - smoothstep(-0.3 * n.y, a, bord(x, z)))
	e += lerpf(-0.12, 0.02, smoothstep(-0.06, 0.06, e + (y - h) * n.y))
	return e / (1.0 + e / (lerpf(1.5, 1.9, raide) * maxf(n.y, 0.34))) if e > 0.0 else e
