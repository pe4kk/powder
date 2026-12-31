// Montagnes au-delà de la zone skiable : maille fixe (data/loin.bin, scripts/loin.gd), pentes, roches et forêts d'après le vrai relief. Version allégée : LEGER.
shader_type spatial;
render_mode cull_back, depth_draw_opaque, shadows_disabled;

#include "res://shaders/carte.gdshaderinc"
#include "res://shaders/air.gdshaderinc"
#include "res://shaders/cristal.gdshaderinc"
uniform float neige_fine = 1.0;      // réglage « Neige détaillée » sur Oui (Terrain.beau)
global uniform vec3 g_mood;
uniform vec3 snow_sun : source_color = vec3(0.945, 0.95, 0.965);
uniform vec3 snow_cool : source_color = vec3(0.86, 0.905, 0.965);
#ifdef LEGER
#define LO_COUCHES 1
#else
#define LO_COUCHES 5
#endif
#include "res://shaders/loin.gdshaderinc"
uniform float portee = 1.0;      // distance de relève des vrais arbres, en part de celle de Haute
varying vec3 v_world;
varying vec4 v_air;
varying vec2 v_doux;      // x : soleil, y : part de neige (light() ne voit pas les variables de fragment())

float core_reach_(vec2 p) { p = abs(p - CORE_AT); return max(p.x, p.y) - core_half; }
void vertex() { v_world = VERTEX; v_air = air_objet(VERTEX, CAMERA_POSITION_WORLD); }      // la maille est déjà à sa place dans le monde
void fragment() {
	vec3 p = v_world, o = CAMERA_POSITION_WORLD - p; float dist = length(o); vec2 u = loin_uv(p.xz), so = normalize(g_sun.xz);
	float ld = lo_niveau(u); vec2 e = 1.0 - LO_LIT(loin_pente, u, ld).rg * 2.0; vec3 n = vec3(-e.x, sqrt(max(1.0 - dot(e, e), 0.02)), -e.y), s = LO_LIT(loin_sol, u, ld).rgb;
	float px = dist * 0.00115 * CR_ECHELLE / clamp(dot(n, o / dist) * 1.6, 0.25, 1.0), clair = smoothstep(0.25, 0.80, dot(texture(loin_soleil, u).rgb, g_mood));
	// là où se dressent les vrais arbres (loin_arbre et loin_sapin), le sol est de la neige à l'ombre, puis on ne la voit plus entre eux
	float pres = dist / portee, vrais = (1.0 - smoothstep(850.0, 1500.0, pres)) * (1.0 - smoothstep(1200.0, 1420.0, core_reach_(p.xz))) * s.g; s.g -= vrais * (0.35 + 0.55 * (1.0 - smoothstep(200.0, 800.0, pres)));
	vec3 m, alb = loin_teinte(p, s, px, so, clair, 1010.0, n, m);
	alb *= 1.0 - vec3(0.66, 0.60, 0.50) * vrais;
	ALBEDO = alb; ROUGHNESS = 0.95; SPECULAR = 0.0; AO = clamp(0.30 + 0.86 * s.b, 0.0, 1.0);
	v_doux = vec2(clair, (1.0 - m.x) * (1.0 - m.y) * (1.0 - m.z));
	FOG = abs(g_cloud_low.a) > 0.01 ? air(p, CAMERA_POSITION_WORLD) : v_air;
	EMISSION = g_mood.z > 0.02 ? vec3(1.0, 0.30, 0.17) * 0.55 * g_mood.z * g_mood.z * smoothstep(2700.0, 4000.0, p.y) * smoothstep(-0.1, 0.6, dot(n, g_sun)) * (1.0 - 0.6 * m.x) * (1.0 - g_mood.x) : vec3(0.0);      // crépuscule : les plus hauts sommets restent embrasés
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
}
// même lumière que terrain.gdshader
void light() {
	float nl = dot(NORMAL, LIGHT), w = 0.10 * v_doux.y, k = max(0.0, (nl + w) / (1.0 + w)); vec3 l = LIGHT_COLOR * mix(vec3(1.0), g_soleil, v_doux.y) * ATTENUATION * v_doux.x;
	DIFFUSE_LIGHT += l * k * mix(vec3(1.0), vec3(0.86, 0.98, 1.16), v_doux.y * (1.0 - smoothstep(0.0, 0.5, nl))) / PI;
#ifndef LEGER
	float f = 1.0 - max(dot(NORMAL, VIEW), 0.0), ct = max(dot(-VIEW, LIGHT), 0.0); SPECULAR_LIGHT += l * v_doux.y * (k * pow(max(dot(NORMAL, normalize(VIEW + LIGHT)), 0.0), 14.0) * 0.050 + f * f * ct * ct * ct * 0.22 * vec3(0.95, 0.97, 1.0));
#endif
}
