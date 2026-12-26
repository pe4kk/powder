## Radar du Kilomètre Lancé : vitesse moyenne sur cent mètres, comme en vraie course, entre deux lignes rouges au bas du mur ; un tableau, juste après, garde le dernier passage et le record.
class_name Radar
extends Node3D

const SAVE := "user://kl.json"
const HAUT := Vector2(2850.0, 3344.0)      # première ligne ; l'axe suit la pente du mur
const SENS := Vector2(-0.323, -0.9464)
const LONG := 100.0
const LARGE := 17.0                         # demi-largeur où le passage compte ; les lignes peintes s'arrêtent à la piste
const JEUX := 229.299                       # km/h : l'or aux Jeux d'Albertville, en février 1992, sur cette piste
const TABLEAU := [80.0, 18.5]               # m après la deuxième ligne, m de côté (à droite, entre la piste et le talus : plus loin, il s'y enfonce) : à 140 km/h, deux secondes pour le lire
const T := 1.6                              # et sa taille
var record := 0.0
var essai := false                          # élan sans limite : la vitesse s'affiche, le record ne bouge pas
var save := true
var _prev := Vector2.INF
var _vrai := LONG                           # les cent mètres, mesurés le long de la pente : même vitesse qu'au compteur
var _t := -1.0                              # temps depuis la première ligne, ou -1
var _chiffres: Label3D
var _bas: Label3D

func _init(hf: HeightField, st: Station, font: Font) -> void:
	record = maxf(0.0, GameMenu.nombre(GameMenu.lire(SAVE).get("record"))); if record > 1000.0: record = 0.0
	_vrai = 0.0
	for i in 20: var a := HAUT + SENS * LONG * i / 20.0; var b := HAUT + SENS * LONG * (i + 1) / 20.0; _vrai += Vector2(LONG / 20.0, hf.height(b.x, b.y) - hf.height(a.x, a.y)).length()
	var tool := SurfaceTool.new(); tool.begin(Mesh.PRIMITIVE_TRIANGLES); var w := Vector2(-SENS.y, SENS.x); var flags := []; var rouge := Color(0.80, 0.05, 0.04)
	for d in [0.0, LONG]:
		var o: Vector2 = HAUT + SENS * d
		for i in 36:
			var x: float = -15.0 + i * 0.75; var v := []
			for c in [[x, 0.0], [x + 0.75, 0.0], [x + 0.75, 0.45], [x, 0.45]]: var q: Vector2 = o + w * c[0] + SENS * c[1]; v.append(Vector3(q.x, hf.height(q.x, q.y) + 0.07, q.y))
			for k in [0, 2, 1, 0, 3, 2]: tool.set_color(rouge); tool.set_normal(Vector3.UP); tool.add_vertex(v[k])
		for x in [-15.8, 12.8]:
			var q: Vector2 = o + w * x
			flags.append([Transform3D(Basis(Vector3.UP, atan2(-SENS.x, -SENS.y) + (PI if x < 0.0 else 0.0)).scaled(Vector3.ONE * 1.5), Vector3(q.x, hf.height(q.x, q.y), q.y)), rouge])
	st._many("Fanion", flags, 420.0, self, false)
	# le tableau : deux poteaux, un panneau sombre un peu épais, de la neige dessus
	var p: Vector2 = HAUT + SENS * (LONG + TABLEAU[0]) + w * TABLEAU[1]; var t := Transform3D(Basis(Vector3.UP, atan2(-SENS.x, -SENS.y)), Vector3(p.x, minf(hf.height(p.x, p.y), minf(hf.height(p.x - 4.0, p.y), hf.height(p.x + 4.0, p.y))), p.y)); var bt := SurfaceTool.new(); bt.begin(Mesh.PRIMITIVE_TRIANGLES)
	for b in [[Vector3(-2.3, 1.4, -0.12), Vector3(0.09, 2.2, 0.09), Color(0.20, 0.21, 0.23)], [Vector3(2.3, 1.4, -0.12), Vector3(0.09, 2.2, 0.09), Color(0.20, 0.21, 0.23)],
		[Vector3(0, 2.75, 0), Vector3(2.75, 1.4, 0.10), Color(0.022, 0.026, 0.034)], [Vector3(0, 4.20, 0), Vector3(2.81, 0.06, 0.16), Color(0.30, 0.31, 0.33)], [Vector3(0, 4.31, 0), Vector3(2.74, 0.06, 0.13), Color(0.92, 0.95, 1.0)]]: _boite(bt, b[0] * T, b[1] * T, b[2])
	for e in [[tool, Transform3D.IDENTITY, false], [bt, t, true]]:
		var mi := MeshInstance3D.new(); mi.mesh = e[0].commit(); mi.material_override = st.mat; mi.transform = e[1]; mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if e[2] else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(mi)
	st.solids.box(t, Vector2.ZERO, Vector2(2.75, 0.16) * T, -0.5, 4.3 * T, "Tableau !")
	var ambre := Color(1.0, 0.66, 0.16)
	_texte(t, "KILOMÈTRE LANCÉ", font, 0.0068, 3.82, Color(0.93, 0.95, 0.98)); _chiffres = _texte(t, "", font, 0.021, 2.86, ambre); _bas = _texte(t, "", font, 0.0064, 1.83, Color(0.93, 0.95, 0.98)); _ecris(0.0)

func _boite(s: SurfaceTool, c: Vector3, h: Vector3, col: Color) -> void:
	for a in 3:
		for sg in [-1.0, 1.0]:
			var n := Vector3.ZERO; n[a] = sg; var u := Vector3.ZERO; u[(a + 1) % 3] = h[(a + 1) % 3]; var v := Vector3.ZERO; v[(a + 2) % 3] = h[(a + 2) % 3]; var o: Vector3 = c + n * h[a]; var q := [o - u - v, o + u - v, o + u + v, o - u + v]
			for k in ([0, 2, 1, 0, 3, 2] if sg > 0.0 else [0, 1, 2, 0, 2, 3]): s.set_color(col); s.set_normal(n); s.add_vertex(q[k])

func _texte(t: Transform3D, x: String, font: Font, px: float, y: float, col: Color) -> Label3D:
	var l := Label3D.new(); l.text = x; l.font = font; l.font_size = 64; l.pixel_size = px * T; l.outline_size = 0; l.modulate = col; l.double_sided = false; l.visibility_range_end = 420.0; l.transform = t * Transform3D(Basis.IDENTITY, Vector3(0, y, 0.12) * T); add_child(l); return l

static func nb(v: float) -> String: return ("%.1f" % v).replace(".", ",")

func _ecris(v: float) -> void:
	_chiffres.text = nb(v if v > 0.0 else record) if maxf(v, record) > 0.0 else "– – –"
	_bas.text = ("RECORD  %s      " % nb(record) if record > 0.0 else "") + "JEUX 1992  229,299"

## où la ligne à d mètres est franchie dans ce pas, ou -1
func _passe(p: Vector2, d: float) -> float:
	var a := (_prev - HAUT).dot(SENS) - d; var b := (p - HAUT).dot(SENS) - d
	if a >= 0.0 or b < 0.0: return -1.0
	var u := a / (a - b); return u if absf((_prev.lerp(p, u) - HAUT).dot(Vector2(-SENS.y, SENS.x))) < LARGE else -1.0

## à chaque pas ; rend {} ou {v: km/h, avant: record d'avant, record: battu ou non}
func step(dt: float, sk: Skier) -> Dictionary:
	var p := Vector2(sk.pos.x, sk.pos.z); var o := {}
	if _prev == Vector2.INF or _prev.distance_squared_to(p) > 400.0 or sk.crash_t > 0.0 or not sk.assis.is_empty(): _t = -1.0; _prev = p; return o      # chute, téléportation, télésiège : rien à mesurer
	if _t >= 0.0:
		var u := _passe(p, LONG)
		if u >= 0.0:
			var v := _vrai / maxf(0.01, _t + dt * u) * 3.6; _t = -1.0
			if v >= 50.0:
				var bat := v > record and not essai; o = {"v": v, "avant": record, "record": bat}
				if bat:
					record = v
					if save: GameMenu.ecrire(SAVE, {"record": snappedf(v, 0.01)})
				_ecris(v)
		else:
			_t += dt; var d := (p - HAUT).dot(SENS)
			if d < -5.0 or _t > 30.0 or absf((p - HAUT).dot(Vector2(-SENS.y, SENS.x))) > 60.0: _t = -1.0
	var u0 := _passe(p, 0.0)
	if u0 >= 0.0: _t = dt * (1.0 - u0)
	_prev = p; return o
