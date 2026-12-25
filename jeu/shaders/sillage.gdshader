// Sillon dans la poudreuse au-delà du carré de neige vive (wake.gd) : la même coupe que l'image des creux, éclairée d'après son vrai profil. Le ruban est presque plat ; de plus loin que quelques mètres, on y voit la même tranchée.
// VERTEX : x, z, hauteur ; UV.x : écart au milieu de la course (m) ; CUSTOM0 : skis ; CUSTOM1 : profondeur, bourrelets, chute.
shader_type spatial;
render_mode cull_disabled, depth_draw_never;
#include "res://shaders/carte.gdshaderinc"
#include "res://shaders/air.gdshaderinc"
#include "res://shaders/cristal.gdshaderinc"
#include "res://shaders/profil.gdshaderinc"
uniform vec4 carre = vec4(0.0);      // carré de neige vive : milieu, demi-côté
float hors_carre(vec2 p) { vec2 d = abs(p - carre.xy); return carre.z > 0.0 ? smoothstep(carre.z - 1.4, carre.z - 0.3, max(d.x, d.y)) : 1.0; }
global uniform vec3 g_mood;
uniform sampler2D sun_core : filter_linear, repeat_disable;
uniform sampler2D core_h : filter_linear, repeat_disable;
varying float v_sunlit; varying vec4 v_air; varying vec3 v_nb; varying vec2 v_xz; varying vec4 v_s; varying vec3 v_k; varying float v_ombre;
float haut(vec2 p) { return textureLod(core_h, core_uv(p), 0.0).r; }
void vertex() {
	vec3 w = (MODEL_MATRIX * vec4(VERTEX.xzy, 1.0)).xyz; v_xz = w.xz; v_s = CUSTOM0; v_k = CUSTOM1.xyz; v_air = air_objet(w, CAMERA_POSITION_WORLD);
	v_nb = vec3(haut(w.xz - vec2(1.5, 0.0)) - haut(w.xz + vec2(1.5, 0.0)), 3.0, haut(w.xz - vec2(0.0, 1.5)) - haut(w.xz + vec2(0.0, 1.5)));
	v_sunlit = smoothstep(0.31, 0.85, dot(textureLod(sun_core, core_uv(w.xz), 0.0).rgb, g_mood));
	w += (CAMERA_POSITION_WORLD - w) * 0.004; VERTEX = w;      // un rien plus près de l'œil : la maille du sol, plus grosse, ne le perce pas
}
void fragment() {
	vec2 p = v_xz, ax = dFdx(p), ay = dFdy(p); float dist = length(VERTEX), v = UV.x, ho = hors_carre(p) * (1.0 - smoothstep(110.0, 200.0, dist)) * (1.0 - smoothstep(1.25, 1.55, abs(v))); if (ho < 0.004) discard;
	float vx = dFdx(v), vy = dFdy(v), det = ax.x * ay.y - ax.y * ay.x; vec2 la = vec2(vx * ay.y - vy * ax.y, vy * ax.x - vx * ay.x) * (det < 0.0 ? -1.0 : 1.0); la /= max(length(la), 1e-9);      // en travers du sillon, vers les v croissants
	float px = max(length(ax), length(ay)), e = clamp(px * 0.6, 0.02, 0.16);
#ifdef LEGER
	vec3 n = vec3(pf_b(p * 2.3), pf_b(p * 6.1 + 7.0), 0.0); float mie = 0.0;
#else
	float fin = 1.0 - smoothstep(0.03, 0.12, px); vec3 n = vec3(pf_b(p * 2.3), pf_b(p * 6.1 + 7.0), fin > 0.0 ? pf_b(p * 15.0 + 3.0) * fin : 0.0); float mie = pf_b(p * 8.0 + 21.0);
#endif
	vec3 h = pf_coupe(v, v_s, v_k, n, mie), nb = normalize(v_nb); float re = h.y, a = pf_coupe(v - e, v_s, v_k, n, mie).x, b = pf_coupe(v + e, v_s, v_k, n, mie).x; vec2 g = la * (b - a) / (2.0 * e);
	if (h.z * ho < 0.004) discard;
	vec2 so = normalize(g_sun.xz); float ombre = 0.0;
#ifndef LEGER
	{      // ombre d'un bord sur le fond : trois pas vers le soleil
		float sl = dot(g_sun.xz, la), mo = max(dot(g_sun, nb), 0.05) / max(abs(sl), 0.02), t = 0.11;
		for (int i = 0; i < 3; i++) { ombre = max(ombre, smoothstep(0.0, 0.05, pf_coupe(v + sign(sl) * t, v_s, v_k, n, mie).x - h.x - t * mo)); t *= 1.8; }
	}
	g += (cr_g(p * 9.0 + 2.0).yz * 0.126 + cr_g(p * 34.0).yz * 0.11 * (1.0 - smoothstep(0.006, 0.02, px))) * re * (1.0 - smoothstep(0.02, 0.09, px));      // mottes et grumeaux
#endif
	v_ombre = 1.0 - ombre;
	vec3 nw = normalize(vec3(nb.x, nb.y, nb.z) / max(nb.y, 0.3) - vec3(g.x, 0.0, g.y)); NORMAL = normalize((VIEW_MATRIX * vec4(nw, 0.0)).xyz);
	vec3 alb = cr_blanc(clamp(0.30 - 0.25 * n.y, 0.0, 1.0), 0.0) * cr_modele(clamp(-dot(g, so) * 0.7, -1.0, 1.0));
	ALBEDO = alb * mix(vec3(1.0), vec3(0.70, 0.80, 0.93), smoothstep(0.0, 0.26, -h.x) * 0.75);
	ALPHA = h.z * smoothstep(0.0, 0.35, re) * ho; ROUGHNESS = 0.9; SPECULAR = 0.0; FOG = v_air;
}
void light() {
	float nl = dot(NORMAL, LIGHT); vec3 l = LIGHT_COLOR * ATTENUATION * v_sunlit * v_ombre;
	DIFFUSE_LIGHT += cr_soleil(l) * max(0.0, (nl + 0.1) / 1.1) * mix(vec3(1.0), vec3(0.86, 0.98, 1.16), 1.0 - smoothstep(0.0, 0.5, nl)) / PI;
}
