extends SceneTree
# cout_leger.gd : coût de l'image en qualité Très légère, comme chez l'ami sans carte graphique : cinq vues, vraie boucle du jeu, touches simulées. Temps processeur du programme par image (avec le rendu logiciel, c'est le dessin ;
# les autres programmes de la machine ne le faussent pas), et temps du script seul (médiane, pire image). Pour comparer deux versions : alterner les lancements et garder le minimum (cout_leger.sh).
#   . tests/env.sh; ecran --rendering-method mobile --resolution 1920x1080 --fixed-fps 30 -s tests/cout_leger.gd -- [--lieux=0,1] [--n=16] [--qualite=0] [--sans=ombres,ciel…] [--image=/tmp/x]
#   --fige : vue figée, chaque famille de --sans coupée tour à tour (celles de perf.gd)
const LIEUX := [["piste", 377.0, 807.0, -1.75, "schuss"], ["poudreuse", 690.0, 390.0, -1.0, "virages"], ["forêt", 154.0, -1345.0, 0.0, "virages"], ["station", -560.0, -560.0, -2.6, "schuss"], ["panorama", 2716.0, 3330.0, -2.4, "arret"], ["arc1950", 2096.0, 1905.0, -2.84, "arret"], ["parois", 1345.0, 800.0, -2.41, "arret"]]
var m: Node; var dt := 1.0 / 30.0; var scr := PackedFloat32Array()
## temps de calcul de tous les fils du programme (ms) ; schedstat est mille fois plus fin que /proc/self/stat, mais un fil qui finit en sort : ceux du rendu et du jeu durent toute la partie
func _used() -> float:
	if m != null and m.args.has("peinture"): return _fils().get("llvmpipe-", 0.0)      # la peinture seule : en Haute, un fil du pilote logiciel recompile des programmes même vue figée (vu au débogueur le 2026-12-26), ce qu'une vraie carte ne fait pas
	var o := 0.0
	for t in DirAccess.get_directories_at("/proc/self/task"): var f := FileAccess.open("/proc/self/task/%s/schedstat" % t, FileAccess.READ); if f != null: o += float(f.get_line().get_slice(" ", 0)) / 1e6
	return o
func _fils() -> Dictionary:
	var o := {}
	for t in DirAccess.get_directories_at("/proc/self/task"):
		var f := FileAccess.open("/proc/self/task/%s/schedstat" % t, FileAccess.READ); var n := FileAccess.open("/proc/self/task/%s/comm" % t, FileAccess.READ)
		if f != null and n != null: var k := n.get_line().rstrip("0123456789"); o[k] = o.get(k, 0.0) + float(f.get_line().get_slice(" ", 0)) / 1e6
	return o
## essais de réglages ; sinon une famille de perf.gd
func _essai(g: String, h) -> Callable:
	var e: Environment = m.env
	if g == "rien2": return func(): pass
	if g in ["vive", "passants", "wake", "tracks", "monde", "parc", "voie", "chrono", "radar", "vent", "memoire", "traces_foule", "loin"]:
		var n: Node3D = m.terrain.loin if g == "loin" else m.get(g); if n == null or not n.visible: return func(): pass
		n.visible = false; return func(): n.visible = true
	if g in ["decor", "parois", "reliefs"]:      # décor du village, relief des parois, relief des façades
		var n: Node3D = m.rocks.get("parois") if g == "parois" else m.station.get(g); if n == null: return func(): pass
		n.visible = false; return func(): n.visible = true
	if g in ["materiel", "tete", "tenue"]:      # le skieur par morceaux : skis, bâtons et chaussures ; casque et masque ; corps habillé
		var l := []; var bo = m.body; var tete: Array = bo._tete.find_children("*", "MeshInstance3D", true, false) if bo.get("_tete") != null else []
		for x: MeshInstance3D in bo.find_children("*", "MeshInstance3D", true, false):
			var sorte := "tete" if x in tete else ("tenue" if x.skin != null else "materiel")
			if sorte == g and x.visible and not x.name.begins_with("Ombre"): l.append(x)
		for x in l: x.visible = false
		return func(): for x in l: x.visible = true
	if g == "massifs":
		var l := []; if m.rocks.get("_ombres_pres") != null: l = m.rocks._ombres_pres.filter(func(x): return x.visible); for k in m.rocks._groupes: for x in k: if int(x.get_meta("k", 0)) > 8 and x.visible: l.append(x)
		for x in l: x.visible = false
		return func(): for x in l: x.visible = true
	if g.begins_with("v_"):      # v_terrain, v_building, v_objet, v_sky… : ce dessin tel qu'il est dans une autre version du jeu (--autre=/chemin/du/dossier/jeu), sans rien changer d'autre
		return _autre(g.substr(2))
	if g.begins_with("anneau"):      # anneau0, anneau1 : massifs à mi-distance, au loin
		var l: Array = m.rocks._relais[int(g.right(1))].filter(func(x): return x.visible); for x in l: x.visible = false
		return func(): for x in l: x.visible = true
	if g.begins_with("roc"):      # roc0 à roc7 : une finesse de rochers (Rocks._groupes), roc8 : ombres des massifs de près
		var l: Array = m.rocks._ombres_pres if g == "roc8" else m.rocks._groupes[int(g.right(1))]; l = l.filter(func(x): return x.visible); for x in l: x.visible = false
		return func(): for x in l: x.visible = true
	if g.begins_with("sol"): var q: Dictionary = m._q.duplicate(); var q2 := q.duplicate(); q2.sol = int(g.right(1)); m._quality(q2); m.terrain.update(m.camera.position); return func(): m._quality(q); m.terrain.update(m.camera.position)      # sol0, sol1 : « Neige détaillée »
	if g.begins_with("palier"): m.aisance._au_palier(int(g.right(1)), false); return func(): m.aisance._au_palier(0, false)      # palier0 à palier4 : « Rester fluide », en Haute
	if g == "natif":      # la remise des contours à l'écran (contours.glsl) ; « msaa » : les quatre places de contour par point
		var c = m.aisance.get("contours"); if c == null: return func(): pass
		c.enabled = false; return func(): c.enabled = true
	if g == "ordre":      # sapins du fond peints après le sol proche et les arbres proches
		var o: Array = m.forest._far_mat.map(func(x): return x.render_priority); for i in 3: m.forest._far_mat[i].render_priority = [2, 4, 6][i] if o[0] == 0 else 0
		return func(): for i in 3: m.forest._far_mat[i].render_priority = o[i]
	if g == "falaises":
		var l := m.get_tree().get_nodes_in_group("falaises"); for x in l: x.visible = false
		return func(): for x in l: x.visible = true
	if g == "vides":      # modèles répétés sans aucun exemplaire à peindre : ils gardent un appel de dessin
		var l := m.find_children("*", "MultiMeshInstance3D", true, false).filter(func(x): return x.visible and x.multimesh != null and (x.multimesh.visible_instance_count == 0 or x.multimesh.instance_count == 0))
		for x in l: x.visible = false
		print("sans vides : ", l.size(), " ", l.slice(0, 400).reduce(func(d, x): var k: String = str(x.get_parent().name) + "/" + (x.get_parent().get_script().resource_path.get_file() if x.get_parent().get_script() else ""); d[k] = d.get(k, 0) + 1; return d, {}))
		return func(): for x in l: x.visible = true
	if g.begins_with("vive") and g != "vive":      # vive4 : quatre mailles par mètre au lieu de six
		var o: int = m.vive._maille; m.vive.regle(int(g.substr(4)), false); return func(): m.vive.regle(o, false)
	if g == "sol_uni":      # sol sans calcul au pixel : ce que coûte sa couleur
		var l := []; for q: ShaderMaterial in m.terrain.mats.filter(func(x): return x.shader.code.contains("v_sheen")) + [m.terrain.vive]: l.append([q, q.shader])
		for x in l:
			if not _uni.has(x[1]): var c: String = x[1].code; var i := c.find("void fragment() {"); var j := c.find("\n}\n", i); var n := Shader.new(); n.code = c.substr(0, i) + "void fragment() { ALBEDO = vec3(0.8); ROUGHNESS = 0.9; SPECULAR = 0.0; FOG = v_air; v_sunlit = 1.0; v_sheen = 0.0; v_soft = 1.0; " + c.substr(j); _uni[x[1]] = n
			x[0].shader = _uni[x[1]]
		return func(): for x in l: x[0].shader = x[1]
	if g.begins_with("portees"):      # portees20_50_170 : distances des trois premières finesses de sapins
		var f = m.forest; var d := [f.R1, f.R2, f.SHOW0, m.SAPINS[m._q.sapins][3], m.SAPINS[m._q.sapins][4], f.RS]; var e2 := d.duplicate(); var n := g.substr(7).split_floats("_"); for i in n.size(): e2[i] = n[i]
		var pose := func(x: Array): f.reach(x); f._last_eye = Vector3(1e6, 0, 0); f._more = true; f.see_through(m.camera.position, m.v_pos); f.see_through(m.camera.position, m.v_pos)
		pose.call(e2); return func(): pose.call(d)
	if g.begins_with("rs"):      # rs20 : ombre au modèle fin jusqu'à 20 m
		var f = m.forest; var rs: float = f.RS; var pose := func(r: float): f.RS = r; f._last_eye = Vector3(1e6, 0, 0); f._more = true; f.see_through(m.camera.position, m.v_pos); for q in f._near_mat: q.set_shader_parameter("r_ombre", r)
		pose.call(float(g.substr(2))); return func(): pose.call(rs)
	if g == "doubles":      # petits sapins, porte-skis et lampadaires : chacun porte de nouveau sa propre ombre
		var l: Array = m.station.find_children("*", "MultiMeshInstance3D", true, false).filter(func(x): return x.multimesh != null and x.multimesh.has_meta("ombre") and x.cast_shadow == 0); var o: Array = m.station.find_children("*", "MultiMeshInstance3D", true, false).filter(func(x): return x.material_override == Station._noir and x.visible)
		for x in l: x.cast_shadow = 1
		for x in o: x.visible = false
		return func():
			for x in l: x.cast_shadow = 0
			for x in o: x.visible = true
	if g.begins_with("ombres_avant"):      # Moyenne et Légère : ombre des sapins par les modèles de l'image, comme avant le 2026-12-31 ; ombres_avant34 : modèle fin jusqu'à 34 m
		var f = m.forest; var p0: float = f.portee_ombres; var rs: float = f.RS; var pose := func(p: float, r: float): f.ombres(p); f.RS = r; for q in f._near_mat: q.set_shader_parameter("r_ombre", r)
		var suis := func(): f._last_eye = Vector3(1e6, 0, 0); f._more = true; f.see_through(m.camera.position, m.v_pos); f.see_through(m.camera.position, m.v_pos)
		pose.call(0.0, float(g.substr(12))); suis.call(); return func(): pose.call(p0, rs); suis.call()
	if g == "reflets": var a := e.reflected_light_source; e.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED; return func(): e.reflected_light_source = a
	if g == "ciel_ambiant": var a := e.ambient_light_sky_contribution; e.ambient_light_sky_contribution = 0.0; return func(): e.ambient_light_sky_contribution = a
	if g == "ombre_loin":
		var l := []; for q in [[m.terrain.mats, 2], [m.forest._far_mat, 0]]: for i in range(q[1], q[0].size()): if not "shadows_disabled" in q[0][i].shader.code: l.append([q[0][i], q[0][i].shader])
		var neuf := {}
		for x in l:
			if not neuf.has(x[1]): var n := Shader.new(); n.code = _sans_ombre(x[1].code); neuf[x[1]] = n
			x[0].shader = neuf[x[1]]
		return func(): for x in l: x[0].shader = x[1]
	return h._hide(g)
static func _sans_ombre(c: String) -> String: return c.replace("render_mode ", "render_mode shadows_disabled, ") if "render_mode " in c else c.replace("shader_type spatial;", "shader_type spatial;\nrender_mode shadows_disabled;")
var _uni := {}
func _touche(n: String, v: float) -> void:
	if v > 0.02: Input.action_press(n, v)
	else: Input.action_release(n)
func _image() -> void:
	var a := Time.get_ticks_usec(); m._process(dt); scr.append((Time.get_ticks_usec() - a) / 1000.0); await process_frame
func _initialize() -> void:
	Relais.coupe = true; var t00 := Time.get_ticks_msec(); var u00 := _used(); m = load("res://main.tscn").instantiate(); root.add_child(m); await process_frame
	print("COUT chargement : %d ms de montre, %.0f ms de calcul" % [Time.get_ticks_msec() - t00, _used() - u00])
	m.args["qualite"] = m.args.get("qualite", "0"); m.args["perf"] = "1"; m._apply_options(); m.menu.close(); m._first_run = false; m.rocks.finish(); m.set_process(false)
	if m.args.has("k"): m.aisance.k = float(m.args.k); m.aisance._fit()      # --k=0.85 : netteté des paliers de la résolution automatique
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED); Engine.max_fps = 0; seed(7)
	var n := int(m.args.get("n", "16")); var pre := int(m.args.get("pre", "6")); var im := PackedFloat32Array(); var s: Skier = m.skier; var perf = load("res://tests/perf.gd")
	for l in String(m.args.get("lieux", "0,1,2,3,4")).split(","):
		var p: Array = LIEUX[int(l)]; var cap: float = p[3]; if m.args.has("lieu"): var o := String(m.args.lieu).split_floats(","); p = ["ici", o[0], o[1], o[2], "arret"]; cap = o[2]
		m.aisance.coupe(true); m._depart(Vector3(p[1], 0, p[2]), cap); s.vel = Vector3(sin(cap), 0, cos(cap)) * (0.0 if p[4] == "arret" else 13.0); m._snap_view(); scr.clear(); var t0 := 0.0; var r := []
		im.clear()
		for i in 45 + n:
			if i == 45 - pre - 1:      # décor et façades des environs, construits en tâche de fond après une téléportation : finis avant de compter, sinon ils faussent la mesure ; leur durée est dite à part
				var c0 := _used(); for q in ["reliefs", "decor"]: var o: Node3D = m.station.get(q); if o != null and o.has_method("maintenant"): o.maintenant(m.camera.global_position)
				print("COUT fond %s : %.0f ms de calcul" % [p[0], _used() - c0])
			if i == 45 - pre: m.aisance.coupe(false)
			if i == 45: await RenderingServer.frame_post_draw; t0 = _used(); scr.clear()
			var t := i / 30.0; var err := wrapf(s.yaw - cap, -PI, PI); var st := clampf((err - (0.6 * sin(t * TAU / 2.8) if p[4] == "virages" else 0.0)) * 1.8, -0.9, 0.9) if p[4] != "arret" else 0.0
			_touche("right", st); _touche("left", -st); _touche("tuck", 1.0 if p[4] == "schuss" else 0.0); _touche("brake", 1.0 if p[4] == "arret" else 0.0); await _image()
			if i >= 45: await RenderingServer.frame_post_draw; im.append(_used())
		var c := (_used() - t0) / n; for i in range(n - 1, -1, -1): im[i] -= im[i - 1] if i > 0 else t0
		if m.args.has("brut"):      # chaque image en mouvement, puis la vue figée : un coût qui revient toutes les deux ou trois images se voit ici
			var fi := PackedFloat32Array(); for i in 3: await RenderingServer.frame_post_draw
			for i in n: var a := _used(); await RenderingServer.frame_post_draw; fi.append(_used() - a)
			print("COUT brut %s : %s | figée %s" % [p[0], " ".join(Array(im).map(func(x): return str(int(x)))), " ".join(Array(fi).map(func(x): return str(int(x))))])
		im.sort(); var tri := scr.duplicate(); tri.sort()
		var vp: RID = m.aisance.vue().get_viewport_rid(); for ty in 2: for k in 2: r.append(RenderingServer.viewport_get_render_info(vp, ty, k + 1))
		for q in ["left", "right", "tuck", "brake"]: Input.action_release(q)
		print("COUT %-10s %6.1f ms  mini %.0f milieu %.0f  script %.2f (pire %.1f)  image %d k tri %d appels, ombres %d k tri %d appels  pos %s v %.0f chute %s" % [p[0], c, im[0], im[n / 2], tri[tri.size() / 2], tri[-1], r[0] / 1000, r[1], r[2] / 1000, r[3], Vector2(s.pos.x, s.pos.z).round(), s.speed() * 3.6, s.crash_t > 0.0])
		if m.args.has("image"): root.get_texture().get_image().save_png("%s_%s.png" % [m.args.image, p[0]])
		if m.args.has("compare"):      # --compare=/tmp/x --sans=… : la même vue, réglage coupé (_0) puis en place (_1)
			var hc = perf.new(); hc.m = m
			for g in String(m.args.sans).split(","):
				var back: Callable = _essai(g, hc); for i in 3: await RenderingServer.frame_post_draw
				root.get_texture().get_image().save_png("%s_%s_%s_0.png" % [m.args.compare, p[0], g]); back.call(); for i in 3: await RenderingServer.frame_post_draw
				root.get_texture().get_image().save_png("%s_%s_%s_1.png" % [m.args.compare, p[0], g])
			hc.free()
		if m.args.has("sols"):      # --sols=/tmp/x : la même vue, « Neige détaillée » sur Non, puis Oui
			var q0: Dictionary = m._q.duplicate()
			for k in [0, 1]:
				var q2 := q0.duplicate(); q2.sol = k; m._quality(q2); m.terrain.update(m.camera.position)      # jeu figé : le sol refait doit être remis en place
				for i in 5: await RenderingServer.frame_post_draw
				root.get_texture().get_image().save_png("%s_%s_%d.png" % [m.args.sols, p[0], k])
			m._quality(q0); m.terrain.update(m.camera.position)
		if m.args.has("paliers"):      # --paliers=/tmp/x : la même vue à chaque palier de « Rester fluide »
			for k in Aisance.PALIERS.size():
				m.aisance._au_palier(k, false)
				for i in 3: await RenderingServer.frame_post_draw
				root.get_texture().get_image().save_png("%s_%s_%d.png" % [m.args.paliers, p[0], k])
			m.aisance._au_palier(0, false)
		var pa := m.find_children("*", "GPUParticles3D", true, false); if ["repos", "fige", "anime", "vivant"].any(func(k): return m.args.has(k)): for g in pa: g.speed_scale = 0.0      # la neige en l'air s'arrête aussi, sinon elle s'accumule d'une mesure à l'autre
		if m.args.has("repos"):      # vue figée, dix fois quatre images, le minimum : la mesure la plus fine pour comparer deux versions
			var b := INF; for i in 12: await process_frame
			for k in 10:
				await RenderingServer.frame_post_draw; var a := _used(); for i in 4: await RenderingServer.frame_post_draw
				b = minf(b, (_used() - a) / 4.0)
			var f0 := _fils(); for i in 12: await RenderingServer.frame_post_draw
			var f1 := _fils(); var de := ""; for k in f1: if f1[k] - f0.get(k, 0.0) > 6.0: de += "  %s %.1f" % [k, (f1[k] - f0.get(k, 0.0)) / 12.0]
			print("COUT %-10s %6.1f ms  mini %.0f milieu %.0f  script 0.0 (pire 0.0) repos ; par fil :%s" % [p[0] + "=", b, b, b, de])
		if m.args.has("paires"):      # vue figée : la référence est reprise juste avant et juste après chaque coupe ; l'écart du milieu
			var h2 = perf.new(); h2.m = m; var ec := {}; var une := func() -> float:
				await RenderingServer.frame_post_draw; await RenderingServer.frame_post_draw
				var a := _used(); await RenderingServer.frame_post_draw; return _used() - a
			for tour in int(m.args.get("tours", "3")):
				var r0: float = await une.call()
				for g in String(m.args.sans).split(","):
					var back: Callable = (func(): pass) if g == "rien" else _essai(g, h2); var x: float = await une.call(); back.call(); var r1: float = await une.call(); ec.get_or_add(g, []).append(x - (r0 + r1) * 0.5); print("   anime %d %s : %.0f, réf %.0f %.0f" % [tour, g, x, r0, r1]); r0 = r1
				print("   anime réf %.0f" % r0)
			for g in ec: var ec_g: Array = ec[g]; ec_g.sort(); print("   anime paire sans %-12s %+.0f ms   (%s)" % [g, ec_g[ec_g.size() / 2], " ".join(ec_g.map(func(v): return "%+.0f" % v))])
			h2.free()
		if m.args.has("fige"):
			var h = perf.new(); h.m = m; var mn := {}; var nb := {}
			for tour in int(m.args.get("tours", "3")):
				var li := ["rien"] + Array(String(m.args.get("sans", "ombres,ciel,sapins,rochers,station,skieurs,joueur,terrain,neige,nuage,interface,etalonnage,fxaa,3d,moitie")).split(",")); if tour % 2 == 1: li.reverse()      # un ordre puis l'autre : ni l'un ni l'autre n'est favorisé
				for g in li:
					var back: Callable = (func(): pass) if g == "rien" else _essai(g, h); for i in int(m.args.get("pose", "4")): await RenderingServer.frame_post_draw
					var nm := int(m.args.get("mes", "6")); var a := _used()
					for i in nm: await RenderingServer.frame_post_draw
					mn[g] = minf(mn.get(g, INF), (_used() - a) / nm); nb[g] = [0, 1].map(func(ty): return [1, 2].map(func(k): return RenderingServer.viewport_get_render_info(vp, ty, k))); back.call()
			for g in mn: print("   sans %-12s %6.1f ms  (%+.1f)   image %+d k tri %+d appels, ombres %+d k tri %+d appels" % [g, mn[g], mn[g] - mn.rien, (nb[g][0][0] - nb.rien[0][0]) / 1000, nb[g][0][1] - nb.rien[0][1], (nb[g][1][0] - nb.rien[1][0]) / 1000, nb[g][1][1] - nb.rien[1][1]])
			h.free()
		if m.args.has("anime"):      # vue figée, une seule fonction de la boucle rejouée à chaque image : ce que chacune coûte au dessin en plus de son script
			var fn := {"rien": func(): pass, "tout": func(): m._process(dt), "skieurs": func(): m.crowd.update(dt, s.pos), "corps": func(): m._update_body(dt), "caméra": func(): m._update_camera(dt, false), "masquage": func(): m.masquage.suit(dt, s.vel), "sapins": func(): m.forest.see_through(m.camera.position, m.v_pos), "neige": func(): m._update_snow_fx(), "interface": func(): m._update_hud(dt), "station": func(): m.station.update(dt, m.camera.position), "ombre": func(): m._shade(dt), "terrain": func(): m.terrain.update(m.camera.position); m.rocks.suit(m.camera.position), "objets": func(): m._objects(dt), "voie": func(): m.voie.update(dt, s.pos), "rejeu": func(): m.rejeu.note(dt), "mer": func(): Mood.sea(m._mood(), m.camera.position.y), "physique": func(): for k in 4: s.step(1.0 / 120.0, {"steer": 0.0, "tuck": 0.0, "brake": 0.0, "push": 0.0, "jump": false, "flip": 0.0}), "son": func(): m.audio.update(dt, s, false, m.station.lift_near, m.crowd.who, m.camera.position)}
			var mn := {}; var ms := {}
			for tour in 3:
				for g in fn:
					await RenderingServer.frame_post_draw; fn[g].call(); await RenderingServer.frame_post_draw; var a := _used(); var u := 0
					for i in 6: var b := Time.get_ticks_usec(); fn[g].call(); u += Time.get_ticks_usec() - b; await RenderingServer.frame_post_draw
					mn[g] = minf(mn.get(g, INF), (_used() - a) / 6.0); ms[g] = minf(ms.get(g, INF), u / 6000.0)
			for g in mn: print("   anime %-12s %6.1f ms  (%+.1f), dont script %.2f" % [g, mn[g], mn[g] - mn.rien, ms[g]])
		if m.args.has("vivant"):      # ce que coûte le mouvement lui-même : corps déformé, neige en l'air, image des creux ; ordre tournant, le minimum
			var mv := {"rien": func(): pass, "corps": func(): m.body.sk.set_bone_pose_rotation(0, m.body.sk.get_bone_pose_rotation(0) * Quaternion(Vector3.UP, 1e-4 * (1 if Engine.get_process_frames() % 2 == 0 else -1))), "creux": func(): m.vive._peint(), "neige": func(): pass, "tout": func(): m._process(dt)}
			var mn := {}; var cl := mv.keys()
			for tour in 5:
				for u in cl.size():
					var g: String = cl[(u + tour) % cl.size()]
					if g == "neige" or g == "tout": for x in pa: x.speed_scale = 1.0
					for i in 3: mv[g].call(); await RenderingServer.frame_post_draw
					var a := _used()
					for i in 5: mv[g].call(); await RenderingServer.frame_post_draw
					mn[g] = minf(mn.get(g, INF), (_used() - a) / 5.0); for x in pa: x.speed_scale = 0.0
			for g in mn: print("   anime vivant %-12s %6.1f ms  (%+.1f)" % [g, mn[g], mn[g] - mn.rien])
		if m.args.has("detail"):      # triangles et appels de chaque sorte d'objet (même famille, même modèle), image et ombres
			var gr := {}; var info := func(): return [0, 1].map(func(ty): return [1, 2].map(func(k): return RenderingServer.viewport_get_render_info(vp, ty, k)))
			for g: GeometryInstance3D in m.find_children("*", "GeometryInstance3D", true, false):
				if not g.is_visible_in_tree() or g is GPUParticles3D or g is Label3D or (g.visibility_range_end > 0.0 and g.global_position.distance_to(m.camera.position) > g.visibility_range_end + 400.0 and g.global_position != Vector3.ZERO): continue
				var me: Mesh = g.multimesh.mesh if g is MultiMeshInstance3D and g.multimesh != null else (g.mesh if g is MeshInstance3D else null); if me == null: continue
				var fa: Node = g; while fa.get_parent() != m: fa = fa.get_parent()
				var sc = fa.get_script(); var cl := "%s %s %s fin %.0f" % [sc.resource_path.get_file() if sc != null else fa.name, "multi" if g is MultiMeshInstance3D else "", me.resource_path.get_file() if me.resource_path != "" else "%s/%d tri/%s" % [me.resource_name, me.get_faces().size() / 3 if me.get_surface_count() > 0 and gr.size() < 400 else 0, g.get_parent().name if g.get_parent() != fa else ""], g.visibility_range_end]
				if not gr.has(cl): gr[cl] = []
				gr[cl].append(g)
			await RenderingServer.frame_post_draw; await RenderingServer.frame_post_draw; var r0: Array = info.call(); var li := []
			for cg in gr:
				var et := []; for g in gr[cg]: et.append(g.layers); g.layers = 0
				await RenderingServer.frame_post_draw; await RenderingServer.frame_post_draw; var r1: Array = info.call()
				for i in gr[cg].size(): gr[cg][i].layers = et[i]
				if r0[0][0] - r1[0][0] > 300 or r0[1][0] - r1[1][0] > 300: li.append([r0[0][0] - r1[0][0] + r0[1][0] - r1[1][0], cg, gr[cg].size(), r0[0][0] - r1[0][0], r0[0][1] - r1[0][1], r0[1][0] - r1[1][0], r0[1][1] - r1[1][1]])
			li.sort_custom(func(a, b): return a[0] > b[0])
			for e in li.slice(0, 40): print("   detail %-90s x%d  image %.1f k tri %d appels  ombres %.1f k tri %d appels" % [e[1], e[2], e[3] / 1000.0, e[4], e[5] / 1000.0, e[6]])
		for g in pa: g.speed_scale = 1.0
		if m.args.has("lieu"): break
	var rs := RenderingServer; print("COUT mémoire de la carte : %d Mo, dont images %d, modèles %d" % [rs.get_rendering_info(rs.RENDERING_INFO_VIDEO_MEM_USED) / 1048576, rs.get_rendering_info(rs.RENDERING_INFO_TEXTURE_MEM_USED) / 1048576, rs.get_rendering_info(rs.RENDERING_INFO_BUFFER_MEM_USED) / 1048576])
	quit()

var _faits := {}      # dessin -> [[matière, le nôtre, l'autre]…], préparés une fois : seul l'échange est refait à chaque tour
func _autre(nm: String) -> Callable:
	if not _faits.has(nm):
		var ici := FileAccess.get_file_as_string("res://shaders/%s.gdshader" % nm); var la := FileAccess.get_file_as_string("%s/shaders/%s.gdshader" % [m.args.autre, nm]); var genre := "shader_type sky;" if nm == "sky" else "shader_type spatial;"
		for f in ["facade", "roche", "paroi", "cristal", "air"]:      # les morceaux partagés viennent aussi de l'autre version
			if f != "air": la = la.replace('#include "res://shaders/%s.gdshaderinc"' % f, FileAccess.get_file_as_string("%s/shaders/%s.gdshaderinc" % [m.args.autre, f]))
		var suite := ici.get_slice(genre, 1).strip_edges().left(24); var ms := {}; var l := []; if nm == "sky": ms[m.env.sky.sky_material] = true
		for g: GeometryInstance3D in m.find_children("*", "GeometryInstance3D", true, false):
			for t in [g.material_override] + ((range(g.get_surface_override_material_count()).map(func(i): return g.get_active_material(i))) if g is MeshInstance3D and g.mesh != null else []): if t is ShaderMaterial and t.shader != null: ms[t] = true
		var neufs := {}
		for t: ShaderMaterial in ms:
			var c := t.shader.code; var i := c.find(genre); var j := c.find(suite); if i < 0 or j < 0 or not ici.right(60) == c.right(60): continue
			if not neufs.has(t.shader):
				var n := Shader.new(); n.code = la.replace(genre, genre + c.substr(i + genre.length(), j - i - genre.length())); if "shadows_disabled, " in c: n.code = n.code.replace("render_mode ", "render_mode shadows_disabled, ")
				neufs[t.shader] = n
			l.append([t, t.shader, neufs[t.shader]])
		_faits[nm] = l; print("   dessin %s : %d matières, %d versions" % [nm, l.size(), neufs.size()])
	for e in _faits[nm]: e[0].shader = e[2]
	return func(): for e in _faits[nm]: e[0].shader = e[1]
