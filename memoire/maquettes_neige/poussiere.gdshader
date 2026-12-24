// Poussière de diamant : cristaux qui flottent autour de l'œil, dans une boîte qui le suit. Ils ne s'allument que par instants, surtout du côté du soleil.
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, shadows_disabled, cull_disabled, fog_disabled;
#include "res://shaders/carte.gdshaderinc"
#include "res://shaders/neige_belle.gdshaderinc"
global uniform vec3 g_sun; global uniform vec3 g_mood;
uniform sampler2D core_h : filter_linear, repeat_disable;
varying flat vec3 v_c;
void vertex() {
	vec3 s = MODEL_MATRIX[3].xyz, B = vec3(26.0, 9.0, 26.0); s = vec3(MODEL_MATRIX[3].x, MODEL_MATRIX[3].y, MODEL_MATRIX[3].z);
	vec3 q = s * B + vec3(sin(TIME * 0.31 + s.y * 40.0) * 0.4 + TIME * 0.25, -TIME * 0.18, cos(TIME * 0.27 + s.x * 40.0) * 0.4), w = CAMERA_POSITION_WORLD + (fract((q - CAMERA_POSITION_WORLD) / B) - 0.5) * B;
	vec3 d = w - CAMERA_POSITION_WORLD; float l = length(d); d /= l; float c = max(dot(d, g_sun), 0.0), ph = fract(s.x * 71.3 + s.z * 17.0 + dot(d, vec3(9.0, 13.0, 7.0)) + TIME * (0.25 + 0.4 * s.y));
	float on = smoothstep(0.80, 0.93, ph) * smoothstep(1.0, 0.95, ph) * (0.05 + 1.6 * c * c * c) * smoothstep(1.5, 3.5, l) * (1.0 - smoothstep(9.0, 13.0, l));
	vec3 co = g_neige > 2.5 ? mix(vec3(1.0), 0.5 + 0.7 * cos(6.2832 * (vec3(0.0, 0.33, 0.67) + s.y * 3.0 + ph * 4.0)), 0.55) : vec3(1.0, 0.97, 0.92);
	v_c = max(co, 0.0) * on * 2.6 * (0.4 + s.z);
	float r = on < 0.01 ? 0.0 : (0.0016 + 0.0020 * fract(s.x * 311.0)) * l;
	POSITION = PROJECTION_MATRIX * (VIEW_MATRIX * vec4(w, 1.0) + vec4(VERTEX.xy * r * 2.0, 0.0, 0.0));
}
void fragment() { vec2 e = abs(UV * 2.0 - 1.0); float l = dot(e, e), f = exp(-l * 14.0) + 0.45 * (exp(-e.x * 16.0) * exp(-e.y * 3.5) + exp(-e.y * 16.0) * exp(-e.x * 3.5)) * (1.0 - smoothstep(0.7, 1.0, max(e.x, e.y))); ALBEDO = v_c * f; }
