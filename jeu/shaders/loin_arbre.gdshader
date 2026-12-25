// Arbres au-delà du bord de la zone skiable (scripts/loin.gd) : une image par arbre, la même que celle des arbres lointains (arbre_loin.gdshader), éclairée par loin_soleil.
// Ils s'enfoncent peu à peu avec la distance dans la forêt peinte de loin.gdshader, qui a la même couleur : on ne voit pas où elle prend la relève.
shader_type spatial;
render_mode cull_disabled, shadows_disabled;
#include "res://shaders/carte.gdshaderinc"
#include "res://shaders/air.gdshaderinc"
#include "res://shaders/arbre.gdshaderinc"
global uniform vec3 g_mood;
uniform sampler2D loin_soleil : filter_linear, repeat_disable;
uniform sampler2D l_col : source_color, filter_linear_mipmap, repeat_disable;      // couleur, alpha
uniform sampler2D l_nor : filter_linear_mipmap, repeat_disable;                    // relief x, y ; neige ; creux
varying flat vec4 v_air;
varying flat vec3 v_arbre;      // soleil, tirage, essence
varying flat vec3 v_cote;
varying float v_blanc; varying float v_bout;
void vertex() {
	vec3 o = MODEL_MATRIX[3].xyz; vec2 f = CAMERA_POSITION_WORLD.xz - o.xz, r = fract(o.xz * vec2(0.37, 0.61)); float d = length(f), h = MODEL_MATRIX[1].y * (1.0 - smoothstep(1000.0 + 300.0 * r.x, 1500.0 + 300.0 * r.x, d)), t = fract(r.x + r.y); f /= max(d, 0.001);
	v_cote = vec3(f.y, 0.0, -f.x); vec3 p = o + v_cote * VERTEX.x * h * (0.21 + 0.06 * r.y) + vec3(0.0, (VERTEX.y * 1.10 - 0.05) * h, 0.0); VERTEX = (inverse(MODEL_MATRIX) * vec4(p, 1.0)).xyz;
	float sp = o.y > 1750.0 && r.y > 0.45 ? 3.0 : floor(r.y * 2.999); int vue = int(t * 3.999); UV = vec2((sp + 4.0 * float(vue / 2) + 0.5 + 0.5 * sign(float(VERTEX_ID / 2) - 0.5)) / 8.0, (float(vue % 2) + 1.0 - float(VERTEX_ID == 1 || VERTEX_ID == 2)) / 2.0);
	v_air = air_objet(o, CAMERA_POSITION_WORLD); vec2 q = o.xz - CORE_AT, a = abs(q);
	v_arbre = vec3(smoothstep(0.25, 0.80, dot(textureLod(loin_soleil, 0.5 + sign(q) * (min(a, core_half) / 6.0 + log(1.0 + max(a - core_half, 0.0) * 0.00192 / 6.0) / 0.00192) / 4096.0, 0.0).rgb, g_mood)), t, sp);
}
void fragment() {
	vec4 t = texture(l_col, UV), q = texture(l_nor, UV); vec2 ux = dFdx(UV) * vec2(2048.0, 1024.0), uy = dFdy(UV) * vec2(2048.0, 1024.0);
	if (t.a * (1.0 + 0.30 * max(0.0, 0.5 * log2(max(dot(ux, ux), dot(uy, uy))))) < 0.36) discard;
	vec2 e = q.rg * 2.0 - 1.0; vec3 n = v_cote * e.x + vec3(0.0, e.y, 0.0) + cross(v_cote, vec3(0.0, 1.0, 0.0)) * sqrt(max(0.0, 1.0 - dot(e, e)));
	float s = smoothstep(0.25, 0.75, q.b), occ = q.a; vec3 c = v_arbre.z < 2.5 ? arbre_vert(t.rgb, 0.62, v_arbre.y, 0.9) * (v_arbre.z > 1.5 ? 1.8 : 1.0) : t.rgb * vec3(0.60, 0.67, 0.78);
	ALBEDO = mix(c * mix(0.30, 1.0, occ), arbre_neige(occ), s); AO = mix(0.28, 1.0, occ); AO_LIGHT_AFFECT = 0.35; v_blanc = s; v_bout = occ * occ;
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz); ROUGHNESS = 0.9; SPECULAR = 0.0; FOG = v_air;
}
void light() { DIFFUSE_LIGHT += LIGHT_COLOR * v_arbre.x * arbre_lumiere(NORMAL, LIGHT, VIEW, v_blanc, ATTENUATION, v_bout); }
