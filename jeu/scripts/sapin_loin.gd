## Silhouettes de loin des quatre essences, taillées pour garder à toute distance la masse du sapin vu de près (l'ancien dernier niveau en perdait un quart, et les deux tiers pour le mélèze).
## Trois niveaux : « loin » (dès 200 m), « très loin » (560 m), « fond » (1 400 m). Hauteur 1, largeur dans l'unité de Forest (× 0,56 h) ; une couleur unie par facette.
class_name SapinLoin
extends RefCounted

const SNOW := Color(0.80, 0.84, 0.90)
# étages de bas en haut : [bas, pointe, rayon] ; côtés : faces par étage ; dents : une pointe de branche sur deux dépasse ; neige : part des faces enneigées
const EPICEA := [[[0.085, 0.30, 0.510], [0.185, 0.40, 0.459], [0.285, 0.50, 0.407], [0.385, 0.60, 0.353], [0.484, 0.70, 0.298], [0.584, 0.80, 0.239], [0.684, 0.90, 0.177], [0.784, 1.00, 0.109]], [[0.08, 0.52, 0.50], [0.30, 0.78, 0.365], [0.58, 1.0, 0.225]], [[0.08, 1.0, 0.44]], [[0.085, 0.38, 0.500], [0.25, 0.56, 0.420], [0.42, 0.73, 0.330], [0.60, 0.88, 0.230], [0.77, 1.00, 0.120]]]
const CEMBRO := [[[0.150, 0.36, 0.322], [0.266, 0.47, 0.363], [0.382, 0.59, 0.370], [0.498, 0.70, 0.348], [0.614, 0.80, 0.292], [0.715, 0.90, 0.222], [0.815, 1.00, 0.135]], [[0.12, 0.62, 0.35], [0.36, 0.84, 0.37], [0.62, 1.0, 0.25]], [[0.09, 1.0, 0.42]], [[0.150, 0.44, 0.330], [0.32, 0.62, 0.370], [0.49, 0.78, 0.340], [0.66, 0.90, 0.255], [0.80, 1.00, 0.145]]]
const MELEZE := [[[0.100, 0.23, 0.365], [0.198, 0.33, 0.331], [0.296, 0.43, 0.296], [0.394, 0.52, 0.259], [0.492, 0.62, 0.221], [0.590, 0.72, 0.181], [0.688, 0.82, 0.138], [0.786, 1.00, 0.090]], [[0.09, 0.54, 0.31], [0.33, 0.80, 0.215], [0.60, 1.0, 0.125]], [[0.08, 1.0, 0.26]], [[0.100, 0.32, 0.350], [0.27, 0.50, 0.290], [0.44, 0.66, 0.235], [0.61, 0.82, 0.170], [0.77, 1.00, 0.095]]]
const VERT := Color(0.034, 0.108, 0.074)
const PIN := Color(0.030, 0.092, 0.062)
const BOIS := Color(0.165, 0.118, 0.094)      # branches nues et neige mêlées, vues de loin

## les quatre essences au niveau 0, 1 ou 2 (3 : « loin » allégé, pour Très légère : 50 triangles au lieu de 130), dans l'ordre de Forest : épicéa poudré, épicéa chargé, pin cembro, mélèze
static func models(l: int) -> Array:
	return [_tree(EPICEA[l], l, VERT, 0.45, 11), _tree(EPICEA[l], l, VERT, 0.62, 23), _tree(CEMBRO[l], l, PIN, 0.42, 37), _tree(MELEZE[l], l, BOIS, 0.42, 53)]

static func _tree(tiers: Array, l: int, col: Color, snow: float, seed: int) -> ArrayMesh:
	var r := RandomNumberGenerator.new(); r.seed = seed; var o := [PackedVector3Array(), PackedVector3Array(), PackedColorArray()]; 
	if l in [0, 3]: for i in 3: var a := TAU * i / 3.0; var b := TAU * (i + 1) / 3.0; _tri(o, Vector3(cos(a) * 0.03, 0.0, sin(a) * 0.03), Vector3(cos(b) * 0.03, 0.0, sin(b) * 0.03), Vector3(0, 0.3 if col != BOIS else 0.98, 0), Color(0.085, 0.052, 0.04))
	for t in tiers.size():
		var n := 5 if l == 3 else 4 if l > 0 else 8 if t < 4 else 6
		var q: Array = tiers[t]; var turn := r.randf() * TAU; var top := Vector3(r.randf_range(-0.012, 0.012), q[1], r.randf_range(-0.012, 0.012)) if q[1] < 0.99 else Vector3(0, 1, 0); var rim := []
		for i in n:
			var a := turn + TAU * (i + r.randf_range(-0.12, 0.12)) / n; var w: float = q[2] * (r.randf_range(0.92, 1.18) if i % 2 == 0 else [r.randf_range(0.50, 0.62) * (0.8 if col == BOIS else 1.0), r.randf_range(0.86, 1.0), 0.95, r.randf_range(0.70, 0.85)][l])
			rim.append(Vector3(cos(a) * w, q[0] - ((0.026 if l in [0, 3] else 0.0) if i % 2 == 0 else -0.012), sin(a) * w))
		for i in n:
			var a: Vector3 = rim[i]; var b: Vector3 = rim[(i + 1) % n]; var k := col * r.randf_range(0.84, 1.18); k.a = 1.0
			# neige sur le dos de l'étage : une bande de biais, jamais toute la face, pour que l'arbre reste sombre sur la neige
			# de loin, l'épicéa chargé a une face toute blanche : les quatre essences partagent la même table, la plus détaillée ferait payer ses triangles aux autres (18 puis 4 par arbre)
			if snow > 0.5 and (l == 1 and (i + t) % 4 == 1 or l == 2 and i == 0): _tri(o, top, a, b, SNOW * r.randf_range(0.95, 1.03))
			elif l in [0, 3] and r.randf() < snow or l == 1 and (i + t) % 4 == 0:
				var s := r.randf_range(0.66, 0.88); var c := top.lerp(a, s); var d := top.lerp(b, s * r.randf_range(0.60, 0.95)); _tri(o, top, c, d, SNOW * r.randf_range(0.95, 1.03)); _tri(o, c, a, b, k); _tri(o, c, b, d, k)
			else: _tri(o, top, a, b, k)
	var arr := []; arr.resize(Mesh.ARRAY_MAX); arr[Mesh.ARRAY_VERTEX] = o[0]; arr[Mesh.ARRAY_NORMAL] = o[1]; arr[Mesh.ARRAY_COLOR] = o[2]
	var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr); return m

## facette tournée vers l'extérieur de l'arbre
static func _tri(o: Array, a: Vector3, b: Vector3, c: Vector3, k: Color) -> void:
	var n := (b - a).cross(c - a).normalized(); var m := (a + b + c) / 3.0
	if n.dot(Vector3(m.x, 0.02, m.z)) > 0.0: var t := b; b = c; c = t
	else: n = -n
	for v in [a, b, c]: o[0].append(v); o[1].append(n); o[2].append(k)
