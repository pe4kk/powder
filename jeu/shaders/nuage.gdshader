// Nuage de poudreuse : bouffées en chou-fleur (volute.png) éclairées comme de petits volumes, blanches au soleil, bleutées dessous. En vieillissant elles tournent, se déforment et s'effilochent par les creux. Jamais opaques.
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, shadows_disabled, specular_disabled, unshaded;
#include "res://shaders/carte.gdshaderinc"
global uniform vec3 g_mood;
uniform sampler2D sun_core : filter_linear, repeat_disable;
uniform sampler2D core_h : filter_linear, repeat_disable;
uniform sampler2D volute : filter_linear_mipmap, repeat_enable;
uniform float thick = 1.0;                 // plus léger quand on file droit : il ne cache pas le skieur
uniform float blanc = 0.0;                 // Ultra : poudre plus blanche et plus pleine, comme sur les photos de ski
uniform float clear_sky = 1.0;             // 0 : à l'ombre des arbres
uniform vec3 rider = vec3(0.0, -1e4, 0.0);      // buste du skieur : la poudre ne l'avale jamais
global uniform vec3 g_sun;
uniform vec3 lit_low = vec3(1.5, 1.45, 1.5);   // posés par Mood ; ici on n'en garde que la force et un soupçon de teinte : la poudre en l'air est aussi blanche que celle du sol
uniform vec3 lit_top = vec3(2.6, 2.4, 2.2);
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest;
varying flat vec3 v_clair;                 // couleur du côté éclairé, du côté à l'ombre
varying flat vec3 v_sombre;
varying flat vec4 v_g;                     // hasard, âge 0..1, cosinus et sinus de la rotation
varying flat vec3 v_sol;                   // soleil vu de l'œil
varying flat float v_back;                 // contre-jour : la poudre s'allume, surtout là où elle est mince
varying float v_a;
varying float v_z;
void vertex() {
	// face à l'œil quel que soit le cap : l'orientation du lanceur faisait voir les bouffées par la tranche (lames verticales)
	vec3 w = MODEL_MATRIX[3].xyz; float sz = length(MODEL_MATRIX[0].xyz); MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0] * sz, INV_VIEW_MATRIX[1] * sz, INV_VIEW_MATRIX[2] * sz, MODEL_MATRIX[3]);
	float h = fract(float(INSTANCE_ID) * 0.6180339), an = h * 40.0 + (h - 0.5) * 1.6 * INSTANCE_CUSTOM.y; v_g = vec4(h * 13.0, clamp(INSTANCE_CUSTOM.y, 0.0, 1.0), cos(an), sin(an)); v_a = COLOR.a;
	float lit = smoothstep(0.31, 0.85, dot(textureLod(sun_core, core_uv(w.xz), 0.0).rgb, g_mood)) * clear_sky, haut = smoothstep(-0.1, 1.5, w.y - textureLod(core_h, core_uv(w.xz), 0.0).r);      // le bas du panache reçoit moins de ciel et de soleil que sa crête
	vec3 lum = vec3(0.30, 0.55, 0.15); float ft = dot(lit_top, lum), fl = dot(lit_low, lum); vec3 or = lit_top / ft; ft *= 0.86; float dore = clamp((or.r / or.b - 1.04) * 11.0, 0.0, 0.8);      // soleil bas : la poudre se dore
	v_clair = mix(vec3(0.33, 0.52, 0.98), ft * mix(vec3(0.81, 0.95, 1.14), vec3(1.12, 0.96, 0.96), dore) * mix(0.80, 1.0, haut), lit); v_sombre = mix(vec3(0.21, 0.34, 0.70), fl * mix(vec3(0.30, 0.48, 0.88), vec3(0.58, 0.52, 0.74), dore) * mix(0.66, 0.95, haut), lit);
	float dos = mix(1.0, smoothstep(-1.6, 1.1, dot(w - rider + vec3(0.0, 0.6, 0.0), g_sun)), 0.55 * lit); v_clair *= mix(mix(vec3(0.50, 0.64, 0.86), vec3(0.70, 0.64, 0.80), dore), vec3(1.0), dos);      // les bouffées du côté opposé au soleil sont dans l'ombre des autres
	v_clair = mix(v_clair, dot(v_clair, lum) * mix(vec3(0.86, 1.10, 1.50), vec3(1.02, 1.09, 1.16), lit), 0.65 * blanc); v_sombre = mix(v_sombre, dot(v_sombre, lum) * mix(vec3(0.95, 1.25, 1.75), vec3(1.50, 1.68, 1.90), lit), 0.75 * blanc);
	v_z = -(MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).z; v_sol = normalize((VIEW_MATRIX * vec4(g_sun, 0.0)).xyz);
	if (v_z < 1.2 || v_a * thick < 0.001) MODELVIEW_MATRIX = mat4(0.0);      // invisible (trop près de l'œil, ou dissipée) : aucun pixel à calculer
	v_back = pow(max(dot(normalize((w - CAMERA_POSITION_WORLD)), g_sun), 0.0), 4.0) * lit;
}
void fragment() {
	vec2 p = UV * 2.0 - 1.0; p.y = -p.y; float r2 = dot(p, p);
	vec4 q = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, textureLod(depth_tex, SCREEN_UV, 0.0).r, 1.0); float gap = -q.z / q.w - v_z;
#ifdef SOL_A_PART
	vec3 ici = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz; gap = min(gap, 2.5 * (ici.y - textureLod(core_h, core_uv(ici.xz), 0.0).r));      // sol peint à part : absent de la profondeur lue ici
#endif
	float most = thick * v_a * smoothstep(0.0, 0.5, gap) * smoothstep(1.2, 3.0, v_z);
	if (r2 >= 1.0 || most < 0.001) discard;      // rien à voir ici : on ne calcule pas la suite
	float age = v_g.y; mat2 tour = mat2(vec2(v_g.z, v_g.w), vec2(-v_g.w, v_g.z)); vec2 u = tour * p * (0.20 + 0.10 * age) + vec2(v_g.x, v_g.x * 1.7);
	vec4 a = texture(volute, u + vec2(0.05, 0.03) * age), b = texture(volute, u * 2.3 - vec2(0.09, 0.13) * age + 0.37);
	float n = a.b * 0.62 + b.b * 0.38, g = b.a, corps = 1.0 - r2;
	float e = corps * 1.05 + (n - 0.5) * mix(1.45, 1.15, age) + (g - 0.5) * (0.10 + 0.22 * age) - mix(0.34 - 0.12 * blanc, 0.66 - 0.10 * blanc, age);      // s'use par les creux : des trous et des filaments, jamais un rond qui pâlit
	float al = smoothstep(0.0, mix(0.45, 0.95, age), e) * smoothstep(0.0, 0.22, corps);
	vec2 pn = ((a.rg - 0.5) * 1.5 + (b.rg - 0.5) * 0.9) * tour; float mince = 1.0 - al; vec3 N = normalize(vec3(p * 0.75 - pn * (1.5 - 0.65 * blanc), 0.62));
	float d = clamp(dot(N, v_sol) * 0.85 + 0.22 + (n - 0.5) * mix(0.85, 0.30, age) * (1.0 - 0.45 * blanc) + v_back * 0.7 * mince, 0.0, 1.0);
	ALBEDO = mix(v_sombre, v_clair, d * d * (3.0 - 2.0 * d)) * (1.0 + v_back * (0.25 + 0.75 * mince));
	// bouffées passées entre l'œil et le skieur : trouées autour de lui, intactes derrière et sur les côtés
	vec3 rv = (VIEW_MATRIX * vec4(rider, 1.0)).xyz; float off = length(cross(normalize(VERTEX), rv));
	float veil = (1.0 - smoothstep(0.50, 1.45, off + (n - 0.5) * 0.7)) * (1.0 - smoothstep(0.4, 1.3, v_z + rv.z));
	ALPHA = min((1.0 - 0.97 * veil) * al * most, 0.92);
}
