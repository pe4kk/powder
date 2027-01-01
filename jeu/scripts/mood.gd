## Ambiances de lumière : soleil, ciel, brume, neige et étalonnage changent ensemble pour rester accordés.
class_name Mood
const NAMES := ["Grand bleu", "Heure dorée", "Crépuscule", "Mer de nuages", "Matin", "Midi", "Nuit", "Il vient de neiger"]      # l'ordre des réglages déjà enregistrés : en ajouter à la fin
const ORDRE := [4, 5, 0, 1, 2, 6, 3, 7]                       # l'ordre du menu : celui de la journée
const HEURES := [15.5, 16.75, 17.75, 16.75, 9.5, 12.0, 21.0, 11.0]      # en mars, d'après la hauteur du soleil
const SUITE := [4, 5, 0, 1, 2]                             # ce que traverse une journée qui avance ; la nuit et la mer de nuages se choisissent
## az = d'où vient le soleil, el = sa hauteur (les ombres des montagnes sont précalculées : tools/bake_sun.py) ; nues = part des cumulus, force des cirrus, des moutons, heure de leur lumière (sky.gdshader, tools/make_ciel.py)
static var M := [
	{"az": 230.0, "el": 28.0, "sun": Color(1.0, 0.96, 0.89), "power": 3.5, "amb": Color(0.48, 0.68, 1.0), "amb_e": 0.86, "expo": 0.71,
	"zenith": Color(0.12, 0.34, 0.67), "middle": Color(0.36, 0.62, 0.88), "streak": Color(1.28, 1.30, 1.34), "nues": Color(0.1667, 0.11, 0.0, 0.0),
	"haze": Color(0.53, 0.68, 0.90), "dens": 0.000085, "far": Color(0.76, 0.85, 0.97), "halo": 0.24, "glow": Color(0.90, 0.95, 1.0),
	"cloud": Color(0.97, 0.97, 0.98), "cloud_low": Color(0.58, 0.71, 0.92), "snow_sun": Color(0.90, 0.93, 0.965), "snow_cool": Color(0.77, 0.875, 1.0),
	"lo": Color(0.02, 0.03, 0.06), "hi": Color(1.0, 0.995, 0.975), "sat": 1.12},
	{"az": 250.0, "el": 18.0, "sun": Color(1.0, 0.86, 0.68), "power": 3.6, "amb": Color(0.42, 0.62, 1.0), "amb_e": 0.80, "expo": 0.76,
	"zenith": Color(0.17, 0.35, 0.62), "middle": Color(0.50, 0.63, 0.84), "streak": Color(1.0, 0.88, 0.78), "nues": Color(0.1667, 0.18, 0.0, 0.6),
	"haze": Color(0.44, 0.55, 0.82), "dens": 0.00011, "far": Color(0.93, 0.76, 0.72), "halo": 0.75, "glow": Color(1.0, 0.77, 0.60),
	"cloud": Color(1.0, 0.93, 0.88), "cloud_low": Color(0.55, 0.62, 0.86), "snow_sun": Color(0.955, 0.95, 0.94), "snow_cool": Color(0.86, 0.90, 0.965),
	"lo": Color(0.025, 0.025, 0.065), "hi": Color(1.0, 0.985, 0.95), "sat": 1.12},
	{"az": 262.0, "el": 8.0, "sun": Color(1.0, 0.71, 0.55), "power": 4.3, "amb": Color(0.44, 0.58, 0.95), "amb_e": 1.1, "expo": 0.70,
	"zenith": Color(0.09, 0.19, 0.42), "middle": Color(0.38, 0.47, 0.68), "streak": Color(1.0, 0.60, 0.46), "nues": Color(0.1667, 0.20, 0.0, 1.0),
	"haze": Color(0.40, 0.47, 0.70), "dens": 0.000105, "far": Color(0.93, 0.68, 0.58), "halo": 0.85, "glow": Color(1.0, 0.62, 0.42),
	"cloud": Color(1.0, 0.78, 0.74), "cloud_low": Color(0.50, 0.47, 0.76), "snow_sun": Color(0.92, 0.935, 0.95), "snow_cool": Color(0.82, 0.89, 0.96),
	"lo": Color(0.03, 0.02, 0.08), "hi": Color(1.0, 0.97, 0.94), "sat": 1.03},
	{"az": 250.0, "el": 18.0, "sun": Color(1.0, 0.89, 0.75), "power": 3.4, "amb": Color(0.44, 0.64, 1.0), "amb_e": 0.84, "expo": 0.74,
	"zenith": Color(0.09, 0.27, 0.63), "middle": Color(0.40, 0.60, 0.88), "streak": Color(1.0, 0.92, 0.86), "nues": Color(0.1667, 0.21, 0.0, 0.6),
	"haze": Color(0.48, 0.60, 0.87), "dens": 0.00009, "far": Color(0.90, 0.80, 0.80), "halo": 0.6, "glow": Color(1.0, 0.82, 0.68),
	"cloud": Color(0.98, 0.965, 0.95), "cloud_low": Color(0.56, 0.66, 0.90), "snow_sun": Color(0.945, 0.945, 0.945), "snow_cool": Color(0.84, 0.895, 0.97),
	"lo": Color(0.02, 0.025, 0.06), "hi": Color(1.0, 0.99, 0.96), "sat": 1.12, "map": 1, "sea": 0.97},
	{"az": 125.0, "el": 25.0, "sun": Color(1.0, 0.89, 0.73), "power": 3.7, "amb": Color(0.46, 0.67, 1.0), "amb_e": 0.92, "expo": 0.77,
	"zenith": Color(0.14, 0.36, 0.68), "middle": Color(0.44, 0.66, 0.89), "streak": Color(1.18, 1.16, 1.14), "nues": Color(0.1667, 0.15, 0.0, 0.0),
	"haze": Color(0.55, 0.69, 0.90), "dens": 0.000105, "far": Color(0.84, 0.86, 0.93), "halo": 0.45, "glow": Color(1.0, 0.89, 0.74),
	"cloud": Color(0.99, 0.97, 0.95), "cloud_low": Color(0.58, 0.70, 0.92), "snow_sun": Color(0.95, 0.94, 0.935), "snow_cool": Color(0.79, 0.88, 1.0),
	"lo": Color(0.02, 0.03, 0.06), "hi": Color(1.0, 0.995, 0.975), "sat": 1.10},
	{"az": 166.0, "el": 40.0, "sun": Color(1.0, 0.985, 0.95), "power": 3.8, "amb": Color(0.50, 0.70, 1.0), "amb_e": 0.95, "expo": 0.75,
	"zenith": Color(0.10, 0.32, 0.67), "middle": Color(0.34, 0.61, 0.89), "streak": Color(1.32, 1.34, 1.37), "nues": Color(0.1667, 0.08, 0.0, 0.0),
	"haze": Color(0.54, 0.70, 0.92), "dens": 0.000075, "far": Color(0.75, 0.86, 0.98), "halo": 0.16, "glow": Color(0.92, 0.96, 1.0),
	"cloud": Color(0.98, 0.98, 0.99), "cloud_low": Color(0.60, 0.73, 0.93), "snow_sun": Color(0.90, 0.93, 0.965), "snow_cool": Color(0.77, 0.875, 1.0),
	"lo": Color(0.02, 0.03, 0.06), "hi": Color(1.0, 1.0, 0.985), "sat": 1.12},
	# pleine lune, à la place du soleil de grand bleu (mêmes ombres) ; « g_mood » y vaut (1, 0, 1) : lampes et fenêtres du crépuscule, sans les sommets embrasés
	{"az": 230.0, "el": 28.0, "sun": Color(0.70, 0.82, 1.0), "power": 0.75, "amb": Color(0.36, 0.48, 0.80), "amb_e": 0.24, "expo": 0.95,
	"zenith": Color(0.030, 0.055, 0.13), "middle": Color(0.07, 0.115, 0.23), "streak": Color(0.20, 0.24, 0.34), "nues": Color(0.1667, 0.16, 0.0, 0.0),
	"haze": Color(0.10, 0.16, 0.30), "dens": 0.00008, "far": Color(0.15, 0.22, 0.37), "halo": 0.25, "glow": Color(0.36, 0.44, 0.60),
	"cloud": Color(0.40, 0.46, 0.58), "cloud_low": Color(0.12, 0.17, 0.30), "snow_sun": Color(0.90, 0.93, 0.965), "snow_cool": Color(0.77, 0.875, 1.0),
	"lo": Color(0.012, 0.018, 0.045), "hi": Color(1.0, 0.995, 0.985), "sat": 1.05, "nuit": 1.0, "ombres": Vector3(1.0, 0.0, 1.0)},

	# il vient de neiger (demandé le 2026-12-31, d'après ses photos) : « frais » charge les arbres, couvre les pistes d'une fine couche, accroche des nuages aux versants (air_frais dans air.gdshaderinc, par le signe de g_cloud_low.a)
	{"az": 230.0, "el": 28.0, "sun": Color(0.93, 0.96, 1.0), "frais": 1.0, "power": 0.50, "amb": Color(0.93, 0.95, 1.0), "amb_e": 1.12, "expo": 0.90,
	"zenith": Color(0.66, 0.71, 0.78), "middle": Color(0.80, 0.85, 0.91), "streak": Color(1.02, 1.05, 1.10), "nues": Color(0.95, 0.9, 1.2, 0.0),
	"haze": Color(0.64, 0.73, 0.84), "dens": 0.0002, "far": Color(0.79, 0.86, 0.94), "halo": 0.0, "glow": Color(0.90, 0.93, 0.98),
	"cloud": Color(0.86, 0.88, 0.91), "cloud_low": Color(0.62, 0.67, 0.74), "snow_sun": Color(0.90, 0.93, 0.965), "snow_cool": Color(0.80, 0.88, 0.97),
	"lo": Color(0.03, 0.035, 0.05), "hi": Color(1.0, 1.0, 1.0), "sat": 0.98, "ombres": Vector3(1.0, 0.0, 0.0)}, {}]      # la dernière place : MELE, le moment entre deux ambiances quand la journée avance
const MELE := 8
const CLOUD_TOP := 1290.0

## heure h (15.5 : 15 h 30) entre deux ambiances de la journée : tout est fondu, soleil et ombres des montagnes compris ; rend la place à utiliser
static func a_l_heure(h: float) -> int:
	var i := 0
	while i < SUITE.size() - 2 and h >= HEURES[SUITE[i + 1]]: i += 1
	var a: int = SUITE[i]; var b: int = SUITE[i + 1]; var t := clampf((h - HEURES[a]) / (HEURES[b] - HEURES[a]), 0.0, 1.0); var o := {}
	for k in M[a]: o[k] = (M[a][k] as Color).lerp(M[b][k], t) if M[a][k] is Color else lerpf(M[a][k], M[b][k], t)
	o.ombres = _part(a) * (1.0 - t) + _part(b) * t; o.jeu = [0, 1, 2, 2][i]; M[MELE] = o
	VRAIE[MELE] = lerpf(VRAIE[a], VRAIE[b], t); ECLAT[MELE] = lerpf(ECLAT[a], ECLAT[b], t); RAYON[MELE] = (RAYON[a] as Vector3).lerp(RAYON[b], t)
	return MELE
static func en_clair(h: float) -> String: var m := int(h * 60.0 + 0.01); return "%d h %02d" % [m / 60, m % 60]

## Ombres des montagnes : trois heures par jeu d'images (une par couleur), un seul jeu en mémoire. 0 matin (R matin, G midi), 1 après-midi (R grand bleu, G midi), 2 soir (R grand bleu, G doré, B crépuscule).
## Le contenu des images change en place, tous les shaders suivent ; deux jeux voisins ont une heure commune à la même place, donc rien ne se voit quand la journée passe de l'un à l'autre.
const OMBRES := ["res://data/sun_core.png", "res://data/sun_mid.png", "res://data/sun_far.png", "res://data/loin_soleil.jpg"]
const JEU := [2, 2, 2, 2, 0, 0, 1, 2]
static var jeu := 2
static var _origine := []      # images du soir, gardées dès qu'on les a remplacées
static var _tache := -1
static var _pretes := []
static func _part(i: int) -> Vector3: return Vector3(i == 0 or i == 4, i == 1 or i == 5, i == 2)
static func ombres(j: int, attend := true) -> void:
	if _tache >= 0:
		if not attend and not WorkerThreadPool.is_task_completed(_tache): return
		WorkerThreadPool.wait_for_task_completion(_tache); _tache = -1; _verse(_pretes[0], _pretes[1]); _pretes = []
	if j == jeu: return
	if _origine.is_empty(): _origine = OMBRES.map(func(f): return Annexe.image("sun_core") if f == OMBRES[0] else (load(f) as Texture2D).get_image())
	if j == 2: _verse(j, _origine); return
	_tache = WorkerThreadPool.add_task(func(): _pretes = [j, _lit(j)])
	if attend: ombres(j)
static func _lit(j: int) -> Array:
	var f := FileAccess.open("res://data/ombres_%s.bin" % ["matin", "jour"][j], FileAccess.READ); var o := []
	for i in OMBRES.size():
		var b := f.get_buffer(f.get_32()); var im: Image = _origine[i]
		if im.is_compressed(): o.append(Image.create_from_data(im.get_width(), im.get_height(), false, im.get_format(), b.decompress(im.get_data_size(), FileAccess.COMPRESSION_ZSTD)))
		else: var n := Image.new(); n.load_webp_from_buffer(b); n.convert(im.get_format()); o.append(n if i > 0 else Annexe.colle(n, "sun_core_" + ["matin", "jour"][j]))
	return o
static func _verse(j: int, l: Array) -> void:
	for i in OMBRES.size(): RenderingServer.texture_2d_update((Annexe.tex("sun_core") if i == 0 else load(OMBRES[i]) as Texture2D).get_rid(), l[i], 0)
	jeu = j

static func sun_dir(i: int) -> Vector3:
	var a := deg_to_rad(M[i].az); var e := deg_to_rad(M[i].el)
	return Vector3(sin(a) * cos(e), sin(e), -cos(a) * cos(e))

static func _v(c: Color, w: float) -> Vector4:
	var l := c.srgb_to_linear(); return Vector4(l.r, l.g, l.b, w)
static func _v3(c: Color) -> Vector3:
	var l := c.srgb_to_linear(); return Vector3(l.r, l.g, l.b)

## la mer de nuages s'efface quand on descend vers elle
static func sea(i: int, y: float) -> void:
	if M[i].has("sea"): RenderingServer.global_shader_parameter_set("g_cloud_low", _v(M[i].cloud_low, M[i].sea * smoothstep(CLOUD_TOP + 125.0, CLOUD_TOP + 260.0, y)))

static func apply(i: int, env: Environment, sky: ShaderMaterial, sun: DirectionalLight3D, terrain_mats: Array, tracks: Material, cloud: ShaderMaterial = null) -> void:
	var m: Dictionary = M[i]; var d := sun_dir(i); var rs := RenderingServer
	rs.global_shader_parameter_set("g_sun", d)
	rs.global_shader_parameter_set("g_haze", _v(m.haze, m.dens)); rs.global_shader_parameter_set("g_far", _v(m.far, m.halo))
	rs.global_shader_parameter_set("g_glow", _v3(m.glow))
	rs.global_shader_parameter_set("g_cloud", _v(m.cloud, CLOUD_TOP)); rs.global_shader_parameter_set("g_cloud_low", _v(m.cloud_low, m.get("sea", -m.get("frais", 0.0))))
	rs.global_shader_parameter_set("g_mood", m.get("ombres", _part(m.get("map", i))))      # soleil précalculé utilisé
	sky.set_shader_parameter("zenith", _v3(m.zenith)); sky.set_shader_parameter("middle", _v3(m.middle)); sky.set_shader_parameter("streak", _v3(m.streak)); sky.set_shader_parameter("nues", m.nues); sky.set_shader_parameter("nuit", m.get("nuit", 0.0)); sky.set_shader_parameter("tour", minf(m.az - 230.0, 0.0) / 360.0); _nuages(m, sky, m.sun)
	sun.light_color = m.sun; sun.light_energy = m.power; sun.look_at_from_position(Vector3.ZERO, -d, Vector3.UP)
	var s := _v3(m.sun); rs.global_shader_parameter_set("g_soleil", Vector3.ONE.lerp(Vector3(0.99, 1.0, 1.03) * s.dot(Vector3(0.30, 0.55, 0.15)) / s, 0.80))      # neige « Cristal » : blanche même quand le soleil est doré
	env.ambient_light_sky_contribution = 0.3; env.ambient_light_color = m.amb; env.ambient_light_energy = m.amb_e; env.tonemap_exposure = m.expo; env.adjustment_saturation = m.sat
	env.fog_light_color = m.haze; env.fog_density = m.dens
	# étalonnage : ombres légèrement bleutées, hautes lumières crémeuses, jamais de blanc pur
	var g := Gradient.new(); g.set_color(0, m.lo); g.set_color(1, m.hi)
	var gt := GradientTexture1D.new(); gt.gradient = g; gt.width = 256; env.adjustment_color_correction = gt
	for t in terrain_mats: t.set_shader_parameter("snow_sun", m.snow_sun); t.set_shader_parameter("snow_cool", m.snow_cool)
	(tracks as ShaderMaterial).set_shader_parameter("sun_dir", d)
	if cloud:      # la poudre en l'air prend la lumière du moment
		var w := Vector3.ONE.lerp(_v3(m.sun), 0.28) * (0.20 if m.has("nuit") else 1.0); var b := _v3(m.amb) * (0.35 if m.has("nuit") else 1.0); cloud.set_shader_parameter("lit_top", w * 2.55 + b * 0.35); cloud.set_shader_parameter("lit_low", w * 1.35 + b * 0.5)

## lumière sur les nuages : le soleil du moment, et dans leurs creux le ciel, adouci par la neige
static func _nuages(m: Dictionary, sky: ShaderMaterial, soleil: Color) -> void:
	sky.set_shader_parameter("clair", _v3(soleil) * m.power * 0.55); sky.set_shader_parameter("sombre", _v3((m.middle as Color).lerp(Color(0.74, 0.79, 0.88), 0.62)) * lerpf(0.75, 1.0, smoothstep(6.0, 24.0, m.el)))
	if m.has("frais"): sky.set_shader_parameter("clair", _v3(Color(0.90, 0.93, 0.98))); sky.set_shader_parameter("sombre", _v3(Color(0.64, 0.70, 0.79)))

## lumière plus vraie (qualité Haute, avec les arbres réalistes). Part de chaque ambiance, pour qu'elles restent différentes ; VRAIE : de combien on s'en éloigne.
## L'ambiance vient surtout du ciel peint, donc de sa direction : bleue par-dessus, claire par-dessous, où la neige renvoie le soleil (sol). L'air s'allume vers le soleil (ECLAT : force de cette clarté).
static var VRAIE := [0.6, 1.0, 0.45, 1.0, 0.55, 0.6, 0.0, 0.0, 1.0]
static var ECLAT := [1.35, 1.9, 1.6, 1.9, 1.6, 1.25, 0.6, 0.5, 1.9]
static func vraie(i: int, env: Environment, sky: ShaderMaterial, sun: DirectionalLight3D) -> void:
	var m: Dictionary = M[i]; var k: float = VRAIE[i]; var rs := RenderingServer; var c: Color = (m.sun as Color).lerp(Color.WHITE, 0.30 * k); sun.light_color = c; sun.light_energy = m.power * 0.96; sun.shadow_blur = 1.5
	var s := _v3(c); rs.global_shader_parameter_set("g_soleil", Vector3.ONE.lerp(Vector3(0.99, 1.0, 1.03) * s.dot(Vector3(0.30, 0.55, 0.15)) / s, lerpf(0.80, 0.58, k)))
	env.ambient_light_color = (m.amb as Color).lerp(Color(0.78, 0.84, 0.94), 0.80 * lerpf(1.0, k, 0.5)); env.ambient_light_energy = m.amb_e * 2.25; env.ambient_light_sky_contribution = 0.75
	var clair := Vector3.ONE.lerp(s, 0.5) * lerpf(0.45, 0.60, sin(deg_to_rad(m.el)) * 2.0); sky.set_shader_parameter("sol", clair * Vector3(0.96, 1.0, 1.08) * (m.power / 3.5 if m.has("nuit") else 1.0))
	rs.global_shader_parameter_set("g_haze", _v((m.haze as Color).lerp(Color(0.50, 0.65, 0.85), 0.7 * k), m.dens)); var f := _v((m.far as Color).lerp(Color(0.78, 0.89, 1.0), 0.88 * k), 0.0) * 1.2; f.w = lerpf(m.halo, 0.62, 0.7); rs.global_shader_parameter_set("g_far", f)
	rs.global_shader_parameter_set("g_glow", _v3((m.glow as Color).lerp(Color(1.0, 0.965, 0.90), 0.88 * k)) * ECLAT[i])
	sky.set_shader_parameter("zenith", _v3((m.zenith as Color).lerp(Color(0.17, 0.37, 0.66), 0.7 * k))); sky.set_shader_parameter("middle", _v3((m.middle as Color).lerp(Color(0.46, 0.67, 0.90), 0.7 * k))); sky.set_shader_parameter("streak", _v3((m.streak as Color).lerp(Color.WHITE, 0.7 * k)))
	_nuages(m, sky, c); env.adjustment_saturation = lerpf(env.adjustment_saturation, 1.0, k); env.adjustment_contrast = 1.10
## couleur des rayons de soleil (rayons.gd) : toujours claire, comme de l'air éclairé ; une teinte franche salirait les sapins. Moins forte soleil haut, et au crépuscule, où le ciel sombre la fait ressortir
static var RAYON := [Vector3(0.78, 0.78, 0.76), Vector3(1.0, 0.95, 0.88), Vector3(0.84, 0.63, 0.50), Vector3(0.95, 0.91, 0.85), Vector3(0.92, 0.89, 0.83), Vector3(0.70, 0.71, 0.70), Vector3(0.10, 0.13, 0.19), Vector3.ZERO, Vector3.ONE]
static func rayon(i: int) -> Vector3: return RAYON[i]
