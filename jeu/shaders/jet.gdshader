// Jet de poudreuse aux tibias et sous la carre : paquets de neige étirés dans le sens du vol, denses en partant, effilochés en grains puis en brume. Même lumière que nuage.gdshader.
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, shadows_disabled, specular_disabled, unshaded;
#include "res://shaders/carte.gdshaderinc"
global uniform vec3 g_mood;
global uniform vec3 g_sun;
global uniform vec3 g_soleil;          // même blanc que la neige du sol
uniform sampler2D sun_core : filter_linear, repeat_disable;
uniform float clear_sky = 1.0;             // 0 : à l'ombre des arbres
uniform float dame = 0.0;                  // 1 sur piste : dessous plus marqué, sinon la gerbe blanche se perd sur la neige blanche
uniform vec3 lit_low = vec3(1.5, 1.45, 1.5);
uniform vec3 lit_top = vec3(2.6, 2.4, 2.2);
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest;
varying flat float v_lit; varying flat float v_seed; varying flat float v_back;
varying float v_vie; varying float v_z; varying vec2 v_sun;
float h21(vec2 p) { p = fract(p * vec2(123.34, 456.21)); p += dot(p, p + 45.32); return fract(p.x * p.y); }
float vn(vec2 p) { vec2 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f); return mix(mix(h21(i), h21(i + vec2(1, 0)), f.x), mix(h21(i + vec2(0, 1)), h21(i + vec2(1, 1)), f.x), f.y); }
void vertex() {
	v_seed = fract(float(INSTANCE_ID) * 0.6180339) * 50.0; v_vie = COLOR.a;
	v_lit = smoothstep(0.31, 0.85, dot(textureLod(sun_core, core_uv(MODEL_MATRIX[3].xz), 0.0).rgb, g_mood)) * clear_sky;
	// face à l'œil, en long dans le sens du vol (vu par la tranche, il se raccourcit)
	float sz = length(MODEL_MATRIX[1].xyz); vec3 vol = (VIEW_MATRIX * vec4(MODEL_MATRIX[1].xyz / max(sz, 1e-4), 0.0)).xyz; float lo = length(vol.xy); vec3 vy = lo > 0.05 ? vec3(vol.xy / lo, 0.0) : vec3(0.0, 1.0, 0.0), vx = vec3(vy.y, -vy.x, 0.0);
	vec4 mi = VIEW_MATRIX * vec4(MODEL_MATRIX[3].xyz, 1.0); MODELVIEW_MATRIX = mat4(vec4(vx * sz, 0.0), vec4(vy * sz * mix(0.72, 1.0, lo), 0.0), vec4(0.0, 0.0, sz, 0.0), mi); v_z = -mi.z;
	vec3 so = (VIEW_MATRIX * vec4(g_sun, 0.0)).xyz; v_sun = normalize(vec2(dot(so, vx), dot(so, vy)) + 1e-4);
	v_back = pow(max(dot(normalize(MODEL_MATRIX[3].xyz - CAMERA_POSITION_WORLD), g_sun), 0.0), 5.0);
	if (v_z < 1.2 || v_vie < 0.01) MODELVIEW_MATRIX = mat4(0.0);
}
void fragment() {
	vec2 p = UV * 2.0 - 1.0; p.y = -p.y; float r = length(p); if (r >= 1.0) discard;
	vec4 q = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, textureLod(depth_tex, SCREEN_UV, 0.0).r, 1.0); float doux = smoothstep(-0.01, 0.16, -q.z / q.w - v_z); if (doux < 0.01) discard;
	float n = vn(p * vec2(2.6, 2.0) + v_seed) * 0.50 + vn(p * vec2(6.4, 5.0) - v_seed) * 0.30, g = vn(p * vec2(21.0, 15.0) + v_seed * 3.0), age = 1.0 - v_vie; n += g * 0.20;
	// il se vide par le bruit, pas en devenant transparent : des paquets, puis des grains
	float seuil = 0.22 + 0.40 * age + 0.42 * r * r, flou = mix(0.26, 0.50, age), a = smoothstep(seuil - flou * 0.5, seuil + flou, n) * (1.0 - smoothstep(0.70, 1.0, r));
	a += smoothstep(0.62, 0.86, g) * smoothstep(seuil - 0.26, seuil, n) * (1.0 - smoothstep(0.6, 0.95, r)) * 0.45;      // grains arrachés au bord
	float up = clamp(0.50 + 0.55 * dot(p, v_sun) + (n - 0.5) * 1.1, 0.0, 1.0);
	vec3 bl = mix(vec3(1.0), g_soleil, 0.35); ALBEDO = mix(mix(vec3(0.20, 0.33, 0.70), lit_low * bl * mix(vec3(0.62, 0.74, 0.95), vec3(0.36, 0.47, 0.66), dame), v_lit), mix(vec3(0.33, 0.52, 1.02), lit_top * bl * (0.92 + 0.6 * v_back), v_lit), up);
	ALPHA = clamp(a * (1.0 + 0.5 * dame), 0.0, 1.0) * mix(0.80, 0.22, age) * doux * smoothstep(1.2, 2.6, v_z);
}
