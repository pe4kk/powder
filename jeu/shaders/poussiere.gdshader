// Poussière de diamant : cristaux qui flottent autour de l'œil, dans une boîte qui le suit. Ils ne s'allument que par instants, surtout du côté du soleil.
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, shadows_disabled, cull_disabled, fog_disabled;
global uniform vec3 g_sun;
varying flat float v_c;
void vertex() {
	vec3 s = MODEL_MATRIX[3].xyz, B = vec3(26.0, 9.0, 26.0);
	vec3 q = s * B + vec3(sin(TIME * 0.31 + s.y * 40.0) * 0.4 + TIME * 0.25, -TIME * 0.18, cos(TIME * 0.27 + s.x * 40.0) * 0.4), w = CAMERA_POSITION_WORLD + (fract((q - CAMERA_POSITION_WORLD) / B) - 0.5) * B;
	vec3 d = w - CAMERA_POSITION_WORLD; float l = length(d); d /= l; float c = max(dot(d, g_sun), 0.0), ph = fract(s.x * 71.3 + s.z * 17.0 + dot(d, vec3(9.0, 13.0, 7.0)) + TIME * (0.25 + 0.4 * s.y));
	float on = smoothstep(0.80, 0.93, ph) * (1.0 - smoothstep(0.95, 1.0, ph)) * (0.05 + 1.6 * c * c * c) * smoothstep(1.5, 3.5, l) * (1.0 - smoothstep(9.0, 13.0, l));
	v_c = on * 2.6 * (0.4 + s.z);
	float r = on < 0.01 ? 0.0 : (0.0016 + 0.0020 * fract(s.x * 311.0)) * mix(l, 5.0, 0.6);      // plus petits quand ils sont loin
	POSITION = PROJECTION_MATRIX * (VIEW_MATRIX * vec4(w, 1.0) + vec4(VERTEX.xy * r * 2.0, 0.0, 0.0));
}
void fragment() { vec2 e = abs(UV * 2.0 - 1.0); ALBEDO = vec3(0.92, 0.97, 1.0) * v_c * exp(-dot(e, e) * 14.0); }
