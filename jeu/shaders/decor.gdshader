// Vie des villages vue de près (scripts/decor.gd) : objets fondus par case. Mêmes matières que les gares (gare.gdshader), sans leurs panneaux ni leur repère : ici le fil du bois suit le mur.
// UV.x : matière (1 tôle, 2 galvanisé, 3 caoutchouc, 4 béton, 5 bardage debout, 6 poutre, 7 vitre, 8 neige, 9 lumière, 11 toile, 12 peinture, 13 derrière une vitrine) ; UV.y : jour reçu, calculé d'avance ; CUSTOM0 : écart au pied de l'objet, dont il sort en grandissant.
shader_type spatial;
#include "res://shaders/air.gdshaderinc"
global uniform vec3 g_mood;
global uniform float g_beau;          // 1 en qualité Haute
global uniform vec3 g_eye;
uniform float loin_max = 80.0;
uniform sampler2D planches : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D crepi : filter_linear_mipmap_anisotropic, repeat_enable;
varying vec4 v_air;
varying vec3 v_o;
varying vec3 v_sol;      // correction du soleil : la neige reste blanche
varying float v_mat;     // part de l'éclat du soleil
#define SOL
#include "res://shaders/ombre.gdshaderinc"
#include "res://shaders/cristal.gdshaderinc"
void vertex() {
	vec3 pied = (MODEL_MATRIX * vec4(VERTEX - CUSTOM0.xyz, 1.0)).xyz; VERTEX -= CUSTOM0.xyz * smoothstep(loin_max * 0.72, loin_max * 0.98, distance(pied.xz, g_eye.xz)); v_o = VERTEX;
	if (!IN_SHADOW_PASS) { vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; v_air = air_objet(w, CAMERA_POSITION_WORLD); v_sunlit = au_soleil(w); }
}
vec3 reflet(vec3 r, float flou) { return mix(g_haze.rgb * 0.24, mix(g_far.rgb, g_haze.rgb * 0.78, smoothstep(0.0, 0.5, r.y)), smoothstep(-flou, flou, r.y)); }
void fragment() {
	int m = int(UV.x * 16.0); float jour = clamp(UV.y, 0.0, 1.0), lisse = 0.0; vec3 a = COLOR.rgb, n = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz), g = normalize(cross(dFdx(v_o), dFdy(v_o)) + 1e-12); g *= sign(dot(g, n) + 1e-6);
	float plat = step(0.75, abs(g.y)); vec3 T = plat > 0.5 ? vec3(1.0, 0.0, 0.0) : normalize(vec3(g.z, 0.0, -g.x)), B = plat > 0.5 ? vec3(0.0, 0.0, 1.0) : cross(g, T);
	vec2 q = vec2(dot(v_o, T), dot(v_o, B)), qx = dFdx(q), qy = dFdy(q), k = vec2(0.0); float px = max(length(qx), length(qy)), pr = 1.0 - smoothstep(0.004, 0.022, px), mi = 1.0 - smoothstep(0.03, 0.14, px), givre = 1.0;
	ROUGHNESS = 0.75; SPECULAR = 0.25; v_sol = vec3(1.0); v_mat = 0.4;
	if (m == 5 || m == 6) {
		vec2 u = m == 5 ? q : q.yx, ux = m == 5 ? qx : qx.yx, uy = m == 5 ? qy : qy.yx; float e = m == 5 ? 0.75 : 0.62; vec3 t = textureGrad(planches, u * e, ux * e, uy * e).rgb;
		a *= mix(1.0, t.b * 2.0, 0.9 * mi); vec2 s = (t.rg * 2.0 - 1.0) * vec2(1.0, -1.0) * 0.6 * mi; k = m == 5 ? s : s.yx; a = mix(a, vec3(dot(a, vec3(0.3, 0.55, 0.15))) * vec3(1.02, 1.0, 0.98), 0.20 + 0.25 * smoothstep(0.45, 0.8, air_noise(q * vec2(1.3, 0.6)))); ROUGHNESS = 0.9; SPECULAR = 0.15; v_mat = 0.12;
	} else if (m == 8) {      // la même neige que dehors
		vec3 w = air_noise_d(v_o.xz * 1.9 + v_o.y * 0.7), w2 = air_noise_d(mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8)) * v_o.xz * 8.0 + 3.0); vec2 s = (w.yz * 0.08 + w2.yz * 0.04 * mi) * smoothstep(0.35, 0.85, n.y) + (pr > 0.0 ? air_noise_d(v_o.xz * 27.0).yz * 0.03 * pr : vec2(0.0)); n = normalize(n - vec3(s.x, 0.0, s.y));
		a = cr_blanc(clamp(0.55 - w.x * 0.35 - w2.x * 0.18 + (1.0 - jour) * 0.5, 0.0, 1.0), 0.0); v_sol = g_soleil; ROUGHNESS = 0.8; SPECULAR = 0.0; givre = 0.0; jour = mix(1.0, jour, 0.6); v_mat = 1.0;
	} else if (m == 7) {
		vec3 r = (INV_VIEW_MATRIX * vec4(reflect(-VIEW, NORMAL), 0.0)).xyz; r += (air_noise(q * 0.9) - 0.5) * 0.05; float fz = 0.12 + 0.88 * pow(1.0 - clamp(dot(VIEW, NORMAL), 0.0, 1.0), 4.0); a = mix(vec3(0.030, 0.036, 0.040) * (0.6 + 0.9 * air_noise(q * 1.3)), reflet(r, 0.06), fz); ROUGHNESS = 0.08; SPECULAR = 0.5; givre = 0.0; v_mat = 1.0;
	} else if (m == 9) { EMISSION = a * vec3(1.0, 0.62, 0.30) * (0.35 + 0.9 * (1.0 - v_sunlit) + 4.0 * g_mood.z); a *= 0.7; givre = 0.0; }
	else if (m == 13) {      // étalage : peu de jour, la lampe du dessus, et la vitre par devant qui prend le reflet de la rue
		a *= 0.80 + 0.40 * air_noise(q * 23.0) * mi; float ha = 0.55 + 0.45 * jour; EMISSION = a * vec3(1.0, 0.72, 0.44) * ha * (0.22 + 0.34 * (1.0 - v_sunlit) + 2.2 * g_mood.z); vec3 r = (INV_VIEW_MATRIX * vec4(reflect(-VIEW, NORMAL), 0.0)).xyz; r.y += (air_noise(q * 0.8) - 0.5) * 0.12;
		float fz = (0.10 + 0.75 * pow(1.0 - clamp(dot(VIEW, NORMAL), 0.0, 1.0), 3.0)) * g_beau * step(plat, 0.5) * (1.0 - 0.6 * g_mood.z); a = mix(a * 0.42, reflet(r, 0.25), fz); EMISSION *= 1.0 - fz; ROUGHNESS = 0.5; SPECULAR = 0.2; givre = 0.0;
	}
	else if (m == 4) {
		vec3 t = textureGrad(crepi, q / 1.9, qx / 1.9, qy / 1.9).rgb; k = (t.rg * 2.0 - 1.0) * vec2(1.0, -1.0) * 0.4 * mi; a *= mix(1.0, t.b * 2.0, 0.6) * (0.86 + 0.28 * air_noise(q * vec2(4.0, 0.7))); ROUGHNESS = 0.92; v_mat = 0.12;
	} else if (m == 11) {      // toile, tissu, bûches : trame et taches ; une vitrine est éclairée de l'intérieur
		a *= 0.82 + 0.36 * air_noise(q * 6.0); a *= 1.0 + (air_noise(q * 90.0) - 0.5) * 0.3 * pr; ROUGHNESS = 0.92; SPECULAR = 0.12; v_mat = 0.12; givre = 0.0;
	} else {      // peinture et métaux : le ciel glisse dessus, un voile de sel en bas
		float f = air_noise(q * (m == 2 ? 40.0 : 7.0)); a *= 1.0 + (f - 0.5) * (m == 2 ? 0.30 * pr : 0.10 * mi); lisse = m == 3 ? 0.0 : (m == 12 ? 0.6 : 0.4); ROUGHNESS = m == 3 ? 0.88 : 0.38; SPECULAR = 0.4;
	}
	if (m != 8) n = normalize(n - T * k.x - B * k.y);
	if (lisse > 0.0 && g_beau > 0.5 && jour > 0.35) { vec3 v = (INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz; a = mix(a, reflet(reflect(-v, n), 0.22), lisse * (0.07 + 0.75 * pow(1.0 - clamp(dot(v, n), 0.0, 1.0), 4.0)) * smoothstep(0.35, 0.55, jour)); }
	float gi = givre * smoothstep(0.55, 0.92, n.y) * smoothstep(0.60, 0.82, jour);
	if (gi > 0.0) { gi *= smoothstep(0.30, 0.52, air_noise(q * 3.1) * 0.6 + air_noise(q * 11.0) * 0.4); a = mix(a, cr_blanc(0.2, 0.0), gi); v_sol = mix(v_sol, g_soleil, gi); ROUGHNESS = mix(ROUGHNESS, 0.8, gi); }
	ALBEDO = a * mix(0.50, 1.0, jour); AO = mix(0.22, 1.0, jour); NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz); FOG = v_air;
}
