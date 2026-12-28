extends SceneTree
# clignote.gd : le sol change-t-il de clarté d'un coup, l'espace d'une image ? Vraie boucle du jeu, en virages ; chaque image est coupée en cases, une case bien plus sombre (ou plus claire) que l'image d'avant ET celle d'après est un défaut (image gardée).
#   . tests/env.sh; ecran --resolution 640x360 --fixed-fps 30 -s tests/clignote.gd -- --qualite=3 [--x=690 --z=390 --cap=-1.0] [--n=60] [--paliers=8] (change de palier « Rester fluide » toutes les 8 images) [--fsr=1] [--mood=1] [--garde=/tmp/x]
const C := Vector2i(16, 9)
## points impossibles (ni nombre ni infini valable, ou négatifs) dans l'image avant la lueur, tous objets confondus : la lueur les étale en grande tache noire
class Impossible extends CompositorEffect:
	const SRC := "#version 450\nlayout(local_size_x = 8, local_size_y = 8) in;\nlayout(rgba16f, set = 0, binding = 0) uniform readonly image2D im;\nlayout(std430, set = 0, binding = 1) buffer R { uint n; uint x; uint y; uint neg; uint fort; uint nx; uint ny; uint lum; } r;\nvoid main() { ivec2 i = ivec2(gl_GlobalInvocationID.xy); if (any(greaterThanEqual(i, imageSize(im)))) return; vec4 c = imageLoad(im, i); if (any(isnan(c.rgb)) || any(isinf(c.rgb))) { atomicAdd(r.n, 1u); r.x = uint(i.x); r.y = uint(i.y); } float m = min(c.r, min(c.g, c.b)), M = max(c.r, max(c.g, c.b)); atomicMax(r.lum, uint(clamp(M, 0.0, 60000.0) * 100.0)); if (m < -0.001) { atomicAdd(r.neg, 1u); uint f = uint(clamp(-m, 0.0, 60000.0) * 1000.0); if (atomicMax(r.fort, f) < f) { r.nx = uint(i.x); r.ny = uint(i.y); } } }"
	var n := 0; var neg := 0; var fort := 0.0; var lum := 0.0; var ou := Vector2i(-1, -1); var total := 0; var vus := 0; var _sh: RID; var _pi: RID; var _b: RID
	func _init() -> void: effect_callback_type = EFFECT_CALLBACK_TYPE_POST_TRANSPARENT; access_resolved_color = true
	func _render_callback(_t: int, d: RenderData) -> void:
		var b := d.get_render_scene_buffers() as RenderSceneBuffersRD; var rd := RenderingServer.get_rendering_device(); var tx := b.get_color_texture(); var t := b.get_internal_size(); vus += 1
		if not _sh.is_valid(): var s := RDShaderSource.new(); s.source_compute = SRC; _sh = rd.shader_create_from_spirv(rd.shader_compile_spirv_from_source(s)); _pi = rd.compute_pipeline_create(_sh); _b = rd.storage_buffer_create(32)
		var z := PackedByteArray(); z.resize(32); rd.buffer_update(_b, 0, 32, z); var u0 := RDUniform.new(); u0.uniform_type = RenderingDevice.UNIFORM_TYPE_IMAGE; u0.binding = 0; u0.add_id(tx); var u1 := RDUniform.new(); u1.uniform_type = RenderingDevice.UNIFORM_TYPE_STORAGE_BUFFER; u1.binding = 1; u1.add_id(_b)
		var l := rd.compute_list_begin(); rd.compute_list_bind_compute_pipeline(l, _pi); rd.compute_list_bind_uniform_set(l, UniformSetCacheRD.get_cache(_sh, 0, [u0, u1]), 0); rd.compute_list_dispatch(l, ceili(t.x / 8.0), ceili(t.y / 8.0), 1); rd.compute_list_end()
		var o := rd.buffer_get_data(_b).to_int32_array(); n = o[0]; neg = o[3]; ou = Vector2i(o[1], o[2]) if n > 0 else Vector2i(o[5], o[6]); fort = o[4] / 1000.0; lum = maxf(lum, o[7] / 100.0); if n + neg > 0: total += 1
func _initialize() -> void:
	var m = load("res://main.tscn").instantiate(); root.add_child(m); await process_frame
	var a: Dictionary = m.args; m.menu.opts.mood = int(a.get("mood", 1)); m._apply_options(); m.menu.close(); m._first_run = false; m.rocks.finish()
	for l in m.get_children(): if l is CanvasLayer and l != m.aisance.get("_toile"): l.visible = false
	var s: Skier = m.skier; var cap := 0.0; var ici := 0; var lieux: Array = String(a.get("lieux", "690/390/-1.0")).split(",")      # x/z/cap, un départ toutes les --n images
	var im_ := Impossible.new()
	if a.has("nan"): _roses(m); for k in 3: await process_frame
	if a.has("nan"): var co := Compositor.new(); var l0: Array = m.camera.compositor.compositor_effects if m.camera.compositor != null else []; co.compositor_effects = l0 + [im_]; m.camera.compositor = co
	for o: String in String(a.get("cache", "")).split(",", false): m.get(o).visible = false      # --cache=forest,buee : trouver l'objet en cause
	if a.has("nu"): for o in [m.forest, m.rocks, m.station, m.crowd]: o.visible = false      # --nu : sans arbres ni rochers, une branche devant la caméra ne compte plus, et tout va plus vite
	var saute := int(a.get("saute", 0))      # un saut toutes les --saute images
	var g := []; var im := []; var ev := []; var n := int(a.get("n", 60)); var pas := int(a.get("paliers", 0)); var mal := 0; var t0 := Time.get_ticks_msec(); var pal := 0; var roses := 0
	for i in n * lieux.size():
		var note := ""
		if i % n == 0: var q0: Array = Array(lieux[i / n].split("/")).map(func(w): return float(w)); cap = q0[2]; m._depart(Vector3(q0[0], 0, q0[1]), cap); s.vel = Vector3(sin(cap), 0, cos(cap)) * 14.0; m._snap_view(); ici = i
		if pas > 0 and i > 3 and i % pas == 0: pal = (pal + 1) % Aisance.PALIERS.size(); m.aisance._au_palier(pal, false); note = "palier %d" % pal
		var err := wrapf(s.yaw - cap, -PI, PI); var st := clampf((err - 0.5 * sin(i / 30.0 * 2.2)) * 1.8, -0.9, 0.9)
		for e in [["right", st], ["left", -st]]: if e[1] > 0.02: Input.action_press(e[0], e[1])
		else: Input.action_release(e[0])
		if saute > 0: if i % saute == 5: Input.action_press("jump")
		elif i % saute == 12: Input.action_release("jump")
		if a.has("schuss"): Input.action_press("tuck")
		await process_frame; await RenderingServer.frame_post_draw
		var p := root.get_texture().get_image(); p.convert(Image.FORMAT_RGB8); var q: Image = p.duplicate(); q.resize(C.x * 8, C.y * 8, Image.INTERPOLATE_BILINEAR); q.resize(C.x, C.y, Image.INTERPOLATE_BILINEAR)
		var l := PackedFloat32Array(); for y in C.y: for k in C.x: l.append(q.get_pixel(k, y).get_luminance())
		g.append(l); im.append(p); ev.append(note); if im.size() > 3: im[-4] = null
		if a.has("nan"):
			if im_.n + im_.neg > 0: print("IMPOSSIBLE image %d lieu %s : %d points, vers %s, %d négatifs jusqu'à -%.3f, pos %s" % [i, lieux[i / n], im_.n, im_.ou, im_.neg, im_.fort, s.pos]); im_.fort = 0.0
			var ro := 0; for y in range(0, p.get_height(), 2): for k in range(0, p.get_width(), 2): var c := p.get_pixel(k, y); if c.r > 0.6 and c.b > 0.6 and c.g < 0.5 * minf(c.r, c.b): ro += 1
			if ro > 0: roses += 1; print("ROSE image %d lieu %s : %d points, pos %s" % [i, lieux[i / n], ro, s.pos]); if a.has("garde"): p.save_png("%s_rose%d.png" % [a.garde, i])
		if i - ici < 4: continue
		var cs := []
		for k in range(C.x * 3, l.size()):
			var u: float = g[-3][k]; var v: float = g[-2][k]; var w: float = g[-1][k]
			if (v < minf(u, w) * 0.72 and minf(u, w) > 0.15) or v > maxf(u, w) * 1.4 + 0.05: cs.append(k)
		if cs.size() >= int(a.get("cases", 4)):
			mal += 1; print("CLIGNOTE image %d : %d cases sur %d, %.2f -> %.2f -> %.2f %s" % [i - 1, cs.size(), l.size() - C.x * 3, g[-3][cs[0]], g[-2][cs[0]], g[-1][cs[0]], ev[-2]])
			if a.has("garde"): for k in 3: im[-3 + k].save_png("%s_%d_%d.png" % [a.garde, i - 1, k])
	print("point le plus lumineux : %.1f" % im_.lum); print("CLIGNOTE bilan : %d défauts et %d images roses en %d images (points impossibles : %d images sur %d), %d s, v %.0f km/h" % [mal, roses, n * lieux.size(), im_.total, im_.vus, (Time.get_ticks_msec() - t0) / 1000, s.speed() * 3.6]); quit()
## --nan : tout point du sol dont le calcul est impossible est peint en rose vif (la lueur l'étalerait en noir)
func _roses(m) -> void:
	var garde_fou := "NORMAL = normalize((VIEW_MATRIX * vec4(nw, 0.0)).xyz);"
	var faux := "\n	bool faux = false; vec3 fx[4] = {ALBEDO, NORMAL, EMISSION, FOG.rgb}; for (int i = 0; i < 4; i++) faux = faux || any(isnan(fx[i])) || any(isinf(fx[i])); if (faux || isnan(v_sunlit) || isnan(FOG.a)) { ALBEDO = vec3(1.0, 0.0, 1.0); EMISSION = vec3(6.0, 0.0, 6.0); NORMAL = vec3(0.0, 0.0, 1.0); FOG = vec4(0.0); v_sunlit = 1.0; }"
	for e: ShaderMaterial in [m.terrain.material, m.terrain.vive] + m.terrain.mats:
		if e.shader.code.contains("bool faux"): continue
		var sh := Shader.new(); sh.code = e.shader.code.replace(garde_fou, garde_fou + faux); print("ROSE posé : ", sh.code != e.shader.code); e.shader = sh
