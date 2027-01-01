// Arbres réalistes de loin : une image par arbre, toujours tournée vers l'œil (tools/bake_arbres_loin.gd), éclairée par son relief. Deux triangles par arbre.
// Mêmes règles que sapin_loin.gdshader : espèce dans les signes de INSTANCE_CUSTOM.r et .a, sapins d'appoint qui poussent loin du skieur.
shader_type spatial;
render_mode cull_disabled, alpha_to_coverage;
#include "res://shaders/carte.gdshaderinc"
#include "res://shaders/air.gdshaderinc"
#include "res://shaders/arbre.gdshaderinc"
#include "res://shaders/bois.gdshaderinc"
varying flat float v_nu; varying vec2 v_q;
global uniform vec3 g_mood;
global uniform vec3 g_eye;
uniform sampler2D sun_core : filter_linear, repeat_disable;
uniform sampler2D l_col : source_color, filter_linear_mipmap, repeat_disable;      // couleur, alpha
uniform sampler2D l_nor : filter_linear_mipmap, repeat_disable;                    // relief x, y ; neige ; creux
uniform float large = 0.0;
uniform float r_loin = 120.0;
uniform int essence = -1;      // réglage « Sapins » : une seule essence partout (-1 : mêlées)
varying flat float v_loin;
varying flat vec4 v_air;
varying flat vec4 v_arbre;      // soleil, clarté, tirage, essence
varying flat vec3 v_cote;
varying float v_blanc; varying float v_bout;
void vertex() {
	int sp = essence >= 0 ? essence : (INSTANCE_CUSTOM.r < 0.0 ? 1 : 0) + (INSTANCE_CUSTOM.a < 0.0 ? 2 : 0);
	vec3 o = MODEL_MATRIX[3].xyz; float d = distance(o.xz, g_eye.xz), r = abs(INSTANCE_CUSTOM.r), add = floor(r * 0.5), t = fract(o.x * 0.37 + o.z * 0.61);
	float grow = add < 0.5 ? 1.0 : (IN_SHADOW_PASS ? 0.0 : smoothstep(0.0, 260.0, d - 280.0 - add * 25.0));
	v_loin = arbre_relais(d, r_loin, t); if (IN_SHADOW_PASS) v_loin = step(0.5, v_loin); if (v_loin <= 0.0) grow = 0.0;
	vec2 f = IN_SHADOW_PASS ? g_sun.xz : CAMERA_POSITION_WORLD.xz - o.xz; f /= max(length(f), 0.001); vec3 cote = vec3(f.y, 0.0, -f.x);
	float w = length(MODEL_MATRIX[0].xyz) * 0.56 * (1.0 + large * smoothstep(250.0, 1900.0, d)) * grow; vec2 q = VERTEX.xy;      // q.x de -1 à 1, q.y de 0 à 1
	vec3 p = o + cote * q.x * w + MODEL_MATRIX[1].xyz * ((q.y * 1.10 - 0.03) * grow); VERTEX = (inverse(MODEL_MATRIX) * vec4(p, 1.0)).xyz;
	int vue = int(t * 3.999); UV = vec2((float(sp + 4 * (vue / 2)) + 0.5 + 0.5 * q.x) / 8.0, (float(vue % 2) + 1.0 - q.y) / 2.0);
	v_cote = cote; v_nu = bois_nu(INSTANCE_CUSTOM.a); v_q = vec2(q.x, q.y * 1.10 - 0.03); if (!IN_SHADOW_PASS) { v_air = air_objet(o, CAMERA_POSITION_WORLD); v_arbre = vec4(smoothstep(0.31, 0.85, dot(textureLod(sun_core, core_uv(o.xz), 0.0).rgb, g_mood)), r - add * 2.0, t, float(sp)); }
}
void fragment() {
	if (v_loin < 1.0 && v_loin <= arbre_grain(FRAGCOORD.xy)) discard;
	// bois serré : l'image du feuillage est remontée, le fût nu est dessiné dessous
	float ym = (v_q.y - v_nu) / (1.0 - v_nu), vb = 1.0 / 2.0, v0 = UV.y + (v_q.y + 0.03) / 1.10 * vb; vec2 uv = v_nu > 0.0 ? vec2(floor(UV.x * 8.0) / 8.0 + clamp(0.5 + (fract(UV.x * 8.0) - 0.5) / (1.0 - 0.55 * v_nu), 0.0, 1.0) / 8.0, v0 - clamp((ym + 0.03) / 1.10, 0.0, 1.0) * vb) : UV; bool fut = v_nu > 0.0 && ym < 0.06 && abs(v_q.x) < 0.045;
	vec4 t = texture(l_col, uv), q = texture(l_nor, uv); if (v_nu > 0.0 && ym < 0.0) t.a = 0.0; if (fut) { t = vec4(0.11, 0.085, 0.07, 1.0); q = vec4(0.5 + 9.0 * v_q.x, 0.5, 0.0, 0.5); } vec2 ux = dFdx(UV) * vec2(2048.0, 1024.0), uy = dFdy(UV) * vec2(2048.0, 1024.0);
	ALPHA = t.a * (1.0 + 0.30 * max(0.0, 0.5 * log2(max(dot(ux, ux), dot(uy, uy))))); ALPHA_SCISSOR_THRESHOLD = 0.32; ALPHA_ANTIALIASING_EDGE = 0.36; ALPHA_TEXTURE_COORDINATE = UV;
	vec2 e = q.rg * 2.0 - 1.0; vec3 n = v_cote * e.x + vec3(0.0, e.y, 0.0) + cross(v_cote, vec3(0.0, 1.0, 0.0)) * sqrt(max(0.0, 1.0 - dot(e, e)));
	float plus = v_arbre.w == 2.0 ? 0.20 * air_frais() : 0.30 * air_frais() + arbre_tirage(v_arbre.z) - 0.005 + 0.12 * dot(n.xz, VENTE) - 0.06 * (1.0 - plaques), s = smoothstep(0.25 - plus, 0.75 - plus, q.b), occ = q.a; if (v_arbre.w > 2.5) s = max(s, 0.34 * (1.0 - plaques)); if (v_arbre.w == 2.0) { vec2 pq = fract(UV * vec2(8.0, 2.0)) * vec2(7.0, 21.0) + v_arbre.z * 31.0; s = max(s, 1.15 * smoothstep(0.50, 0.64, air_noise(pq) * 0.7 + air_noise(pq * 2.3) * 0.3) * smoothstep(-0.45, 0.35, e.y) * mix(0.5, 1.0, occ)); } s *= mix(0.62, 1.0, plaques); vec3 c = fut ? t.rgb : v_arbre.w < 2.5 ? arbre_vert(t.rgb, 0.62, v_arbre.z, v_arbre.y) * (v_arbre.w > 1.5 ? mix(vec3(0.62, 0.66, 0.68), vec3(1.8), plaques) : vec3(1.0)) : t.rgb * vec3(0.60, 0.67, 0.78);
	ALBEDO = mix(c * mix(mix(0.58, 0.30, plaques), 1.0, occ), arbre_neige(occ), s); AO = mix(mix(0.48, 0.28, plaques), 1.0, occ); AO_LIGHT_AFFECT = 0.35; v_blanc = s; v_bout = occ * occ;
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz); ROUGHNESS = 0.9; SPECULAR = 0.0; FOG = v_air;
}
void light() { DIFFUSE_LIGHT += LIGHT_COLOR * v_arbre.x * arbre_lumiere(NORMAL, LIGHT, VIEW, v_blanc, ATTENUATION, v_bout); }
