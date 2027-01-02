## Les Arcs — Arc 1600 : scène principale (construite par code).
## Mode capture : godot --path . -- --shot=res://out.png --cam=x,y,z --look=x,y,z [--frames=8]
extends Node3D

var core: HeightField
var mid: HeightField
var far: HeightField
var terrain: Terrain
var mask: Mask
var forest: Forest
var masquage: Masquage            # ce que la montagne cache n'est pas dessiné
var skier: Skier
var body: SkierBody
var crouch := 0.2
var hud: Label
var hud_speed: Label
var hud_piste: Label
var hud_msg: Label
var tracks: Tracks
var traces_amis: Tracks                 # celles des autres joueurs, et celles des skieurs du domaine : à part, pour ne jamais user la place des nôtres
var traces_foule: Tracks
var wake: Wake
var memoire: MemoireNeige           # traces gardées d'une partie à l'autre, et partagées
var _carre := Vector4.ZERO
var vive: NeigeVive                # neige qui se creuse sous les skis
var bench: Bench
var spray: GPUParticles3D
var plume: GPUParticles3D          # poudreuse : grande gerbe d'éclats
var jet: GPUParticles3D            # poudreuse : paquets de neige qui partent des tibias et de la carre
var cloud: GPUParticles3D          # poudreuse : nuage léger qui reste derrière
var map_view: MapView
var mini_map: MapView
var repere: Repere                     # le ping du plan, vu en jouant
var cam_zoom := 1.0
var _snowy := 0.0
var features: Dictionary
var lifts: Array = []
var _piste_grid := {}
var _msg_t := 0.0
var audio: SkiAudio
var _plant_prev := 1.0
var camera: Camera3D
var cam_mode := 0
var cam_pos := Vector3.ZERO
var cam_look := Vector3.ZERO
var cam_dir := Vector3.FORWARD
var acc := 0.0
var v_pos := Vector3.ZERO           # position, cap et inclinaison affichés : interpolés entre deux pas de physique
var v_yaw := 0.0
var v_lean := 0.0
var _p0 := []
var v_flip := 0.0
var _cork := 0.0                 # rotation désaxée
var _steep := 0.0                # 0..0.7 : raideur de la pente devant, au-delà de 14°
const SLOW := 0.28               # part du temps retirée au plus fort du ralenti (0,64 était trop)
var _slow := 0.0                 # 0..1 : ralenti d'une grosse figure au snowpark
var _rate := 1.0                 # vitesse du temps
var _show := 0.0                 # 0..1 : une figure est en cours (caméra)
var _style := {"n": 0}
var _spots := []                    # endroits des dernières figures : [position, heure]
var run := {}                       # descente libre en cours : temps, vitesse max, sauts…
var voie: Voie                         # film de couleur sur les itinéraires
var chrono: Chrono
var radar: Radar
var glades: Array = []
var _map_seen := false
var _wild: Array = []                 # tronçons des itinéraires : [a, b, nom]
var _area := ""                      # hors-piste : nom de l'itinéraire ou du lieu connu le plus proche
var _area_t := 0.0
var hud_title: Label
var _whoosh_t := 0.0
var _up := Vector3.UP               # redressement du skieur, lissé
var _air := 0.0
var _cam_off := Vector3.ZERO        # la caméra suit un écart lissé, jamais une position en retard
var _look_off3 := Vector3.ZERO
var hands := []
var burst: GPUParticles3D
var _kicks: Array = []
var parc: Parc
var tunnel: Tunnel
var home_spot := []                 # dernier point de départ choisi : [position, cap, message]
var spawn := Vector3.ZERO
var spawn_yaw := 0.0
const STEP := 1.0 / 120.0
var sun: DirectionalLight3D
var env: Environment
var sky_mat: ShaderMaterial; var _vent_ciel := 0.0; var _vent_vu := 0.0
var monde: Monde
var figures: Figures
var _high := -1.0
var station: Station
var crowd: Crowd
var slalom: Slalom
var menu: GameMenu
var font: Font
var font_bold: Font
var police: Font                         # affichage et menus : Overpass, blanche, sans cadre
var police_gras: Font
var ui: Control
var flakes: GPUParticles3D
var poussiere: MultiMeshInstance3D
var vent: Vent
var hud_fig: Label                       # dernière figure
var jauge: Jauge                         # vitesse en plus, tant qu'elle dure
const FIG_Y := 74.0                      # bas du nom de la figure, depuis le bas de l'écran : au milieu, sous les skis
var hud_sous: Label                      # sous son nom : à l'envers, grab, vitesse gagnée
var _fig_n := 0                          # à quel point la figure se fête, 0 à 6
var _fig_age := 9.0
var _fig_t := 0.0
var _ici := ""                           # piste ou lieu où l'on est ; vu à l'image d'avant ; dernier annoncé
var _ici_vu := ""
var _ici_dit := ""
var nouveau: Nouveau
var _nouv_t := 0.0      # pendant ce temps, le nom de la piste attend
var _nouv := false      # une version vient de sortir : à dire une seule fois, dans un moment calme
var _ici_t := 0.0
var _piste_t := 0.0
var hud_time: Label
var hud_info: Label
var hud_panel: VBoxContainer
var hud_fps: Label
var hud_heure: Label
var look_off := Vector2.ZERO        # regard libre (clic droit ou stick droit)
var rocks: Rocks
var solids: Solids
var args := {}
var frames := 0

const _LUES := ["core_mask_low.png", "core_tint.png", "map.jpg", "sun_core.png", "sun_mid.png", "sun_far.png", "mid_tint.png", "mid_forest.png"]
func _exit_tree() -> void: Langue.fin(); Annexe.fin()

func _ready() -> void:
	Langue.choisit(Langue.depart())
	var _t0 := Time.get_ticks_msec(); (func(): _boot = (Time.get_ticks_msec() - _t0) / 1000.0).call_deferred()
	Annexe.vide.call_deferred()      # les images lues d'avance (130 Mo) ne servent plus : il reste les textures
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=", true, 1)
		args[kv[0]] = kv[1] if kv.size() > 1 else "1"
	for f in _LUES: ResourceLoader.load_threaded_request("res://data/" + f)      # grandes images : lues sur les autres cœurs pendant que le reste se prépare
	Annexe.prepare(); core = HeightField.new("res://data/core_low_%d.f32", Annexe.N, Annexe.DEMI, Annexe.AT, "res://data/rampes.json"); core.add_bumps("res://data/moguls.bin", Annexe.DOS + "moguls.bin")
	parc = Parc.new(core); core.parc_box = parc.rect; core.parc = parc; add_child(parc); tunnel = Tunnel.new(core); core.tunnel = tunnel; add_child(tunnel)
	mid = HeightField.new("res://data/mid_low.f32", 1024, 8192.0)
	far = HeightField.new("res://data/far_low.f32", 2048, 40960.0)
	_environment()
	mask = Mask.new("res://data/core_mask_low.png", core)      # avant la texture : elle prend la même image
	var tex := {
		"glow_map": Annexe.tex("glow"), "core_mask": Annexe.tex("core_mask_low"), "mid_forest": load("res://data/mid_forest.png"),
		"groom": _groom_texture(), "mogul": core.bumps, "mogul_at": core.bump_index, "mogul_near": core.bump_near,
		"core_tint": Annexe.tex("core_tint"), "mid_tint": _raw_texture("res://data/mid_tint.png"),
		"sun_core": Annexe.tex("sun_core"), "sun_mid": load("res://data/sun_mid.png"), "sun_far": load("res://data/sun_far.png"),
	}
	tex.tunnel_a = Vector4(tunnel.a.x, tunnel.a.y, tunnel.t.x, tunnel.t.y); tex.tunnel_l = tunnel.long
	for f in _LUES: if f != "map.jpg": ResourceLoader.load_threaded_get("res://data/" + f)      # sans cet appel, Godot garde chaque image demandée d'avance jusqu'à la fin, même remplacée
	forest = Forest.new("res://data/forest.f32", core, mask); forest.sun = sun; tex.sous_bois = Forest.SHADE[Forest.dense]; tex.woods = forest.woods
	terrain = Terrain.new(core, mid, far, tex); terrain.masque = mask
	add_child(terrain)
	add_child(forest)
	skier = Skier.new(core, mask, forest)
	solids = Solids.new(core); _nature()
	font = load("res://fonts/BarlowCondensed-SemiBold.ttf"); font_bold = load("res://fonts/BarlowCondensed-Bold.ttf")
	police = load("res://fonts/Overpass-Bold.ttf"); police_gras = load("res://fonts/Overpass-Black.ttf"); for f: FontFile in [police, police_gras]: f.fallbacks = [font_bold]      # flèches et signes rares
	features = Annexe.json("features")
	station = Station.new(features, core, mid, mask, font_bold, solids)
	add_child(station); monde = Monde.new(core, station); monde.save = not (args.has("sim") or args.has("shot")); add_child(monde); monde.discovered.connect(_found); monde.star.connect(_star)
	figures = Figures.new(); figures.save = monde.save; add_child(figures)
	parc.build(tex, station); skier.parc = parc; tunnel.build(tex, station)
	for e in parc.mods: if e.kind == "table": lips.append(e.o)
	skier.station = station; solids.finish(); skier.solids = solids; monde.betes.installe(forest, rocks, solids, mask)
	crowd = Crowd.new(features, core, mask, station); crowd.forest = forest; crowd.solids = solids; add_child(crowd)
	slalom = Slalom.new(features, core, station, font_bold); add_child(slalom)
	station.saplings(_saplings, _tree_mat)
	_find_spawn(); _closures()
	var tops := [Vector2(spawn.x, spawn.z)]
	for l in lifts: var q: Array = _start_near(l.top, str(l.name)); tops.append(Vector2(q[0].x, q[0].z))
	glades = []
	for g in Annexe.json("couloirs"):      # couloirs en forêt (tools/make_glades.py)
		var gl := PackedVector2Array(); for q in g.pts: gl.append(Vector2(q[0], q[1]))
		glades.append(gl)
	var wild := []                      # grands itinéraires hors-piste (tools/make_itineraires.py)
	for g in JSON.parse_string(FileAccess.get_file_as_string("res://data/itineraires.json")):
		var gl := PackedVector2Array(); for q in g.pts: gl.append(Vector2(q[0], q[1]))
		wild.append([str(g.nom), gl]); for i in gl.size() - 1: _wild.append([gl[i], gl[i + 1], str(g.nom)])
	chrono = Chrono.new(features, core, mask, station, font_bold, tops, glades, wild); add_child(chrono); chrono.refait = _refait; chrono.save = not args.has("sim"); radar = Radar.new(core, station, font_bold); add_child(radar); radar.save = chrono.save
	voie = Voie.new(core, mask, chrono.lines, tex.sun_core); add_child(voie)
	home_spot = _first_spot()
	skier.place(spawn.x, spawn.z, spawn_yaw)
	body = SkierBody.new()
	add_child(body)
	tracks = Tracks.new(Mood.sun_dir(1))
	tracks.max_batches = 260; traces_amis = Tracks.new(Mood.sun_dir(1)); traces_foule = Tracks.new(Mood.sun_dir(1)); traces_amis.max_batches = 400; traces_foule.max_batches = 120
	for t in [traces_amis, traces_foule]: t.partage(tracks.material); add_child(t)
	add_child(tracks); tracks.material.set_shader_parameter("sun_core", tex.sun_core)
	tracks.mien = true; tracks._cur.set_instance_shader_parameter("mien", 1.0)
	wake = Wake.new(core, tex.sun_core); add_child(wake); vive = NeigeVive.new(terrain, core); vive.sillage = wake; add_child(vive); boules = Boulettes.new(core, vive); add_child(boules);
	nouveau = Nouveau.new(str(args.get("version", "")), str(args.get("liste", Nouveau.LISTE))); nouveau.trouve.connect(func(): menu.nouvelle(); _nouv = true); add_child(nouveau)
	memoire = MemoireNeige.new(core, tracks.material, wake); memoire.actif = memoire.actif and monde.save and DisplayServer.get_name() != "headless"; wake.anciens = memoire; add_child(memoire)
	bench = Bench.new(); bench.core = core; bench.depart = _depart; add_child(bench)
	bench.finished.connect(func(t: String): _restart(true); menu.open("bench", {"text": t}))
	burst = _make_spray(); burst.one_shot = true; burst.explosiveness = 0.92; burst.amount = 700; burst.lifetime = 1.1
	var bp := burst.process_material as ParticleProcessMaterial
	bp.spread = 75.0; bp.initial_velocity_min = 1.5; bp.initial_velocity_max = 7.0; bp.scale_max = 1.7; bp.emission_box_extents = Vector3(0.5, 0.3, 0.7); add_child(burst)
	_kicks = Annexe.json("kickers")
	for k in _kicks + Annexe.json("sauts"):
		if k.get("lieu", "") != "vagues": lips.append(Vector2(k.x, k.z))
	spray = _make_spray()
	add_child(spray)
	plume = _make_spray(); plume.amount = 5200; plume.lifetime = 1.3; plume.visibility_aabb = AABB(Vector3(-40, -15, -40), Vector3(80, 35, 80)); add_child(plume)
	var pp := plume.process_material as ParticleProcessMaterial
	pp.gravity = Vector3(0, -6.0, 0); pp.damping_min = 1.5; pp.damping_max = 4.0; pp.spread = 24.0; pp.scale_min = 0.4; pp.scale_max = 1.5
	cloud = _make_cloud(); add_child(cloud); crowd.gerbe = _make_jet(); _mat_gerbe = _mat_jet; _mat_gerbe.set_shader_parameter("dame", 1.0); crowd.regle_gerbe(); jet = _make_jet(); add_child(jet); buee = Buee.new(); add_child(buee)
	_index_pistes()
	audio = SkiAudio.new()
	add_child(audio)
	_inputs()
	_build_ui()
	camera = Camera3D.new()
	camera.fov = 62.0
	camera.near = 0.3
	camera.far = 120000.0
	add_child(camera); aisance.vois(camera)
	if args.has("cam"):
		var cam := _vec(args["cam"])
		if cam.y == 0.0: cam.y = _ground(cam.x, cam.z) + 3.0
		camera.position = cam
		var look := _vec(args.get("look", "700,0,0"))
		if look.y == 0.0: look.y = _ground(look.x, look.z) + 1.0
		camera.look_at(look)
	else:
		# mode capture du jeu : on laisse le skieur descendre quelques secondes (pilote simple)
		var sim := float(args.get("sim", "0"))
		var tsim := 0.0
		var since := 0.0
		var next_log := 0.0
		var log := args.has("log")
		var crashes := 0
		var off := 0.0
		if args.has("slalom"):
			slalom.save = false; _start_slalom(); slalom.state = "run"
			_route.append(Vector2(skier.pos.x, skier.pos.z))
			for g in slalom.gates: _route.append(g.c)
			_route.append(slalom.gates[-1].c + slalom.gates[-1].d * 30.0)
			slalom.finished.connect(func(r):
				print("SLALOM ", r)
				if args.has("ghost"): FileAccess.open(args["ghost"], FileAccess.WRITE).store_string(JSON.stringify(slalom.last_run)))
		elif sim > 0.0: _build_route(String(args.get("route", "Belvédère,Cachette")).split(","))
		while tsim < sim:
			skier.step(STEP, _pilot()); slalom.step(STEP, skier)
			for ev in skier.events:
				if ev == "jumped": print("SAUT %.1f s %d m" % [skier.jump_info.t, roundi(skier.jump_info.d)])
				if ev == "crash": crashes += 1; print("CHUTE t=%.1f %s (%d, %d)" % [tsim, skier.crash_msg, skier.pos.x, skier.pos.z])
			skier.events.clear()
			if skier.on_piste < 0.3: off += STEP
			tsim += STEP
			since += STEP
			if log and tsim >= next_log:
				next_log += 10.0
				var ps := _piste_at(skier.pos.x, skier.pos.z)
				print("t=%3d s  %3d km/h  alt %d  %s  (étape %d/%d)" % [roundi(tsim), roundi(skier.speed() * 3.6), roundi(skier.pos.y), str(ps[2]) if ps.size() > 0 else "-", _route_i, _route.size()])
			if since > 0.05:
				since = 0.0
				_sync_view(1.0); _update_body(0.05)
				_update_snow_fx()
			if slalom.state == "done": break
			if _route.size() > 0 and _route_i >= _route.size() - 1 and _route[-1].distance_to(Vector2(skier.pos.x, skier.pos.z)) < float(args.get("fin", "15")): break
		if log: print("FIN t=%.1f s, alt %d, chutes %d, hors-piste %.1f s" % [tsim, roundi(skier.pos.y), crashes, off])
		crowd.update(0.0, skier.pos)
		for i in 60: crowd.update(0.05, skier.pos)
		if args.has("cammode"): cam_mode = int(args["cammode"])
		_sync_view(1.0); _update_body(1.0)
		_update_camera(1.0, true)
		if args.has("kick"):              # --kick=n,vitesse,secondes : saute le tremplin n (Espace tenu) puis fige l'image
			var o := String(args["kick"]).split(","); var kk: Dictionary = _kicks[int(o[0])]
			skier.place(kk.x - sin(kk.yaw) * 22.0, kk.z - cos(kk.yaw) * 22.0, kk.yaw); skier.vel = Vector3(sin(kk.yaw), 0, cos(kk.yaw)) * float(o[1]) / 3.6
			_sync_view(1.0); _update_body(1.0); _update_camera(1.0, true)
			for i in int(float(o[2]) * 60.0):
				for q in 2: skier.step(STEP, {"steer": float(args.get("steer", "0")) if not skier.grounded else 0.0, "tuck": 0.0, "brake": 0.0, "push": 0.0, "jump": true})
				if args.has("fall") and i == int(float(args["fall"]) * 60.0): skier._crash("Chute")
				_sync_view(1.0); _update_body(1.0 / 60.0); _update_camera(1.0 / 60.0, false); _update_snow_fx()
		if args.has("choc"):              # --choc=skieur|sapin|rocher|sol,km/h,décalage (m),secondes après le contact
			var o := String(args["choc"]).split(","); var c := Vector2.ZERO; var hit := -1.0; var wt := crowd.who[0]
			if o[0] == "sapin": var i := int(args.get("num", "20000")); c = Vector2(forest.xs[i], forest.zs[i])
			elif station.props.of(o[0]).size() > 0: var l := station.props.of(o[0]); var e: Dictionary = l[int(args.get("num", "0")) % l.size()]; c = Vector2(e.o.x, e.o.z)
			elif o[0] == "mur": var l: Array = station._polys.values(); c = l[int(args.get("num", "0")) % l.size()][0].c
			elif o[0] == "rocher": var i := int(args.get("num", "9000")); c = Vector2(rocks.xs[i], rocks.zs[i])
			else: c = Vector2(skier.pos.x, skier.pos.z)
			var nn := core.normal(c.x, c.y, 6.0); var dr := Vector2(nn.x, nn.z).normalized(); var from := c - dr * 9.0 + Vector2(-dr.y, dr.x) * float(o[2])
			for w in crowd.who: w.path = -1; w.n.visible = false; w.pos = skier.pos
			if o[0] == "skieur": wt.path = 0; wt.pos = Vector3(c.x, core.height(c.x, c.y), c.y); wt.vel = Vector3(dr.x, 0, dr.y) * 4.0; wt.yaw = atan2(dr.x, dr.y) + 0.5; wt.fall = 0.0; wt.cool = 0.0; wt.n.visible = true; crowd._stand(wt, nn, 0.1, 0.02)
			skier.place(from.x, from.y, atan2(dr.x, dr.y)); skier.vel = Vector3(dr.x, 0, dr.y) * float(o[1]) / 3.6
			var film := String(args.get("film", "")).split("/"); var fi := 0; set_process(not args.has("film")); set_physics_process(not args.has("film"))
			_sync_view(1.0); _update_body(1.0); _update_camera(1.0, true)
			for i in 900:
				skier.step(STEP, {"steer": 0.0, "tuck": 0.0, "brake": 0.0, "push": 0.0, "jump": false})
				if o[0] == "sol" and i == 60: skier._crash("Chute")
				if i % 2 == 0:
					if o[0] == "skieur" and hit < 0.0 and wt.fall <= 0.0:
						wt.pos += wt.vel / 60.0; wt.pos.y = core.height(wt.pos.x, wt.pos.z); crowd._stand(wt, nn, 0.1, 0.02)
					crowd._me = skier.pos
					if wt.fall > 0.0: crowd._tumble(wt, 1.0 / 60.0)
					var touched := station.props.hits.size() > 0; _objects(1.0 / 60.0)
					if hit < 0.0 and touched: hit = skier.t; print("CONTACT objet, vitesse %d km/h" % roundi(skier.speed() * 3.6))
					_bump(); _sync_view(1.0); _update_body(1.0 / 60.0); _update_camera(1.0 / 60.0, false); _update_snow_fx()
				if hit < 0.0 and (skier.wobble > 0.0 or skier.crash_t > 0.0): hit = skier.t; print("CONTACT chute=%s vitesse %d km/h" % [skier.crash_t > 0.0, roundi(skier.speed() * 3.6)])
				if hit >= 0.0 and args.has("film") and skier.t - hit >= float(film[0]):      # --film=t1/t2/… : une image par instant, en un seul lancement
					_side_view(); terrain.update(camera.position); forest.see_through(camera.position, v_pos + Vector3(0, 0.7, 0)); await RenderingServer.frame_post_draw; await RenderingServer.frame_post_draw
					get_viewport().get_texture().get_image().save_png("%s_%d.png" % [args["shot"], fi]); fi += 1; film.remove_at(0)
					if film.is_empty(): get_tree().quit(); return
				if hit >= 0.0 and not args.has("film") and skier.t - hit >= float(o[3]): break
			crowd.set_process(false)
		_side_view()
		if args.has("turn"):       # pose de virage imposée
			skier.lean = float(args["turn"]); _sync_view(1.0); _update_body(1.0)
	station.finish(); aisance.reach([station]); station.update(0.0, camera.position); aisance.split(chrono); _chauffe()
	masquage = Masquage.new(forest._hf, camera); masquage.actif = not args.has("tout"); add_child(masquage); masquage.ajoute_tout([station, monde, rocks, parc] + get_tree().get_nodes_in_group("falaises")); masquage.terrain(terrain); forest.confie(masquage); station.reliefs.cadre = func(g: GeometryInstance3D, oui: bool) -> void: (masquage.ajoute if oui else masquage.retire).call(g)      # --tout : dessiner aussi ce que la montagne cache
	terrain.update(camera.position)
	if args.has("page"): menu.open(args["page"], {"start": home_spot[3], "vmax": 84, "dist": 3150.0, "drop": 512, "jumps": 5, "best_jump": 17, "falls": 0, "time": 71.42, "medal": "ARGENT", "record": true, "old": 73.0, "best": 71.42, "missed": 0})
	elif args.has("plan"):              # --plan=1 [--centre=x,z --zoom=mètres par pixel --souris=x,y]
		_toggle_map(true)
		if args.has("centre"): var o := String(args["centre"]).split(","); map_view.center = Vector2(float(o[0]), float(o[1]))
		elif not args.has("zoom"): map_view.move_sel(Vector2.LEFT)
		if args.has("zoom"): map_view.mpp = float(args["zoom"])
		if args.has("souris"): var o := String(args["souris"]).split(","); map_view._hover = Vector2(float(o[0]), float(o[1])); map_view._aim.call_deferred()
	elif not (args.has("shot") or args.has("sim") or args.has("cam")): _menu("home")

## Les gerbes de neige préparaient leur dessin à la première poudreuse : à-coup en plein virage. Quelques grains jaillissent sous la neige, derrière l'accueil : tout est prêt au départ.
func _chauffe() -> void:
	if args.has("shot"): return
	var l := []
	for p: GPUParticles3D in [plume, cloud, spray, burst, jet]:
		var d: GPUParticles3D = p.duplicate(0); d.amount = 4; d.one_shot = false; d.explosiveness = 0.0; d.amount_ratio = 1.0; d.emitting = true; d.position = Vector3(0, -7, -9); camera.add_child(d); l.append(d)
	for e in [[tracks._cur.mesh, tracks.material], [wake._parts[-1].mesh, wake._mat]]:      # traces et sillage, de même
		var d := MeshInstance3D.new(); d.mesh = e[0]; d.material_override = e[1]; d.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; d.position = Vector3(0, -7, -9); camera.add_child(d); l.append(d)
	for i in 20: await get_tree().process_frame
	for d in l: d.queue_free()

func _vec(s: String) -> Vector3:
	var p := s.split(",")
	return Vector3(float(p[0]), float(p[1]), float(p[2]))

func _ground(x: float, z: float) -> float:
	if core.inside(x, z, 10.0): return core.height(x, z)
	if mid.inside(x, z, 10.0): return mid.height(x, z)
	return far.height(x, z)

## image utilisée telle quelle (sans compression ni niveaux réduits)
func _raw_texture(path: String) -> Texture2D:
	return ImageTexture.create_from_image((load(path) as Texture2D).get_image())

func _groom_texture() -> ImageTexture:
	return ImageTexture.create_from_image(Image.create_from_data(Annexe.N / 2, Annexe.N / 2, false, Image.FORMAT_RGH, Annexe.groom()))

func _environment() -> void:
	sky_mat = ShaderMaterial.new(); sky_mat.shader = load("res://shaders/sky.gdshader")
	for k in ["cumulus", "voile", "rang"]: sky_mat.set_shader_parameter(k, load("res://data/ciel_%s.png" % k))
	var sky := Sky.new(); sky.process_mode = Sky.PROCESS_MODE_INCREMENTAL      # le ciel change de teinte tous les 44 m de dénivelé : ses reflets se refont en plusieurs images, sans à-coup
	sky.sky_material = sky_mat
	env = Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 0.71
	env.tonemap_white = 6.0
	env.ambient_light_energy = 0.74
	env.ambient_light_sky_contribution = 0.3
	env.ambient_light_color = Color(0.58, 0.70, 0.94)
	env.adjustment_enabled = true
	env.adjustment_saturation = 1.16
	env.adjustment_contrast = 1.05
	env.ssao_enabled = true
	env.ssao_radius = 2.0
	env.ssao_intensity = 1.5
	env.glow_enabled = true
	env.glow_intensity = 0.25
	env.glow_hdr_threshold = 1.4
	# perspective aérienne : les montagnes lointaines prennent la couleur du ciel ; brume froide dans la vallée
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_EXPONENTIAL
	env.fog_density = 0.00011
	env.fog_aerial_perspective = 0.85
	env.fog_sky_affect = 0.0
	env.fog_light_color = Color(0.70, 0.83, 0.95)
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	sun = DirectionalLight3D.new()
	sun.light_color = Color(1.0, 0.90, 0.76)
	sun.light_energy = 3.2
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	sun.directional_shadow_max_distance = 600.0
	sun.directional_shadow_blend_splits = true
	sun.directional_shadow_split_1 = 0.035; sun.directional_shadow_split_2 = 0.12; sun.directional_shadow_split_3 = 0.40
	sun.shadow_blur = 0.6; sun.shadow_normal_bias = 2.5; sun.shadow_bias = 0.03; sun.light_angular_distance = 0.0      # ombres nettes, collées aux skis
	add_child(sun)

## sapins à facettes (models/sapins.glb) et rochers
var _saplings := []
var _trees := []                    # sapins à facettes : cinq finesses des quatre essences
var _tree_mat: Material
func _nature() -> void:
	var kit := {}
	var tree_mat := ShaderMaterial.new(); tree_mat.shader = load("res://shaders/lowpoly.gdshader")
	tree_mat.set_shader_parameter("sun_core", Annexe.tex("sun_core"))
	var g2: Node3D = load("res://models/sapins.glb").instantiate()
	for mi in g2.find_children("*", "MeshInstance3D", true, false): kit[String(mi.name)] = mi.mesh
	g2.free(); var real := []
	for l in ["Tuile", "Loin", "Tres", "Pres", "Moyen"]:
		for n in ["Poudre", "Charge", "Cembro", "Meleze"]: real.append(kit[l + n])
	_trees = real
	_tree_mat = tree_mat; _saplings = _trees.slice(0, 3)      # niveau 60-130 m : l'ancien indice donnait le modèle des lointains à 2 m de l'œil
	forest.build(tree_mat, _trees)
	rocks = Rocks.new("res://data/rocks.f32", core)
	add_child(rocks)
	_cliffs(rocks.mats[Rocks.M_PAROIS])
	skier.rocks = rocks; solids.rocks = rocks

## parois rocheuses : triangles francs (data/cliffs.bin), par blocs de 256 m
func _cliffs(m: ShaderMaterial) -> void:
	var hard := []; var tous := []; var lus := Annexe.parois(); var nb := lus.size()
	for e in lus:
		var arr := []; arr.resize(Mesh.ARRAY_MAX); arr[Mesh.ARRAY_VERTEX] = e[0]; arr[Mesh.ARRAY_NORMAL] = e[1]; hard.append([e[0], e[2]])
		if not e[3].is_empty(): arr[Mesh.ARRAY_CUSTOM0] = e[3]
		tous.append([arr, e[2]])
	var mil := []; mil.resize(nb)      # du sommet au milieu de son triangle : de près, un carreau le remplace (parois.gd)
	WorkerThreadPool.wait_for_group_task_completion(WorkerThreadPool.add_group_task(func(i: int): mil[i] = Parois.milieux(hard[i][0]), nb, -1, true))
	for i in nb:
		var arr: Array = tous[i][0]; arr[Mesh.ARRAY_CUSTOM1] = mil[i]; var c: Vector3 = tous[i][1]
		var me := ArrayMesh.new(); me.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr, [], {}, Mesh.ARRAY_CUSTOM_RGB_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT | (0 if arr[Mesh.ARRAY_CUSTOM0] == null else Mesh.ARRAY_CUSTOM_RGBA8_UNORM << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT))
		var mi := MeshInstance3D.new(); mi.mesh = me; mi.material_override = m; mi.position = c; mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; mi.visibility_range_end = 3400.0; mi.add_to_group("falaises")
		add_child(mi)
	solids.add_cliffs(hard); rocks.parois = Parois.new(core, rocks.mats.slice(Rocks.M_CARREAUX, Rocks.M_MASSIF), hard); rocks.add_child(rocks.parois); solids.parois = rocks.parois

## quatre niveaux (0 très légère, 1 légère, 2 moyenne, 3 haute ; --qualite=0..3) : ce qui coûte cher baisse, le décor reste le même
var aisance: Aisance
var prepare := Prepare.new()
## la journée avance en remontant (Réglages, Lumière) : l'ambiance choisie est l'heure du premier départ, 1000 m de montée font une heure. Le soir dure un moment, puis, à un départ, un nouveau matin commence. La nuit et la mer de nuages ne bougent pas
const JOUR := 1000.0
var _heure := -1.0           # 9.5 matin … 17.75 crépuscule ; -1 : heure fixe
var _heure_de := -1          # ambiance dont elle est partie
var _heure_vue := -1.0
var _mele := 0
func _mood() -> int: return _mele if _heure >= 0.0 else int(args.get("mood", menu.opts.mood))
func heure() -> float: return _heure if _heure >= 0.0 else float(Mood.HEURES[_mood()])
func _regle_heure() -> void:
	var i := int(args.get("mood", menu.opts.mood)); var on: bool = i in Mood.SUITE and (args.has("heure") or (int(menu.opts.get("jour", 1)) == 1 and not args.has("sim") and not args.has("shot") and not args.has("perf")))
	if not on: _heure = -1.0; _heure_de = -1
	elif _heure_de != i: _heure_de = i; _heure = float(args.get("heure", Mood.HEURES[i]))
	if _heure >= 0.0: _mele = Mood.a_l_heure(_heure); _heure_vue = _heure
func _avance_heure(montee: float, coupe := false) -> void:
	if _heure < 0.0: return
	_heure = minf(_heure + maxf(0.0, montee) / JOUR, SOIR + 0.25)
	if _heure > SOIR and coupe: _heure = Mood.HEURES[Mood.SUITE[0]]
	if absf(minf(_heure, 17.75) - minf(_heure_vue, 17.75)) < 0.004: return      # assis, une petite touche toutes les cinq secondes : rien ne saute
	_heure_vue = _heure; _mele = Mood.a_l_heure(_heure); _lumiere(not coupe); _beau(_q.neige > 2)
	if rayons != null: rayons.teinte = Mood.rayon(_mood())
const SOIR := 18.35
var _frais := 0.0      # « Il vient de neiger » : flocons plus nombreux et plus gros, neige qui tombe des branches frôlées
func _neige_fraiche(k: float) -> void:
	_frais = k; if flakes == null: return
	(flakes.draw_pass_1.surface_get_material(0) as ShaderMaterial).set_shader_parameter("frais", k)
	var n := maxi(30, int(lerpf(700.0, 2200.0, k) * [0.25, 0.5, 1.0, 1.0][_q.get("effets", 3)])); if flakes.amount != n: flakes.amount = n
func _lumiere(doux := false) -> void:
	crowd.nuit = Mood.M[_mood()].has("nuit")
	_neige_fraiche(float(Mood.M[_mood()].get("frais", 0.0)))
	Mood.ombres(Mood.M[_mood()].get("jeu", Mood.JEU[mini(_mood(), 7)]), not doux)
	Mood.apply(_mood(), env, sky_mat, sun, [terrain.material, terrain.vive] + terrain.mats + rocks.mats, tracks.material, cloud.draw_pass_1.surface_get_material(0))
	for k in ["lit_top", "lit_low"]: for mj: ShaderMaterial in [_mat_jet, _mat_gerbe, buee.mat]: mj.set_shader_parameter(k, (cloud.draw_pass_1.surface_get_material(0) as ShaderMaterial).get_shader_parameter(k))
	vent.lumiere(_mat_jet.get_shader_parameter("lit_low"), _mat_jet.get_shader_parameter("lit_top"))

func _apply_options() -> void:
	_regle_heure(); _lumiere()
	forest.choisit(clampi(int(args.get("arbres", menu.opts.trees)), 0, Forest.ESSENCES.size() - 1) - 1)
	var q := clampi(int(args.get("qualite", int(menu.opts.quality) + 1)), 0, 3); var d := Aisance.details(q, {} if args.has("qualite") else menu.opts); var fs := clampi(int(args.get("fsr", 0 if args.has("qualite") else menu.opts.get("fsr", 0))), 0, 3); if fs > 0: d.fsr = fs
	if int(menu.opts.quality) == 3 and not args.has("qualite"): d.ultra = 3      # passer d'Ultra à Haute change donc les réglages : tout est reposé, ombres comprises
	_quality(d); aisance.nom = (Aisance.NAMES[q] if not d.has("ultra") else "Ultra" if RenderingServer.get_current_rendering_method() == "forward_plus" else "Haute (Ultra : ferme Powder et relance-le)") + ("" if Aisance.changes(q, d) == "" else " modifiée (%s)" % Aisance.changes(q, d)); _souple(); aisance.limit(int(menu.opts.get("cap", 0)))
	if _essence != forest.essence: _essence = forest.essence; _jeunes()
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(0.0001, float(menu.opts.volume))))
	hud_fps.visible = bool(menu.opts.fps)
	memoire.partage = int(menu.opts.get("traces", 1)) == 1; var part_traces: float = [0.3, 0.6, 1.0, 1.0][_q.neige]
	if memoire.dense != part_traces: memoire.dense = part_traces; memoire.refais()
	forest.perce = int(args.get("perce", menu.opts.get("perce", 1))) == 1
	voie.regle(int(args.get("voie", menu.opts.get("voie", Voie.DEPART))), _q.neige)
	body.tissu(_q.neige > 1)
	body.leger(_q.decor == 0); for a in (reseau.amis.values() if reseau != null else []): a.corps.tissu(_q.neige > 1); a.corps.leger(_q.decor == 0); Skis.poser(a.corps.skis, a.fiche[1])
	Skis.poser(body.skis, int(args["skis"]) if args.has("skis") else Skis.porte(int(menu.opts.get("skis", 0)), figures))
	body.casque(int(args.get("casque", menu.opts.get("casque", 0))))
	body.set_bag(int(args.get("sac", menu.opts.get("bag", 1))) > 0); var ln := clampi(int(args.get("masque", menu.opts.get("lens", 0))), 0, SkierBody.LENS.size() - 1); body.lens(ln)
	var w := clampi(int(args.get("tenue", menu.opts.get("wear", 0))), 0, Monde.WEAR.size() - 1)
	menu.stars = monde.total_stars().x; body.wear(w if args.has("tenue") or menu.wear_ok(w) else 0)
	if essai != null: essai.habille()
	if reseau != null and reseau.actif(): _se_presenter()      # nom et tenue changés en route : les amis le voient tout de suite

## qualité Haute embellie : modelé de la neige, cristaux, sapins nuancés (g_beau dans les shaders), lumière moins brûlée, ombres plus fines
func _beau(on: bool) -> void:
	RenderingServer.global_shader_parameter_set("g_beau", 1.0 if on else 0.0); wake.fin = on      # le reste ne coûte rien (des couleurs seulement) : toutes les qualités en profitent
	sun.shadow_blur = 0.9
	var o: Dictionary = Mood.M[_mood()]
	env.tonemap_exposure = o.expo * 0.83; env.adjustment_contrast = 1.12; var soir := smoothstep(16.0, 8.0, o.el); env.adjustment_saturation = o.sat * lerpf(0.99, 0.90, soir)
	env.ambient_light_color = (o.amb as Color).lerp(Color(0.76, 0.81, 0.93), 0.62); env.ambient_light_energy = o.amb_e * 1.30      # ombres moins « plastique bleu », éclairées par tout le ciel
	RenderingServer.global_shader_parameter_set("g_far", Mood._v(o.far, o.halo) * Vector4(1.18, 1.26, 1.36, 1.0).lerp(Vector4(1.25, 1.25, 1.3, 1.0), soir))      # horizon lumineux et bleuté, ni gris ni laiteux : les lointains gardent leur modelé
	RenderingServer.global_shader_parameter_set("g_haze", Mood._v(o.haze, o.dens * 0.78))
	sun.light_energy = o.power * 0.88; env.tonemap_white = 7.0      # la neige au soleil garde son modelé au lieu de plafonner
	env.glow_intensity = 0.38; env.glow_bloom = 0.0
	# neige « Cristal » : le halo reste fin autour des grains, et l'ombre prend le bleu du ciel
	if _lueur.is_empty(): _lueur = range(7).map(func(i): return env.get_glow_level(i))
	for i in 7: env.set_glow_level(i, [0.8, 1.0, 0.7][i] if i < 3 else _lueur[i])
	env.glow_hdr_threshold = 1.25
	Mood.vraie(_mood(), env, sky_mat, sun)
	poussiere.visible = _q.neige > 2; vent.regle(_q.neige)
	var complet := RenderingServer.get_current_rendering_method() == "forward_plus"
	if args.has("ultra"): _ultra(String(args.ultra))
	elif complet and int(menu.opts.quality) == 3 and not args.has("qualite"): _ultra(ULTRA)
	else: _ultra("" if not complet or _q.neige < 3 else "arbres" if Mood.M[_mood()].has("nuit") else HAUTE, 0.35 if Mood.M[_mood()].has("frais") else 0.7)
	forest.sous_bois((64.0 if int(menu.opts.quality) == 3 else 44.0) if complet and _q.sapins == 3 and not args.has("sans_bois") and not args.has("sans_sous") else 0.0, rocks.mats[Rocks.M_PRES], terrain.material)
var _lueur := []
var _q := {}                 # niveau de chaque détail (Aisance.DETAILS)
## Très légère, dernier recours, du moins visible au plus visible : 1 sapins simplifiés dès 62 m au lieu de 100, et moitié moins de skieurs ; 2 gerbes moins fournies. (Essayé puis retiré : plus d'ombre sous les sapins, forêt défigurée sans gain mesuré.)
var _fournies := 1.0
func _secours(n: int) -> void:
	if _q.sapins == 0: forest.reach([0.0, 12.0, 34.0, 100.0, 2000.0, 10.0] if n > 0 else SAPINS[0])      # un détail relevé exprès par le joueur reste comme il l'a choisi
	if _q.monde == 0: crowd.few = 0.2 if n > 0 else 0.4
	_fournies = 0.5 if n > 1 else 1.0
## Ultra : l'œil s'habitue (mesuré sur de vraies photos de ski) : ombre plus sombre à côté du soleil, claire et bleutée quand tout est à l'ombre
var _etait_u := false
var _panache := 0.0      # Ultra : la poudre vole autour des jambes même tout droit
var _dose := 1.0         # part d'Ultra prise par Haute
var _oeil_de := 0.0
var _oeil := 0.0
var _oeil_vu := 0.0
var _oeil_t := 0.0
func _habitue(dt: float) -> void:
	if _oeil_de <= 0.0: return
	_oeil_t -= dt
	if _oeil_t <= 0.0:      # part de la neige à l'ombre devant la caméra : une montagne, ou les arbres
		_oeil_t = 0.25; var p := camera.position; var f := -camera.global_basis.z; f.y = 0.0; f = f.normalized(); var d := sun.global_basis.z.normalized(); var s := 0.0
		for q in [[4.0, 0.0], [10.0, -5.0], [10.0, 5.0], [22.0, -11.0], [22.0, 0.0], [22.0, 11.0], [45.0, -20.0], [45.0, 20.0]]:
			var a: Vector3 = p + f * q[0] + f.cross(Vector3.UP) * q[1]; a.y = _ground(a.x, a.z) + 0.5; s += 1.0 - forest.sunlit(a, d) * (1.0 - _shade_k)
		_oeil_vu = smoothstep(0.35, 1.0, s / 8.0)
	_oeil = lerpf(_oeil, _oeil_vu, 1.0 - exp(-dt / 1.1)); env.tonemap_exposure = _oeil_de * lerpf(1.0, lerpf(0.98, 1.60, _oeil), _dose)
	var t := Vector3(1.09, 1.14, 1.16).lerp(Vector3(1.03, 1.14, 1.24), _oeil); t = Vector3.ONE.lerp(t, _dose); for m in [terrain.material, terrain.vive] + terrain.mats + rocks.mats + forest.matieres_sous(): m.set_shader_parameter("ombre_claire", t)
## Ultra : au-dessus de Haute, pour les grosses cartes (Réglages → Qualité ; essai d'une partie : --ultra=ombres,arbres…)
## Haute en prend une part (rendu complet seulement) : à l'ombre des arbres, la neige y était bien plus sombre et plus bleue que sur ses photos, et une bande grise bordait l'horizon. Surtout des réglages : presque rien à calculer
const HAUTE := "arbres,teinte,oeil,lumiere,neige"
const ULTRA := "ombres,arbres,teinte,oeil,sol,gerbe,lumiere,roche,creux,neige"
func _ultra(quoi: String, dose := 1.0) -> void:
	var u := quoi.split(","); var vp := aisance.vue()
	var plein := quoi != ""; sky_mat.set_shader_parameter("pur", 0.0); sun.light_angular_distance = 0.0; sun.directional_shadow_pancake_size = 20.0
	if not plein and not _etait_u: return
	_etait_u = plein; forest.ultra("arbres" in u and (dose >= 1.0 or not Arbres.un_passage()), dose < 1.0);      # en Haute, pas sur une puce intégrée : deux fois plus de triangles
	rocks.en_ultra("roche" in u, dose >= 1.0)
	if "lumiere" in u and not Mood.M[_mood()].has("nuit") and not Mood.M[_mood()].has("frais"):      # comme sur les photos de ski : air limpide, ciel profond, soleil franc
		var o: Dictionary = Mood.M[_mood()]; var j := smoothstep(8.0, 20.0, o.el); RenderingServer.global_shader_parameter_set("g_haze", Mood._v((o.haze as Color).lerp(Color(0.50, 0.68, 0.96), 0.55 * j), o.dens * lerpf(0.80, 0.70, j)))
		sky_mat.set_shader_parameter("pur", j); sky_mat.set_shader_parameter("nues", Color(minf(o.nues.r, 0.1667), o.nues.g * 0.7, 0.0, o.nues.a))
		sky_mat.set_shader_parameter("zenith", Mood._v3((o.zenith as Color).darkened(0.24 * j))); sky_mat.set_shader_parameter("middle", Mood._v3((o.middle as Color).darkened(0.16 * j)))      # grand ciel bleu, celui qu'on espère au ski
		sun.light_energy *= 0.98; env.adjustment_contrast = 1.14; env.adjustment_saturation *= 1.08
	if "ombres" in u:      # ombre nette, qui garde la forme de l'arbre ; un soleil large (0,32 degré) la réduisait à une traînée floue, et coûtait plus. Sans les 90 m de « pancake », le haut des arbres était rabattu à 20 m et des pans entiers de sol passaient à tort au soleil, en grands polygones. 4096 points suffisent : en 8192, la forêt coûtait presque le double
		sun.light_angular_distance = 0.0; sun.shadow_blur = 0.6; sun.directional_shadow_pancake_size = 90.0; RenderingServer.directional_shadow_atlas_set_size(4096, true); RenderingServer.directional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_SOFT_HIGH); sun.directional_shadow_max_distance = 500.0
		sun.directional_shadow_split_1 = 0.028; sun.directional_shadow_split_2 = 0.10; sun.directional_shadow_split_3 = 0.34
	if "rebond" in u:
		env.ssil_enabled = true; env.ssil_radius = 6.0; env.ssil_intensity = 1.1; env.ssil_sharpness = 0.98; env.ssao_enabled = true; env.ssao_radius = 2.2; env.ssao_intensity = 3.0; env.ssao_power = 1.4; env.ssao_light_affect = 0.0
		RenderingServer.environment_set_ssao_quality(RenderingServer.ENV_SSAO_QUALITY_HIGH, false, 0.5, 3, 120.0, 400.0); RenderingServer.environment_set_ssil_quality(RenderingServer.ENV_SSIL_QUALITY_HIGH, false, 0.5, 4, 120.0, 400.0)
	if "air" in u:
		env.volumetric_fog_enabled = true; env.volumetric_fog_density = 0.0035; env.volumetric_fog_albedo = Color(0.93, 0.96, 1.0); env.volumetric_fog_anisotropy = 0.72; env.volumetric_fog_length = 160.0; env.volumetric_fog_detail_spread = 2.0; env.volumetric_fog_ambient_inject = 0.25; env.volumetric_fog_sky_affect = 0.0; env.volumetric_fog_gi_inject = 0.0
		RenderingServer.environment_set_volumetric_fog_volume_size(192, 128); RenderingServer.environment_set_volumetric_fog_filter_active(true)
	tracks.material.set_shader_parameter("bleu", 0.45 if "sol" in u or "neige" in u else 1.0); tracks.material.set_shader_parameter("miettes", 0.55 if "neige" in u else 0.0)
	if "arbres" in u and dose >= 1.0: forest.reach([26.0, 70.0, 150.0, 560.0, 3200.0, 45.0, 1.0])
	elif _q.sapins == 3 and not args.has("sapins"): forest.reach([12.0, 42.0, 78.0, 560.0, 3200.0, 15.0, 1.0] if "arbres" in u and not Arbres.un_passage() else SAPINS[3])      # en Haute, les modèles d'Ultra ont deux fois plus de triangles de près : ils cèdent la place plus tôt aux moyens, pour le même prix
	if "teinte" in u: env.ambient_light_energy *= lerpf(1.0, 1.40, dose); env.ambient_light_color = env.ambient_light_color.lerp(Color(0.90, 0.90, 0.92), 0.6 if dose >= 1.0 else 0.12)      # vraies photos : à l'ombre, la neige est claire et gris-bleu
	if "roche" in u: for q in rocks.mats: q.set_shader_parameter("t_grain", load("res://data/grain.png"))
	for q in [terrain.material, terrain.vive] + terrain.mats + rocks.mats: q.set_shader_parameter("ombre_claire", Vector3.ONE.lerp(Vector3(1.22, 1.13, 1.07), dose) if "teinte" in u else Vector3.ONE)
	for q in rocks.mats: q.set_shader_parameter("penombre", 1.0 if "creux" in u else 0.0); if "creux" in u: q.set_shader_parameter("ombrage", Annexe.tex("ombrage"))
	for q in [terrain.material, terrain.vive] + terrain.mats:
		q.set_shader_parameter("grain_h", 1.0 if "neige" in u and not "sol" in u else 0.0); if "neige" in u: q.set_shader_parameter("t_grain", load("res://data/grain.png"))
		q.set_shader_parameter("raide", float(args.get("raide", 1.0)) if "neige" in u else 0.0)      # neige coulée des pentes raides
		q.set_shader_parameter("ultra", 1.0 if "sol" in u else 0.0); q.set_shader_parameter("penombre", 1.0 if "creux" in u else 0.0)
		if "creux" in u: q.set_shader_parameter("ombrage", Annexe.tex("ombrage"))      # pénombre sous les branches (make_ombrage.py)
		if "sol" in u: q.set_shader_parameter("brasse", Annexe.tex("brasse")); q.set_shader_parameter("paquets", load("res://data/paquets.png")); q.set_shader_parameter("t_grain", load("res://data/grain.png"))
	_panache = 1.0 if "gerbe" in u else 0.0; var nb := 420 if "gerbe" in u else 150
	if cloud.amount != nb: cloud.amount = nb      # même valeur ou non, le moteur relance le nuage à zéro
	(cloud.draw_pass_1.surface_get_material(0) as ShaderMaterial).set_shader_parameter("blanc", _panache)
	_dose = dose; _oeil_de = env.tonemap_exposure if "oeil" in u and not Mood.M[_mood()].has("nuit") else 0.0; _oeil_t = 0.0
	if "bords" in u: vp.msaa_3d = Viewport.MSAA_8X
var _essence := -1
func _jeunes() -> void: station.restyle(forest.assortis(forest._arbres if forest.vrai else _trees).slice(0, 3), forest.jeune if forest.vrai else _tree_mat, [] if forest.vrai or args.has("ombres_avant") else forest.silhouettes().slice(0, 3))      # petits sapins du bord des pistes
const SAPINS := [[0.0, 16.0, 46.0, 130.0, 2400.0, 12.0], [12.0, 34.0, 80.0, 220.0, 3000.0, 8.0], [18.0, 44.0, 120.0, 320.0, 3200.0, 24.0], [18.0, 44.0, 80.0, 560.0, 3200.0, 24.0, 1.0]]      # septième nombre : arbres réalistes (arbres.gd)
func _quality(q: Dictionary) -> void:
	if aisance == null:
		aisance = Aisance.new(); add_child(aisance); bench.aisance = aisance; bench.foret = forest; bench.solides = solids; bench.rochers = rocks; aisance.allege = _secours; aisance.pose = _palier; aisance.occupe = _plan_ou_loupe
		aisance.attend = func(): return prepare.on
		aisance.essaie = func(): return menu.visible and not map_view.visible
		aisance.hold = func(): return menu.visible or map_view.visible or args.has("shot") or args.has("perf")
	if rayons != null: rayons.teinte = Mood.rayon(_mood())
	# Puce intégrée (Adreno de l'Aspire) : Godot dessine d'abord la forme de tout, puis les couleurs. Cette puce ne retrouve pas au bit près la même hauteur les deux fois : la neige passait « derrière » sa propre forme, d'où un sol noir par moments. Un seul passage, donc.
	# Mais sans ce premier passage, chaque branche cachée est peinte pour rien (16,6 ms en forêt sur l'Aspire) : la neige seule est donc peinte à part, en une fois (Terrain.apart), et le reste garde ses deux passages.
	var ap := Arbres.sol_a_part(int(q.get("fsr", 0)) > 0 and q.res > 1); ProjectSettings.set_setting("rendering/driver/depth_prepass/enable", ap or not Arbres.un_passage())
	_beau.call_deferred(q.neige > 2)      # à chaque fois : changer de lumière remet ses réglages d'origine
	if q == _q: return
	_q = q; terrain.setup([96, 128, 144, 160][q.neige], q.sol == 0, q.neige == 0, q.neige > 0, ap); terrain.beau(q.sol > 0); parc.beau(q.sol > 0); if masquage != null: masquage.terrain(terrain)
	vive.regle(6 if Arbres.un_passage() or q.neige < 3 else [6, 8, 8, 8][q.sol], q.ombres > 1)      # puce intégrée : 8 ms pour ce seul carré, mesurées sur l'Aspire ; trois fois moins de sommets, le détail reste calculé au pixel
	for e in [[cloud.draw_pass_1.surface_get_material(0), "nuage"], [_mat_jet, "jet"]]: _souple_sol(e[0], e[1], ap)
	Mood.apply(_mood(), env, sky_mat, sun, [terrain.material, terrain.vive] + terrain.mats + rocks.mats, tracks.material)
	sky_mat.set_shader_parameter("voiles", q.neige > 0); aisance.loin = q.decor; aisance.sol = q.sol; aisance.net = q.res == 0 and q.neige > 0 and Arbres.un_passage(); var full := RenderingServer.get_current_rendering_method() == "forward_plus"; aisance.fsr = int(q.get("fsr", 0)) if full and q.res > 1 else 0; aisance.setup(q.res); var vp := aisance.vue(); var f2: bool = aisance.fsr > 0
	vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR2 if f2 else Viewport.SCALING_3D_MODE_FSR if q.res in [1, 2] and full else Viewport.SCALING_3D_MODE_BILINEAR; terrain.finesse(aisance.grain())
	if RenderingServer.get_current_rendering_method() == "mobile": get_tree().root.anisotropic_filtering_level = Viewport.ANISOTROPY_2X; vp.anisotropic_filtering_level = Viewport.ANISOTROPY_2X      # puce sans carte graphique (avant : override.cfg)
	vp.msaa_3d = [Viewport.MSAA_DISABLED, Viewport.MSAA_DISABLED, Viewport.MSAA_2X, Viewport.MSAA_4X][0 if f2 else q.bords]      # FSR 2 lisse déjà les bords, d'une image à l'autre
	vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA if q.bords < 2 and not f2 else Viewport.SCREEN_SPACE_AA_DISABLED
	_contours()
	vp.mesh_lod_threshold = [4.0, 2.0, 1.0, 1.0][q.decor]      # pixels d'écart permis aux modèles simplifiés
	RenderingServer.directional_shadow_atlas_set_size([1024, 2048, 4096, 4096][q.ombres], true)
	RenderingServer.directional_soft_shadow_filter_set_quality([RenderingServer.SHADOW_QUALITY_HARD, RenderingServer.SHADOW_QUALITY_SOFT_VERY_LOW, RenderingServer.SHADOW_QUALITY_SOFT_MEDIUM, RenderingServer.SHADOW_QUALITY_SOFT_MEDIUM][q.ombres])
	sun.directional_shadow_mode = [DirectionalLight3D.SHADOW_ORTHOGONAL, DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS, DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS, DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS][q.ombres]
	sun.directional_shadow_max_distance = [50.0, 180.0, 320.0, 420.0][q.ombres]
	if q.sol == 0 and q.ombres == 0 or ap: terrain.sans_ombre(sun.directional_shadow_max_distance)
	env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED if q.effets == 0 else Environment.REFLECTION_SOURCE_SKY      # Très légère : le reflet du ciel était cherché pour chaque pixel de l'image, neige et sapins compris, qui n'en montrent rien (8 % de la vue de piste)
	env.ssao_enabled = false      # un huitième de l'image, et invisible en jeu avec nos aplats
	var fond: bool = q.ombres > 2; sun.directional_shadow_blend_splits = fond
	# Haute : deuxième zone jusque vers 70 m, sinon les ombres des parasols et des arbres se précisent d'un coup devant soi. En Moyenne, sans fondu, elles sont déjà nettes de loin : rien à changer.
	sun.directional_shadow_split_1 = 0.04 if fond else 0.035; sun.directional_shadow_split_2 = 0.17 if fond else 0.12; sun.directional_shadow_split_3 = 0.42 if fond else 0.40
	env.glow_enabled = q.effets > 1; _pose_rayons.call_deferred(q.effets > 1 and full)      # la caméra n'existe pas encore au premier appel
	_natif.call_deferred(q.res == 0 and q.bords < 2)
	station.reliefs.regle(q.neige)
	forest.simple = q.bords < 3 or f2; var sa: Array = SAPINS[q.sapins]; if args.has("sapins"): sa = Array(String(args.sapins).split(",")).map(func(v): return float(v))      # --sapins=… : essai de distances
	forest.reach(sa); forest.ombres(0.0 if args.has("ombres_avant") else sun.directional_shadow_max_distance); forest.sans_ombre(sun.directional_shadow_max_distance < sa[2] - 40.0); _fournies = 1.0; _jeunes()
	aisance.reach([station, monde, rocks, parc, crowd]); aisance.reach(get_tree().get_nodes_in_group("falaises")); rocks.accorde(terrain.N, q.neige, q.decor < 2); crowd.few = [0.4, 0.7, 1.0, 1.0][q.monde]; crowd.pas = 0.067 if q.monde == 0 else 0.0334; rocks.ombres_courtes(q.ombres == 0); station.lazy = [2.5, 1.5, 1.0, 1.0][q.decor]; station.close = [45.0, 110.0, 160.0, 160.0][q.decor]; station.sobre = [260.0, 700.0, 1e9, 1e9][q.decor]; station.marge = [5.0, 35.0, 35.0, 35.0][q.decor]; station.portee = [1000.0, 1300.0, 1300.0, 1300.0][q.decor]
	if masquage != null: masquage.portees()
	for e in [[plume, 5200], [spray, 1600], [burst, 700], [cloud, 150], [jet, 300], [flakes, lerpf(700.0, 2200.0, _frais)]]: e[0].amount = maxi(30, int(e[1] * [0.25, 0.5, 1.0, 1.0][q.effets]))

## « Rester fluide » : en Moyenne et en Haute, réglage des Choix détaillés ; --palier=0..4 pour l'imposer (images, mesures)
var _souple_de := []
func _souple() -> void:
	var on: bool = int(menu.opts.get("tenir", 1)) == 1 and not ["qualite", "shot", "perf", "sim"].any(func(a): return args.has(a)) or args.has("souple"); var de := [on, _q, get_window().size]
	if args.has("palier"): aisance._au_palier(int(args.palier), false)
	elif de != _souple_de: _souple_de = de; aisance.assouplis(on)
func _plan_ou_loupe() -> bool: return map_view.visible or bench.loupe.on
func _palier(n: int) -> void:
	if _q.is_empty() or _q.res < 2: return
	var p: Array = Aisance.PALIERS[n]; var vp := aisance.vue(); var full := RenderingServer.get_current_rendering_method() == "forward_plus"
	terrain.finesse(aisance.grain()); aisance._fit(); vp.fsr_sharpness = 0.5 if n > 0 or aisance.fsr > 0 else 0.2; vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR2 if aisance.fsr > 0 else Viewport.SCALING_3D_MODE_FSR if (n > 0 or _q.res == 2) and full else Viewport.SCALING_3D_MODE_BILINEAR
	if _q.ombres > 1:
		RenderingServer.directional_shadow_atlas_set_size(3072 if p[1] > 0 else 4096, true)
		sun.directional_shadow_max_distance = ([320.0, 420.0][_q.ombres - 2]) * (0.75 if p[1] > 0 else 1.0)
	_contours()
	aisance.limit(aisance.cap)

## poudre en l'air : elle se fond dans ce qu'elle touche ; quand le sol est peint à part, elle lit sa hauteur sur la carte du relief
func _souple_sol(m: ShaderMaterial, nom: String, ap: bool) -> void:
	var s: Shader = load("res://shaders/%s.gdshader" % nom); if ap: var o := Shader.new(); o.code = s.code.replace("shader_type spatial;", "shader_type spatial;\n#define SOL_A_PART"); s = o
	m.shader = s; m.set_shader_parameter("core_h", core.texture)

## puce intégrée qui peine (palier de « Rester fluide », ou résolution basse) : le lissage 4X prend le quart de l'image (14 à 16 ms sur 55, mesurés sur l'Aspire) ; le filtre d'écran suffit, sauf si le joueur a choisi ses contours
func _contours() -> void:
	if not Arbres.un_passage() or RenderingServer.get_current_rendering_method() != "forward_plus" or aisance.fsr > 0 or _q.bords < 2: return
	var vp := aisance.vue(); var filtre: bool = (aisance.palier > 0 or _q.res < 2) and int(menu.opts.get("d_bords", -1)) < 0 and not args.has("msaa")
	vp.msaa_3d = Viewport.MSAA_DISABLED if filtre else Viewport.MSAA_2X if _q.bords == 2 else Viewport.MSAA_4X; vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA if filtre else Viewport.SCREEN_SPACE_AA_DISABLED

## Très légère : la montagne native, aux contours natifs ou agrandie, selon ce que la carte supporte (aisance.gd) ; --facon=0..2 pour l'imposer
func _natif(on: bool) -> void:
	aisance.natif(on and not args.has("facon") and not args.has("shot") and not args.has("perf"), env)
	if args.has("facon"): aisance._peins(int(args.facon))

func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventMouseMotion and not menu.visible and not map_view.visible: _regarde(e.relative)
	if e is InputEventMouseButton and e.pressed and not map_view.visible and not menu.visible:
		if e.button_index == MOUSE_BUTTON_WHEEL_UP: cam_zoom = clampf(cam_zoom / 1.1, 0.5, 2.5)
		if e.button_index == MOUSE_BUTTON_WHEEL_DOWN: cam_zoom = clampf(cam_zoom * 1.1, 0.5, 2.5)

## regard à la souris (Réglages → Souris) : 0 et 1, la souris tourne la caméra sans rien appuyer ; 2, seulement en tenant le clic droit ; 3, jamais. Lâchée, la caméra revient seule derrière le skieur
var _regard_t := 9.0                   # temps depuis le dernier geste
var _frole := 0.0                      # un frôlement de la souris ne compte pas
var _prise_t := 0.0                    # la souris vient d'être prise : son premier saut ne compte pas
func _regarde(d: Vector2) -> void:
	var genre := clampi(int(menu.opts.get("souris", 0)), 0, 3); var clic := Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT)
	if genre == 3 or (genre == 2 and not clic) or _prise_t > 0.0: return
	if genre < 2:
		_frole += d.length()
		if _regard_t > 0.6 and _frole < 14.0: return
	_regard_t = 0.0; look_off = (look_off - d * (0.0035 if genre == 2 else 0.0011 if genre == 1 else 0.0022)).clamp(Vector2(-2.6, -0.7), Vector2(2.6, 0.8))
## la souris n'est prise que pendant qu'on skie : menu, plan ou autre fenêtre, elle redevient une souris
func _souris(dt: float) -> void:
	_prise_t -= dt; _frole = maxf(0.0, _frole - 70.0 * dt); _regard_t += dt
	var prend := int(menu.opts.get("souris", 0)) < 2 and not menu.visible and not map_view.visible and not bench.on and get_window().has_focus() and not args.has("shot") and not args.has("perf") and DisplayServer.get_name() != "headless"
	var mode := Input.MOUSE_MODE_CAPTURED if prend else Input.MOUSE_MODE_VISIBLE
	if Input.mouse_mode != mode: Input.mouse_mode = mode; _prise_t = 0.12
	if Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT): return
	var bouge := skier.speed() > 3.0 or not skier.assis.is_empty() or spect.on()      # à l'arrêt, on regarde autour de soi aussi longtemps qu'on veut
	var attend := 0.0 if int(menu.opts.get("souris", 0)) > 1 else 1.3 if skier.assis.is_empty() and not spect.on() else 4.0
	if bouge and _regard_t > attend or attend == 0.0: look_off = look_off.lerp(Vector2.ZERO, minf(1.0, dt * (4.0 if attend == 0.0 else 3.0 * smoothstep(0.0, 0.7, _regard_t - attend))))

func _process(dt: float) -> void:
	var vrai := dt
	dt = minf(dt, 0.08)      # au-dessous de 12 images par seconde seulement, le temps ralentit
	if rejeu.on(): rejeu.image(vrai); return
	# ralenti : léger, et seulement sur les grosses figures lancées dans le snowpark ; jamais ailleurs sur la montagne
	var act := 0.0 if skier.grounded or skier.crash_t > 0.0 or not skier.big else clampf(maxf(absf(skier.spin_v) / 5.0, maxf(1.0 if skier.flip_way != 0 else 0.0, skier.grab)), 0.0, 1.0)
	_show = move_toward(_show, act, dt * (4.0 if act > _show else 2.5))
	_slow = move_toward(_slow, 1.0 if skier.epic() and skier.eta > 0.42 and parc.where(Vector2(skier.takeoff.x, skier.takeoff.z)).x >= 0.0 else 0.0, dt * 3.2)
	var free := not slalom.pris() and not args.has("sim") and int(menu.opts.get("slow", 1)) == 1 and not bench.on
	_rate = 1.0 - SLOW * smoothstep(0.0, 1.0, _slow) if free else 1.0
	dt *= _rate
	if not args.has("cam"):
		if map_view.visible:
			for e in [["ui_left", Vector2.LEFT], ["ui_right", Vector2.RIGHT], ["ui_up", Vector2.UP], ["ui_down", Vector2.DOWN]]:
				if Input.is_action_just_pressed(e[0]): map_view.move_sel(e[1])
			if Input.is_action_just_pressed("ui_accept") and map_view.sel >= 0: _spawn_at_lift(map_view.sel)
			if Input.is_action_just_pressed("ping"): map_view.pinguer_ici()
		if Input.is_action_just_pressed("lift") and not spect.on() and not menu.visible and not map_view.visible and not slalom.pris() and not bench.on: _ride()
		if Input.is_action_just_pressed("replace") and not spect.on() and skier.crash_t <= 0.0 and skier.grounded and not menu.visible and not map_view.visible and slalom.state != "count" and not bench.on: _replace_here()
		if bench.on:
			if Input.is_action_just_pressed("quit") or Input.is_action_just_pressed("map"): bench.stop(); _apply_options(); _restart(true); menu.open("options")
		elif spect.on() and not menu.visible and not map_view.visible and (Input.is_action_just_pressed("quit") or Input.is_action_just_pressed("ui_cancel")): spect.sort()
		elif Input.is_action_just_pressed("quit") or ((menu.visible or map_view.visible) and Input.is_action_just_pressed("ui_cancel")):
			if map_view.visible: _toggle_map(false)
			elif menu.page == "pause": _menu("resume")
			elif menu.visible and menu.page != "home": _menu("back")
			elif not menu.visible: _open_pause()
		if spect.on() and not menu.visible and not map_view.visible:
			if Input.is_action_just_pressed("left"): spect.suivant(-1)
			if Input.is_action_just_pressed("right"): spect.suivant(1)
			for x in ["map", "reset", "spectateur"]: if Input.is_action_just_pressed(x): spect.sort(); break
		elif Input.is_action_just_pressed("revoir") and not menu.visible and not map_view.visible and rejeu.entre(): return
		elif Input.is_action_just_pressed("spectateur") and not menu.visible and not map_view.visible and not bench.on and not slalom.pris(): _regarder()
		if Input.is_action_just_pressed("map") and not menu.visible and not bench.on: _toggle_map(not map_view.visible)
		if Input.is_action_just_pressed("reset") and not menu.visible and not map_view.visible and not bench.on: _restart()
		if Input.is_action_just_pressed("camera") and not menu.visible and not map_view.visible: cam_mode = (cam_mode + 1) % 3
		var frozen := menu.visible or map_view.visible or prepare.on
		var hold := frozen or slalom.state == "count" or spect.on(); _attend = hold
		var inp := {
			"steer": _steer_axis(dt), "tuck": Input.get_action_strength("tuck"),
			"brake": Input.get_action_strength("brake"), "push": Input.get_action_strength("tuck"), "jump": Input.is_action_pressed("jump") or Input.is_action_just_pressed("jump"),      # appuyé et relâché entre deux images (PC lent) : l'appui compte quand même
			 "grab2": Input.is_action_pressed("grab2"),
			"flip": _salto_axis() if not slalom.pris() else 0.0,
		}
		if bench.on: inp = bench.input()
		if not args.has("shot") and not hold:
			acc += dt
			while acc >= STEP:
				_p0 = [skier.pos, skier.yaw, skier.lean, skier.flip]
				station.avance = dt - acc + STEP; skier.step(STEP, inp); slalom.step(STEP, skier); acc -= STEP
			_track_run(dt)
			if slalom.perdu > 4.0: slalom.stop(); _slalom_libre(); _message("Slalom arrêté", 2.0)      # parti ailleurs : plus de portes à l'écran, tout le reste revient
		var porte := hold and reseau.ensemble() and _porte(dt)
		_sync_view(acc / STEP if not hold or porte else 1.0)
		if not frozen:
			slalom.frame(dt)
			if not args.has("shot"):
				crowd.update(dt, _foyer()); _traces_foule()
				if not spect.on(): _bump()
		var stick := Vector2(Input.get_joy_axis(0, JOY_AXIS_RIGHT_X), Input.get_joy_axis(0, JOY_AXIS_RIGHT_Y))
		if stick.length() > 0.2: look_off = look_off.lerp(Vector2(-stick.x * 2.4, -stick.y * 0.7), minf(1.0, dt * 6.0))
		else: _souris(dt)
		if Input.is_action_just_pressed("fullscreen"):
			var w := get_window()
			w.mode = Window.MODE_WINDOWED if w.mode == Window.MODE_FULLSCREEN or w.mode == Window.MODE_EXCLUSIVE_FULLSCREEN else Window.MODE_FULLSCREEN
		if Input.is_action_just_pressed("mute") and not menu.ecrit():
			audio.toggle_mute(); _message("Son coupé" if audio.muted else "", 1.2)
		rejeu.entend(skier.events)
		for ev in skier.events:
			if ev == "crash":
				run["falls"] = run.get("falls", 0) + 1
				if PARLANTES.any(func(c): return skier.crash_msg.begins_with(c)): _message(skier.crash_msg, 2.0)
				audio.crash(skier.crash_msg, skier.force); _puff(0.4 + 0.6 * skier.force)
			if ev == "trick": audio.play("whoosh", 0.45)
			if ev == "grab": audio.play("pole", 0.25)
			if ev == "jump": audio.play("jump", _loud(0.8))
			if ev == "jumped": _jumped(skier.jump_info)
			if ev == "railon": audio.play("metal", _loud(0.45), 1.15); _puff(0.12)
			if ev == "assis":
				audio.play("land", 0.22)
				if _neuf and not _tele_hint: _tele_hint = true; _tell("Espace : descendre du siège", 3.0)
			if ev == "railed": _railed(skier.rail_info)
			if ev == "metal": audio.play("metal", _loud(0.7))
			if ev == "land": _puff(0.5); vive.choc(clampf(-skier.compress * 1.3, 0.2, 1.0)); _creux_v -= 4.8 * clampf(-skier.compress, 0.0, 1.0)
			if ev == "thud": _puff(clampf(skier.thud / 10.0, 0.25, 0.8)); audio.play("land", clampf(skier.thud / 9.0, 0.3, 1.0))
			if ev == "stagger": audio.play("land", 0.35); _puff(0.3)
			if ev == "near": _near()
			if ev == "moguls": _moguls(skier.mogul_run)
			if ev == "crash": _brush = [0, 0.0]
			if ev == "branch": audio.play("branch", _loud(0.9) * (0.4 + 0.6 * skier.feuilles))
			if ev == "tree": audio.play("tree", 0.4 + 0.5 * skier.force); _shed(skier.shaken, 0.4 + 0.6 * skier.force)
			if ev == "bump": audio.play("rock" if skier.on_rock > 0 else "land", _loud(0.8))
			if ev == "rise": _puff(0.25)
			if ev == "land": audio.play("land", _loud(1.0))
		skier.events.clear()
		for n in slalom.sounds: audio.play(n, 0.8)
		slalom.sounds.clear()
		_whoosh_t -= dt
		if _whoosh_t <= 0.0 and skier.speed() > 11.0 and not frozen:
			var tn := forest.nearest(skier.pos.x, skier.pos.z, 3.2)
			if tn.i >= 0: audio.play("whoosh", _loud(0.6)); _whoosh_t = 0.35
		_objects(dt)
		if not hold and not porte: _edge(dt)
		if not args.has("side"):
			_update_body(dt)
			if not hold and not bench.on: rejeu.note(dt)
			if spect.on(): station.update(dt, camera.position); _ensemble(vrai); _vu_par = true      # les sièges d'abord : l'ami y est assis
			if spect.on(): spect.image(dt)
			if not essai.image(dt) and not spect.on():
				_update_camera(dt, false)
				if menu.visible and not menu.affiche() and not GameMenu.onglets(menu.page).is_empty(): camera.global_rotate(Vector3.UP, 0.42)      # réglages : le skieur passe à droite du texte, sans que la caméra se déplace
		masquage.suit(dt, spect.ami().vel if spect.on() else skier.vel)
		forest.see_through(camera.position, _foyer() + Vector3(0, 0.7, 0))
		_update_snow_fx()
		_update_hud(dt)
		if skier.plant < _plant_prev - 0.5: audio.play("pole", _loud(0.6))
		_plant_prev = skier.plant
		Mood.sea(_mood(), camera.position.y)
		audio.slow = _rate
		audio.update(dt, skier, frozen, station.lift_near, crowd.who, camera.position)
	if not _vu_par and (reseau.ensemble() or not (menu.visible and menu.page != "home") and not map_view.visible): station.update(dt / _rate if reseau.ensemble() else dt, camera.position)      # à plusieurs, les remontées ne s'arrêtent jamais
	var fs := clampf((skier.speed() - 6.0) / 22.0, 0.0, 1.0)
	flakes.global_position = camera.position + skier.vel * 0.45; flakes.speed_scale = _rate
	(flakes.draw_pass_1.surface_get_material(0) as ShaderMaterial).set_shader_parameter("vel", skier.vel)
	_shade(dt)
	flakes.amount_ratio = maxf(0.15 + 0.85 * fs, _frais)
	if not _vu_par: _ensemble(vrai)
	_habitue(vrai)
	_vu_par = false
	var hi := roundf(smoothstep(2100.0, 3150.0, v_pos.y) * 24.0) / 24.0      # par paliers : le ciel n'est repeint que lorsqu'il change
	if hi != _high: _high = hi; sky_mat.set_shader_parameter("high", hi)
	if _q.neige > 2:      # les nuages dérivent d'un degré par minute, par pas d'un pixel : bouger en continu ferait refaire les reflets du ciel à chaque image ; ils vont et viennent sur 15 degrés, leur lumière reste juste
		_vent_ciel += dt
		if _vent_ciel - _vent_vu > 2.0: _vent_vu = _vent_ciel; sky_mat.set_shader_parameter("derive", sin(_vent_ciel / 860.0) * 15.0 / 360.0)
	terrain.update(camera.position); rocks.suit(camera.position); voie.limite({} if spect.on() else chrono.vedette, Vector2(skier.pos.x, skier.pos.z), dt); voie.update(dt, _foyer())
	frames += 1
	if args.has("profil"): _profile()
	if args.has("mesure"): _mesure()
	if args.has("shot") and frames == int(args.get("frames", "8")):
		get_viewport().get_texture().get_image().save_png(args["shot"])
		print("capture : ", args["shot"])
		if args.has("stats"):
			print("STATS triangles %d, objets %d, image %.0f ms" % [RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME),
				RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), 1000.0 / maxf(0.01, Engine.get_frames_per_second())])
		get_tree().quit()

## --mesure : temps de rendu mesuré (carte graphique, processeur), médiane sur 9 images (--sans=rochers : sans cette famille)
var _mes := [[], []]
var _boot := 0.0
func _mesure() -> void:
	if frames == 4: aisance.mesure(true)
	if frames == 5 and args.has("sans"):
		var g := String(args["sans"])
		if g == "ombres": sun.shadow_enabled = false
		elif g == "ciel": env.background_mode = Environment.BG_COLOR
		elif g == "ssao": env.ssao_enabled = false
		elif g == "lueur": env.glow_enabled = false
		elif g == "falaises": get_tree().set_group("falaises", "visible", false)
		else: ({"terrain": terrain, "sapins": forest, "rochers": rocks, "station": station, "skieurs": crowd}[g] as Node3D).visible = false
	if frames < 10: return
	_mes[0].append(aisance.carte()); _mes[1].append(aisance.dessin() + RenderingServer.get_frame_setup_time_cpu())
	if _mes[0].size() == 9:
		_mes[0].sort(); _mes[1].sort(); print("PROFIL mesure : graphique %.1f ms, processeur %.2f ms, chargement %.1f s" % [_mes[0][4], _mes[1][4], _boot]); get_tree().quit()

## --profil : coût de chaque famille d'objets, en la masquant tour à tour
var _prof := {}
func _profile() -> void:
	var groups := {"rien": null, "terrain": terrain, "sapins": forest, "rochers": rocks, "station": station, "skieurs": crowd, "joueur": body, "traces": tracks}
	var k := (frames - 6) / 4
	if frames < 6: return
	if (frames - 6) % 4 == 3 and k < groups.size():
		_prof[groups.keys()[k]] = [RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)]
	if (frames - 6) % 4 == 0:
		for n in groups.values():
			if n: n.visible = true
		if k < groups.size() and groups.values()[k]: groups.values()[k].visible = false
	if k == groups.size():
		var t: Array = _prof["rien"]
		print("PROFIL total %d triangles, %d appels" % [t[0], t[1]])
		for g in _prof:
			if g != "rien": print("PROFIL   %-9s %8d triangles  %5d appels" % [g, t[0] - _prof[g][0], t[1] - _prof[g][1]])
		get_tree().quit()

# --------------------------------------------------------------- jeu
func _find_spawn() -> void:
	var f := features
	for l in f["lifts"]:
		var pts: Array = l["pts"]
		var a := Vector2(pts[0][0], pts[0][1])
		var b := Vector2(pts[-1][0], pts[-1][1])
		# OSM ne garantit pas le sens : le sommet est l'extrémité la plus haute
		if _ground(a.x, a.y) > _ground(b.x, b.y):
			var t := a; a = b; b = t
		if core.inside(b.x, b.y, 60.0): lifts.append({"name": l["name"], "top": b, "bottom": a})
	# départ : sommet du télésiège Mont-Blanc, sur Belvédère (vers Cachette) ; la piste Mont-Blanc part juste en dessous
	for l in lifts:
		if l.name == "Mont-Blanc":
			var st := _start_near(l.top, "Belvédère")
			spawn = st[0]
			spawn_yaw = st[1]

## point de départ sur la piste la plus proche d'un sommet, tourné vers l'aval : [position, cap]
func _start_near(top: Vector2, prefer := "") -> Array:
	# point dégagé d'une piste, à l'écart de la gare et du bord, d'où ça descend vraiment
	var bst := []; var bs := 1e9
	for p in features["pistes"]:
		if p.get("area", false) or p["diff"] == "park": continue
		var pts: Array = p["pts"]
		for k in pts.size() - 1:
			var a := Vector2(pts[k][0], pts[k][1]); var b := Vector2(pts[k + 1][0], pts[k + 1][1]); var ln := a.distance_to(b)
			if ln < 0.5 or minf(a.distance_to(top), b.distance_to(top)) > 200.0 + ln: continue
			var s := 0.0
			while s < ln:
				var c := a.lerp(b, s / ln); s += 5.0
				var dt := c.distance_to(top)
				if dt > 180.0 or not core.inside(c.x, c.y, 130.0) or mask.piste(c.x, c.y) < 0.8 or forest.nearest(c.x, c.y, 5.0).d < 4.0 or not station.hit(c, 5.0, core.height(c.x, c.y) + 1.0).is_empty(): continue
				var d := (b - a) / ln
				if core.height(a.x, a.y) < core.height(b.x, b.y): d = -d
				var drop := core.height(c.x, c.y) - core.height(c.x + d.x * 30.0, c.y + d.y * 30.0)
				var back := c - d * 7.0
				if drop < 2.0 or not station.hit(back, 2.0, core.height(back.x, back.y) + 3.0).is_empty(): continue
				var sc := dt - (60.0 if p["name"] == prefer else 0.0) + maxf(0.0, 35.0 - dt) * 3.0
				if sc < bs: bs = sc; bst = [Vector3(c.x, 0, c.y), atan2(d.x, d.y)]
	if not bst.is_empty(): return bst
	var best := []
	var bd := 140.0
	for p in features["pistes"]:
		if p.get("area", false): continue
		var pts: Array = p["pts"]
		for k in pts.size():
			var d := Vector2(pts[k][0], pts[k][1]).distance_to(top)
			if d > 140.0: continue
			if p["name"] == prefer: d -= 1000.0      # la piste demandée passe avant les autres
			if d < bd: bd = d; best = [pts, k]
	if best.is_empty():
		var n := core.normal(top.x, top.y, 6.0)
		var dn := Vector2(n.x, n.z).normalized()
		return [Vector3(top.x + dn.x * 22.0, 0, top.y + dn.y * 22.0), atan2(dn.x, dn.y)]
	var line: Array = best[0]
	var i: int = best[1]
	var here := Vector2(line[i][0], line[i][1])
	# sens de la descente : le voisin le plus bas
	var j := mini(i + 1, line.size() - 1)
	var q := maxi(i - 1, 0)
	if j == i or (q != i and core.height(line[q][0], line[q][1]) < core.height(line[j][0], line[j][1])): j = q
	var to := Vector2(line[j][0], line[j][1])
	return [Vector3(here.x, 0, here.y), atan2(to.x - here.x, to.y - here.y)]

# --------------------------------------------------------------- pilote automatique (tests)
## --route=Belvédère,Cachette : suit ces pistes depuis le départ ; sert aux captures et au testeur
var _route := PackedVector2Array()
var _route_i := 0

func _build_route(names: PackedStringArray) -> void:
	var cur := Vector2(spawn.x, spawn.z)
	for ni in names.size():
		var used := {}
		while true:
			# tronçon de cette piste qui passe au plus près de la position courante
			var bw := -1
			var bk := 0
			var bd := 120.0 if _route.is_empty() else 60.0
			for w in features["pistes"].size():
				var p: Dictionary = features["pistes"][w]
				if used.has(w) or p.get("area", false) or p["name"] != names[ni]: continue
				for k in p["pts"].size() - 1:
					var d := Vector2(p["pts"][k][0], p["pts"][k][1]).distance_to(cur)
					if d < bd: bd = d; bw = w; bk = k
			if bw < 0: break
			used[bw] = true
			var pts: Array = features["pistes"][bw]["pts"]
			var switched := false
			for k in range(bk, pts.size()):
				cur = Vector2(pts[k][0], pts[k][1])
				_route.append(cur)
				if ni + 1 < names.size() and _starts_here(names[ni + 1], cur):
					switched = true; break
			if switched: break

func _starts_here(piste: String, at: Vector2) -> bool:
	for p in features["pistes"]:
		if p["name"] == piste and not p.get("area", false) and Vector2(p["pts"][0][0], p["pts"][0][1]).distance_to(at) < 20.0: return true
	return false

func _pilot() -> Dictionary:
	if _route.is_empty():
		return {"steer": 0.0, "tuck": 0.0, "brake": 0.0, "push": 0.0, "jump": false}
	var here := Vector2(skier.pos.x, skier.pos.z)
	var sp := skier.speed()
	if args.has("slalom") and slalom.next < slalom.gates.size():
		# slalom : vise la porte suivante, en préparant déjà celle d'après
		var g: Dictionary = slalom.gates[slalom.next]
		var g2: Dictionary = slalom.gates[mini(slalom.next + 1, slalom.gates.size() - 1)]
		var dd: float = (g.c - here).dot(g.d)
		var aim: Vector2 = g.c + (g.c - g2.c).project(Vector2(-g.d.y, g.d.x)).limit_length(2.0) + g.d * 3.0
		if dd < 5.0: aim = aim.lerp(g2.c, 0.35)
		var er := wrapf(atan2(aim.x - here.x, aim.y - here.y) - atan2(skier.vel.x, skier.vel.z) if sp > 3.0 else 0.0, -PI, PI)
		var vm := float(args.get("vmax", "60")) / 3.6
		return {"steer": clampf(-er * 4.0, -1.0, 1.0), "tuck": 1.0 if absf(er) < 0.15 and sp < vm * 0.9 else 0.0, "brake": 0.6 if sp > vm else 0.0, "push": 1.0 if sp < 5.0 else 0.0, "jump": false}
	while _route_i < _route.size() - 1 and _route[_route_i].distance_to(here) < 9.0 + sp * 0.7: _route_i += 1
	var to := _route[_route_i] - here
	var e := wrapf(atan2(to.x, to.y) - skier.yaw, -PI, PI)
	var vmax := float(args.get("vmax", "60")) / 3.6
	return {"steer": clampf(-e * 2.5, -1.0, 1.0), "tuck": 1.0 if absf(e) < 0.2 and sp < vmax * 0.8 else 0.0,
		"brake": 1.0 if sp > vmax or (absf(e) > 0.7 and sp > 8.0) else 0.0, "push": 1.0 if sp < 5.0 else 0.0, "jump": false}

func _inputs() -> void:
	var keys := {"left": [KEY_LEFT, KEY_A, KEY_Q], "right": [KEY_RIGHT, KEY_D], "tuck": [KEY_UP, KEY_W, KEY_Z], "brake": [KEY_DOWN, KEY_S],
		"jump": [KEY_SPACE], "reset": [KEY_R], "replace": [KEY_T], "camera": [KEY_C], "quit": [KEY_ESCAPE], "map": [KEY_M], "mute": [KEY_N], "lift": [KEY_E], "grab2": [KEY_V], "spectateur": [KEY_F], "revoir": [KEY_B], "ping": [KEY_P], "fullscreen": [KEY_F11]}
	for act in keys:
		if not InputMap.has_action(act): InputMap.add_action(act, 0.15)
		for k in keys[act]:
			var e := InputEventKey.new()
			# direction : position des touches ; lettres (M, N, R, C) : ce qui est écrit dessus, AZERTY compris
			if act in ["left", "right", "tuck", "brake"]: e.physical_keycode = k
			else: e.keycode = k
			InputMap.action_add_event(act, e)
	var pads := {"left": [JOY_AXIS_LEFT_X, -1.0], "right": [JOY_AXIS_LEFT_X, 1.0], "tuck": [JOY_AXIS_TRIGGER_RIGHT, 1.0], "brake": [JOY_AXIS_TRIGGER_LEFT, 1.0]}
	for act in pads:
		var j := InputEventJoypadMotion.new(); j.axis = pads[act][0]; j.axis_value = pads[act][1]; InputMap.action_add_event(act, j)
	var b := InputEventJoypadButton.new(); b.button_index = JOY_BUTTON_A; InputMap.action_add_event("jump", b)
	for e in [["ui_accept", JOY_BUTTON_A], ["ui_cancel", JOY_BUTTON_B], ["quit", JOY_BUTTON_START], ["camera", JOY_BUTTON_Y], ["ping", JOY_BUTTON_Y], ["reset", JOY_BUTTON_X], ["map", JOY_BUTTON_BACK], ["brake", JOY_BUTTON_B], ["replace", JOY_BUTTON_LEFT_SHOULDER], ["lift", JOY_BUTTON_RIGHT_SHOULDER], ["grab2", JOY_BUTTON_RIGHT_STICK], ["revoir", JOY_BUTTON_DPAD_UP]]:
		var jb := InputEventJoypadButton.new(); jb.button_index = e[1]; InputMap.action_add_event(e[0], jb)

## vue de côté pour les captures
func _side_view() -> void:
	if args.has("side"):
		# --side=angle,distance,hauteur visée : tourne autour du skieur (0 = de face, 90 = sa gauche)
		var o := String(args["side"]).split(",")
		var ang := skier.yaw + deg_to_rad(float(o[0]))
		var dist := float(o[1]) if o.size() > 1 else 3.7
		var ty := float(o[2]) if o.size() > 2 else 0.8
		camera.position = skier.pos + Vector3(sin(ang), 0, cos(ang)) * dist + Vector3(0, ty + dist * 0.08, 0)
		camera.position.y = maxf(camera.position.y, _ground(camera.position.x, camera.position.z) + 0.4)
		camera.look_at(skier.pos + Vector3(0, ty, 0))

## objets touchés pendant cette image : bruit, neige, mouvement
## volume d'un petit bruit : il grandit avec la vitesse, comme la glisse
func _loud(top: float) -> float: return top * lerpf(0.15, 1.0, clampf(skier.speed() / 28.0, 0.0, 1.0))

func _objects(dt: float) -> void:
	for h in station.props.hits:
		match h[0]:
			"pole": audio.play("flex", 0.5 + 0.5 * h[1])
			"sign": audio.play("metal", 0.5 + 0.4 * h[1])
			"net": audio.play("net", 0.5 + 0.5 * h[1]); _puff(0.4)
			"young": audio.play("branch", 0.5 + 0.4 * h[1]); _puff(0.35)
	station.props.hits.clear()
	station.props.frame(dt, skier.pos); forest.passe(v_pos, skier.vel, dt); forest.frame(dt); _neige_branches()

## feuillage traversé : la neige des branches qu'il écarte tombe sur son passage
var _secoue: GPUParticles3D
func _neige_branches() -> void:
	var f := skier.feuilles if skier.speed() > 1.5 else 0.0
	if _secoue == null:
		if f < 0.03: return
		_secoue = _make_spray(); _secoue.one_shot = false; _secoue.explosiveness = 0.0; _secoue.amount = 520; _secoue.lifetime = 1.3; _secoue.local_coords = false; var m := _secoue.process_material as ParticleProcessMaterial
		m.spread = 70.0; m.direction = Vector3.DOWN; m.initial_velocity_min = 0.2; m.initial_velocity_max = 1.8; m.gravity = Vector3(0, -7.5, 0); m.scale_max = 1.5; m.emission_box_extents = Vector3(0.8, 0.8, 0.8); add_child(_secoue)
	_secoue.emitting = f > 0.03
	if _secoue.emitting: _secoue.global_position = v_pos + Vector3(0, 1.5, 0); _secoue.amount_ratio = clampf(f * (2.2 + 3.8 * _frais), 0.15 + 0.30 * _frais, 1.0)

## paquet de neige qui tombe des branches d'un sapin secoué
func _shed(i: int, force: float) -> void:
	if i < 0: return
	if shed == null:
		shed = _make_spray(); shed.one_shot = true; shed.explosiveness = 0.55; shed.amount = 420; shed.lifetime = 1.5
		var m := shed.process_material as ParticleProcessMaterial
		m.spread = 60.0; m.direction = Vector3.DOWN; m.initial_velocity_min = 0.2; m.initial_velocity_max = 1.6; m.gravity = Vector3(0, -7.0, 0); m.scale_max = 1.9
		add_child(shed)
	var h: float = forest.hs[i]; (shed.process_material as ParticleProcessMaterial).emission_box_extents = Vector3(h * 0.16, h * 0.12, h * 0.16)
	shed.global_position = Vector3(forest.xs[i], core.height(forest.xs[i], forest.zs[i]) + minf(h * 0.45, 4.5), forest.zs[i])
	shed.amount_ratio = clampf(force, 0.2, 1.0); shed.restart()

var shed: GPUParticles3D
var _vu := 1.0
var _pitch := 0.0
var _bos_moy := 0.35                # bosses : hauteur moyenne de la neige sur le passage, et direction moyenne de la descente
var _cap_moy := 0.0
var _lift := 0.0                 # skis posés sur les crêtes : ils ne traversent pas la bosse
func _bump() -> void:
	if skier.crash_t > 0.0 or not skier.assis.is_empty(): return      # assis sur un siège, personne ne le bouscule
	var dv := crowd.bump(skier.pos, skier.vel)
	if dv != Vector3.ZERO: skier.bumped(dv); audio.play("land", 0.6)

func _sync_view(u: float) -> void:
	_vu = u
	if _p0.is_empty() or u >= 1.0 or (_p0[0] as Vector3).distance_to(skier.pos) > 3.0: v_pos = skier.pos; v_yaw = skier.yaw; v_lean = skier.lean; v_flip = skier.flip
	else: v_pos = (_p0[0] as Vector3).lerp(skier.pos, u); v_yaw = lerp_angle(_p0[1], skier.yaw, u); v_lean = lerpf(_p0[2], skier.lean, u); v_flip = lerp_angle(_p0[3], skier.flip, u)

var _tour := 0.6                 # angle de la caméra autour du siège
var _tele_hint := false          # « Espace : descendre », une fois par partie
var _salto_reste := 0.0          # angle de salto affiché qui reste à effacer après la réception, dernier angle montré, et centre du pivot (1 : le corps, 0 : les skis)
var _salto_vu := 0.0
var _pivot := 1.0
var _tenu_av := true
func _update_body(dt: float) -> void:
	var goal := skier.normal; var assis := not skier.assis.is_empty(); var tenu := skier.grounded or skier.riding or assis
	if not tenu and skier.speed() > 3.0:                  # en l'air : skis dans le sens du vol
		# en l'air : skis dans le sens du vol sans jamais piquer du nez, puis à plat sur la neige où il va se poser ; ↑ et ↓ penchent les spatules
		var vd := skier.vel.normalized(); var h2 := Vector3(vd.x, 0.0, vd.z); var pique := clampf(atan2(vd.y, maxf(0.05, h2.length())), -0.35, 0.45); h2 = h2.normalized()
		goal = (Vector3.UP * cos(pique) - h2 * sin(pique)).slerp(skier.sol, 1.0 - smoothstep(0.18, 0.75, skier.eta))
		goal = goal.rotated(Vector3.UP.cross(h2).normalized(), skier.assiette * (-1.0 if skier.facing_back() else 1.0)) if h2 != Vector3.ZERO else goal
	_up = goal if dt >= 0.99 or _up.distance_squared_to(goal) < 1e-5 else _up.slerp(goal, 1.0 - exp(-dt * (18.0 if tenu else 9.0))).normalized()
	_air = move_toward(_air, 0.0 if tenu else 1.0, dt * (4.0 if not skier.riding else 9.0))
	var up := _up
	var vlean := -v_lean if skier.switch else v_lean              # en arrière, la gauche du corps est la droite de la course
	var yaw := v_yaw - signf(v_lean) * skier.over * 0.24        # en dérapage, les skis se mettent un peu en travers
	var fwd := Vector3(sin(yaw), 0, cos(yaw))
	fwd = (fwd - up * fwd.dot(up)).normalized()
	var left := up.cross(fwd)
	var b := Basis(left, up, fwd)
	var p := v_pos
	body.global_transform = Transform3D(b, p); body.tr_sit = smoothstep(0.0, 1.0, skier.assise)
	if absf(skier.equi) > 0.01 and skier.doll == null:            # en équilibre sur un rail ou un câble : le corps et les skis penchent autour de lui, quel que soit le sens des skis
		var ax := Vector3(skier.vel.x, 0, skier.vel.z).normalized() if skier.speed() > 0.2 and absf(skier.vel.x) + absf(skier.vel.z) > 0.1 else Vector3(fwd.x, 0, fwd.z).normalized(); body.global_transform = Transform3D(Basis(ax, skier.equi * 0.62) * b, p)
	if assis: var q := skier.pose_assise(_vu); station.nacelle.T = q[0]; body.global_transform = Transform3D(q[2], q[1]); _up = (q[2] as Basis).y
	var ct := lerpf(0.15, 0.36, clampf(skier.speed() / 20.0, 0.0, 1.0)) + skier.carve * 0.28 + maxf(0.0, -skier.compress) * 0.6 + maxf(0.0, skier.compress) * 0.5 + _air * 0.35 + skier.brake * 0.3 + (1.2 * skier.crash_t if skier.rising else 0.0) + skier.wobble * 0.3
	# bosses : les genoux montent sur la crête et se déplient dans le creux, le buste reste calme (SkierBody.bosse)
	var mog := core.bumpy(p.x, p.z) if skier.grounded and skier.crash_t <= 0.0 else 0.0
	var w_air := 0.0 if tenu else 1.0
	if skier.riding: ct += 0.30
	var ph := absf(skier.flip) / TAU; var fw := w_air if skier.flip_way != 0 or ph > 0.02 else 0.0; var land := w_air * (1.0 - smoothstep(0.16, 0.46, skier.eta)) if skier.big else 0.0
	var arch := fw * (0.0 if skier.reste else 1.0) * (1.0 - smoothstep(0.05, 0.20, ph)) * (1.0 if skier.flip_way < 0 else 0.35); var grp := fw * smoothstep(0.07, 0.24, ph) * (1.0 - smoothstep(0.66, 0.90, ph)) if not skier.reste else 0.0; grp = maxf(grp, 0.9 * w_air * skier.amorce); arch = maxf(arch, 0.9 * w_air * -skier.amorce); var open := maxf(land, fw * (smoothstep(0.74, 0.94, ph) if not skier.reste else 1.0)) * (1.0 - skier.grab)
	# réception : il s'enfonce dans ses jambes d'autant plus bas que le choc est fort, puis se redresse sans hâte (un ressort amorti, plus lent pour un gros choc)
	if dt >= 0.99 or skier.doll != null: _amorti = 0.0; _amorti_v = 0.0; skier.choc_vu = 0.0
	elif not tenu or skier.riding or assis: _amorti *= exp(-dt * 10.0); _amorti_v = 0.0; skier.choc_vu = 0.0
	elif skier.choc_vu > 0.0:
		var f := smoothstep(2.5, 15.0, skier.choc_vu); _amorti_w = lerpf(10.0, 6.0, f); _amorti_v = maxf(_amorti_v, f * _amorti_w * 2.3); skier.choc_vu = 0.0
	for i in 4: _amorti_v += (-_amorti_w * _amorti_w * _amorti - 1.7 * _amorti_w * _amorti_v) * minf(dt, 0.05) / 4.0; _amorti += _amorti_v * minf(dt, 0.05) / 4.0
	body.amorti = clampf(_amorti, -0.08, 1.0)
	var ks := minf(1.0, dt * 14.0)
	body.tr_arch = lerpf(body.tr_arch, arch, ks); body.tr_tuck = lerpf(body.tr_tuck, grp, ks); body.tr_open = lerpf(body.tr_open, open, minf(1.0, dt * 9.0))
	body.tr_spin = lerpf(body.tr_spin, clampf(skier.spin_v / 5.5, -1.0, 1.0) * w_air * (1.0 - 0.7 * land) * (0.35 if fw > 0.0 else 1.0) if skier.big else (-sin(skier.rail_side) if skier.riding else 0.0), minf(1.0, dt * 10.0))
	# la main va au ski en un quart de seconde ; une autre prise attend qu'elle l'ait lâché
	if body.tr_grab < 0.02: body.tr_kind = skier.grab_kind
	body.tr_grab = move_toward(body.tr_grab, skier.grab if body.tr_kind == skier.grab_kind else 0.0, dt * (4.2 if not tenu else 7.0))
	_switch_pose(dt, vlean)
	ct += 0.45 * maxf(grp, absf(body.tr_spin) * 0.6) + 0.25 * body.tr_grab - 0.55 * land - 0.5 * arch * w_air
	_cork = lerpf(_cork, clampf(skier.spin_v / 7.0, -1.0, 1.0) * 0.42 * w_air * smoothstep(0.15, 0.55, skier.eta) if skier.big else 0.0, minf(1.0, dt * 6.0))
	crouch += (clampf(ct, 0.0, 1.0) - crouch) * minf(1.0, dt * (30.0 if mog > 0.2 else (16.0 if skier.compress < -0.15 else 8.0)))
	var pitch := 0.0
	if mog > 0.05:                              # les skis suivent la neige, pas le corps
		var hd := Vector3(fwd.x, 0, fwd.z); var q0 := p - hd * 0.6; var q1 := p + hd * 0.6
		pitch = clampf(atan2(core.height(q1.x, q1.z) - core.height(q0.x, q0.z), 1.2) - asin(clampf(fwd.y, -1.0, 1.0)), -0.45, 0.45)
	var hb := core.bump(p.x, p.z); var champ := smoothstep(0.15, 0.6, mog) * smoothstep(1.5, 5.0, skier.speed()) * float(not skier.riding and not skier.switch)
	if dt >= 0.99 or mog < 0.05: _bos_moy = hb if mog > 0.05 else 0.35
	if dt >= 0.99: _cap_moy = v_yaw
	_bos_moy = lerpf(_bos_moy, hb, 1.0 - exp(-dt * 2.0)); _cap_moy = lerp_angle(_cap_moy, v_yaw, 1.0 - exp(-dt * 0.9))
	var tourne := smoothstep(0.06, 0.32, absf(v_lean)) * smoothstep(3.0, 8.0, skier.speed()) * float(tenu and not skier.riding and not skier.switch)
	body.virage = lerpf(body.virage, tourne, 1.0 - exp(-dt * (4.0 if tourne > body.virage else 0.55)))
	body.bosse = move_toward(body.bosse, champ, dt * 3.0); body.releve = lerpf(body.releve, clampf((hb - _bos_moy) * 0.80, -0.42, 0.30) * champ, minf(1.0, dt * 16.0))
	body.devers = lerpf(body.devers, asin(clampf(left.y, -1.0, 1.0)), minf(1.0, dt * 7.0))
	body.aplomb = lerpf(body.aplomb, -asin(clampf(fwd.y, -1.0, 1.0)), minf(1.0, dt * 10.0)); body.vallee = lerpf(body.vallee, clampf(wrapf(_cap_moy - v_yaw, -PI, PI), -0.8, 0.8) * 0.85, minf(1.0, dt * 8.0))
	_pitch = lerpf(_pitch, pitch, minf(1.0, dt * 25.0)); body.ski_pitch = _pitch
	var lift := 0.0
	if mog > 0.05:
		var hd2 := Vector2(fwd.x, fwd.z).normalized(); var side := Vector2(-hd2.y, hd2.x) * 0.13
		var tan_s := tan(asin(clampf(fwd.y, -1.0, 1.0)) + _pitch)
		for d: float in [-0.7, -0.35, 0.0, 0.35, 0.7, 0.95]:
			for sd: float in [-1.0, 1.0]:
				lift = maxf(lift, core.height(p.x + hd2.x * d + side.x * sd, p.z + hd2.y * d + side.y * sd) - p.y - tan_s * d)
	_lift = lerpf(_lift, minf(lift, 0.3), minf(1.0, dt * 40.0))
	if _lift > 0.002: body.global_position.y += _lift
	var heap := 0.0                             # talus de neige au pied des gros rochers : les skis passent dessus
	if skier.doll == null and not skier.riding and skier.assis.is_empty():
		for d: float in [-0.6, 0.0, 0.6]: heap = maxf(heap, rocks.heap(p.x + fwd.x * d, p.z + fwd.z * d) - p.y - fwd.y * d)
	if heap > _heap: _heap = lerpf(_heap, minf(heap, 1.6), minf(1.0, dt * 30.0))
	else: _heap = lerpf(_heap, heap, minf(1.0, dt * 14.0))
	if _heap > 0.002: body.global_position.y += _heap
	if menu.visible and menu.affiche(): body.global_position += up * 0.07      # écran d'accueil : skis entiers sur la neige
	if skier.grounded and skier.doll == null: body.global_position -= up * skier.sink; body.ski_pitch += (0.075 + 0.035 * skier.floaty if not skier.switch else -0.05) * skier.deep * smoothstep(1.0, 5.0, skier.speed())      # skis dans la poudre, spatules qui ressortent
	var poster := menu.affiche()
	if poster: crouch = 0.45
	# poudre accrochée : elle vient avec la neige profonde et les chutes, elle s'envole avec la vitesse
	var got := 0.55 if skier.crash_t > 0.0 else skier.deep * (0.35 + 0.5 * absf(skier.lean)) if skier.grounded else 0.0
	_snowy = move_toward(_snowy, maxf(got, 0.0), dt * (0.9 if got > _snowy else 0.03 + 0.004 * skier.speed())) if dt < 0.99 else 0.0
	body.weather(_snowy, smoothstep(5.0, 28.0, skier.speed()))
	body.neige = core; body.vite = skier.speed(); body.pas = dt; body.au_sol = tenu and not assis and not skier.riding and skier.doll == null
	if skier.speed() > 3.0: body.air = body.air.lerp(-(body.global_transform.basis.inverse() * skier.vel).normalized(), minf(1.0, dt * 8.0)).normalized()
	body.viv.frame(dt, skier, body.global_transform, -vlean, forest, core)
	if poster: body.viv.k = 0.0
	body.pose(crouch, 0.16 if poster else -vlean + (sin(skier.t * 9.0) * 0.30 * skier.wobble if body.viv.k < 0.5 else body.viv.roule * 0.16) + sin(skier.t * 21.0) * 0.012 * skier.tuck * smoothstep(26.0, 36.0, skier.speed()), skier.tuck, skier.t, skier.push, skier.brake, skier.plant, skier.plant_side, maxf(skier.wobble, 0.22 + 0.9 * smoothstep(0.1, 0.8, absf(skier.equi)) if skier.riding and not skier.rail.box else absf(skier.equi) * 0.8), _air)
	# salto et rotation désaxée tournent autour du centre du corps, pas des skis
	var salto := 0.0 if tenu else wrapf(-v_flip if skier._sw0 else v_flip, -PI, PI)
	if not tenu or dt >= 0.99 or skier.doll != null: _salto_reste = 0.0; _pivot = 1.0
	elif not _tenu_av: _salto_reste = _salto_vu      # posé avec un peu de tour en trop ou en moins : le corps finit de se redresser au lieu de se retrouver debout d'un coup (affichage seulement)
	_salto_reste = _salto_reste * exp(-dt * 13.0) if absf(_salto_reste) > 0.01 else 0.0; _pivot *= exp(-dt * 13.0) if tenu else 1.0; _tenu_av = tenu; salto += _salto_reste; _salto_vu = salto
	if skier.doll == null and (absf(salto) > 0.001 or absf(_cork) > 0.002 or _air > 0.01):
		var hd3 := Vector3(skier.vel.x, 0, skier.vel.z).normalized() if skier.speed() > 1.0 else Vector3(sin(yaw), 0, cos(yaw))
		var turn := Basis(Vector3.UP.cross(hd3), salto) * Basis(hd3, _cork) * Basis(Vector3.UP.cross(hd3), -absf(_cork) * 0.55)
		var c := body.global_transform.basis.y * body.com * (_pivot if _salto_reste != 0.0 else 1.0); var bt := body.global_transform
		body.global_transform = Transform3D(turn * bt.basis, bt.origin + c - turn * c + bt.basis.y * maxf(0.0, 0.92 - body.com) * _air * 0.7)
	_bas = 0.0
	if skier.doll != null:            # chute : le corps suit Ragdoll ; relevé : il revient en douceur à la pose debout
		var w := smoothstep(0.0, 0.10, skier.doll.t) if not skier.doll.renverse else 1.0
		if skier.rising: w = smoothstep(0.12, 1.0, skier.crash_t / Skier.RISE)
		body.pose_doll(skier.doll, _vu, w, skier.doll.released and not (skier.rising and skier.crash_t < 0.6 * Skier.RISE), dt)
		var bas := 0.24 * w * (1.0 - mask.piste(v_pos.x, v_pos.z)) * (1.0 - smoothstep(0.2, 0.9, v_pos.y - core.height(v_pos.x, v_pos.z))) if vive.actif else 0.0; body.global_position.y -= bas; _bas = bas      # couché dans le creux qu'il fait (neige_vive.gd), pas posé dessus ; ni sur un toit ni en l'air
		if body._off: for k in 2: (body.skis[k].get_child(0) as Node3D).global_position.y += bas * 0.95      # skis déchaussés : ils glissent presque en surface

	if not rejeu.on(): _souffle(dt, body.visible and cam_mode != 2)

## souffle visible dans le froid : à l'arrêt, sur le siège, après l'effort ; rien en Très légère. Sert aussi au rejeu, où « body » et « skier » sont ceux qu'on rejoue
func _souffle(dt: float, vu: bool) -> void:
	if _q.effets <= 0: buee.visible = false; return
	var bo := body.bouche(); if _t_soleil <= 0.0 and _q.neige < 3: _t_soleil = 0.4; _eclaire = forest.sunlit(v_pos + Vector3(0, 0.9, 0), sun.global_basis.z.normalized())
	_t_soleil -= dt; buee.image(dt, bo[0], bo[1], body.viv.expire if vu else 0.0, body.viv.effort, skier.vel, _eclaire * (1.0 - _shade_k))
var buee: Buee
var _t_soleil := 0.0

## en arrière : il regarde par-dessus l'épaule du côté où il tourne
var _heap := 0.0
var _amorti := 0.0               # flexion de réception : 0 debout .. 1 au plus bas
var _amorti_v := 0.0
var _amorti_w := 8.0
var _fp_off := 0.0               # vue subjective : écart entre le regard et le corps (le regard reste vers l'aval)
func _switch_pose(dt: float, vlean: float) -> void:
	var on := skier.facing_back() and skier.crash_t <= 0.0
	if on and body.tr_back < 0.1 and absf(skier.spin) > 1.0: body.tr_side = signf(skier.spin)      # la tête finit le tour commencé
	var want: float = signf(vlean) if on and absf(vlean) > 0.22 else signf(body.tr_side)
	body.tr_side = move_toward(body.tr_side, want, dt * 3.5); body.tr_back = move_toward(body.tr_back, 1.0 if on else 0.0, dt * 4.5) if dt < 0.99 else (1.0 if on else 0.0)

## du skieur vers la caméra : elle s'arrête devant le premier mur, et passe par-dessus une paroi basse
func _devant_les_murs(p: Vector3, target: Vector3) -> Vector3:
	var o := target - p; var d := Vector2(o.x, o.z).length(); var n := ceili(d / 0.7)
	for i in range(1, n + 1):
		var q := p + Vector3(o.x, 0, o.z) * (float(i) / n); var y := p.y + lerpf(1.3, o.y, float(i) / n)
		if not solids.wall(Vector2(q.x, q.z), 0.45, y - 0.35, y + 0.35).is_empty():
			var u := maxf(0.0, (i - 1.0) / n); return Vector3(p.x + o.x * u, maxf(p.y + lerpf(1.7, o.y, u), core.height(p.x + o.x * u, p.z + o.z * u) + 1.3), p.z + o.z * u)
	var c := solids.paroi(target.x, target.z)
	if c > target.y - 0.7 and c < target.y + 5.0: target.y = c + 0.7
	return target

const PLONGE := 28.0                   # la caméra ne regarde pas plus bas que cela (degrés), même dans le très raide
## la caméra derrière quelqu'un (nous, ou un ami qu'on regarde) : [où elle va, ce qu'elle vise]. Sapins, rochers, murs, plafonds et fortes pentes compris
func _derriere(p: Vector3, back: Vector3, dist: float, height: float, dt: float, snap: bool, leve := 0.0, montre := 0.0) -> Array:
	var target := Vector3.ZERO
	# un mur juste derrière : elle passe sur le côté, au lieu de finir au-dessus de sa tête
	var libre := _recul(p, back, dist, height); var but := 0.0
	if libre < (0.75 if absf(_cote) > 0.1 else 0.5):
		var mieux := libre + 0.12
		for a in ([0.7, 1.2, 1.7, 2.2] if _cote >= 0.0 else [-0.7, -1.2, -1.7, -2.2]) + ([-0.7, -1.2, -1.7, -2.2] if _cote >= 0.0 else [0.7, 1.2, 1.7, 2.2]):
			var l := _recul(p, back.rotated(Vector3.UP, a), dist, height)
			if l > mieux + 0.1: mieux = l; but = a
			if l >= 0.95: break
	_cote = but if snap else move_toward(_cote, lerpf(_cote, but, 1.0 - exp(-2.6 * dt)), 1.9 * dt); back = back.rotated(Vector3.UP, _cote)
	# un sapin derrière le skieur : la caméra se rapproche au lieu d'entrer dedans. En douceur, et moins s'il va vite : l'arbre est déjà passé (tests/camera_foret.gd) ; un rocher ou un mur l'arrête aussitôt
	var haut := height; var recul := 1.0; var dur := 1.0; var dur_vu := false      # plus près, elle descend et vise plus court : le skieur n'est jamais coupé en bas de l'image
	for q in [1.0, 0.72, 0.48, 0.3]:
		target = p - back * dist * q; recul = q; height = haut * lerpf(0.62, 1.0, (q - 0.3) / 0.7)
		var rk := rocks.nearest(target.x, target.z, 6.0)
		if not ((rk.i < 0 or rk.d > rk.rad * 1.5 + 0.6 or height > rocks.hs[rk.i] + 1.0) and station.hit(Vector2(target.x, target.z), 0.6, p.y + height).is_empty() and rocks.probe(Vector3(target.x, p.y + height, target.z), 0.5) == Vector3.ZERO): continue
		if not dur_vu: dur = q; dur_vu = true
		var tr := forest.nearest(target.x, target.z, 3.0)
		if tr.i < 0 or tr.d > 1.2 + forest.hs[tr.i] * 0.13: break
	if not dur_vu: dur = 0.3
	if snap: _serre = recul; _serre_t = 0.0
	else:
		_serre_t = 0.45 if recul < _serre - 0.02 else _serre_t - dt      # l'arbre passé, elle attend un peu avant de reculer : elle ne pompe pas d'un arbre à l'autre
		var va := Vector2(p.x - _serre_p.x, p.z - _serre_p.z).length() / maxf(dt, 0.001)
		if recul < _serre: _serre = lerpf(_serre, recul, 1.0 - exp(-lerpf(3.5, 1.1, smoothstep(3.0, 13.0, va)) * dt))
		elif _serre_t <= 0.0: _serre = lerpf(_serre, recul, 1.0 - exp(-1.3 * dt))
	_serre_p = p; recul = minf(_serre, dur)
	target = p - back * dist * recul; height = haut * lerpf(0.62, 1.0, (recul - 0.3) / 0.7)
	_pres = recul if snap else lerpf(_pres, recul, 1.0 - exp(-5.0 * dt))
	# pente raide : la caméra prend de la hauteur et plonge vers le bas, on voit où l'on va tomber
	var gr := (core.height(p.x - back.x * 5.0, p.z - back.z * 5.0) - core.height(p.x + back.x * 22.0, p.z + back.z * 22.0)) / 27.0
	var st := clampf(gr - 0.25, 0.0, 0.7) * (1.0 - 0.7 * montre)
	_steep = st if snap else lerpf(_steep, st, 1.0 - exp(-2.2 * dt))
	height += _steep * 2.6; var vide := int(args.get("vide", 1)) > 0      # --vide=0 : comme avant le 2027-01-02, pour comparer
	target.y = maxf(p.y + height + leve * -3.0, core.height(target.x, target.z) + 1.3 + (_steep * 0.5 if vide else 0.0))
	var ciel := minf(solids.plafond(p.x, p.z, p.y + 1.2), solids.plafond(target.x, target.z, p.y + 1.2)) - 1.1      # sous la coque d'une gare : la caméra se baisse au lieu d'entrer dedans
	if ciel < target.y: target.y = maxf(ciel, core.height(target.x, target.z) + 1.3)
	if core.sous: target = tunnel.camera(target, p)
	# mais pas autant que la pente : regardée dans son axe, une pente à 40 degrés paraît plate. L'horizon reste en haut de l'image, et la neige s'enfuit dessous (PLONGE)
	var vise := 1.0 - _steep * 6.5
	if vide:
		var d := Vector2(target.x - p.x, target.z - p.z).length(); var sous := target.y + leve * 3.0 - p.y
		var bas := maxf(deg_to_rad(PLONGE), atan2(sous, d) - deg_to_rad(camera.fov * 0.5 - 7.0))      # les skis ne sortent jamais par le bas de l'image
		vise = lerpf(vise, maxf(vise, sous - (d + 5.0 * _pres) * tan(bas)), smoothstep(0.03, 0.2, _steep))
	return [_devant_les_murs(p, target), p + back * 5.0 * _pres + Vector3(0, vise + leve * 3.0, 0)]

## quelle part du recul voulu est libre de murs, 0 à 1
var _cote := 0.0                       # de combien la caméra s'est écartée d'un mur (rad)
var _pres := 1.0                       # à quel point elle s'est rapprochée, en douceur
var _serre := 1.0                      # la même chose, pour les seuls arbres
var _serre_t := 0.0
var _serre_p := Vector3.ZERO
var _sw_vu := false
var _pose := true                      # à l'arrêt, sans avoir tourné sur place depuis
func _recul(p: Vector3, back: Vector3, dist: float, height: float) -> float:
	var n := ceili(dist / 0.7)
	for i in range(1, n + 1):
		var u := float(i) / n; var q := p - back * dist * u; var y := p.y + lerpf(1.3, height, u)
		if not solids.wall(Vector2(q.x, q.z), 0.45, y - 0.35, y + 0.35).is_empty(): return (i - 1.0) / n
	return 1.0

var _creux := 0.0                      # la caméra encaisse la réception avec les jambes du skieur : elle s'enfonce (15 cm au plus), puis remonte (m)
var _creux_v := 0.0
func _update_camera(dt: float, snap: bool) -> void:
	var p := v_pos
	if skier.grounded and cam_mode != 2: p.y -= core.bump(p.x, p.z) * 0.8      # la caméra ne saute pas à chaque bosse
	if menu.affiche():      # affiche : skieur de trois quarts, soleil et vallée derrière lui
		body.set_first_person(false)
		for h in hands: h.visible = false
		var a := deg_to_rad(Mood.M[_mood()].az + 34.0); var to := Vector3(sin(a), 0, -cos(a)); var rt := Vector3(-to.z, 0, to.x)
		skier.yaw = atan2(-to.x, -to.z) - 0.75; v_yaw = skier.yaw
		camera.fov = 46.0; camera.position = p - to * 4.4 - rt * 1.15 + Vector3(0, 0.95, 0)
		camera.position.y = maxf(camera.position.y, core.height(camera.position.x, camera.position.z) + 0.5)
		camera.look_at(camera.position + to * 10.0 + Vector3(0, 1.0, 0)); _cam_off = camera.position - p; return
	var head := Vector3(sin(v_yaw), 0, cos(v_yaw)) * (-1.0 if skier.switch else 1.0)
	if skier._stand: head = cam_dir                                # il se retourne sur place : la caméra ne bouge pas
	var sp := skier.speed()
	var want := head
	if sp > 2.5: want = Vector3(skier.vel.x, 0, skier.vel.z).normalized().lerp(head, 0.3 if skier.grounded else 0.0).normalized()
	var suit := maxf(smoothstep(0.8, 3.0, sp), 1.0 if absf(_steer) > 0.1 or skier.switch != _sw_vu or skier.crash_t > 0.0 or not skier.grounded else 0.0)      # à l'arrêt, skis en travers : elle garde la route qu'on suivait au lieu de regarder à côté ; elle ne tourne que si on tourne
	if suit > 0.5: _sw_vu = skier.switch
	if sp > 3.0: _pose = true
	elif suit >= 1.0 and absf(_steer) > 0.1: _pose = false
	if sp < 0.8 and suit < 0.5 and _pose and not snap:      # arrêté sans avoir tourné depuis : elle glisse doucement vers le bas de la pente, là où l'on va repartir
		var g := Vector3(core.height(p.x - 8.0, p.z) - core.height(p.x + 8.0, p.z), 0, core.height(p.x, p.z - 8.0) - core.height(p.x, p.z + 8.0)) / 16.0
		if g.length() > 0.08: want = g.normalized(); suit = 0.32
	cam_dir = want if snap else cam_dir.lerp(want, minf(1.0, dt * (2.5 - 1.4 * body.bosse) * suit)).normalized()      # dans les bosses les skis battent de gauche à droite sous lui : elle regarde la descente
	cam_dir = cam_dir.normalized()
	var target: Vector3
	var look: Vector3
	body.set_first_person(cam_mode == 2 and skier.crash_t <= 0.0)
	if hands.is_empty():
		for nm in ["g", "d"]:      # les vrais gants, manches et bâtons du skieur (tools/bake_mains.gd)
			var h := MeshInstance3D.new(); h.mesh = load("res://models/main_%s.res" % nm); body.dress_hand(h); h.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; camera.add_child(h); hands.append(h)
	for i in 2:                               # deux mains symétriques devant soi : elles vivent avec la vitesse, les virages et l'élan
		var sd := -1.0 if i == 0 else 1.0; var h: Node3D = hands[i]; h.visible = cam_mode == 2 and skier.crash_t <= 0.0
		var bob := sin(skier.t * 9.0 + i * 1.3) * 0.004 * minf(1.0, sp / 12.0)
		h.position = Vector3(sd * (0.36 - 0.10 * skier.tuck) + v_lean * 0.05, -0.31 + bob + sd * v_lean * 0.10 + 0.06 * _air, -0.56 - 0.06 * skier.tuck)
		h.rotation = Vector3(-0.42, PI + sd * 0.20, v_lean * 0.25)
	camera.near = 0.04 if cam_mode == 2 else 0.3
	if cam_mode == 2:
		# aux yeux du skieur : suit la tête (flexion, inclinaison), vibre avec la vitesse
		var eye := body.eye_position()
		var shake := smoothstep(8.0, 30.0, sp) * 0.007 * (1.0 if skier.grounded else 0.0)
		var bb0 := body.global_transform.basis
		if menu.opts.shake: eye += (bb0.y * sin(skier.t * 31.0) + bb0.x * 0.6 * sin(skier.t * 23.0 + 1.0)) * shake
		# regard le long de la pente, un peu vers le bas (spatules en bas de l'écran), roulis modéré dans les virages
		var bb := body.global_transform.basis
		var turned := PI * signf(body.tr_side) if (skier.facing_back() or skier._stand) and skier.crash_t <= 0.0 else 0.0
		if skier._stand: turned = wrapf(skier._stand_to - v_yaw, -PI, PI)
		elif absf(_fp_off) > 2.5 and absf(turned) > 2.5: _fp_off = absf(_fp_off) * signf(turned)
		_fp_off = turned if snap or skier._stand else lerpf(_fp_off, turned, 1.0 - exp(-9.0 * dt))
		var fwd := bb.z.normalized().rotated(bb.y.normalized(), _fp_off + body.vallee * body.bosse)      # dans les bosses, les yeux restent vers la vallée
		eye += fwd * 0.12 * (1.0 - cos(_fp_off))                       # en arrière, penché par-dessus l'épaule : le pantalon sort du champ
		var upv := bb.y.normalized()
		var tilt := bb.x * (-v_lean * 0.3) * cos(_fp_off)
		eye.y = maxf(eye.y, core.height(eye.x, eye.z) + 0.16)      # la tête dans la poudreuse, on voyait la montagne par en dessous
		cam_pos = eye
		camera.position = eye
		var gz := fwd.rotated(Vector3.UP, look_off.x)
		camera.look_at(eye + gz * 10.0 - upv * (5.1 - 2.3 * body.tr_sit - look_off.y * 9.0), (Vector3.UP * 0.6 * (1.0 - smoothstep(0.0, 0.5, absf(wrapf(v_flip, -PI, PI)))) + upv * 0.4 + tilt).normalized())
		camera.fov = lerpf(camera.fov, 86.0 + minf(8.0, sp * 0.25), 1.0 if snap else minf(1.0, dt * 2.0))
		return
	elif not skier.assis.is_empty():                              # sur le siège : du côté opposé aux pylônes ; de trois quarts arrière, ou de trois quarts avant quand des passagers le cacheraient, droit derrière et basse près des gares, pour passer sous la coque avec lui
		var sg := skier.assis; var gare := maxf(1.0 - smoothstep(4.0, 16.0, sg.s), smoothstep(sg.l.half - 22.0, sg.l.half - 11.0, sg.s)); var but := 0.3 if sg.s > sg.l.half - 34.0 or sg.s < 8.0 else (2.25 if (station.occupe(sg.i, sg.l, sg.s) > 0 or station.prise(sg.l, sg.i)) and sg.x > -0.7 * (sg.l.places - 1) * 0.5 else 1.12)
		if sg.t < 0.1: _tour = 0.3
		_tour = but if snap else _tour + (but - _tour) * minf(1.0, dt * 0.9)
		var fs := Vector3(sin(skier.assis.yaw), 0, cos(skier.assis.yaw)); var out := (-fs).rotated(Vector3.UP, _tour + look_off.x); var d := (3.9 if cam_mode == 0 else 9.0) * cam_zoom; var up := lerpf(2.0 if cam_mode == 0 else 3.6, 1.5, gare) + look_off.y * -3.0; d = lerpf(d, minf(d, 3.6), gare)
		for q in [1.0, 0.8, 0.62, 0.5]:                            # un sapin de la lisière, un pylône : on se rapproche
			target = p + out * d * q + Vector3(0, up, 0); var tr := forest.nearest(target.x, target.z, 4.0)
			if (tr.i < 0 or tr.d > 1.0 + forest.hs[tr.i] * 0.13 or target.y > core.height(target.x, target.z) + forest.hs[tr.i] + 0.5) and station.hit(Vector2(target.x, target.z), 0.9, target.y).is_empty(): break
		target.y = maxf(target.y, core.height(target.x, target.z) + 1.3); look = p + fs * (0.45 + 0.9 * cos(_tour)) + Vector3(0, 0.62, 0); _steep = lerpf(_steep, 0.0, minf(1.0, dt * 2.0))
	else:
		var fast := smoothstep(10.0, 26.0, sp)               # plus ça va vite, plus la caméra descend
		var far: Array = [[0.62, 0.70], [0.80, 0.85], [1.0, 1.0]][clampi(int(args.get("camd", menu.opts.get("cam", 0))), 0, 2)]; var dist := ((6.6 - 0.5 * fast) * float(far[0]) if cam_mode == 0 else 16.0) * cam_zoom
		var height := ((4.0 - 1.1 * fast) * float(far[1]) if cam_mode == 0 else 9.6) * cam_zoom
		dist *= 1.0 - 0.26 * _show; height *= 1.0 - 0.55 * _show      # figure : la caméra descend, le skieur se découpe sur le ciel
		var back := cam_dir.rotated(Vector3.UP, look_off.x + 0.42 * _show * smoothstep(0.1, 0.6, skier.eta))
		var pl := _derriere(p, back, dist, height, dt, snap, look_off.y, _show); target = pl[0]; look = pl[1]
	var k := 1.0 if snap else minf(1.0, dt * (30.0 if cam_mode == 2 else 6.0))
	k = 1.0 if snap else 1.0 - exp(-6.0 * dt)
	_cam_off = _cam_off.lerp(target - p, k)
	cam_pos = p + _cam_off
	cam_pos.y = maxf(cam_pos.y, core.height(cam_pos.x, cam_pos.z) + 1.2)
	_look_off3 = look - p if snap else _look_off3.lerp(look - p, 1.0 - exp(-10.0 * dt))
	cam_look = p + _look_off3
	_creux_v += (-160.0 * _creux - 15.0 * _creux_v) * dt; _creux += _creux_v * dt
	if snap or not menu.opts.shake: _creux = 0.0; _creux_v = 0.0
	camera.position = cam_pos + Vector3.UP * _creux
	camera.look_at(cam_look)
	var sh := smoothstep(21.0, 36.0, sp) * (1.0 if skier.grounded else 0.2)
	if sh > 0.0 and not snap and menu.opts.shake: camera.rotate_object_local(Vector3.RIGHT, sin(skier.t * 47.0) * 0.0022 * sh); camera.rotate_object_local(Vector3.UP, sin(skier.t * 39.0 + 1.0) * 0.0016 * sh)
	camera.fov = lerpf(camera.fov, 62.0 + minf(22.0, sp * 0.62) + _steep * 8.0, 1.0 if snap else minf(1.0, dt * 2.0))

# --------------------------------------------------------------- neige : traces et gerbes
func _make_spray() -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.amount = 1600; p.lifetime = 0.62; p.local_coords = false; p.emitting = false
	p.visibility_aabb = AABB(Vector3(-25, -10, -25), Vector3(50, 20, 50))
	var m := ParticleProcessMaterial.new()
	m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX; m.emission_box_extents = Vector3(0.12, 0.03, 0.7)
	m.direction = Vector3(0, 1, 0); m.spread = 15.0
	m.initial_velocity_min = 1.5; m.initial_velocity_max = 5.5
	m.gravity = Vector3(0, -8.5, 0); m.damping_min = 1.0; m.damping_max = 2.5
	m.angle_min = 0.0; m.angle_max = 360.0; m.angular_velocity_min = -400.0; m.angular_velocity_max = 400.0
	m.scale_min = 0.35; m.scale_max = 1.15
	var c := Curve.new(); c.add_point(Vector2(0, 1)); c.add_point(Vector2(0.55, 0.75)); c.add_point(Vector2(1, 0))      # les éclats rétrécissent : rien de flou ni de transparent
	var ct := CurveTexture.new(); ct.curve = c; m.scale_curve = ct
	p.process_material = m
	p.transform_align = GPUParticles3D.TRANSFORM_ALIGN_Z_BILLBOARD_Y_TO_VELOCITY
	var arr := []; arr.resize(Mesh.ARRAY_MAX); arr[Mesh.ARRAY_VERTEX] = PackedVector3Array([Vector3(-0.022, -0.05, 0), Vector3(0.006, 0.085, 0), Vector3(0.026, -0.035, 0)]); arr[Mesh.ARRAY_NORMAL] = PackedVector3Array([Vector3.UP, Vector3.UP, Vector3.UP])
	var q := ArrayMesh.new(); q.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	var sm := ShaderMaterial.new(); sm.shader = load("res://shaders/spray.gdshader"); sm.set_shader_parameter("sun_core", Annexe.tex("sun_core")); q.surface_set_material(0, sm); p.draw_pass_1 = q
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return p

## nuage de poudreuse : quelques dizaines de bouffées qui grandissent et se dissipent
func _make_cloud() -> GPUParticles3D:
	var p := GPUParticles3D.new(); p.amount = 150; p.lifetime = 1.7; p.local_coords = false; p.emitting = false
	p.visibility_aabb = AABB(Vector3(-40, -15, -40), Vector3(80, 35, 80)); p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.transform_align = GPUParticles3D.TRANSFORM_ALIGN_Z_BILLBOARD
	var m := ParticleProcessMaterial.new(); m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX; m.emission_box_extents = Vector3(0.3, 0.05, 0.5)
	m.spread = 22.0; m.gravity = Vector3(0, -1.2, 0); m.damping_min = 2.0; m.damping_max = 4.0; m.scale_min = 0.7; m.scale_max = 1.3
	var c := Curve.new(); c.max_value = 4.0; c.add_point(Vector2(0, 0.6)); c.add_point(Vector2(0.35, 2.1)); c.add_point(Vector2(1, 3.4)); var ct := CurveTexture.new(); ct.curve = c; m.scale_curve = ct
	var g := Gradient.new(); g.set_color(0, Color(1, 1, 1, 0.0)); g.set_color(1, Color(1, 1, 1, 0.0)); g.add_point(0.10, Color(1, 1, 1, 0.55)); g.add_point(0.45, Color(1, 1, 1, 0.30)); var gt := GradientTexture1D.new(); gt.gradient = g; m.color_ramp = gt
	p.process_material = m; var arr := []; arr.resize(Mesh.ARRAY_MAX); var v := PackedVector3Array(); var u := PackedVector2Array()      # octogone : un cinquième de surface en moins que le carré, le dessin est rond
	for i in 8:
		for k in [-1, i + 1, i]: var c8 := Vector2.ZERO if k < 0 else Vector2.from_angle((k + 0.5) * TAU / 8.0) * 0.5412; v.append(Vector3(c8.x, c8.y, 0)); u.append(Vector2(0.5 + c8.x, 0.5 - c8.y))
	arr[Mesh.ARRAY_VERTEX] = v; arr[Mesh.ARRAY_TEX_UV] = u; var q := ArrayMesh.new(); q.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	var sm := ShaderMaterial.new(); sm.shader = load("res://shaders/nuage.gdshader"); sm.set_shader_parameter("volute", load("res://data/volute.png")); sm.set_shader_parameter("core_h", core.texture); sm.set_shader_parameter("sun_core", Annexe.tex("sun_core")); q.surface_set_material(0, sm); p.draw_pass_1 = q
	return p

## ombre légère du panache sur la neige : c'est elle qui le pose dans la pente. Une traînée en travées inégales, jamais un rond
var boules: Boulettes
var _ombre_f := 0.0
func _ombre_fx(f: float, ob: Basis, out: float, dt: float) -> void:
	_ombre_f = lerpf(_ombre_f, f * _clear * (1.0 - _shade_k) if _q.effets > 1 else 0.0, minf(1.0, dt * 5.0)); terrain.panache[1] = 0.0
	var v := Vector3(skier.vel.x, 0, skier.vel.z); if _ombre_f < 0.03 or v.length() < 1.0: return
	v = v.normalized(); var y := ob.y; var z := (v - y * v.dot(y)).normalized(); var s := sun.global_basis.z; var o := v_pos - z * 2.9 - ob.x * out * 0.75 - Vector3(s.x, 0, s.z) / maxf(s.y, 0.25) * 0.5
	terrain.panache = [Transform3D(Basis(y.cross(-z), y, -z), o), 0.40 * _ombre_f]

## jet de poudreuse : paquets denses, étirés dans le sens du vol, qui s'effilochent en retombant
var _mat_jet: ShaderMaterial
var _mat_gerbe: ShaderMaterial          # celle des snowboardeurs (crowd.gd)
func _make_jet() -> GPUParticles3D:
	var p := GPUParticles3D.new(); p.amount = 300; p.lifetime = 0.8; p.local_coords = false; p.emitting = false; p.randomness = 0.3
	p.visibility_aabb = AABB(Vector3(-25, -10, -25), Vector3(50, 25, 50)); p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; p.transform_align = GPUParticles3D.TRANSFORM_ALIGN_Y_TO_VELOCITY
	var m := ParticleProcessMaterial.new(); m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX; m.emission_box_extents = Vector3(0.12, 0.02, 0.4); m.gravity = Vector3(0, -6.0, 0); m.damping_min = 1.5; m.damping_max = 4.0; m.scale_min = 0.6; m.scale_max = 1.25
	var c := Curve.new(); c.max_value = 3.0; c.add_point(Vector2(0, 0.35)); c.add_point(Vector2(0.25, 1.0)); c.add_point(Vector2(1, 2.1)); var ct := CurveTexture.new(); ct.curve = c; m.scale_curve = ct
	var g := Gradient.new(); g.set_color(0, Color(1, 1, 1, 1)); g.set_color(1, Color(1, 1, 1, 0)); var gt := GradientTexture1D.new(); gt.gradient = g; m.color_ramp = gt; p.process_material = m
	var arr := []; arr.resize(Mesh.ARRAY_MAX); var v := PackedVector3Array(); var u := PackedVector2Array()
	for i in 8:
		for k in [-1, i + 1, i]: var c8 := Vector2.ZERO if k < 0 else Vector2.from_angle((k + 0.5) * TAU / 8.0) * 0.5412; v.append(Vector3(c8.x * 0.30, c8.y * 0.44, 0)); u.append(Vector2(0.5 + c8.x, 0.5 - c8.y))
	arr[Mesh.ARRAY_VERTEX] = v; arr[Mesh.ARRAY_TEX_UV] = u; var q := ArrayMesh.new(); q.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	_mat_jet = ShaderMaterial.new(); _mat_jet.shader = load("res://shaders/jet.gdshader"); _mat_jet.set_shader_parameter("volute", load("res://data/volute.png")); _mat_jet.set_shader_parameter("sun_core", Annexe.tex("sun_core")); q.surface_set_material(0, _mat_jet); p.draw_pass_1 = q
	return p

func _jet_fx(on: bool, ob: Basis, out: float, turn: float) -> void:
	turn = maxf(turn, vive._choc); var sp := skier.speed(); var e := _profond() * smoothstep(1.5, 9.0, sp) if on else 0.0
	var pi := (1.0 - _profond()) * smoothstep(6.0, 15.0, sp) * smoothstep(0.35, 0.85, turn) * (1.0 - clampf(e * 2.0, 0.0, 1.0)) if on and skier.doll == null else 0.0      # piste damée : un éventail bas et court sous la carre, dès qu'elle mord
	e = maxf(e, pi); jet.emitting = e > 0.05
	if not jet.emitting: return
	_mat_jet.set_shader_parameter("clear_sky", _clear); _mat_jet.set_shader_parameter("dame", pi); jet.amount_ratio = clampf(e * (0.34 + 0.66 * turn), 0.05, 1.0) * _fournies
	var ext := (body.skis[0].global_position + body.skis[1].global_position) * 0.5 - ob.x * out * (0.16 * turn); var pm := jet.process_material as ParticleProcessMaterial      # tout droit, aux deux tibias ; en virage, sous le ski extérieur
	jet.global_transform = Transform3D(ob, ext + ob.z * lerpf(0.22, -0.05, turn) + Vector3(0, skier.sink * 0.8, 0)); pm.emission_box_extents = Vector3(0.20 - 0.08 * turn, 0.03, 0.10 + 0.45 * turn)
	pm.direction = (ob.inverse() * ((-ob.x * out * (0.15 + 1.0 * turn) + Vector3(0, 0.75 + 0.25 * turn, 0)).normalized() + skier.vel * (0.035 + 0.03 * turn))).normalized(); pm.spread = 34.0 - 16.0 * turn + (30.0 * turn if out == 0.0 else 0.0)
	pm.initial_velocity_min = 0.5 + sp * (0.05 + 0.08 * turn); pm.initial_velocity_max = 1.1 + sp * (0.09 + 0.30 * turn); pm.scale_min = 0.45 + 0.25 * turn; pm.scale_max = 0.85 + 0.65 * turn
	if pi > 0.0: pm.direction = (ob.inverse() * (-ob.x * out + Vector3(0, 0.34, 0) + skier.vel * 0.02).normalized()).normalized(); pm.spread = lerpf(pm.spread, 13.0, pi); pm.initial_velocity_max *= lerpf(1.0, 0.72, pi); pm.scale_min *= lerpf(1.0, 0.65, pi); pm.scale_max *= lerpf(1.0, 0.85, pi)

## poudreuse : la neige jaillit du virage par-dessus l'épaule, une étrave s'ouvre devant les tibias, un nuage reste dans l'air
var _clear := 1.0
var _thick := 1.0
## poudreuse sous le skieur ; pendant une chute, seulement tant que le corps laboure la neige
var _laboure := 0.0
func _profond() -> float: return skier.deep if skier.doll == null else _laboure

func _powder_fx(on: bool, ob: Basis, out: float) -> void:
	var sp := skier.speed(); var e := _profond() * smoothstep(3.0, 13.0, sp) if on else 0.0
	var turn := clampf(skier.carve * 1.25 + skier.skid * 0.8 + skier.brake * 0.5, 0.0, 1.0) if skier.doll == null else 0.8
	if on: _clear = lerpf(_clear, forest.sunlit(v_pos + Vector3(0, 0.8, 0), sun.global_basis.z), 0.12)      # sur la piste aussi, sinon la gerbe y garde l'ombre de la dernière forêt
	plume.emitting = e > 0.05; cloud.emitting = e > 0.05; _jet_fx(on, ob, out, turn)
	var dt := clampf(get_process_delta_time(), 0.004, 0.05) * (rejeu._vit if rejeu != null and rejeu.on() else 1.0); _ombre_fx(e * turn, ob, out, dt)      # au ralenti du rejeu, elles ralentissent aussi
	if _q.effets > 1: boules.suit(v_pos - ob.x * out * 0.35, -ob.x * out, skier.vel, e * turn if out != 0.0 else 0.0, dt)
	if e <= 0.05: return
	plume.amount_ratio = clampf(e * (0.22 + 0.78 * turn), 0.05, 1.0) * _fournies; cloud.amount_ratio = clampf(e * (0.22 + 0.33 * _panache + (0.78 - 0.33 * _panache) * turn), 0.1, 1.0) * _fournies
	(cloud.draw_pass_1.surface_get_material(0) as ShaderMaterial).set_shader_parameter("clear_sky", _clear)
	(cloud.draw_pass_1.surface_get_material(0) as ShaderMaterial).set_shader_parameter("rider", v_pos + Vector3(0, 0.95, 0))
	_thick = lerpf(_thick, lerpf(0.4 + 0.7 * _panache, 1.45 + 0.9 * _panache, smoothstep(0.1, 0.7, turn)), 0.08); (cloud.draw_pass_1.surface_get_material(0) as ShaderMaterial).set_shader_parameter("thick", _thick)
	var haut := turn * smoothstep(8.0, 20.0, sp) * float(_q.effets > 0)      # un grand virage lancé lève un mur de neige qui accompagne le skieur, un petit virage une simple volute
	var o := v_pos - ob.x * out * 0.30 + Vector3(0, 0.10, 0)
	plume.global_transform = Transform3D(ob, o + ob.z * 0.25); cloud.global_transform = Transform3D(ob, o - ob.z * (0.7 - 0.45 * haut + 1.6 * (1.0 - turn)) + Vector3(0, 0.25, 0))
	var side := -ob.x * out * (0.5 + 1.1 * turn)
	var pm := plume.process_material as ParticleProcessMaterial
	var loc := ob.inverse()      # le lanceur attend une direction dans son propre repère : donnée dans celui du monde, elle tournait deux fois et la neige partait de travers
	pm.direction = (loc * (side + Vector3(0, 0.95, 0) + skier.vel * 0.035)).normalized(); pm.spread = 20.0 + 14.0 * (1.0 - turn)
	pm.initial_velocity_min = 1.0 + sp * 0.10; pm.initial_velocity_max = 3.0 + sp * (0.20 + 0.26 * turn); pm.emission_box_extents = Vector3(0.25, 0.04, 0.55)
	var cm := cloud.process_material as ParticleProcessMaterial
	cm.direction = (loc * (side * 0.8 + Vector3(0, 0.62 + 0.42 * haut, 0) + skier.vel * (0.05 + 0.05 * haut))).normalized(); cm.initial_velocity_min = 1.0 + sp * 0.12; cm.initial_velocity_max = 2.0 + sp * (0.26 + 0.22 * haut); cm.scale_min = (0.7 + 0.15 * haut) * (1.0 + 0.25 * _panache); cm.scale_max = (1.3 + 0.45 * haut) * (1.0 + 0.55 * _panache)
	if _panache > 0.0: cm.initial_velocity_max *= 1.25; cm.direction = (cm.direction + loc * Vector3(0, 0.45 * turn, 0)).normalized()

## largeur et force d'une trace, selon la neige et l'appui
static func _trait(piste: float, appui: float, deep: float) -> Vector2: return Vector2((0.09 + appui) * (1.7 - piste * 0.7) + 0.13 * deep, 1.0 - piste * 0.15 + 0.45 * deep)

## les amis laissent leurs traces, même loin de nous : on les retrouve en passant là où ils sont passés
func _traces_amis() -> void:
	for a: Reseau.Ami in reseau.amis.values():
		if a.poses.is_empty(): continue
		var g := a.corps.global_transform; var pts := []; var v: Vector3 = a.poses[-1].vel; var pose := v.length() > 0.5
		for k in 2:
			var w: Vector3 = (a.corps.skis[k].global_transform if a.corps.visible else g * Transform3D(Basis(), Vector3(0.11 - 0.22 * k, 0, 0))) * Vector3(0, 0, -0.3); var h := core.height(w.x, w.z)
			pose = pose and absf(w.y - h) < 0.35; w.y = h; pts.append(w)
		if not pose or g.basis.y.y < 0.35 or pts[0].distance_to(pts[1]) > 1.6: traces_amis.reset(a.id); continue      # en l'air, sur un toit, assis, ou par terre
		var p := mask.piste(g.origin.x, g.origin.z); var f := Vector3(v.x, 0, v.z).normalized(); var x := Vector3(g.basis.z.x, 0, g.basis.z.z).normalized(); var t := _trait(p, minf(0.30, 0.40 * (1.0 - absf(f.dot(x)))) + 0.02, 1.0 - p)
		traces_amis.add(pts, g.basis.x, t.x, t.y, a.id)

## les skieurs du domaine aussi, à côté de nous : un quart d'entre eux par image
func _traces_foule() -> void:
	for i in range(frames % 4, crowd.who.size(), 4):
		var w := crowd.who[i]; var v := Vector3(w.vel.x, 0, w.vel.z)
		if w.path < 0 or not w.n.visible or w.fall > 0.0 or v.length() < 0.8 or w.pos.distance_squared_to(skier.pos) > 90000.0: traces_foule.reset(i); continue
		var x := w.n.global_basis.x; x = Vector3(x.x, 0, x.z).normalized(); var pts := []
		if w.surf > 0:      # une planche : un seul sillon, large à plat, plus fin et décalé sur la carre
			var q: Vector3 = w.pos - x * 0.10 * w.lean * w.size; q.y = core.height(q.x, q.z); traces_foule.add([q], x, (0.27 - 0.12 * absf(w.lean)) * w.size, _trait(mask.piste(w.pos.x, w.pos.z), 0.0, 0.0).y, i); continue
		for k in 2: var q: Vector3 = w.pos + x * (0.11 - 0.22 * k) * w.size; q.y = core.height(q.x, q.z); pts.append(q)
		var t := _trait(mask.piste(w.pos.x, w.pos.z), absf(w.lean) * 0.05, 0.0); traces_foule.add(pts, x, t.x * w.size, t.y, i)

## poudreuse : le corps tombé s'y imprime, la pointe des bâtons y laisse un trou
func _marques(tombe: bool, prof: float, pas: float) -> void:
	if tombe:
		if not skier.rising: vive.tombe(skier.doll.points(1.0), skier.doll.free, prof, skier.vel, pas)
	elif prof > 0.3 and not skier.riding:
		for s in 2:
			var q := body.pointe(s)
			if q.y - core.height(q.x, q.z) < 0.03: vive.creuse(Vector2(q.x, q.z), 0.11, prof * 0.09, prof * 0.012, 0.8)

## ce que les skis viennent de marquer passe dans la mémoire de la neige : le sillon en poudreuse, sinon la trace
func _retiens() -> void:
	var a: Transform3D = body.skis[0].global_transform; var b: Transform3D = body.skis[1].global_transform; var m := (a.origin + b.origin) * 0.5; var o := Vector2(m.x, m.z); var t: Dictionary = vive._avant
	if not t.is_empty() and skier.deep > 0.05: memoire.note(t.o, Vector2(t.d.y, -t.d.x), t.s.x, t.s.z, (t.s.y + t.s.w) * 0.5, Vector3(t.n.x, t.n.y, t.n.z), skier.deep)
	else:
		var x := Vector2(body.global_basis.x.x, body.global_basis.x.z).normalized(); var e := (Vector2(a.origin.x - b.origin.x, a.origin.z - b.origin.z)).dot(x) * 0.5
		memoire.note(o, x, e, -e, _trait(skier.on_piste, skier.skid * 0.40 + absf(skier.lean) * 0.05, skier.deep).x * 0.5, Vector3.ZERO, skier.deep)

## l'ami qu'on regarde est tombé dans la poudreuse : la neige se creuse sous lui chez nous aussi, et il s'y couche
var _bas := 0.0                        # de combien notre corps tombé est couché dans son creux
var _ami_vu := 0
var _ami_bas := 0.0
func _neige_ami(pas: float) -> void:
	var a := spect.ami(); if a == null or a.poses.is_empty(): return
	if a.id != _ami_vu: _ami_vu = a.id; _ami_bas = 0.0; wake.cut(); vive.coupe()
	var l := a.corps.points(); var h := (l[Ragdoll.HIP] + l[Ragdoll.HIP_L]) * 0.5; var t := l[Ragdoll.HEAD]; h.y -= core.height(h.x, h.z); t.y -= core.height(t.x, t.z)
	var chute: bool = a.siege.is_empty() and h.y > -0.6 and h.y < 0.9 and (h.y < 0.36 or t.y < 0.6); var p := mask.piste(a.pos.x, a.pos.z); var prof := (1.0 - p) * (1.0 - core.bumpy(a.pos.x, a.pos.z))
	vive.suit(a.pos, a.vel, [a.corps.skis[0].global_transform, a.corps.skis[1].global_transform], prof, 0.0, 0.0, 0.0, false, pas, chute)
	if chute: vive.tombe(l, [[], []], prof, a.vel, pas)
	else: wake.cut(); vive.coupe()
	_ami_bas = lerpf(_ami_bas, 0.24 * (1.0 - p) * (1.0 - smoothstep(0.2, 0.9, a.pos.y - core.height(a.pos.x, a.pos.z))) if chute and vive.actif else 0.0, minf(1.0, pas * 8.0)); a.corps.global_position.y -= _ami_bas

func _update_snow_fx() -> void:
	var sp := skier.speed()
	var on := skier.grounded and skier.crash_t <= 0.0 and sp > 0.5
	var b := body.global_transform
	if skier.switch: b.basis = Basis(-b.basis.x, b.basis.y, -b.basis.z)      # repère de la course, pas du corps
	if on:
		var side := b.basis.x
		var pts := []
		for s in 2:
			var ski: Node3D = body.skis[s]
			var w := ski.global_transform * Vector3(0, 0, -0.3)
			w.y = core.height(w.x, w.z)
			pts.append(w)
		tracks.add(pts, side, (0.09 + skier.skid * 0.40 + absf(skier.lean) * 0.05) * (1.7 - skier.on_piste * 0.7) + 0.13 * skier.deep, 1.0 - skier.on_piste * 0.15 + 0.45 * skier.deep, 0, skier.deep)
	else:
		tracks.reset(); memoire.fini()
		if skier.doll == null and not spect.on(): wake.cut(); vive.coupe()
	var bank := clampf(skier.carve * 1.25 + skier.skid * 0.8 + skier.brake * 0.5, 0.0, 1.0); var throw := -signf(skier.lean) if absf(skier.lean) > 0.05 else 0.0
	var tombe := skier.doll != null; var prof := skier.deep if not tombe else (1.0 - mask.piste(v_pos.x, v_pos.z)) * (1.0 - core.bumpy(v_pos.x, v_pos.z)); var pas := clampf(get_process_delta_time(), 0.004, 0.05)
	if spect.on(): _neige_ami(pas)
	else: _ami_vu = 0; vive.suit(v_pos, skier.vel, [body.skis[0].global_transform, body.skis[1].global_transform], prof, skier.sink, bank, throw, on and not tombe and not skier.riding, pas, tombe)
	if on: _retiens()
	if memoire.ami_depuis == 0 and reseau.ensemble(): memoire.ami_depuis = MemoireNeige.maintenant()
	memoire.suit(v_pos, pas)
	if vive.actif and not spect.on(): _marques(tombe, prof, pas)
	_carre_vif()
	_laboure = lerpf(_laboure, prof * smoothstep(0.0, 5.0, skier.doll.down) if tombe and not skier.rising else 0.0, minf(1.0, pas * 14.0))      # un corps qui touche la neige la fait voler, un corps en l'air non
	_gerbes(on, b)

func _carre_vif() -> void:
	if terrain.trou != _carre: _carre = terrain.trou; wake.carre(_carre); tracks.material.set_shader_parameter("carre", _carre)

## neige qui vole ; b : repère de la course
func _gerbes(on: bool, b: Transform3D) -> void:
	var sp := skier.speed(); var inten := skier.skid * minf(1.0, sp / 5.0) + skier.carve * 0.35 + (1.0 - skier.on_piste) * minf(1.0, sp / 12.0) * 0.5
	inten += skier.brake * minf(1.0, sp / 7.0) * 0.6
	if skier.crash_t > 0.0 and sp > 2.0: inten = 1.0
	spray.emitting = (on or skier.crash_t > 0.0) and inten > 0.04
	spray.amount_ratio = clampf(inten, 0.05, 1.0)
	# la neige part de la carre du ski extérieur, vers l'extérieur du virage
	var out := signf(skier.lean) if absf(skier.lean) > 0.05 else 0.0
	var ob := Basis(b.basis.x.normalized(), b.basis.y.normalized(), b.basis.z.normalized())
	spray.global_transform = Transform3D(ob, v_pos + ob.x * 0.24 * -out - ob.z * 0.9 + Vector3(0, 0.05, 0))
	var pm := spray.process_material as ParticleProcessMaterial
	pm.direction = (ob.inverse() * (skier.vel * 0.02 - ob.x * out * 1.4 + Vector3(0, 0.55, 0))).normalized()
	pm.initial_velocity_max = 2.5 + sp * 0.16 * (0.5 + skier.skid)
	pm.emission_box_extents = Vector3(0.12 if out != 0.0 else 0.3, 0.03, 0.45)
	_powder_fx(on or _laboure > 0.05, ob, out)

# --------------------------------------------------------------- interface
## fines paillettes de neige dans l'air : donnent la vitesse
## de rares cristaux flottent dans l'air froid et s'allument du côté du soleil (Haute) ; ils vivent dans une boîte qui suit l'œil, tout est calculé dans le shader
func _make_poussiere() -> MultiMeshInstance3D:
	var n := MultiMeshInstance3D.new(); var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.mesh = QuadMesh.new(); mm.instance_count = 300
	var r := RandomNumberGenerator.new(); r.seed = 3
	for i in 300: mm.set_instance_transform(i, Transform3D(Basis(), Vector3(r.randf(), r.randf(), r.randf())))
	n.multimesh = mm; var sm := ShaderMaterial.new(); sm.shader = load("res://shaders/poussiere.gdshader"); n.material_override = sm
	n.custom_aabb = AABB(Vector3.ONE * -1e5, Vector3.ONE * 2e5); n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; return n

func _make_flakes() -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.amount = 700; p.lifetime = 1.2; p.local_coords = false; p.preprocess = 1.0
	p.visibility_aabb = AABB(Vector3(-60, -30, -60), Vector3(120, 60, 120))
	var m := ParticleProcessMaterial.new()
	m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX; m.emission_box_extents = Vector3(16, 7, 16)
	m.gravity = Vector3(0.4, -0.5, 0.2); m.initial_velocity_max = 0.6; m.spread = 180.0; m.scale_min = 0.5; m.scale_max = 1.3
	var a := Gradient.new(); a.offsets = PackedFloat32Array([0.0, 0.25, 0.75, 1.0]); a.colors = PackedColorArray([Color(1, 1, 1, 0), Color(1, 1, 1, 0.9), Color(1, 1, 1, 0.9), Color(1, 1, 1, 0)])
	var gt := GradientTexture1D.new(); gt.gradient = a; m.color_ramp = gt
	p.process_material = m
	var q := QuadMesh.new(); q.size = Vector2.ONE
	var sm := ShaderMaterial.new(); sm.shader = load("res://shaders/flake.gdshader"); q.material = sm
	p.draw_pass_1 = q; p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return p

func _label(size: int, col := Color(1, 1, 1), f: Font = null) -> Label:
	var l := Label.new()
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	l.add_theme_font_override("font", f if f else police)
	l.add_theme_color_override("font_shadow_color", Color(0.08, 0.12, 0.27, 0.20)); l.add_theme_color_override("font_outline_color", Color(0.08, 0.12, 0.27, 0.16))
	l.add_theme_constant_override("shadow_offset_x", 0); l.add_theme_constant_override("shadow_offset_y", 3); l.add_theme_constant_override("shadow_outline_size", 16); l.add_theme_constant_override("outline_size", 7)      # deux halos très légers : lisible sur la neige, sans contour dur
	return l

func _place(c: Control, preset: int, off: Vector2) -> void:
	ui.add_child(c)
	c.set_anchors_and_offsets_preset(preset, Control.PRESET_MODE_MINSIZE)
	c.offset_left += off.x; c.offset_right += off.x; c.offset_top += off.y; c.offset_bottom += off.y
	if preset in [Control.PRESET_CENTER_TOP, Control.PRESET_CENTER, Control.PRESET_CENTER_BOTTOM]: c.grow_horizontal = Control.GROW_DIRECTION_BOTH
	if preset in [Control.PRESET_BOTTOM_RIGHT, Control.PRESET_TOP_RIGHT]: c.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	if preset in [Control.PRESET_BOTTOM_RIGHT, Control.PRESET_CENTER_BOTTOM]: c.grow_vertical = Control.GROW_DIRECTION_BEGIN

func _build_ui() -> void:
	var cl := CanvasLayer.new(); add_child(cl)
	add_child(prepare); prepare.pose(self, police)
	ui = Control.new(); ui.set_anchors_preset(Control.PRESET_FULL_RECT); ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cl.add_child(ui)
	# vitesse seule, en bas à droite ; la figure au milieu de l'écran
	hud_speed = _label(96, Color.WHITE, police_gras); hud_speed.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT; hud_speed.text = "0"; _place(hud_speed, Control.PRESET_BOTTOM_RIGHT, Vector2(-70, -30))
	hud_fig = _label(54, Color.WHITE, police); hud_fig.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; _place(hud_fig, Control.PRESET_CENTER_TOP, Vector2.ZERO)
	hud_sous = _label(36, Color.WHITE, police); hud_sous.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; _place(hud_sous, Control.PRESET_CENTER_TOP, Vector2.ZERO)
	hud_fig.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM; var ecl := ShaderMaterial.new(); ecl.shader = load("res://shaders/eclat.gdshader"); hud_fig.material = ecl
	# nom de la piste, à côté de la petite carte, deux secondes
	hud_piste = _label(50, Color.WHITE, police); _place(hud_piste, Control.PRESET_BOTTOM_LEFT, Vector2(306, -46)); hud_piste.grow_vertical = Control.GROW_DIRECTION_BEGIN
	hud_heure = _label(30, Color.WHITE, police); _place(hud_heure, Control.PRESET_BOTTOM_LEFT, Vector2(44, -282)); hud_heure.grow_vertical = Control.GROW_DIRECTION_BEGIN      # l'heure, petite, au-dessus de la carte
	hud_msg = _label(46, Color.WHITE, police); hud_msg.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; _place(hud_msg, Control.PRESET_CENTER_TOP, Vector2(0, 110))
	# chrono et slalom, en haut à droite
	hud_panel = VBoxContainer.new(); hud_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE; hud_panel.add_theme_constant_override("separation", -8); hud_panel.visible = false; _place(hud_panel, Control.PRESET_TOP_RIGHT, Vector2(-70, 44))
	hud_title = _label(34, Color.WHITE, police); hud_time = _label(84, Color.WHITE, police_gras); hud_info = _label(32, Color.WHITE, police)
	for l in [hud_title, hud_time, hud_info]: l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT; hud_panel.add_child(l)
	repere = Repere.new(police); ui.add_child(repere); ui.move_child(repere, 0); repere.allume(self)      # le ping, sous tout le reste
	jauge = Jauge.new(police, police_gras); _place(jauge, Control.PRESET_TOP_RIGHT, Vector2(-70, 44))
	hud_fps = _label(28, Color.WHITE); _place(hud_fps, Control.PRESET_TOP_LEFT, Vector2(114, 26)); hud_fps.z_index = 1      # au-dessus du menu : on lit l'effet de chaque choix
	# découvertes, nouvelles figures : une ligne en haut, au milieu
	hud_find = _label(36, Color.WHITE, police); hud_find.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; _place(hud_find, Control.PRESET_CENTER_TOP, Vector2(0, 40)); hud_find.visible = false; hud_found = hud_find
	# rappel des commandes, seulement au début
	hud = _label(32, Color.WHITE, police); hud.text = "Tourner  ← →     Schuss  ↑     Freiner  ↓     Sauter  Espace\nEn l'air : tourner  ← →     saltos  ↑ ↓     grab  Espace ou V\nRevenir sur la piste  T     Plan  M     Menu  Échap"
	_place(hud, Control.PRESET_CENTER_TOP, Vector2(0, 250)); hud.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var maptex: Texture2D = ResourceLoader.load_threaded_get("res://data/map.jpg")
	for i in glades.size():
		var l: PackedVector2Array = glades[i]
		var dir := l[1] - l[0]; lifts.append({"name": "Forêt %d" % (i + 1), "top": l[0], "bottom": l[-1], "line": l, "yaw": atan2(dir.x, dir.y)})
	mini_map = MapView.new(maptex, lifts, true); mini_map.mid = Vector2(core.cx, core.cz)
	mini_map.set_anchors_preset(Control.PRESET_BOTTOM_LEFT); mini_map.offset_left = 36; mini_map.offset_right = 276; mini_map.offset_top = -276; mini_map.offset_bottom = -36
	mini_map.mpp = 2.2; mini_map.font = font_bold
	ui.add_child(mini_map)
	map_view = MapView.new(maptex, lifts, false); map_view.mid = mini_map.mid
	map_view.font = font
	map_view.set_anchors_preset(Control.PRESET_FULL_RECT); map_view.visible = false
	map_view.teleport.connect(_spawn_at_lift); map_view.teleport_at.connect(_spawn_at); map_view.info = _map_info
	for l in chrono.lines:
		if not l.has("glade"): map_view.races.append({"at": l.a[0], "col": DIFF.get(l.diff, ["", Color.GRAY])[1], "line": l})
	map_view.wild = wild_lines(); mini_map.wild = map_view.wild; map_view.chrono = chrono; map_view.race.connect(_start_race)
	var plan := Plan.new(features, core, font_bold); map_view.plan = plan; mini_map.plan = plan      # tracés et noms, communs aux deux cartes
	for l in chrono.lines: if l.has("glade") or l.has("free"): plan.add_line(l.name, "foret" if l.has("glade") else "freeride", l.p)
	for l in lifts: plan.dots.append([l.top, str(l.name)])
	for r in map_view.races: plan.marks.append(r.at)
	for g in MapView.GRANDS: plan.marks.append(g.at)
	plan.places = monde.places; plan.found = monde.found; plan.prepare(); plan.ready_.connect(func(_i): map_view.refresh(); mini_map.refresh())
	if args.has("shot"): plan.wait()
	map_view.closed.connect(func(): _toggle_map(false))
	map_view.pingue.connect(func(): mini_map.ping = map_view.ping; mini_map.queue_redraw(); repere.pose(map_view.ping, _ground(map_view.ping.x, map_view.ping.y) if map_view.ping != Vector2.INF else 0.0); audio.play("gate", 0.3))
	ui.add_child(map_view)
	menu = GameMenu.new(police, police_gras); menu.figures = figures; menu.bilan = _feats; menu.action.connect(_menu); ui.add_child(menu); _brancher_reseau()
	slalom.finished.connect(func(r):
		var t := ""; var g := Slalom.next_goal(r.time, r.missed)
		if r.medal != "": t = "Médaille d'or !" if r.medal == "OR" else "Médaille d'argent" if r.medal == "ARGENT" else "Médaille de bronze"
		elif r.missed > Slalom.MAX_MISSED: t = "Pas de médaille : %d portes manquées" % r.missed
		if r.record: t += ("\n" if t != "" else "") + ("Nouveau record !" if r.old > 0.0 else "Premier temps enregistré")
		else: t += ("\n" if t != "" else "") + "Record  " + GameMenu.fmt(r.best)
		if g != "": t += "\n" + g
		_slalom_end = {"title": "Slalom  ·  Cachette  ·  arrivée", "time": r.time, "info": t + "\nR : recommencer", "k": 1.0, "diff": "intermediate", "hot": 1 if r.record or r.medal != "" else 0}; _slalom_t = 14.0; _slalom_libre())
	_fade = ColorRect.new(); _fade.color = Color(0.93, 0.95, 0.98, 0.0); _fade.mouse_filter = Control.MOUSE_FILTER_IGNORE; _fade.set_anchors_preset(Control.PRESET_FULL_RECT); _fade.visible = false; ui.add_child(_fade)      # caché hors des fondus : même transparent, il repeignait tout l'écran à chaque image
	map_view.places = monde.places; map_view.found = monde.found; mini_map.places = monde.places; mini_map.found = monde.found; menu.carnet = _carnet
	flakes = _make_flakes(); add_child(flakes); poussiere = _make_poussiere(); add_child(poussiere); vent = Vent.new(terrain.material.get_shader_parameter("sun_core"), terrain.material.get_shader_parameter("core_h")); add_child(vent)
	_apply_options()

## rayons de soleil dans l'air (rayons.gd) ; éteints, la caméra n'a plus d'effet du tout : coût nul
var rayons: Rayons
func _pose_rayons(on: bool) -> void:
	if not on: camera.compositor = null; return
	if rayons == null: rayons = Rayons.new(); rayons.teinte = Mood.rayon(_mood())
	if camera.compositor == null: var c := Compositor.new(); c.compositor_effects = [rayons]; camera.compositor = c

## à l'ombre d'une montagne trop lointaine pour la carte d'ombres : un écran invisible, entre le soleil et le skieur, lui coupe la lumière
var _screen: MeshInstance3D
var _shade_t := 0.0
var _shade_k := 0.0
var _shaded := false
func _shade(dt: float) -> void:
	_shade_t -= dt; var d := sun.global_basis.z.normalized(); if rayons != null and camera.compositor != null: rayons.vers = d; rayons.dt = dt; rayons.pres = camera.near
	if _shade_t <= 0.0:
		_shade_t = 0.2; _shaded = false; var r := 25.0
		while r < 5000.0 and not _shaded:
			var p := v_pos + d * r; _shaded = _ground(p.x, p.z) > p.y + 1.5 + r * 0.004; r *= 1.16
	_shade_k = move_toward(_shade_k, 1.0 if _shaded else 0.0, dt * 1.6)
	if _screen == null:
		_screen = MeshInstance3D.new(); var b := BoxMesh.new(); b.size = Vector3(7, 7, 0.1); _screen.mesh = b; _screen.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY; add_child(_screen)
	_screen.visible = _shade_k > 0.0
	if _screen.visible: _screen.global_basis = sun.global_basis; _screen.global_position = v_pos + d * 9.0 + sun.global_basis.x * 7.5 * (1.0 - _shade_k)
	if _q.neige > 2:      # liseré du skieur à contre-jour : éteint dans l'ombre d'une montagne ou d'un arbre
		if _shade_t == 0.2: _eclaire = forest.sunlit(v_pos + Vector3(0, 0.9, 0), d)
		_eclat = lerpf(_eclat, _eclaire * (1.0 - _shade_k), 1.0 - exp(-7.0 * dt)); body.lueur(Mood._v3(sun.light_color) * sun.light_energy * snappedf(_eclat, 0.02))
var _eclaire := 1.0
var _eclat := 1.0

## ligne de découverte, en bas de l'écran ; une nouvelle remplace la précédente
var hud_find: Label
var hud_found: Label
var _find_t := 0.0
func _tell(t: String, dur := 4.0) -> void:
	hud_found.text = t; _find_t = dur; hud_find.size = Vector2.ZERO; hud_find.reset_size()
func _found(l: Dictionary) -> void: audio.play("find", 0.55); map_view.refresh(); mini_map.refresh(); _tell(l.n, 5.0)      # un secret : les autres lieux sont tous nommés sur le plan
func _star(n: int, total: int, row: int) -> void:
	audio.play("star", 0.5, pow(1.0595, [0, 2, 4, 7, 9, 12, 14, 16][mini(row - 1, 7)]))
	var t := "%d étoile%s sur %d" % [n, "s" if n > 1 else "", total]      # à la suite : le son monte, il le dit
	for i in Monde.WEAR.size(): if Monde.WEAR[i][1] == n and n > 0 and not Monde.FREE_WEAR: t = "%d étoiles : tenue « %s » débloquée" % [n, Monde.WEAR[i][0]]; _tell(t, 7.0); _gain(10 * mini(row, 8)); return
	_tell(t, 2.6); _gain(100)      # elles sont rares, et au-dessus d'un saut ou dans un couloir

## remontée la plus proche, quand on s'arrête à son départ
var _at_lift := -1
func _lift_here() -> void:
	_at_lift = -1; var p := Vector2(skier.pos.x, skier.pos.z); var bd := 34.0
	if slalom.pris() or skier.speed() > 7.0 or skier.crash_t > 0.0: return
	for i in lifts.size():
		if lifts[i].has("line"): continue
		var d: float = p.distance_to(lifts[i].bottom)
		if d < bd: bd = d; _at_lift = i
	if not skier.assis.is_empty(): return
	if _at_lift >= 0: _tell("E : %s" % lifts[_at_lift].name + ("" if not _neuf or _tele_hint or station.quai_pres(p) > 34.0 else "\nou monte sur le quai et attends un siège"), 0.3)      # en lignes : sur une seule, le texte passait sur le chrono
func _ride() -> void:
	if _at_lift < 0 or _fade.color.a > 0.0 or slalom.pris() or bench.on: return      # pendant un slalom, la remontée d'avant le départ ne compte plus
	var i := _at_lift; var tw := create_tween(); audio.play("go", 0.2)
	_fade.visible = true; tw.tween_property(_fade, "color:a", 1.0, 0.35); tw.tween_callback(func(): if not menu.visible and not map_view.visible and not slalom.pris() and not bench.on and not spect.on(): _spawn_at_lift(i));      # Échap ou M pendant le fondu : on reste
	tw.tween_interval(0.12); tw.tween_property(_fade, "color:a", 0.0, 0.55); tw.tween_callback(_fade.hide)
var _fade: ColorRect

func _open_pause() -> void:
	menu.open("pause", {"slalom": slalom.state != "off", "start": home_spot[3]})

func _first_spot() -> Array: return [spawn, spawn_yaw, "Belvédère, puis Cachette… ou la Mont-Blanc", "départ Belvédère"]

func _menu(id: String) -> void:
	match id:
		"resume": menu.close(); skier._need_release = true; skier._jump_held = false
		"free": menu.close(); slalom.stop(); _restart()
		"arc1600": menu.close(); slalom.stop(); home_spot = _first_spot(); _restart()
		"aiguille":
			menu.close(); slalom.stop()
			for l in chrono.lines: if l.name == "Aiguille Rouge": _start_race(l); break
		"slalom": menu.close(); _start_slalom()
		"restart": menu.close(); _restart()
		"map":
			var home := menu._from == "home"; menu.close()
			if home: _restart(true)                          # l'affiche avait tourné le skieur : plan refermé sans choisir, il part face à la pente
			_toggle_map(true)
		"options": menu.stars = monde.total_stars().x; menu.open("options")
		"carnet", "figures", "exploits", "amis", "image", "montagne", "conduite", "touches": menu.open(id)
		"skieur": menu.stars = monde.total_stars().x; menu.open(id)
		"inviter", "rejoindre", "separer": _amis(id)
		"regarder": _regarder()
		"pseudo": menu.open(id)
		"code": DisplayServer.clipboard_set(reseau.code if reseau.code != "" else reseau.code_maison)
		"bench", "loupe":
			slalom.stop(); menu.close(); if prepare.on: await prepare.fini
			bench.skier = skier; _first_run = false; _hint_t = 0.0
			if id == "loupe": bench.detail(self)
			else: bench.start()
		"invisible": DisplayServer.clipboard_set("Powder %s · %s · %s · %d × %d\n%s%s" % [ProjectSettings.get_setting("application/config/version", "?"), RenderingServer.get_video_adapter_name(), RenderingServer.get_current_rendering_method(), get_window().size.x, get_window().size.y, _q, "\n" + reseau.refaire(camera)])
		"copy": DisplayServer.clipboard_set(menu.result); _message("Copié", 1.0)
		"back": menu.open("options") if menu.page in ["bench", "image"] else menu.open("skieur") if menu.page == "pseudo" else menu.open(menu._from, {"start": home_spot[3], "slalom": slalom.state != "off", "best": slalom.best.get("time", 0.0)})
		"apply":
			var de := [_q, _essence]; _apply_options()
			if de != [_q, _essence]: prepare.lance()
		"home": slalom.stop(); _restart(true); menu.open("home", {"best": slalom.best.get("time", 0.0)})
		"quit": get_tree().quit()

## slalom fini ou abandonné : chronos des pistes et skieurs du domaine reviennent
func _slalom_libre() -> void: chrono.reset(); chrono.visible = true; crowd.quiet = false
func _start_slalom() -> void:
	station.props.reset()
	slalom.begin(); _hint_t = 0.0; chrono.reset(); chrono.visible = false; _park.on = false; crowd.quiet = true
	skier.place(slalom.start_pos.x, slalom.start_pos.z, slalom.start_yaw)
	_snap_view(); tracks.reset(); wake.cut(); vive.coupe(); _msg_t = 0.0; hud_msg.text = ""; _fig_t = 0.0; _ici_dit = ""

## skier à plusieurs : inviter, rejoindre, se séparer (menu « Skier à plusieurs »), et à chaque image les autres skieurs
var reseau: Reseau
var _dits: Array = []                   # nouvelles des autres, l'une après l'autre
func _brancher_reseau() -> void:
	reseau = Reseau.new(); reseau.police = font_bold; add_child(reseau); menu.reseau = reseau; menu.chez.connect(_retrouver)
	reseau.horloge = func(): return station._t
	reseau.regle = func(h: float): station.regler(h)
	reseau.gare = station; station.cache = func() -> bool: return menu.visible and menu.page != "home" or map_view.visible or _fade.color.a > 0.9
	rejeu = Rejeu.new(); rejeu.m = self; add_child(rejeu); essai = Essayage.new(); essai.m = self; add_child(essai)
	spect = Spectateur.new(); spect.m = self; add_child(spect); spect.nom = _label(40, Color.WHITE, police); spect.nom.visible = false; spect.nom.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED; ui.add_child(spect.nom)
	reseau.annonce.connect(_nouvelle)
	reseau.change.connect(func(): if menu.visible and menu.page == "amis" and not menu.ecrit(): menu.open("amis"))

func _nouvelle(t: String) -> void:
	if spect.figure(t): return
	_dits.append(t); if _dits.size() > 4: _dits.pop_front()

func _amis(id: String) -> void:
	_se_presenter()
	match id:
		"inviter": reseau.inviter()
		"rejoindre": reseau.rejoindre(str(menu.opts.get("code", "")))
		"separer": reseau.quitter()
	if menu.page == "amis": menu.open("amis")

func _se_presenter() -> void:
	reseau.se_presenter(str(menu.opts.get("nom", "Skieur")), [body.worn, Skis.porte(int(menu.opts.get("skis", 0)), figures), int(menu.opts.get("lens", 0)), int(menu.opts.get("bag", 1)), body.porte])

func _ensemble(dt: float) -> void:
	reseau.update(dt); reseau.siege(skier); reseau.ping(map_view.ping); _pings_amis()
	if _find_t < 0.6 and not _dits.is_empty() and not menu.visible: _tell(_dits.pop_front(), 3.0)
	if not reseau.ensemble():
		if not map_view.amis.is_empty(): map_view.amis = []; mini_map.amis = []; map_view.voir_amis(); mini_map.queue_redraw()
		return
	if not bench.on: reseau.envoyer(dt, body, Vector3.ZERO if _attend and skier.assis.is_empty() else skier.vel, _bas)
	reseau.chrono(dt, _panneau); reseau.montrer(spect.ami().pos if spect.on() else camera.global_position); _traces_amis()
	var l := []
	for a: Reseau.Ami in reseau.amis.values(): if not a.poses.is_empty(): l.append([Vector2(a.pos.x, a.pos.z), a.cap, a.nom])
	map_view.amis = l; mini_map.amis = l
	if map_view.visible: map_view.voir_amis()
	elif frames % 6 == 0: mini_map.queue_redraw()

## les pings des amis : chacun sa couleur, gardée tant qu'il est là
var reperes := {}                      # id -> Repere
func _pings_amis() -> void:
	if reperes.is_empty() and not reseau.ensemble(): return
	var change := false
	for id in reperes.keys(): if not reseau.amis.has(id): reperes[id].eteins(); reperes[id].queue_free(); reperes.erase(id); change = true
	for id in reseau.amis:
		var a: Reseau.Ami = reseau.amis[id]
		if not reperes.has(id):
			var n := 0; while reperes.values().any(func(r): return r.rang == n + 1): n += 1
			var r := Repere.new(police, Repere.AMIS[n % Repere.AMIS.size()]); r.rang = n + 1; ui.add_child(r); ui.move_child(r, 0); r.allume(self); reperes[id] = r
		var r: Repere = reperes[id]; if r.nom != a.nom: r.nom = a.nom; change = true
		if r.at != a.ping:
			r.pose(a.ping, _ground(a.ping.x, a.ping.y) if a.ping != Vector2.INF else 0.0); change = true
			if r.actif(): audio.play("gate", 0.2)
	if not change: return
	var l := []; for r: Repere in reperes.values(): if r.actif(): l.append([r.at, r.col, r.nom])
	map_view.pings = l; mini_map.pings = l; map_view.voir_amis(); mini_map.queue_redraw()

## regarder les amis skier, de leur point de vue (spectateur.gd)
var spect: Spectateur
var _vu_par := false                   # les amis viennent d'être placés, avant la caméra qui en suit un
func _foyer() -> Vector3: return essai.pied() if essai.on() else spect.ami().pos if spect.on() and spect.ami() != null else v_pos      # celui que la caméra suit
func _regarder(i := 0) -> void:
	if spect.entre(i): menu.close()
	elif reseau.actif(): _tell("Aucun ami à regarder pour l'instant", 3.0)

## revoir son saut (rejeu.gd)
var rejeu: Rejeu
var essai: Essayage                     # le skieur montré dans les réglages, page « Tenue et matériel »
## sur un siège, on continue de monter pendant que le jeu attend (rejeu, menu à plusieurs) : le siège, lui, ne s'arrête pas
var _attend := false                   # le joueur ne skie pas : menu, plan, spectateur, rejeu
func _porte(dt: float) -> bool:
	if skier.assis.is_empty(): return false
	acc += dt
	while acc >= STEP:
		_p0 = [skier.pos, skier.yaw, skier.lean, skier.flip]; station.avance = dt - acc + STEP; skier.step(STEP, {"steer": 0.0, "tuck": 0.0, "brake": 0.0, "push": 0.0, "jump": false, "grab2": false, "flip": 0.0}); acc -= STEP
		if spect.on() and skier.assis.is_empty(): spect.depose(); acc = 0.0      # arrivé en haut pendant qu'on regarde un ami
	return true

## se retrouver à côté d'un ami : juste derrière lui, tourné comme lui
func _retrouver(id: int) -> void:
	if not reseau.amis.has(id): return
	var a: Reseau.Ami = reseau.amis[id]; if a.poses.is_empty(): return
	spect.sort(); _spawn_at(Vector2(a.pos.x, a.pos.z) - Vector2(sin(a.cap), cos(a.cap)) * 5.0); _message("", 0.0)

## téléportation : corps et caméra replacés d'un coup
func _snap_view() -> void:
	_p0 = []; _sync_view(1.0)
	_update_body(1.0)
	_update_camera(1.0, true)

## le panneau du chrono garde son bord droit quand le texte change de longueur
func _fit_panel() -> void: hud_panel.offset_left = -70.0; hud_panel.offset_right = -70.0; hud_panel.offset_top = 44.0; hud_panel.offset_bottom = 44.0

var _panneau := {}                     # notre chrono, tel qu'affiché : ceux qui nous regardent le voient aussi
var _slalom_end := {}                  # résultat du slalom, affiché dans le panneau pendant qu'on continue à skier
var _slalom_t := 0.0
var _steer := 0.0
var _hint_t := 8.0
var _neuf := false                     # une des cinq premières parties : les touches sont rappelées à l'écran, ensuite plus jamais (elles sont dans Réglages → Touches)
var _first_run := true
## rappel des touches : aux cinq premières parties seulement, celles de la manette si elle est branchée
func _rappel() -> void:
	var n := int(menu.opts.get("parties", 0)); if n >= 5: return
	_neuf = true; map_view.neuf = true; menu.opts.parties = n + 1; GameMenu.ecrire(GameMenu.OPTS, menu.opts); _hint_t = 12.0
	if not Input.get_connected_joypads().is_empty(): hud.text = "Tourner  stick gauche     Schuss  gâchette droite     Freiner  gâchette gauche     Sauter  A\nEn l'air : tourner  stick gauche     saltos  gâchettes     grab  A\nRevenir sur la piste  LB     Plan  Select     Menu  Start"
## clavier : la direction monte en un dixième de seconde ; stick : direct
func _steer_axis(dt: float) -> float:
	_steer = fleche(_steer, Input.get_axis("left", "right"), Input.get_action_strength("brake"), skier, float(menu.opts.sens), dt)
	return _steer
static func fleche(st: float, want: float, frein: float, sk: Skier, sens: float, dt: float) -> float:
	# vite, la flèche seule taille le virage ; avec ↓ en plus, appui à fond : dérapage
	want *= lerpf(1.0, 0.7, smoothstep(11.5, 19.0, sk.speed()) * (1.0 - frein)) if sk.grounded else 1.0
	var vif := sk.grounded and not sk.riding      # sur la neige, la carre prend aussitôt ; en l'air et sur un câble, le dosage d'avant
	return move_toward(st, want, sens * ((14.0 if vif else 7.0) if want == 0.0 else (16.0 if vif else 9.0) if st * want < 0.0 else 6.0 if vif else 4.0) * dt)

## saltos : ↑ et ↓ tenus ensemble, le dernier appuyé l'emporte (avant, ils s'annulaient : ↓ ne faisait rien tant que ↑ n'était pas lâché)
var _haut_t := -1.0                    # instant de l'appui, -1 : pas appuyé
var _bas_t := -1.0
var _muet := 0.0                       # touche tenue depuis avant le saut, une fois l'autre utilisée : elle ne compte plus avant d'être lâchée
func _salto_axis() -> float:
	var h := Input.get_action_strength("tuck"); var b := Input.get_action_strength("brake")
	if h < 0.3: _haut_t = -1.0
	elif _haut_t < 0.0: _haut_t = skier.t
	if b < 0.3: _bas_t = -1.0
	elif _bas_t < 0.0: _bas_t = skier.t
	if skier.grounded or _muet > 0.0 and _haut_t < 0.0 or _muet < 0.0 and _bas_t < 0.0: _muet = 0.0
	if _haut_t >= 0.0 and _bas_t >= 0.0:
		var bas := _bas_t >= _haut_t
		if not skier.grounded and minf(_haut_t, _bas_t) < skier.t - skier.air_time: _muet = 1.0 if bas else -1.0
		return -b if bas else h
	if _muet > 0.0 and h >= 0.3 or _muet < 0.0 and b >= 0.3: return 0.0
	return h - b

func _toggle_map(on: bool) -> void:
	map_view.visible = on; aisance.coupe(on)      # le plan couvre tout l'écran : inutile de calculer la montagne derrière
	if not on and run.is_empty() and slalom.state == "off" and not args.has("plan"): _restart()
	skier._need_release = true; skier._jump_held = false      # Espace lâché pendant que le plan est ouvert : pas de saut au retour
	if on:
		map_view.plan.prepare(); map_view.center = Vector2(skier.pos.x, skier.pos.z)
		map_view.mpp = 4.6 if not _map_seen else 3.2; _map_seen = true      # la première fois, toute la largeur du domaine, déjà nommée
		map_view.player = skier.pos; map_view.player_yaw = skier.heading()
		map_view._hover = map_view.get_local_mouse_position(); map_view._aim(); map_view.refresh()

## figure réussie : son nom au-dessus de la vitesse, puis il s'efface (les points s'ajoutent au carnet)
static func _pour_cent(x: float) -> String: return ("+ %.1f %%" % (x * 100.0)).replace(".", ",").replace(",0 %", " %")
## n = à quel point elle se fête (Figures.niveau) : plus grande, plus chaude, plus longtemps, et un accord de plus en plus plein
func _figure(t: String, n := 0, sous := "") -> void:
	var c: Color = Figures.TEINTES[n]; hud_fig.text = t; hud_sous.text = sous; _fig_n = n; _fig_age = 0.0; _fig_t = [2.0, 2.4, 2.8, 3.3, 4.2, 5.6, 6.6][n]
	var taille: int = [54, 58, 66, 76, 88, 104, 112][n]; var w := police.get_string_size(Langue.dit(t), HORIZONTAL_ALIGNMENT_LEFT, -1, taille).x; taille = mini(taille, int(taille * 1200.0 / w)); w = minf(w, 1200.0)
	hud_fig.add_theme_font_size_override("font_size", taille); hud_fig.add_theme_color_override("font_color", c if n < 6 else Color.WHITE); hud_fig.add_theme_color_override("font_outline_color", Color(0.08, 0.12, 0.27, 0.16 + 0.05 * n if n < 6 else 0.72)); hud_fig.reset_size()
	var m: ShaderMaterial = hud_fig.material; m.set_shader_parameter("fin", Figures.TEINTES[2] if n == 4 else c); m.set_shader_parameter("large", w); m.set_shader_parameter("aurore", 1.0 if n == 5 else 0.0); m.set_shader_parameter("obsidienne", 1.0 if n == 6 else 0.0)
## fêtée : le nom, ce qu'elle rapporte, et son accord ; un nouveau rang, plus rare, garde le sien
func _feter(nm: String, pts: int, elan := 0.0, son := true, grabs := []) -> void:
	var n := Figures.niveau(pts, Figures.saltos(nm)); var d := PackedStringArray(); var gros := nm
	if nm.begins_with("Switch "): gros = nm.trim_prefix("Switch "); d.append("Switch")
	var gr := " + ".join(PackedStringArray(grabs))
	if gr != "" and gros.ends_with(" " + gr): gros = gros.trim_suffix(" " + gr); d.append(gr)      # un grab seul reste le nom de la figure
	if elan >= 0.005: d.append(_pour_cent(elan))
	_figure(gros, n, "    ".join(d))
	if son and n > 0: audio.play("bravo_%d" % n, [0.0, 0.30, 0.38, 0.46, 0.56, 0.62, 0.66][n])

## les chutes dont la cause ne se voit pas ; un sapin, un rocher, un mur, un filet, on l'a vu
const PARLANTES := ["Salto", "Réception", "Perte de carre", "Secoué"]
## Règle (2027-01-01) : l'écran ne dit jamais ce que le joueur voit, sait ou vient de choisir lui-même
func _message(t: String, dur: float) -> void:
	hud_msg.text = t
	_msg_t = dur

func _restart(quiet := false) -> void:
	if slalom.state != "off": _start_slalom(); return
	var l: Dictionary = chrono.retry if not chrono.retry.is_empty() else {} if chrono.vedette.is_empty() else chrono.vedette.line
	if not quiet and not l.is_empty() and _refait(l): _start_race(l); return      # R en pleine course, ou juste après l'arrivée : on refait la même piste
	if quiet: _hint_t = 0.0; _depart(home_spot[0], home_spot[1]); _msg_t = 0.0; hud_msg.text = ""; return
	_depart(home_spot[0], home_spot[1]); _message("", 0.0)

## R refait-il cette piste ? Oui si on l'a choisie comme départ, ou si le départ choisi est plus bas qu'elle (monté en télésiège). Une piste croisée en descendant, elle, ne remplace jamais le départ choisi (contrôle : tests/retour.gd)
func _refait(l: Dictionary) -> bool:
	var d: Vector2 = l.p[maxi(0, l.s0 - 4)]; var h := Vector2(home_spot[0].x, home_spot[0].z)
	return h.distance_to(d) < 2.0 or core.height(h.x, h.y) < core.height(d.x, d.y)

## départ juste au-dessus de la ligne d'une piste chronométrée
var _visee := ""
func _start_race(l: Dictionary) -> void:
	var k: int = maxi(0, l.s0 - 4); var d: Vector2 = l.p[k + 1] - l.p[k]; slalom.stop(); run = {"on": false}
	if map_view.visible: _toggle_map(false)
	home_spot = [Vector3(l.p[k].x, 0, l.p[k].y), atan2(d.x, d.y), "Piste " + l.name, "départ " + l.name]
	_depart(home_spot[0], home_spot[1]); _message(chrono.goals(l) if l.name != _visee else "", 4.0); _visee = l.name      # les temps à battre, une fois ; le nom de la piste s'affiche déjà en bas

func _depart(p: Vector3, yaw: float) -> void:
	station.props.reset()
	skier.place(p.x, p.z, yaw)
	if not slalom.pris(): skier.vel = Vector3(sin(yaw), 0.0, cos(yaw)) * 5.0      # déjà un peu lancé : pas de départ à l'arrêt
	_snap_view(); tracks.reset(); wake.cut(); vive.coupe()
	_style = {"n": 0}; _park.on = false
	run = {"time": 0.0, "vmax": 0.0, "dist": 0.0, "top": skier.pos.y, "jumps": 0, "best_jump": 0.0, "falls": 0, "on": true, "last": skier.pos}
	chrono.reset(); chrono.visible = not slalom.pris(); crowd.quiet = slalom.pris()

## en haut d'une remontée : à la sortie de la gare même, là où le siège nous laisse, jamais au départ d'une piste du même nom plus loin. Devant de préférence, sur du plat dégagé, face à la descente
func _arrivee(top: Vector2, bas: Vector2) -> Array:
	var f := (top - bas).normalized(); var l := []
	for d in range(16, 62, 3):
		for k in 24:
			var c := top + f.rotated(k * TAU / 24.0) * d; if not _is_free(c, 2.6): continue
			l.append([d * 0.05 - 0.7 * cos(k * TAU / 24.0) - 2.0 * mask.piste(c.x, c.y) + 4.0 * (1.0 - core.normal(c.x, c.y, 4.0).y), c])
	if l.is_empty(): return _start_near(top)
	l.sort_custom(func(a, b): return a[0] < b[0]); var best := []; var bs := -1e9
	for q in l.slice(0, 16):
		var g := _way_down(q[1]); var sc: float = g[1] - q[0]
		if sc > bs: bs = sc; best = [Vector3(q[1].x, 0, q[1].y), g[0]]
	return best

func _spawn_at_lift(i: int) -> void:
	var top: Vector2 = lifts[i].top
	var st: Array = [parc.at(20.0), parc.yaw_at(20.0)] if lifts[i].name == "Snow Park" else [Vector3(top.x, 0, top.y), lifts[i].yaw] if lifts[i].has("yaw") else _arrivee(top, lifts[i].bottom)
	home_spot = [st[0], st[1], "Sommet : " + str(lifts[i].name), "départ " + str(lifts[i].name)]      # le troisième sert de clé aux records
	slalom.stop(); _toggle_map(false); if not lifts[i].has("line"): _avance_heure(core.height(top.x, top.y) - core.height(lifts[i].bottom.x, lifts[i].bottom.y), true)
	_depart(st[0], st[1]); _message("", 0.0)

## ce que la carte dit du point visé
func _map_info(w: Vector2, named := "") -> String:
	if not core.inside(w.x, w.y, EDGE): return "Hors du terrain : départ au plus près"
	var a := _piste_at(w.x, w.y)
	return "%s   ·   %d m   ·   pente %d°" % [named if named != "" else str(a[2]) if a.size() > 0 and str(a[2]) != "" and mask.piste(w.x, w.y) > 0.3 else "Hors-piste", core.height(w.x, w.y), rad_to_deg(acos(clampf(core.normal(w.x, w.y, 6.0).y, -1.0, 1.0)))]

## départ libre : le point dégagé le plus proche du clic, face à la descente
const EDGE := 100.0
func _spawn_at(w: Vector2) -> void:
	var lim := core.half - EDGE - 1.0; var cc := Vector2(core.cx, core.cz); w = w.clamp(cc - Vector2(lim, lim), cc + Vector2(lim, lim))
	var at := w; var found := false; var yaw := 0.0; var sc := -1e9; var tried := 0
	for i in 4000:                         # spirale : du clic vers l'extérieur, jusqu'à 95 m
		var c := w + Vector2.from_angle(i * 2.39996) * 1.5 * sqrt(float(i))
		if (i > 0 and i % 4 != 0 and found) or not _is_free(c, 2.6): continue
		var g := _way_down(c)
		if not found or g[1] > sc + 0.05: at = c; yaw = g[0]; sc = g[1]; found = true      # une place d'où ça ne descend pas : on regarde un peu plus loin
		tried += 1
		if sc > 0.15 or tried > 24: break
	if not found: _message("Pas de place pour partir ici", 2.5); _toggle_map(false); return
	var a := _piste_at(at.x, at.y)
	var nm := str(a[2]) if a.size() > 0 and str(a[2]) != "" and mask.piste(at.x, at.y) > 0.3 else "hors-piste"
	home_spot = [Vector3(at.x, 0, at.y), yaw, "Point %d,%d" % [roundi(at.x), roundi(at.y)], "départ " + nm]
	slalom.stop(); run = {"on": false}; _toggle_map(false)
	_depart(home_spot[0], yaw); _message("", 0.0)

## la place est-elle libre pour un skieur ? (terrain, arbres, rochers, falaises, bâtiments, remontées)
func _is_free(c: Vector2, r: float) -> bool:
	if not core.inside(c.x, c.y, EDGE) or mask.building(c.x, c.y) > 0.1 or core.normal(c.x, c.y, 3.0).y < 0.66: return false
	var y := core.height(c.x, c.y); var t := forest.nearest(c.x, c.y, r + 1.5); var k := rocks.nearest(c.x, c.y, r + 1.0)
	for q in [Vector2(1.6, 0), Vector2(-1.6, 0), Vector2(0, 1.6), Vector2(0, -1.6)]:      # pas collé à une paroi
		if solids.ground(c.x + q.x, c.y + q.y, y + 6.0)[0] > core.height(c.x + q.x, c.y + q.y) + 0.5: return false
	return (t.i < 0 or t.d - t.rad > r - 1.0) and (k.i < 0 or k.d - k.rad > r - 1.0) and solids.ground(c.x, c.y, y + 3.0)[0] < y + 0.3 and solids.wall(c, 1.2, y + 0.3, y + 2.0).is_empty() and station.hit(c, r, y + 1.0).is_empty()

## [cap, qualité] du départ : le long de la piste, sinon la pente ; dégagé sur 25 m, sans creux ni remontée
func _way_down(c: Vector2) -> Array:
	var y := core.height(c.x, c.y); var a := _piste_at(c.x, c.y); var best := 0.0; var bs := -1e9; var along := Vector2.ZERO
	if a.size() > 0 and mask.piste(c.x, c.y) > 0.3:
		along = (a[1] - a[0]).normalized()
		if core.height(a[0].x, a[0].y) < core.height(a[1].x, a[1].y): along = -along
	for i in 48:
		var d := Vector2.from_angle(i * TAU / 48.0); var sc := d.dot(along) * 1.5; var last := y
		for q in [3.0, 7.0, 12.0, 18.0, 25.0, 35.0]:
			var g := core.height(c.x + d.x * q, c.y + d.y * q); sc -= maxf(0.0, g - last) * 3.0; last = g
		sc += clampf((y - last) / 35.0, -1.0, 1.0) * 2.0
		for q in [5.0, 10.0, 15.0, 20.0, 25.0]:
			var p: Vector2 = c + d * float(q)
			if not core.inside(p.x, p.y, EDGE) or not _is_free(p, 1.6): sc -= 0.8 * (1.0 - q / 35.0)
		if sc > bs: bs = sc; best = atan2(d.x, d.y)
	return [best, bs]

## T : remis debout sur la piste la plus proche, sans perdre sa descente
func _replace_here(margin := 60.0) -> void:
	var q := Vector2(skier.pos.x, skier.pos.z)
	var bd := 1e9; var at := q; var dir := Vector2(sin(skier.yaw), cos(skier.yaw))
	for p in features["pistes"]:
		if p.get("area", false): continue
		var pts: Array = p["pts"]
		for k in pts.size() - 1:
			var a := Vector2(pts[k][0], pts[k][1]); var b := Vector2(pts[k + 1][0], pts[k + 1][1])
			var c := Geometry2D.get_closest_point_to_segment(q, a, b)
			if c.distance_to(q) < bd and core.inside(c.x, c.y, margin) and a.distance_to(b) > 0.1:
				bd = c.distance_to(q); at = c
				dir = (b - a).normalized() * (1.0 if core.height(a.x, a.y) >= core.height(b.x, b.y) else -1.0)
	var y := core.height(at.x, at.y); var o := at
	if not solids.wall(at, 0.6, y + 0.3, y + 1.7).is_empty():      # l'axe de la piste passe dans un bâtiment ou une gare : la place libre la plus proche
		for i in range(1, 1500):
			var c := o + Vector2.from_angle(i * 2.39996) * 0.8 * sqrt(float(i))
			if _is_free(c, 1.6): at = c; break
	skier.place(at.x, at.y, atan2(dir.x, dir.y)); _snap_view(); tracks.reset(); wake.cut(); vive.coupe()
	if not run.is_empty(): run.last = skier.pos

## pistes qui descendent hors du terrain : une ligne de filets les ferme, au lieu d'un mur invisible
func _closures() -> void:
	for l in JSON.parse_string(FileAccess.get_file_as_string("res://data/filets.json")):      # filets de sécurité posés le long d'une piste (Clair Blanc : on tomberait depuis la bleue)
		var nets := []
		for i in l.size() - 1:
			var a := Vector2(l[i][0], l[i][1]); var b := Vector2(l[i + 1][0], l[i + 1][1]); var d := (b - a).normalized(); var k := maxi(1, roundi(a.distance_to(b) / 5.9))
			for j in k:
				var c := a.lerp(b, (j + 0.5) / k); var y := core.height(c.x, c.y); var p0 := c - d * 2.9; var p1 := c + d * 2.9; var x := Vector3(p1.x - p0.x, core.height(p1.x, p1.y) - core.height(p0.x, p0.y), p1.y - p0.y)
				nets.append([Transform3D(Basis(x / 5.8, Vector3.UP, Vector3(d.x, 0, d.y).cross(Vector3.UP)), Vector3(c.x, y - 0.05, c.y)), Color.WHITE])
		if not nets.is_empty(): station._many("Filet", nets, 900.0, self)
	var done := []; var m := Skier.EDGE + 8.0
	for p in features["pistes"]:
		if p.get("area", false): continue
		for i in p["pts"].size() - 1:
			var a := Vector2(p["pts"][i][0], p["pts"][i][1]); var b := Vector2(p["pts"][i + 1][0], p["pts"][i + 1][1])
			if core.inside(a.x, a.y, m) == core.inside(b.x, b.y, m): continue
			var o := b if core.inside(a.x, a.y, m) else a; var q := a if o == b else b
			for n in 12:                       # point exact où la piste franchit la limite
				var c := (o + q) * 0.5
				if core.inside(c.x, c.y, m): q = c
				else: o = c
			var qc := q - Vector2(core.cx, core.cz); var e := Vector2(signf(qc.x), 0) if absf(qc.x) > absf(qc.y) else Vector2(0, signf(qc.y)); var side := Vector2(-e.y, e.x)
			if done.any(func(d): return d.distance_to(q) < 30.0): continue
			done.append(q); var nets := []
			for sd: float in [-1.0, 1.0]:
				var k := 0 if sd > 0.0 else 1
				while k < 9 and (k < 3 or mask.piste(q.x + side.x * sd * k * 6.0, q.y + side.y * sd * k * 6.0) > 0.2):
					var c := q + side * sd * k * 6.0; k += 1
					if core.inside(c.x, c.y, Skier.EDGE): nets.append([Transform3D(Basis(Vector3.UP, atan2(e.x, e.y)), Vector3(c.x, core.height(c.x, c.y), c.y)), Color.WHITE])
			if nets.size() > 0: station._many("Filet", nets, 900.0, self)      # un groupe par piste : la distance d'affichage se mesure au centre du groupe

var _edge_t := 0.0
## bord du terrain : prévient, puis ramène au départ au lieu de laisser le skieur coincé
func _edge(dt: float) -> void:
	var p := skier.pos - Vector3(core.cx, 0, core.cz); var m := maxf(absf(p.x), absf(p.z)); var end := core.half - Skier.EDGE
	if m > end - 14.0 and (skier.speed() < 3.0 or m > end - 1.0): _edge_t += dt
	else: _edge_t = maxf(0.0, _edge_t - dt * 2.0)
	var out := skier.vel.x * signf(p.x) if absf(p.x) > absf(p.z) else skier.vel.z * signf(p.z)
	if _edge_t > 0.25 or (m > end - 90.0 and out > 4.0 and m + out * 4.0 > end): _message("Fin du domaine", 0.6)
	if _edge_t > 1.8: _edge_t = 0.0; _replace_here(150.0); _message("Fin du domaine", 2.0)

var _slow_t := 0.0
func _track_run(dt: float) -> void:
	if run.is_empty() or slalom.pris(): return
	run.time += dt; run.vmax = maxf(run.vmax, skier.speed() * 3.6)
	var stepd := skier.pos.distance_to(run.last)
	if stepd < 10.0: run.dist += stepd
	if not skier.assis.is_empty(): _avance_heure(skier.pos.y - run.last.y if stepd < 10.0 else 0.0)
	run.last = skier.pos
	var kl := radar.step(dt, skier); if not kl.is_empty(): _radar(kl)
	chrono.step(dt, skier, run); _brush_end(dt); monde.step(dt, skier.pos, skier.vel); _lift_here(); _park_step(dt)
	_slow_t = _slow_t + dt if skier.speed() < 1.5 and skier.crash_t <= 0.0 and _at_lift < 0 and skier.assis.is_empty() else 0.0
	if _neuf and skier.on_piste < 0.3 and _slow_t > 4.0 and _slow_t < 9.0 and _msg_t <= 0.0: _message("T : revenir sur la piste", 0.4)
	for n in chrono.sounds: audio.play(n, 0.45)
	chrono.sounds.clear()

## passage au radar du Kilomètre Lancé : la vitesse deux secondes, en or si c'est un record
func _radar(k: Dictionary) -> void:
	var fou: bool = k.v > Radar.JEUX; var bat: bool = k.record and k.avant > 0.0
	_figure(Radar.nb(k.v) + " km/h", 5 if fou else 2 if bat else 0, "Plus vite qu'aux Jeux de 1992" if fou else "Record" if bat else "Record  " + Radar.nb(k.avant) if k.avant > 0.0 and not k.record else "")
	audio.play("medal" if bat or fou else "gate", 0.4 if bat or fou else 0.3); _new_tricks(figures.vitesse(k.v))

## passage dans le snowpark : les points des figures s'additionnent de l'entrée à la sortie, record gardé
var _park := {"on": false, "pts": 0, "n": 0, "out": 0.0}
const PARK := "user://snowpark.json"
var _park_hint := false          # rappel des touches, une fois par partie
func _park_step(dt: float) -> void:
	var s := parc.where(Vector2(skier.pos.x, skier.pos.z)).x
	if not _park.on:
		if s > 60.0 and s < 170.0: _park = {"on": true, "pts": 0, "n": 0, "out": 0.0}
		if _park.on and _neuf and not _park_hint: _park_hint = true; _message("Rails et box :  ←→ en travers   Espace sauter", 4.0)
		return
	_park.out = _park.out + dt if s < 0.0 or s > 690.0 else 0.0
	if _park.out < 1.6: return
	_park.on = false
	if _park.n == 0: return
	var old := int(GameMenu.nombre(GameMenu.lire(PARK).get("record")))
	var rec: bool = _park.pts > old
	if rec and not (args.has("sim") or args.has("shot")): GameMenu.ecrire(PARK, {"record": _park.pts})
	_message("Snowpark  ·  %d points" % _park.pts + ("\nnouveau record" if rec else ""), 3.0)
	if rec: audio.play("medal", 0.35)
	_new_tricks(figures.passage(_park.pts))

## nuage d'éclats : choc, réception, jeune sapin traversé
func _puff(force: float) -> void:
	burst.global_position = v_pos + Vector3(0, 0.25, 0)
	(burst.process_material as ParticleProcessMaterial).direction = (skier.vel * 0.12 + Vector3.UP).normalized()
	burst.amount_ratio = force; burst.restart()

## sapins frôlés à la suite : la série monte tant qu'on enchaîne en moins de 3 s ; une chute la perd
var _brush := [0, 0.0]
func _near() -> void:
	if slalom.pris(): return
	_brush[0] += 1; _brush[1] = 3.0; audio.play("whoosh", minf(0.6, 0.25 + 0.04 * _brush[0]))
	if _brush[0] >= 3: _figure("%d sapins frôlés" % _brush[0]); _fig_t = 0.8

func _brush_end(dt: float) -> void:
	if _brush[0] == 0: return
	_brush[1] -= dt
	if _brush[1] > 0.0: return
	var n: int = _brush[0]; _brush = [0, 0.0]
	if n < 3: return
	var pts := 10 * n * (n + 1) / 2; feats.near = maxi(feats.near, n); _figure("%d sapins frôlés" % n); _new_tricks(figures.brushed(n, pts)); _gain(pts)

## bosses : une série de virages en cadence vient de finir sans chute
func _moguls(n: int) -> void:
	if slalom.pris() or n < 4: return
	var pts := 25 * n; _figure("%d virages dans les bosses" % n); _new_tricks(figures.moguls(n, pts)); _gain(pts)

## progression par secteur, pour la page « Carnet » du menu
func _carnet() -> Array:
	var o := []
	for s in ["Arc 1600", "Arc 1800", "Vallandry – Peisey", "Arc 2000", "Aiguille Rouge", "Villaroger"]: o.append([s, monde.total_stars(s)])
	o.append(["Tout le domaine", monde.total_stars()]); return o

## exploits depuis le lancement du jeu, montrés dans le menu Échap
var feats := {"style": 0, "jump": 0.0, "pts": 0, "trick": "", "near": 0}
func _feats() -> String:
	var g := {"or": 0, "argent": 0, "bronze": 0}; var n := 0
	for l in chrono.lines:
		if not chrono.best.has(l.name): continue
		var md := chrono.medal(l.name, chrono.best[l.name].time); n += 1
		if md != "": g[md] += 1
	var t := PackedStringArray(["Parcours chronométrés   %d / %d" % [n, chrono.lines.size()], "Or %d     Argent %d     Bronze %d" % [g.or, g.argent, g.bronze]])
	if not slalom.best.is_empty(): t.append("Slalom   " + GameMenu.fmt(slalom.best.time))
	if feats.style > 0: t.append("\nCette fois   %s points" % Figures.spaced(feats.style))
	if feats.jump > 5.0: t.append("Plus long saut   %d m" % roundi(feats.jump))
	if feats.trick != "": t.append("%s   %d points" % [feats.trick, feats.pts])
	if feats.near > 0: t.append("%d sapins frôlés à la suite" % feats.near)
	return "\n".join(t)

var lips := PackedVector2Array()          # lèvres des tremplins et des sauts naturels
func _jumped(j: Dictionary) -> void:
	feats.jump = maxf(feats.jump, j.d)
	if not run.is_empty(): run.jumps += 1; run.best_jump = maxf(run.best_jump, j.d)
	if slalom.pris():
		if j.get("elan", 0.0) >= 0.005: _feter(j.trick.name, j.trick.pts, j.elan, true, j.trick.grabs)
		return
	var k: Dictionary = j.trick; j.lieu = parc.module(Vector2(skier.takeoff.x, skier.takeoff.z))
	if k.pts == 0 or (j.d < 3.0 and j.t < 1.2):              # sautiller sur place n'est pas un saut
		if j.d > 12.0: _figure("%d m" % roundi(j.d))
		if k.pts == 0: _new_tricks(figures.jump(j, 0, false, 0))
		return
	var pts: int = k.pts + roundi(j.d) * 5
	if j.clean: pts = roundi(pts * 1.25)
	var lip := false
	for q in lips: if q.distance_squared_to(Vector2(skier.takeoff.x, skier.takeoff.z)) < 64.0: lip = j.d > 8.0; break
	pts = pts * 2 if lip else roundi(pts * clampf(j.d / 10.0, 0.3, 1.0))      # lancé d'un tremplin : le vrai spot paie double ; un petit saut sur du plat, presque rien
	if not run.is_empty(): run.kinds = run.get("kinds", {}).merged({k.name: true})
	pts = _score(k.name, pts, k.pts, j.get("elan", 0.0), k.grabs)
	_new_tricks(figures.jump(j, pts, skier.on_piste < 0.3 and not _park.on, run.get("kinds", {}).size()))

## toute source de points passe par ici : total de la partie, total gardé, et rang annoncé d'une ligne en bas
func _gain(n: int) -> bool:
	feats.style += n; var r := figures.gain(n)
	if r > 0: _tell("Rang %s" % Figures.RANKS[r][0] + ("   ·   %s" % Figures.prize(r) if Figures.prize(r) != "" else ""), 7.0); audio.play("medal", 0.35)
	return r > 0

## figures et exploits réussis pour la première fois (clefs) : une ligne en bas, et parfois un masque gagné ; elle laisse la place à un rang tout juste atteint
func _new_tricks(l: PackedStringArray) -> void:
	if l.is_empty(): return
	var fig := Array(l).filter(func(k): return not Figures.exploit(k)); var ex := Array(l).filter(func(k): return Figures.exploit(k)); var t := PackedStringArray(); var c := figures.count()
	if fig.size() > 0: t.append("%s   ·   %d / %d" % ["Nouvelle figure" if fig.size() == 1 else "Nouvelles figures", c.x, c.y])      # son nom vient de s'afficher
	if ex.size() > 0: t.append("%s   ·   %s" % ["Exploit" if ex.size() == 1 else "Exploits", ", ".join(PackedStringArray(ex.map(Figures.nom)))])
	var dons := PackedStringArray(Array(fig).map(Figures.cadeau).filter(func(g): return g != "")); var rang := _find_t > 1.0 and hud_found.text.begins_with("Rang")
	if not dons.is_empty(): _tell("\n".join(([hud_found.text] if rang else []) + Array(dons)), 8.0); return      # un cadeau ne se perd jamais, même quand la figure fait aussi monter de rang
	var s := "\n".join(t)
	if not rang:
		_tell(s, 5.0)
		if _fig_n == 0 or _fig_age > 0.1: audio.play("find", 0.45)      # une grosse figure a déjà son accord

## points d'une figure ou d'un rail
func _score(nm: String, p: int, dur: int, elan := 0.0, grabs := []) -> int:
	if not _style.has("list"): _style.list = []
	_style.n = _style.list.count(nm); _style.list.append(nm)                    # parmi les six dernières : alterner deux figures ne trompe personne
	if _style.list.size() > 6: _style.list.pop_front()
	_spots = _spots.filter(func(q): return q[1] > skier.t - 45.0); var at := Vector2(skier.pos.x, skier.pos.z)
	_style.n += 2 * _spots.filter(func(q): return at.distance_squared_to(q[0]) < 400.0).size(); _spots.append([at, skier.t])      # ni sautiller sur place
	var pts := roundi(p / (1.0 + 0.5 * _style.n) / 10.0) * 10                   # toujours la même figure rapporte de moins en moins
	var rang := _gain(pts)
	if pts > feats.pts: feats.pts = pts; feats.trick = nm
	if _park.on: _park.pts += pts; _park.n += 1
	if not run.is_empty():
		run.style = run.get("style", 0) + pts
		if pts > int(run.get("best_pts", 0)): run.best_pts = pts; run.best_trick = nm
	_feter(nm, dur, elan, not rang, grabs)
	if pts >= 150: reseau.nouvelle(nm)
	return pts

## un rail ou un box vient d'être quitté
func _railed(j: Dictionary) -> void:
	if slalom.pris(): return
	_new_tricks(figures.rail(j, _score(j.name, j.pts, j.pts)))

func wild_lines() -> Array: return chrono.lines.filter(func(l): return l.has("free"))
const DIFF := {"novice": ["verte", Color(0.13, 0.64, 0.29)], "easy": ["bleue", Color(0.12, 0.44, 0.88)], "intermediate": ["rouge", Color(0.85, 0.15, 0.17)],
	"advanced": ["noire", Color(0.1, 0.1, 0.1)], "expert": ["noire", Color(0.1, 0.1, 0.1)], "freeride": ["itinéraire", Color(0.94, 0.54, 0.11)], "park": ["snowpark", Color(0.42, 0.18, 0.72)]}

func _index_pistes() -> void:
	for p in features["pistes"]:
		if p.get("area", false) or str(p["name"]) == "": continue
		var pts: Array = p["pts"]
		for k in pts.size() - 1:
			var a := Vector2(pts[k][0], pts[k][1])
			var b := Vector2(pts[k + 1][0], pts[k + 1][1])
			var n := maxi(2, ceili(a.distance_to(b) / 24.0))      # tous les 24 m : aucune case oubliée sur les longs tronçons
			for i in n + 1:
				var q := a.lerp(b, float(i) / n)
				var key := Vector2i(floori(q.x / 32.0), floori(q.y / 32.0))
				if not _piste_grid.has(key): _piste_grid[key] = []
				_piste_grid[key].append([a, b, p["name"], p["diff"]])

func _piste_at(x: float, z: float, keep := "") -> Array:      # keep : nom déjà affiché, gardé tant que l'autre piste n'est pas nettement plus proche
	var best := []
	var bd := 26.0
	var q := Vector2(x, z)
	for i in range(-1, 2):
		for j in range(-1, 2):
			for seg in _piste_grid.get(Vector2i(floori(x / 32.0) + i, floori(z / 32.0) + j), []):
				var d := Geometry2D.get_closest_point_to_segment(q, seg[0], seg[1]).distance_to(q)
				if seg[2] == keep: d -= 4.0
				if d < bd: bd = d; best = seg
	return best

## hors-piste : l'itinéraire suivi, sinon le lieu déjà découvert le plus proche
func _where(p: Vector2) -> String:
	var bd := 45.0; var o := ""
	for s in _wild:
		if absf(s[0].x - p.x) > 80.0 or absf(s[0].y - p.y) > 80.0: continue
		var d := Geometry2D.get_closest_point_to_segment(p, s[0], s[1]).distance_to(p)
		if d < bd: bd = d; o = "   ·   " + str(s[2])
	if o != "": return o
	bd = 650.0
	for l in monde.places:
		if l.k in ["trouvaille", "decor", "secret"] or not monde.found.has(l.n): continue
		var d := Vector2(l.x, l.z).distance_to(p)
		if d < bd: bd = d; o = "   ·   " + str(l.n)
	return o

func _update_hud(dt: float) -> void:
	var hide := menu.visible
	if hide or map_view.visible: dt = 0.0      # un message ou le résultat du slalom ne s'efface pas pendant qu'il est caché
	for c in [mini_map, hud_speed, hud_msg]: c.visible = not hide
	hud_heure.visible = not hide and int(menu.opts.get("montre", 1)) == 1; if hud_heure.visible: hud_heure.text = Mood.en_clair(heure())
	var foy := _foyer(); var vu := spect.on(); hud_speed.text = str(roundi((spect.ami().vel.length() if vu and spect.ami() != null else skier.speed()) * 3.6))
	var ps := _piste_at(foy.x, foy.z, _ici)
	if ps.size() > 0 and str(ps[2]) != "": _ici = str(ps[2])
	else:
		_area_t -= dt
		if _area_t <= 0.0: _area_t = 0.4; _area = _where(Vector2(foy.x, foy.z))
		_ici = ("Hors-piste" + _area) if (mask.piste(foy.x, foy.z) if vu else skier.on_piste) < 0.3 else ""
	# annoncé une fois, quand on y est depuis une demi-seconde ; les liaisons sans nom et le même lieu retrouvé ne redisent rien
	_ici_t = _ici_t + dt if _ici == _ici_vu else 0.0; _ici_vu = _ici
	_nouv_t -= dt
	if _ici_t > 0.5 and _ici != "" and _ici != _ici_dit and _nouv_t <= 0.0: _ici_dit = _ici; hud_piste.text = _ici; _piste_t = 2.6
	if _nouv and _piste_t <= 0.0 and _ici_t > 3.0 and not hide and not vu and not menu.visible and skier.grounded and not slalom.pris(): _nouv = false; hud_piste.text = "Powder %s disponible" % Nouveau.version; _piste_t = 5.0; _nouv_t = 5.0
	_piste_t -= dt; hud_piste.modulate.a = clampf(_piste_t * 2.0, 0.0, 1.0); hud_piste.visible = _piste_t > 0.0 and not hide
	_fig_t -= dt; hud_fig.modulate.a = clampf(_fig_t * 2.0, 0.0, 1.0); hud_fig.visible = _fig_t > 0.0 and not hide; hud_sous.visible = hud_fig.visible; hud_sous.modulate.a = hud_fig.modulate.a
	if hud_fig.visible:                  # arrive d'un petit bond, d'autant plus franc qu'elle est difficile
		hud_fig.position = Vector2((ui.size.x - hud_fig.size.x) * 0.5, ui.size.y - FIG_Y - hud_fig.size.y + (0.0 if hud_sous.text != "" else 30.0)); hud_sous.reset_size(); hud_sous.position = Vector2((ui.size.x - hud_sous.size.x) * 0.5, ui.size.y - FIG_Y - 10.0)
		_fig_age += dt; hud_fig.pivot_offset = hud_fig.size * Vector2(0.5, 1.0); hud_fig.scale = Vector2.ONE * (1.0 + (0.04 + 0.05 * _fig_n) * exp(-_fig_age * 5.0) * cos(_fig_age * 11.0)); hud_fig.material.set_shader_parameter("t", _fig_age if _fig_n >= 3 else 9.0)
	if not hide and not vu: jauge.suivre(skier, dt)
	else: jauge.visible = false
	var racing := slalom.state in ["run", "count"] and not hide
	hud_msg.modulate = Color(1.0, 0.36, 0.30) if racing and slalom.bad and slalom.split_t > 0.0 else Color.WHITE
	if slalom.state == "done":
		_slalom_t -= dt
		if _slalom_t <= 0.0 or not chrono.live.is_empty(): slalom.stop()      # un chrono de piste part : il prend la place du résultat
	var c := chrono.shown
	if slalom.state == "done": c = _slalom_end
	elif racing: c = {"title": "Slalom  ·  Cachette", "time": slalom.total(), "k": float(slalom.next) / (slalom.gates.size() - 1), "diff": "intermediate", "hot": 0,
		"info": "Porte %d / %d" % [mini(slalom.next, slalom.gates.size() - 1), slalom.gates.size() - 1] + ("" if slalom.best.is_empty() else "   Record " + GameMenu.fmt(slalom.best.time))}
	_panneau = c; if vu: c = reseau.chrono_de(spect.ami())      # on regarde un ami : c'est son chrono qu'on lit
	hud_panel.visible = not c.is_empty() and not hide
	if hud_panel.visible:
		var tt := str(c.title)
		if hud_title.text != tt: hud_title.text = tt; _fit_panel()
		hud_time.visible = c.time >= 0.0
		if hud_time.visible: hud_time.text = GameMenu.fmt(c.time)
		hud_time.modulate = Color(1.0, 0.45, 0.38) if c.get("perd", false) else Color.WHITE      # trop loin : le chrono rougit, il va s'arrêter
		if hud_info.text != c.info: hud_info.text = c.info; _fit_panel()
		hud_info.modulate = [Color(1.0, 0.45, 0.38), Color.WHITE, Color(0.55, 1.0, 0.62)][int(c.hot) + 1]
	jauge.position.y = move_toward(jauge.position.y, 60.0 + hud_panel.size.y if hud_panel.visible else 40.0, dt * 600.0)      # sous le chrono quand il est là
	if racing:
		if slalom.state == "count": hud_msg.text = str(ceili(slalom.count)) + "\n" + slalom.goals(); _msg_t = 0.05
		elif slalom.time < 0.8: hud_msg.text = "Partez !"; _msg_t = 0.05
		elif slalom.split_t > 0.0: hud_msg.text = slalom.split_msg; _msg_t = 0.05
	if _first_run and not menu.visible and not map_view.visible: _first_run = false; _rappel()      # première fois sur les skis, d'où qu'on parte
	_hint_t -= dt; hud.modulate.a = clampf(_hint_t, 0.0, 1.0); hud.visible = not hide and _hint_t > 0.0
	hud_fps.visible = bench.on or bool(menu.opts.fps) or menu.page == "image"
	if hud_fps.visible: hud_fps.text = bench.label() if bench.on else "%d images/s" % Engine.get_frames_per_second()
	_find_t -= dt; hud_find.visible = _find_t > 0.0 and not hide and not map_view.visible; hud_find.modulate.a = clampf(_find_t * 2.5, 0.0, 1.0); hud_find.position.x = (hud_find.get_parent_control().size.x if hud_find.get_parent_control() != null else get_viewport().get_visible_rect().size.x) / 2.0 - hud_find.size.x / 2.0
	if _msg_t > 0.0:
		_msg_t -= dt
		if _msg_t <= 0.0: hud_msg.text = ""
	hud_msg.visible = hud_msg.text != "" and not hide
	hud.position.y = maxf(250.0, hud_msg.position.y + hud_msg.get_minimum_size().y + 12.0) if hud_msg.visible else 250.0      # le rappel des touches, sous le message
	hud_msg.position.y = maxf(110.0, hud_find.position.y + hud_find.size.y + 8.0) if hud_find.visible else 110.0      # jamais l'un sur l'autre
	if hud_msg.offset_left != 0.0 or hud_msg.offset_right != 0.0: hud_msg.offset_left = 0.0; hud_msg.offset_right = 0.0
	var cap: float = spect.ami().cap if vu and spect.ami() != null else skier.heading()
	var at := Vector2(foy.x, foy.z)      # redessinée seulement quand elle a bougé d'un tiers de pixel ou tourné d'un degré
	if at.distance_squared_to(mini_map.center) > (0.5 if _q.res > 1 else 4.0) or absf(angle_difference(cap, mini_map.player_yaw)) > 0.02:
		mini_map.center = at; mini_map.player = foy; mini_map.player_yaw = cap; mini_map.queue_redraw()
	for r: Repere in [repere] + reperes.values(): r.suivre(camera, foy, not hide and not map_view.visible and not slalom.pris() and not bench.on, dt)
	if map_view.visible:
		map_view.player = skier.pos; map_view.player_yaw = skier.heading()
