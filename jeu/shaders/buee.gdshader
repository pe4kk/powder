// Buée de la respiration (buee.gd) : voile léger, rongé par un bruit, qui gonfle et s'efface en une seconde. Même lumière que la poudre soulevée (lit_top, lit_low), blanche au soleil, bleu pâle à l'ombre, jamais mauve.
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, shadows_disabled, specular_disabled, unshaded;
#include "res://shaders/carte.gdshaderinc"
global uniform vec3 g_mood;
global uniform vec3 g_sun;
global uniform vec3 g_soleil;
uniform sampler2D sun_core : filter_linear, repeat_disable;
uniform float clair = 1.0;
uniform vec3 lit_low = vec3(1.5, 1.45, 1.5);
uniform vec3 lit_top = vec3(2.6, 2.4, 2.2);
varying flat vec3 v_k;         // force, hasard, soleil
varying flat float v_contre;
varying vec2 v_sun;
float h21(vec2 p) { p = fract(p * vec2(123.34, 456.21)); p += dot(p, p + 45.32); return fract(p.x * p.y); }
float vn(vec2 p) { vec2 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f); return mix(mix(h21(i), h21(i + vec2(1, 0)), f.x), mix(h21(i + vec2(0, 1)), h21(i + vec2(1, 1)), f.x), f.y); }
void vertex() {
	float t = INSTANCE_CUSTOM.x, r = mix(0.028, 0.155, 1.0 - pow(max(1.0 - t, 0.0), 1.8)) * (0.85 + 0.4 * INSTANCE_CUSTOM.y); vec3 o = MODEL_MATRIX[3].xyz; float a = INSTANCE_CUSTOM.y * 6.2832;
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0] * r, INV_VIEW_MATRIX[1] * r, INV_VIEW_MATRIX[2] * r, MODEL_MATRIX[3]);
	float z = -(MODELVIEW_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).z;
	v_k = vec3(INSTANCE_CUSTOM.z * smoothstep(0.0, 0.10, t) * pow(max(1.0 - t, 0.0), 1.5) * smoothstep(0.5, 1.4, z), INSTANCE_CUSTOM.y * 40.0 + t * 0.9, smoothstep(0.31, 0.85, dot(textureLod(sun_core, core_uv(o.xz), 0.0).rgb, g_mood)) * clair);
	v_contre = pow(max(dot(normalize(o - CAMERA_POSITION_WORLD), g_sun), 0.0), 4.0); v_sun = normalize((VIEW_MATRIX * vec4(g_sun, 0.0)).xy + 1e-4);
	if (v_k.x < 0.003) MODELVIEW_MATRIX = mat4(0.0);
}
void fragment() {
	vec2 p = UV * 2.0 - 1.0; float r = length(p); if (r >= 1.0) discard;
	float n = vn(p * 1.9 + v_k.y) * 0.62 + vn(p * 4.6 - v_k.y * 1.3) * 0.38, a = smoothstep(0.05, 0.85, (1.0 - r) * 1.15 + (n - 0.5) * 0.9);
	float up = clamp(0.5 + 0.55 * dot(vec2(p.x, -p.y), v_sun) + (n - 0.5) * 0.6, 0.0, 1.0); vec3 bl = mix(vec3(1.0), g_soleil, 0.3);
	ALBEDO = mix(mix(vec3(0.34, 0.45, 0.72), lit_low * bl * vec3(0.80, 0.88, 1.0), v_k.z), mix(vec3(0.46, 0.62, 0.98), lit_top * bl * (1.0 + 0.5 * v_contre), v_k.z), up);
	ALPHA = a * sqrt(a) * v_k.x * (0.66 + 0.20 * v_contre * v_k.z);
}
