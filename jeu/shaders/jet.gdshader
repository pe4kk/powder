// Jet de poudreuse aux tibias et sous la carre : paquets de neige étirés dans le sens du vol, denses en partant, effilochés en grains puis en brume. Même lumière que nuage.gdshader.
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, shadows_disabled, specular_disabled, unshaded;
#include "res://shaders/carte.gdshaderinc"
global uniform vec3 g_mood;
global uniform vec3 g_sun;
uniform sampler2D sun_core : filter_linear, repeat_disable;
uniform sampler2D volute : filter_linear_mipmap, repeat_enable;
uniform float clear_sky = 1.0;             // 0 : à l'ombre des arbres
uniform float dame = 0.0;                  // 1 sur piste : neige fine et sèche, bouffée douce et blanche, à peine bleutée dessous ; trop modelée, elle ferait un semis de taches grises sur la neige au soleil
uniform vec3 lit_low = vec3(1.5, 1.45, 1.5);
uniform vec3 lit_top = vec3(2.6, 2.4, 2.2);
#ifdef SOL_A_PART
uniform sampler2D core_h : filter_linear, repeat_disable;
#endif
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest;
varying flat vec3 v_clair; varying flat vec3 v_sombre; varying flat vec3 v_sol; varying flat float v_seed; varying flat float v_back;
varying float v_vie; varying float v_z;
void vertex() {
	v_seed = fract(float(INSTANCE_ID) * 0.6180339) * 13.0; v_vie = COLOR.a;
	float lit = smoothstep(0.31, 0.85, dot(textureLod(sun_core, core_uv(MODEL_MATRIX[3].xz), 0.0).rgb, g_mood)) * clear_sky;
	// face à l'œil, en long dans le sens du vol (vu par la tranche, il se raccourcit)
	float sz = length(MODEL_MATRIX[1].xyz); vec3 vol = (VIEW_MATRIX * vec4(MODEL_MATRIX[1].xyz / max(sz, 1e-4), 0.0)).xyz; float lo = length(vol.xy); vec3 vy = lo > 0.05 ? vec3(vol.xy / lo, 0.0) : vec3(0.0, 1.0, 0.0), vx = vec3(vy.y, -vy.x, 0.0);
	vec4 mi = VIEW_MATRIX * vec4(MODEL_MATRIX[3].xyz, 1.0); MODELVIEW_MATRIX = mat4(vec4(vx * sz, 0.0), vec4(vy * sz * mix(0.72, 1.0, lo), 0.0), vec4(0.0, 0.0, sz, 0.0), mi); v_z = -mi.z;
	vec3 so = (VIEW_MATRIX * vec4(g_sun, 0.0)).xyz; v_sol = normalize(vec3(dot(so, vx), dot(so, vy), so.z));
	vec3 lum = vec3(0.30, 0.55, 0.15); float ft = dot(lit_top, lum), fl = dot(lit_low, lum), dore = clamp((lit_top.r / lit_top.b - 1.04) * 11.0, 0.0, 0.8);
	v_clair = mix(vec3(0.47, 0.61, 0.92) * mix(1.0, 0.94, dame) * mix(vec3(1.0), vec3(0.96, 0.84, 1.06), dore), ft * mix(0.86, 0.98, dame) * mix(vec3(0.81, 0.95, 1.14), vec3(1.12, 0.96, 0.96), dore), lit); v_sombre = mix(vec3(0.31, 0.43, 0.68), fl * mix(mix(vec3(0.30, 0.48, 0.88), vec3(0.58, 0.52, 0.74), dore), vec3(0.62, 0.74, 0.94), dame), lit);
	v_back = pow(max(dot(normalize(MODEL_MATRIX[3].xyz - CAMERA_POSITION_WORLD), g_sun), 0.0), 4.0) * lit;
	if (v_z < 1.2 || v_vie < 0.01) MODELVIEW_MATRIX = mat4(0.0);
}
void fragment() {
	vec2 p = UV * 2.0 - 1.0; p.y = -p.y; float r = length(p); if (r >= 1.0) discard;
	vec4 q = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, textureLod(depth_tex, SCREEN_UV, 0.0).r, 1.0); float gap = -q.z / q.w - v_z;
#ifdef SOL_A_PART
	vec3 ici = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz; gap = min(gap, 2.5 * (ici.y - textureLod(core_h, core_uv(ici.xz), 0.0).r));      // sol peint à part : absent de la profondeur lue ici
#endif
	float doux = smoothstep(-0.01, 0.16, gap); if (doux < 0.01) discard;
	float age = 1.0 - v_vie; vec2 u = p * vec2(0.13, 0.12) + vec2(v_seed, v_seed * 1.7); vec4 a = texture(volute, u - vec2(0.0, 0.07) * age), b = texture(volute, u * 2.3 + vec2(0.05, -0.16) * age + 0.41); float g = texture(volute, u * 1.9 + 0.2).a, n = a.b * 0.62 + b.b * 0.30 + g * 0.12;
	// il se vide par le bruit, pas en devenant transparent : des paquets, puis des grains
	float seuil = 0.20 + 0.40 * age + 0.42 * r * r, flou = mix(0.22, 0.46, age), al = smoothstep(seuil - flou * 0.5, seuil + flou, n) * (1.0 - smoothstep(0.70, 1.0, r));
	al += smoothstep(0.66, 0.90, g) * smoothstep(seuil - 0.22, seuil, n) * (1.0 - smoothstep(0.6, 0.95, r)) * 0.30;      // grains arrachés au bord
	vec2 pn = (a.rg - 0.5) * 1.5 + (b.rg - 0.5); vec3 N = normalize(vec3(p * 0.7 - pn * mix(1.5, 0.55, dame), 0.62)); float d = clamp(dot(N, v_sol) * 0.80 + 0.26 + (n - 0.5) * mix(0.8, 0.35, dame) + 0.24 * dame + v_back * 0.7 * age, 0.0, 1.0);
	ALBEDO = mix(v_sombre, v_clair, d * d * (3.0 - 2.0 * d)) * (1.0 + v_back * (0.25 + 0.75 * age));
	ALPHA = clamp(al * (1.0 + 0.5 * dame), 0.0, 1.0) * mix(0.86, 0.24, age) * doux * smoothstep(1.2, 2.6, v_z);
}
