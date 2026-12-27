class_name Contours extends CompositorEffect
## Très légère : contours à la vraie taille de l'écran, pour un PC sans carte graphique. La montagne reste calculée en petit (aisance.gd), mais avec quatre places de contour par point ;
## contours.glsl les remet chacune à sa place dans une image de la taille de l'écran, étalonnage compris (le moteur n'a plus ni lissage ni agrandissement à faire).
var env: Environment
var image := Texture2DRD.new()      # à montrer sous l'interface, dès que « prete »
var prete := false
var taille := Vector2i(2, 2)        # celle de l'écran
var rd: RenderingDevice
var _sh: RID; var _pi: RID; var _sa: RID; var _doux: RID; var _im: RID
var _t := Vector2i.ZERO

func _init() -> void:
	effect_callback_type = EFFECT_CALLBACK_TYPE_POST_TRANSPARENT; RenderingServer.call_on_render_thread(_prepare)
func _prepare() -> void:
	rd = RenderingServer.get_rendering_device(); if rd == null: return
	_sh = rd.shader_create_from_spirv((load("res://shaders/contours.glsl") as RDShaderFile).get_spirv()); if _sh.is_valid(): _pi = rd.compute_pipeline_create(_sh); _sa = rd.sampler_create(RDSamplerState.new()); var e := RDSamplerState.new(); e.min_filter = RenderingDevice.SAMPLER_FILTER_LINEAR; e.mag_filter = RenderingDevice.SAMPLER_FILTER_LINEAR; _doux = rd.sampler_create(e)
func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE and rd != null:
		image.texture_rd_rid = RID()
		for r in [_im, _sh, _sa, _doux]: if r.is_valid(): rd.free_rid(r)

static func _filmique(x: float) -> float: return (x * (0.88 * x + 0.06) + 0.002) / (x * (0.88 * x + 0.60) + 0.06) - 0.01 / 0.30

func _render_callback(_type: int, data: RenderData) -> void:
	if rd == null or not _pi.is_valid() or env == null: return
	var b := data.get_render_scene_buffers() as RenderSceneBuffersRD; if b == null or b.get_msaa_3d() != RenderingServer.VIEWPORT_MSAA_4X: return
	var ms := b.get_color_layer(0, true); if not ms.is_valid(): return
	if _t != taille:
		image.texture_rd_rid = RID(); if _im.is_valid(): rd.free_rid(_im)
		var f := RDTextureFormat.new(); f.width = taille.x; f.height = taille.y; f.format = RenderingDevice.DATA_FORMAT_R8G8B8A8_UNORM; f.usage_bits = RenderingDevice.TEXTURE_USAGE_STORAGE_BIT | RenderingDevice.TEXTURE_USAGE_SAMPLING_BIT | RenderingDevice.TEXTURE_USAGE_CAN_COPY_FROM_BIT
		_im = rd.texture_create(f, RDTextureView.new()); image.texture_rd_rid = _im; _t = taille
	var t := b.get_internal_size(); var double := 2.0 if RenderingServer.get_current_rendering_method() == "mobile" else 1.0      # le rendu simplifié range les couleurs à moitié de leur valeur
	var u0 := RDUniform.new(); u0.binding = 0; u0.uniform_type = RenderingDevice.UNIFORM_TYPE_SAMPLER_WITH_TEXTURE; u0.add_id(_sa); u0.add_id(ms)
	var u1 := RDUniform.new(); u1.binding = 1; u1.uniform_type = RenderingDevice.UNIFORM_TYPE_IMAGE; u1.add_id(_im)
	if env.adjustment_color_correction == null: return
	var u2 := RDUniform.new(); u2.binding = 2; u2.uniform_type = RenderingDevice.UNIFORM_TYPE_SAMPLER_WITH_TEXTURE; u2.add_id(_doux); u2.add_id(RenderingServer.texture_get_rd_texture(env.adjustment_color_correction.get_rid()))
	var c := PackedFloat32Array([_t.x, _t.y, t.x, t.y, env.tonemap_exposure * double, 1.0 / _filmique(env.tonemap_white), env.adjustment_contrast, env.adjustment_saturation]).to_byte_array()
	var l := rd.compute_list_begin(); rd.compute_list_bind_compute_pipeline(l, _pi); rd.compute_list_bind_uniform_set(l, UniformSetCacheRD.get_cache(_sh, 0, [u0, u1, u2]), 0); rd.compute_list_set_push_constant(l, c, c.size())
	rd.compute_list_dispatch(l, ceili(_t.x / 8.0), ceili(_t.y / 8.0), 1); rd.compute_list_end(); prete = true
