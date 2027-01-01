// Sous-bois (sous_bois.gd) : arbustes nus givrés, brindilles, troncs couchés et leur coussin de neige. COLOR : r neige, g hauteur ou longueur, b tirage ; INSTANCE_CUSTOM : r tirage, g 1 tronc, 2 coussin au sol
shader_type spatial;
render_mode cull_disabled;
#include "res://shaders/carte.gdshaderinc"
#include "res://shaders/air.gdshaderinc"
#include "res://shaders/cristal.gdshaderinc"
#define ULTRA
#include "res://shaders/roche.gdshaderinc"
uniform float penombre = 0.0; uniform sampler2D ombrage : filter_linear, repeat_disable;
global uniform vec3 g_mood;
uniform sampler2D sun_core : filter_linear, repeat_disable;
uniform float fin = 64.0;
varying flat float v_sunlit; varying flat vec4 v_air; varying flat float v_reste; varying flat vec2 v_t; varying vec3 v_n; varying vec3 v_w; varying float v_blanc;
void vertex() {
	vec3 o = MODEL_MATRIX[3].xyz; float d = distance(o.xz, g_eye.xz); v_t = INSTANCE_CUSTOM.rg; v_reste = 1.0 - smoothstep(fin * 0.72, fin, d);
	if (v_t.y < 0.5) { VERTEX += NORMAL * 0.00035 * max(0.0, d - 6.0) / length(MODEL_MATRIX[1].xyz) * 2.0; }      // de loin, un rameau ne devient pas plus fin qu'un point
	if (v_reste <= 0.0) VERTEX = vec3(0.0);
	v_w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; v_n = normalize(MODEL_NORMAL_MATRIX * NORMAL); v_air = air_objet(o, CAMERA_POSITION_WORLD); v_sunlit = smoothstep(0.31, 0.85, dot(textureLod(sun_core, core_uv(o.xz), 0.0).rgb, g_mood));
}
void fragment() {
	float reste = v_reste; float coeur = v_t.y > 1.5 ? 1.0 - smoothstep(0.45, 0.95, COLOR.g) : 1.0;
	vec3 n = normalize(v_n); float fr = air_frais(), s, occ = 1.0; vec3 bois = mix(vec3(0.060, 0.043, 0.034), vec3(0.135, 0.105, 0.085), COLOR.b * 0.6 + v_t.x * 0.4);
	vec3 nei = vec3(0.0), nw = n;
	if (COLOR.r > 0.5) { vec2 q = v_w.xz + v_w.y * vec2(0.5, 0.3), b = cr_g(q / 1.7 + 11.0).yz * 0.20 + cr_g(q * 2.1).yz * 0.26 + cr_g(q * 6.0).yz * 0.20 * smoothstep(40.0, 8.0, -VERTEX.z); n = normalize(n - vec3(b.x, 0.0, b.y) * mix(0.35, 1.0, coeur)); nei = ro_neige(v_w, n, normalize(CAMERA_POSITION_WORLD - v_w), distance(v_w, CAMERA_POSITION_WORLD), CR_ECHELLE, v_sunlit, nw) * (v_t.y > 1.5 ? mix(vec3(1.0), vec3(0.935, 0.968, 1.0), penombre) : vec3(1.0)); n = nw; s = 1.0; occ = v_t.y > 1.5 ? 1.0 : mix(0.70, 1.0, smoothstep(-0.1, 0.75, n.y)); }      // la neige du sol, exactement : sinon le coussin se voit comme un objet posé
	else if (v_t.y > 0.5) { float e = air_noise(vec2(COLOR.g * 9.0, COLOR.b * 22.0)) * 0.6 + air_noise(vec2(COLOR.g * 60.0, COLOR.b * 40.0)) * 0.4; bois *= 0.55 + 0.9 * e; s = smoothstep(0.55, 0.8, n.y + (e - 0.5) * 0.9); occ = smoothstep(-1.0, 0.3, n.y) * 0.6 + 0.4; }
	else s = smoothstep(0.05 - 0.55 * fr, 0.60 - 0.45 * fr, n.y + (air_noise(v_w.xz * 7.0 + v_w.y * 5.0) - 0.45) * 0.9) * mix(0.75, 0.95, fr);      // givre et neige sur le dessus des rameaux, presque partout quand il vient de neiger
	v_blanc = s; ALBEDO = (COLOR.r > 0.5 ? nei : mix(bois, mix(snow_cool, snow_sun, smoothstep(0.1, 0.9, n.y)) * 0.96, s)) * occ; if (v_t.y > 0.5) AO = 0.82 * (1.0 - 0.78 * penombre * texture(ombrage, core_uv(v_w.xz)).r); NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz); ROUGHNESS = 0.9; SPECULAR = 0.0; FOG = v_air;
	if (v_t.y > 1.5) reste *= 1.0 - smoothstep(0.84, 1.0, COLOR.g);      // le coussin se fond dans la neige du sol
	if (reste < 1.0 && fract(52.9829189 * fract(dot(floor(FRAGCOORD.xy), vec2(0.06711056, 0.00583715)))) >= reste) discard;
}
void light() { DIFFUSE_LIGHT += ro_lumiere(LIGHT_COLOR * ATTENUATION * v_sunlit, max(dot(NORMAL, LIGHT), 0.0), v_blanc); }
