// Haute : bourrelet de neige rejeté de chaque côté du sillon. Il se fond dans la pente (transparent là où il n'a pas d'épaisseur) et son pied est un peu à l'ombre.
// UV.x : place dans le profil (0 milieu du sillon, 1 pied, 2 paroi, 3 crête, 4 dos, 5 bord extérieur). Moyenne et moins gardent neige.gdshader.
shader_type spatial;
render_mode cull_disabled, depth_prepass_alpha;
#include "res://shaders/carte.gdshaderinc"
#include "res://shaders/air.gdshaderinc"
#include "res://shaders/cristal.gdshaderinc"
global uniform vec3 g_mood;
uniform sampler2D sun_core : filter_linear, repeat_disable;
uniform sampler2D core_h : filter_linear, repeat_disable;
uniform float dome = 0.0;      // 1 : la neige poussée devant les tibias, qui suit le skieur
uniform float flow = 0.0;
varying float v_sunlit; varying vec4 v_air; varying float v_haut; varying vec3 v_eclat;
void vertex() {
	if (dome > 0.5) VERTEX.y *= (0.55 + 0.9 * air_noise(vec2(VERTEX.x * 5.0, VERTEX.z * 3.5 + flow * 1.6))) * (1.0 - 0.92 * smoothstep(0.35, 0.95, length(VERTEX.xz / vec2(0.56, 0.75))));      // bord en pente douce, pas en assiette
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; v_air = air_objet(w, CAMERA_POSITION_WORLD); v_haut = w.y - textureLod(core_h, core_uv(w.xz), 0.0).r;
	v_sunlit = smoothstep(0.31, 0.85, dot(textureLod(sun_core, core_uv(w.xz), 0.0).rgb, g_mood));
	w += (CAMERA_POSITION_WORLD - w) * 0.004; VERTEX = dome > 0.5 ? (inverse(MODEL_MATRIX) * vec4(w, 1.0)).xyz : w;      // un rien plus près de l'œil : la maille du sol, plus grosse, ne le perce pas
}
void fragment() {
	vec3 w = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz; float dist = length(CAMERA_POSITION_WORLD - w), u = UV.x; vec2 q = w.xz, ax = dFdx(q), ay = dFdy(q), pn; float px = fwidth(q.x) + fwidth(q.y);
	float h = air_noise(q * 6.5) * 0.7 + air_noise(q * 17.0) * 0.45, corps = max(dome, smoothstep(1.0, 1.7, u)), bord = max(dome, 1.0 - smoothstep(3.6, 5.0, u + (h - 0.55) * 1.3));
	// profil arrondi, tiré de la place dans le bourrelet et non des facettes du maillage
	if (dome > 0.5) { vec3 nf = normalize(cross(dFdx(w), dFdy(w))); nf *= sign(nf.y); pn = nf.xz / max(nf.y, 0.35) * -0.42; }
	else { float de = ax.x * ay.y - ax.y * ay.x, ux = dFdx(u), uy = dFdy(u); vec2 g = vec2(ux * ay.y - uy * ax.y, uy * ax.x - ux * ay.x) * (de < 0.0 ? -1.0 : 1.0); pn = g / max(length(g), 1e-9) * (smoothstep(0.7, 1.9, u) * (1.0 - smoothstep(2.0, 3.1, u)) * 1.5 - smoothstep(2.9, 4.0, u) * (1.0 - smoothstep(4.2, 5.0, u)) * 0.85) * 0.75; }
	// neige brassée : mottes molles, grumeaux, grain
	vec3 a = cr_g(q * 2.4), b = cr_g(q * 6.7 + 3.0); pn += (a.yz * 0.30 + b.yz * 0.30 * (1.0 - smoothstep(0.02, 0.10, px)) + cr_g(q * 17.0 + 9.0).yz * 0.20 * (1.0 - smoothstep(0.008, 0.04, px))) * corps;
	vec3 nw = normalize(vec3(-pn.x, 1.0, -pn.y)); NORMAL = normalize((VIEW_MATRIX * vec4(nw, 0.0)).xyz); v_eclat = cr_eclats(w, normalize(CAMERA_POSITION_WORLD - w), nw, dist, 200.0, g_sun, ax, ay, CR_ECHELLE) * corps;
	vec3 alb = cr_blanc(clamp(0.35 - a.x * 0.6 - b.x * 0.5, 0.0, 1.0), 0.0) * cr_modele(clamp(dot(nw.xz, normalize(g_sun.xz)) * 1.2, -1.0, 1.0));
	ALBEDO = mix(vec3(0.36, 0.44, 0.63), alb, corps);
	ALPHA = mix(0.45 * smoothstep(0.0, 0.9, UV.x) * smoothstep(0.008, 0.035, v_haut), smoothstep(0.004, mix(0.045, 0.075, dome), v_haut + (h - 0.55) * 0.035) * bord, corps) * (1.0 - smoothstep(90.0, 200.0, dist));
	ROUGHNESS = 0.9; SPECULAR = 0.0; FOG = v_air;
}
void light() {
	float nl = dot(NORMAL, LIGHT);
	vec3 l = LIGHT_COLOR * ATTENUATION * v_sunlit;
	DIFFUSE_LIGHT += cr_soleil(l) * max(0.0, (nl + 0.1) / 1.1) * mix(vec3(1.0), vec3(0.86, 0.98, 1.16), 1.0 - smoothstep(0.0, 0.5, nl)) / PI; SPECULAR_LIGHT += l * smoothstep(0.0, 0.15, nl) * v_eclat * 2.6;
}
