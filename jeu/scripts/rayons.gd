class_name Rayons extends CompositorEffect
## Rayons de soleil dans l'air, à contre-jour, coupés par les sapins, les crêtes et les immeubles.
## Rendu complet seulement, Moyenne et Haute (« Neige soulevée » au moins « Moyenne », comme l'éclat du soleil). Dos au soleil, rien n'est calculé.
## Quatre temps sur une image de côté quatre fois plus petit (rayons_flou.glsl ; r : clarté du soleil encore visible, g : ce qu'elle serait sans obstacle) :
## 0 le ciel visible autour du soleil ; 1 et 2 étiré vers le soleil, par pas de plus en plus courts : dix points puis huit en valent quatre-vingts, sans trou, donc ni bandes ni grain ;
## 3 le contraste : un rayon n'existe que par l'ombre d'à côté. Ce qui passe est comparé à ce qui passe à gauche et à droite, surtout au plus clair des deux côtés : entre deux sapins le rayon est franc, au bord d'une crête, sombre d'un seul côté, il reste léger ; ciel dégagé, il ne reste rien, au lieu d'un voile gris sur toute l'image. Les plus vifs sont tassés et tous s'éteignent loin du soleil (une crête nette en ferait des phares), puis fondus avec l'image précédente.
## Enfin la pose (rayons_pose.glsl) : rien à moins de 20 m, et peu sur un sapin à 40 m : le skieur reste noir, un arbre n'est pas sali ; de plus en plus avec la distance, puis moins au-delà de 100 m, où la brume fait déjà ce travail ; peu sur ce qui est déjà clair, pour que la neige ne blanchisse pas.
const FORCE := 39.0          # réglage général, choisi sur images : entre « discrets » (30) et « un peu plus marqués » (60) ; 0 : rien
const PORTEE := 90.0         # mètres d'air pour que les rayons se voient aux deux tiers
const CIEL := 0.45           # part des rayons posée sur le ciel, qui a déjà son éclat
var memoire := 0.45          # secondes de fondu d'une image à l'autre : un tronc qui passe devant le soleil ne clignote pas (0,12 : saccadé, vu par lui sur le film ; à-coups divisés par deux et demi)
var force := FORCE
var vers := Vector3.UP       # vers le soleil
var teinte := Vector3.ONE    # selon le moment de la journée (Mood.rayon)
var dt := 0.016
var pres := 0.3              # plan proche de la caméra : celui de la projection reçue ici est faux
var rd: RenderingDevice
var _sh := []                # programmes
var _pi := []
var _doux: RID; var _net: RID
var _im := []                # trois images de passage, deux de mémoire
var _taille := Vector2i.ZERO
var _tour := 0
var _la := Vector2(INF, INF)      # le soleil à l'image précédente

func _init() -> void:
	effect_callback_type = EFFECT_CALLBACK_TYPE_POST_TRANSPARENT; access_resolved_color = true; access_resolved_depth = true; RenderingServer.call_on_render_thread(_prepare)
func _prepare() -> void:
	rd = RenderingServer.get_rendering_device(); if rd == null: return
	for n in ["flou", "pose"]: var s := rd.shader_create_from_spirv((load("res://shaders/rayons_%s.glsl" % n) as RDShaderFile).get_spirv()); _sh.append(s); _pi.append(rd.compute_pipeline_create(s))
	var e := RDSamplerState.new(); _net = rd.sampler_create(e); e = RDSamplerState.new(); e.min_filter = RenderingDevice.SAMPLER_FILTER_LINEAR; e.mag_filter = RenderingDevice.SAMPLER_FILTER_LINEAR; _doux = rd.sampler_create(e)
func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE and rd != null: for r in _im + _sh + [_doux, _net]: if r.is_valid(): rd.free_rid(r)

func _images(t: Vector2i) -> void:
	for r in _im: rd.free_rid(r)
	_im = []; _taille = t; _la = Vector2(INF, INF)
	var f := RDTextureFormat.new(); f.width = t.x; f.height = t.y; f.format = RenderingDevice.DATA_FORMAT_R16G16_SFLOAT; f.usage_bits = RenderingDevice.TEXTURE_USAGE_SAMPLING_BIT | RenderingDevice.TEXTURE_USAGE_STORAGE_BIT | RenderingDevice.TEXTURE_USAGE_CAN_COPY_TO_BIT | RenderingDevice.TEXTURE_USAGE_CAN_COPY_FROM_BIT
	for i in 5: _im.append(rd.texture_create(f, RDTextureView.new())); rd.texture_clear(_im[i], Color.BLACK, 0, 1, 0, 1)
func _lie(p: int, a: RID, sa: RID, b: RID, sb: RID, o: RID) -> RID:
	var u := []; for k in 3:
		var x := RDUniform.new(); x.binding = k; x.uniform_type = RenderingDevice.UNIFORM_TYPE_IMAGE if k == 2 else RenderingDevice.UNIFORM_TYPE_SAMPLER_WITH_TEXTURE
		if k < 2: x.add_id([sa, sb][k])
		x.add_id([a, b, o][k]); u.append(x)
	return UniformSetCacheRD.get_cache(_sh[p], 0, u)
func _passe(p: int, u: RID, c: PackedFloat32Array, t: Vector2i) -> void:
	var l := rd.compute_list_begin(); rd.compute_list_bind_compute_pipeline(l, _pi[p]); rd.compute_list_bind_uniform_set(l, u, 0); rd.compute_list_set_push_constant(l, c.to_byte_array(), c.size() * 4)
	rd.compute_list_dispatch(l, ceili(t.x / 8.0), ceili(t.y / 8.0), 1); rd.compute_list_end()

## place du soleil dans l'image (0..1), et part des rayons à montrer : entière tant qu'il est dans l'image, éteinte à une demi-image du bord
static func place(cam: Transform3D, pr: Projection, v: Vector3) -> Array:
	var d := v * cam.basis; if d.z > -0.05: return [Vector2.ZERO, 0.0]
	var q := Vector2((d.x * pr.x.x + d.z * pr.z.x) / -d.z, (d.y * absf(pr.y.y) + d.z * pr.z.y) / -d.z); var dehors := maxf(maxf(absf(q.x), absf(q.y)) - 1.0, 0.0)
	return [Vector2(q.x * 0.5 + 0.5, 0.5 - q.y * 0.5), 1.0 - smoothstep(0.0, 1.0, dehors)]

func _render_callback(_type: int, data: RenderData) -> void:
	if rd == null or _pi.size() < 2 or force <= 0.0: return
	var b := data.get_render_scene_buffers() as RenderSceneBuffersRD; var sc := data.get_render_scene_data(); if b == null or sc == null: return
	var pr := sc.get_cam_projection(); var o := place(sc.get_cam_transform(), pr, vers); if o[1] <= 0.001: _la = Vector2(INF, INF); return
	var t := b.get_internal_size(); if t.x < 16 or t.y < 16: return
	var q := Vector2i(ceili(t.x / 4.0), ceili(t.y / 4.0)); if q != _taille: _images(q)
	var s: Vector2 = o[0]; var neuf := _la.x == INF; var g := Vector2.ZERO if neuf else _la - s; _la = s
	var c := PackedFloat32Array([s.x, s.y, g.x, g.y, float(t.x) / t.y, 0.0, 0.0 if neuf else exp(-dt / memoire), 0.0]); var z := b.get_depth_texture(); _tour = 1 - _tour; var garde: RID = _im[3 + _tour]; var passe: RID = _im[4 - _tour]
	_passe(0, _lie(0, z, _net, passe, _doux, _im[0]), c, q); c[5] = 1.0; _passe(0, _lie(0, _im[0], _doux, passe, _doux, _im[1]), c, q); c[5] = 2.0; _passe(0, _lie(0, _im[1], _doux, passe, _doux, _im[2]), c, q); c[5] = 3.0; _passe(0, _lie(0, _im[2], _doux, passe, _doux, garde), c, q)
	var k := teinte * (force * float(o[1])); _passe(1, _lie(1, garde, _doux, z, _net, b.get_color_texture()), PackedFloat32Array([k.x, k.y, k.z, PORTEE, pres, CIEL, 0.0, 0.0]), t)
