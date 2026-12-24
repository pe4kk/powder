// Haute : bourrelet de neige rejeté de chaque côté du sillon. Il se fond dans la pente (transparent là où il n'a pas d'épaisseur) et son pied est un peu à l'ombre.
// UV.x : place dans le profil (0 milieu du sillon, 1 pied, 2 paroi, 3 crête, 4 dos, 5 bord extérieur). Moyenne et moins gardent neige.gdshader.
shader_type spatial;
render_mode cull_disabled, depth_prepass_alpha;
#include "res://shaders/carte.gdshaderinc"
#include "res://shaders/air.gdshaderinc"
global uniform vec3 g_mood;
uniform sampler2D sun_core : filter_linear, repeat_disable;
uniform sampler2D core_h : filter_linear, repeat_disable;
uniform float dome = 0.0;      // 1 : la neige poussée devant les tibias, qui suit le skieur
uniform float flow = 0.0;
varying float v_sunlit; varying vec4 v_air; varying float v_haut;
void vertex() {
	if (dome > 0.5) VERTEX.y *= (0.55 + 0.9 * air_noise(vec2(VERTEX.x * 5.0, VERTEX.z * 3.5 + flow * 1.6))) * (1.0 - 0.92 * smoothstep(0.35, 0.95, length(VERTEX.xz / vec2(0.56, 0.75))));      // bord en pente douce, pas en assiette
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; v_air = air_objet(w, CAMERA_POSITION_WORLD); v_haut = w.y - textureLod(core_h, core_uv(w.xz), 0.0).r;
	v_sunlit = smoothstep(0.31, 0.85, dot(textureLod(sun_core, core_uv(w.xz), 0.0).rgb, g_mood));
	w += (CAMERA_POSITION_WORLD - w) * 0.004; VERTEX = dome > 0.5 ? (inverse(MODEL_MATRIX) * vec4(w, 1.0)).xyz : w;      // un rien plus près de l'œil : la maille du sol, plus grosse, ne le perce pas
}
void fragment() {
	vec3 w = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz, nw = normalize(cross(dFdx(w), dFdy(w))); nw *= sign(nw.y); float dist = length(CAMERA_POSITION_WORLD - w);
	vec2 q = w.xz; float pr = 1.0 - smoothstep(0.006, 0.05, fwidth(q.x) + fwidth(q.y));
	// neige brassée : mottes de quelques centimètres, plus molles vers le bord extérieur
	float h = air_noise(q * 6.5) * 0.7 + air_noise(q * 17.0) * 0.45; vec2 d = vec2(air_noise((q + vec2(0.03, 0.0)) * 6.5) * 0.7 + air_noise((q + vec2(0.03, 0.0)) * 17.0) * 0.45, air_noise((q + vec2(0.0, 0.03)) * 6.5) * 0.7 + air_noise((q + vec2(0.0, 0.03)) * 17.0) * 0.45) - h;
	float corps = max(dome, smoothstep(1.0, 1.7, UV.x)), bord = max(dome, 1.0 - smoothstep(3.6, 5.0, UV.x + (h - 0.55) * 1.3));
	nw = normalize(mix(nw, vec3(0.0, 1.0, 0.0), mix(0.50, 0.62, dome)) - vec3(d.x, 0.0, d.y) * 1.25 * pr * corps);
	NORMAL = normalize((VIEW_MATRIX * vec4(nw, 0.0)).xyz);
	vec3 cl = normalize(vec3(g_sun.x, 0.55, g_sun.z)); float a = clamp((dot(nw, cl) - cl.y) * 1.6, -1.0, 1.0);
	vec3 alb = vec3(0.70, 0.765, 0.88) * mix(vec3(0.86, 0.90, 0.965), vec3(1.05), smoothstep(-0.35, 0.80, dot(nw.xz, normalize(g_sun.xz)))) * (a < 0.0 ? mix(vec3(1.0), vec3(0.70, 0.80, 0.94), -a) : mix(vec3(1.0), vec3(1.07, 1.04, 1.0), a));
	alb *= mix(vec3(1.0), vec3(0.91, 0.94, 0.98), pr * smoothstep(0.62, 0.30, h));
	ALBEDO = mix(vec3(0.42, 0.52, 0.74), alb, corps);
	ALPHA = mix(0.45 * smoothstep(0.0, 0.9, UV.x) * smoothstep(0.008, 0.035, v_haut), smoothstep(0.004, mix(0.045, 0.075, dome), v_haut + (h - 0.55) * 0.035) * bord, corps) * (1.0 - smoothstep(90.0, 200.0, dist));
	ROUGHNESS = 0.9; SPECULAR = 0.0; FOG = v_air;
}
void light() {
	float nl = dot(NORMAL, LIGHT);
	DIFFUSE_LIGHT += LIGHT_COLOR * ATTENUATION * v_sunlit * max(0.0, (nl + 0.1) / 1.1) * mix(vec3(1.0), vec3(1.10, 0.97, 0.86), 1.0 - smoothstep(0.0, 0.45, nl)) / PI;
}
