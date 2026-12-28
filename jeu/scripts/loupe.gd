## Test détaillé : à deux endroits, skieur arrêté, chaque partie de l'image est coupée tour à tour, et l'on note le temps gagné par la carte graphique. Seule une vraie carte dit ce qui coûte :
## le rendu logiciel des essais automatiques s'y trompe. Entre deux coupes, l'image entière est remesurée : le gain est pris sur ses deux voisines. Rien n'est gardé, tout est remis à la fin.
class_name Loupe
extends Node

signal finished(text: String)
const LIEUX := [["Forêt", -397.0, 440.0, 3.14], ["Poudreuse", 690.0, 390.0, -1.0]]
const ATTENTE := 4.0         # avant la première mesure : arrêt du skieur, caméra posée, objets proches chargés
const POSE := 0.25           # après chaque changement ; LONGUE : quand la carte doit recréer ses images
const LONGUE := 0.9
const MESURE := 0.45
var m                        # main.gd
var on := false
var _lieu := 0
var _k := -1                 # étape : 2k image entière, 2k + 1 coupe k
var _t := 0.0
var _ms := PackedFloat32Array()
var _val := []               # par lieu : médiane de chaque étape
var _tri := []
var _coupes := []            # [nom, fonction(coupé), longue]
var _garde := {}
var _palier := 0             # palier de « Rester fluide » avant le test

func start(main) -> void:
	m = main; _palier = m.aisance.palier; if _palier > 0: m.aisance._au_palier(0, false)      # on mesure l'image pleine
	_coupes = _liste(); _val = [[], []]; _tri = [Vector2i.ZERO, Vector2i.ZERO]; on = true; _lieu = 0; _va()
func stop() -> void:
	if not on: return
	if _k >= 0 and _k % 2 == 1: _coupes[_k / 2][1].call(false)
	on = false; _rends()
func _rends() -> void: if _palier > 0: m.aisance._au_palier(_palier, false)
func label() -> String: return "Test détaillé  %d %% · %s        Échap : arrêter" % [roundi(100.0 * (_lieu + maxf(0.0, _k) / (_coupes.size() * 2.0 + 1.0)) / LIEUX.size()), LIEUX[_lieu][0]]
func input() -> Dictionary: return {"steer": 0.0, "tuck": 0.0, "push": 0.0, "brake": 1.0, "jump": false, "flip": 0.0}

func _va() -> void: _k = -1; _t = 0.0; var l: Array = LIEUX[_lieu]; m._depart(Vector3(l[1], 0, l[2]), l[3])
func _process(dt: float) -> void:
	if not on: return
	_t += minf(dt, 0.25)
	if _k < 0:
		if _t >= ATTENTE: _k = 0; _t = 0.0; _ms.clear()
		return
	var coupe := _k % 2 == 1; if coupe and not _coupes[_k / 2][2]: _coupes[_k / 2][1].call(true)      # à chaque image : certains objets se remontrent d'eux-mêmes
	var pose: float = LONGUE if (coupe and _coupes[_k / 2][2]) or (not coupe and _k > 0 and _coupes[_k / 2 - 1][2]) else POSE
	if _t < pose: return
	_ms.append(m.aisance.carte())
	if _t < pose + MESURE or _ms.size() < 5: return
	if _k == 0: var v: RID = m.aisance.vue().get_viewport_rid(); _tri[_lieu] = Vector2i(RenderingServer.viewport_get_render_info(v, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME), RenderingServer.viewport_get_render_info(v, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_SHADOW, RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME))
	_ms.sort(); _val[_lieu].append(_ms[_ms.size() / 2]); _ms.clear(); _t = 0.0
	if coupe: _coupes[_k / 2][1].call(false)
	_k += 1
	if _k % 2 == 1 and _k / 2 < _coupes.size(): _coupes[_k / 2][1].call(true)
	elif _k > _coupes.size() * 2:
		_lieu += 1
		if _lieu < LIEUX.size(): _va()
		else: _lieu = LIEUX.size() - 1; on = false; _rends(); finished.emit(report())

func report() -> String:
	var b := []; for v in _val: var p: Array = range(0, v.size(), 2).map(func(i): return v[i]); p.sort(); b.append(p[p.size() / 2])
	var t := "Carte graphique, image entière : forêt %.1f ms, poudreuse %.1f ms\nTriangles (millions, vue + ombres) : forêt %.2f + %.2f, poudreuse %.2f + %.2f\nTemps gagné sans chaque partie, en ms : forêt | poudreuse\n" % [b[0], b[1], _tri[0].x / 1e6, _tri[0].y / 1e6, _tri[1].x / 1e6, _tri[1].y / 1e6]
	var l := []
	for i in _coupes.size(): var g := _val.map(func(v): return (v[i * 2] + v[i * 2 + 2]) * 0.5 - v[i * 2 + 1]); l.append("%s : %.1f | %.1f" % [_coupes[i][0], g[0], g[1]])
	for i in range(0, l.size(), 2): t += "\n" + l[i] + ("        " + l[i + 1] if i + 1 < l.size() else "")
	return t

## ce qu'on coupe ; chaque fonction reçoit vrai pour couper, faux pour remettre
func _liste() -> Array:
	var vp: Viewport = m.aisance.vue(); var sun: DirectionalLight3D = m.sun; var env: Environment = m.env; var o := []
	for e in [["Contours 2x", Viewport.MSAA_2X], ["Contours sans", Viewport.MSAA_DISABLED]]: o.append([e[0], _valeur.bind(vp, "msaa_3d", e[1]), true])
	if m._q.res > 0: var f := "rendering/driver/depth_prepass/enable"; var la: bool = ProjectSettings.get_setting(f); o.append(["Forme à part" if not la else "Sans forme à part", func(coupe: bool): ProjectSettings.set_setting(f, la != coupe), true])      # dessiner d'abord la forme de tout, puis les couleurs (Arbres.un_passage)
	o.append(["3D à 70 %", _valeur.bind(vp, "scaling_3d_scale", 0.7), true])
	o.append(["Toutes les ombres", _valeur.bind(sun, "shadow_enabled", false), true])
	o.append(["Ombres deux fois moins loin", _valeur.bind(sun, "directional_shadow_max_distance", sun.directional_shadow_max_distance * 0.5), false])
	for e in [["Ombres des sapins", m.forest], ["Ombres des rochers", m.rocks], ["Ombres du village", m.station]]: o.append([e[0], _sans_ombre.bind(e[1]), true])
	if m.rayons != null: o.append(["Rayons de soleil", _valeur.bind(m.camera, "compositor", null), false])      # en Très légère, ce sont les contours natifs qui passent par là : sans eux, image figée
	o.append(["Neige détaillée", func(coupe: bool): m.terrain.beau(not coupe and m._q.sol > 0), true])
	o.append(["Lueur", _valeur.bind(env, "glow_enabled", false), false]); o.append(["Ciel", _valeur.bind(env, "background_mode", Environment.BG_COLOR), false])
	for e in [["Sapins", [m.forest]], ["Rochers et parois", [m.rocks]], ["Relief des parois", [m.rocks.parois]], ["Sol et fond", [m.terrain]], ["Montagnes du fond", [m.terrain.loin]], ["Neige qui se creuse", [m.vive]], ["Village et remontées", [m.station]],
		["Skieur", [m.body]], ["Autres skieurs", [m.crowd]], ["Traces", [m.tracks, m.traces_amis, m.traces_foule, m.memoire, m.wake]], ["Flocons, vent, gerbes", [m.vent, m.poussiere, m.flakes, m.spray, m.plume, m.cloud, m.jet]]]: o.append([e[0], _cache.bind(e[1]), false])
	return o
func _valeur(coupe: bool, ou: Object, nom: String, v: Variant) -> void:
	var k := [ou.get_instance_id(), nom]
	if coupe and not _garde.has(k): _garde[k] = ou.get(nom); ou.set(nom, v)
	elif not coupe and _garde.has(k): ou.set(nom, _garde[k]); _garde.erase(k)
func _cache(coupe: bool, l: Array) -> void:
	for n in l:
		if n == null or not n is Node3D: continue
		var k: int = n.get_instance_id()
		if coupe: if not _garde.has(k): _garde[k] = n.visible
		if coupe: n.visible = false
		elif _garde.has(k): n.visible = _garde[k]; _garde.erase(k)
func _sans_ombre(coupe: bool, r: Node) -> void:      # un modèle qui ne sert qu'à l'ombre est retiré des calques : sans ombre, il se verrait
	if coupe and not _garde.has(r): _garde[r] = r.find_children("*", "GeometryInstance3D", true, false).filter(func(g): return g.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF).map(func(g): return [g, g.cast_shadow, g.layers])
	if not _garde.has(r): return
	for e in _garde[r]:
		if not is_instance_valid(e[0]): continue
		if e[1] == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY: e[0].layers = 0 if coupe else e[2]
		else: e[0].cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if coupe else e[1]
	if not coupe: _garde.erase(r)
