// Gares, cabanes et bouts de téléski vus de près (tools/make_gares.py) : une matière par morceau, calculée ici. De loin et en Très légère, ce sont les modèles « _l » avec objet.gdshader.
// UV.x : matière (0 tôle teintée, 1 tôle, 2 acier galvanisé, 3 caoutchouc, 4 béton, 5 bardage debout, 6 poutre, 7 vitre, 8 neige, 9 lumière, 10 caillebotis, 11 toile) ; UV.y : jour reçu, calculé d'avance.
shader_type spatial;
#include "res://shaders/air.gdshaderinc"
global uniform vec3 g_mood;
global uniform float g_beau;          // 1 en qualité Haute
uniform sampler2D planches : filter_linear_mipmap_anisotropic, repeat_enable;      // matières des façades (tools/make_murs.py) : rouge et vert la pente, bleu la clarté
uniform sampler2D crepi : filter_linear_mipmap_anisotropic, repeat_enable;
varying flat vec3 v_tint;
varying vec4 v_air;
varying vec3 v_o;
varying flat vec3 v_x;      // axes de la gare, vus de l'œil
varying flat vec3 v_y;
varying flat vec3 v_z;
varying vec3 v_sol;      // correction du soleil : la neige reste blanche (cristal.gdshaderinc)
varying float v_mat;     // part de l'éclat du soleil
#define SOL
#include "res://shaders/ombre.gdshaderinc"
#include "res://shaders/cristal.gdshaderinc"
void vertex() {
	v_o = VERTEX; v_tint = INSTANCE_CUSTOM.rgb;
	if (!IN_SHADOW_PASS) { vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; v_air = air_objet(w, CAMERA_POSITION_WORLD); v_sunlit = au_soleil(w); mat3 r = mat3(VIEW_MATRIX * MODEL_MATRIX); v_x = r[0]; v_y = r[1]; v_z = r[2]; }
}
vec3 reflet(vec3 r, float flou) { return mix(g_haze.rgb * 0.24, mix(g_far.rgb, g_haze.rgb * 0.78, smoothstep(0.0, 0.5, r.y)), smoothstep(-flou, flou, r.y)); }      // neige et montagne en bas, ciel en haut
void fragment() {
	int m = int(UV.x * 16.0); float jour = clamp(UV.y, 0.0, 1.0); vec3 a = COLOR.rgb, n = NORMAL, dx = dFdx(v_o), dy = dFdy(v_o), g = abs(normalize(cross(dx, dy) + 1e-12));
	vec2 q; vec3 T, B; if (g.y > max(g.x, g.z)) { q = v_o.xz; T = v_x; B = v_z; } else if (g.x > g.z) { q = v_o.zy; T = v_z; B = v_y; } else { q = v_o.xy; T = v_x; B = v_y; }
	vec2 qx = dFdx(q), qy = dFdy(q), k = vec2(0.0); float px = max(length(qx), length(qy)), pr = 1.0 - smoothstep(0.006, 0.030, px), mi = 1.0 - smoothstep(0.03, 0.16, px), ny = dot(n, v_y), lisse = 0.0, bas = 1.0 - smoothstep(0.25, 1.25, v_o.y), mur = step(g.y, 0.8);
	ROUGHNESS = 0.7; SPECULAR = 0.3; v_sol = vec3(1.0); float givre = 1.0, coul = 0.5; if (mi > 0.0 && m < 7 && m != 3 && mur > 0.5) { coul = air_noise(vec2(q.x * 5.0, q.y * 0.45 + 3.0)); if (pr > 0.0) coul = mix(coul, air_noise(vec2(q.x * 17.0, q.y * 0.9)), 0.4 * pr); }      // coul : coulures
	if (m <= 1) {      // tôle peinte : panneaux de deux mètres, joints creux, rivets, coulures, un peu de sel en bas
		if (m == 0) {
			a *= v_tint; float z = v_o.z + 1.0, j = abs(fract(z / 2.0) - 0.5) * 2.0, l = max(px, 0.007);
			if (g.z < 0.7) { a *= 1.0 + (air_hash(vec2(floor(z / 2.0 + 0.5), 4.0)) - 0.5) * 0.07; a *= 1.0 - 0.62 * smoothstep(l * 1.6, l * 0.4, j) * mi; a *= 1.0 + 0.35 * smoothstep(l * 1.5, l * 0.3, abs(j - 0.016)) * pr; float riv = length(vec2(abs(j - 0.055), (fract(q.y * 5.0) - 0.5) / 5.0)); a *= 1.0 - 0.35 * smoothstep(0.010, 0.006, riv) * pr; }
		}
		a = mix(a, a * vec3(0.66, 0.62, 0.56), smoothstep(0.50, 0.86, coul) * 0.42 * mi * mur); if (bas * mur > 0.0) a = mix(a, vec3(0.42, 0.43, 0.44), bas * 0.30 * smoothstep(0.35, 0.7, air_noise(q * 5.0)));
		vec3 o = air_noise_d(q * 1.2 + 9.0); a *= 1.0 + (o.x - 0.5) * 0.10; k = o.yz * 0.018 * mi; lisse = 0.55; ROUGHNESS = 0.36; SPECULAR = 0.5;
	} else if (m == 2) {      // galvanisé : fleurs de zinc, plus mat
		float f = pr > 0.0 ? air_noise(q * 40.0) : 0.5; a *= 1.0 + (f - 0.5) * 0.36 * pr; a = mix(a, vec3(0.25, 0.15, 0.09), smoothstep(0.80, 0.95, coul) * 0.30 * mi); lisse = 0.30; ROUGHNESS = 0.45; SPECULAR = 0.5;
	} else if (m == 3) { a = mix(a * (1.0 + (air_noise(q * 40.0) - 0.5) * 0.3 * pr), vec3(0.30, 0.33, 0.37), g.y * jour * 0.45 * smoothstep(0.35, 0.8, air_noise(q * 1.3) * 0.6 + air_noise(q * 6.0) * 0.4)); givre = 0.0; ROUGHNESS = 0.85; SPECULAR = 0.25; }      // voile de neige soufflée
	else if (m == 4) {      // béton : banches, trous de coffrage, bullage, traînées sombres sous les arêtes
		vec3 t = textureGrad(crepi, q / 1.9, qx / 1.9, qy / 1.9).rgb; k = (t.rg * 2.0 - 1.0) * vec2(1.0, -1.0) * 0.30 * mi; a *= mix(1.0, t.b * 2.0, 0.45) * (0.86 + 0.28 * coul); float l = max(px, 0.006), h = abs(fract(v_o.y / 0.92 + 0.2) - 0.5) * 0.92;
		a *= 1.0 - 0.35 * mur * mi * smoothstep(l * 1.5, l * 0.4, h); a *= 1.0 - 0.7 * mur * pr * smoothstep(0.022, 0.014, length(vec2(abs(q.x - (g.x > g.z ? round(q.x) : 0.0)) - 0.30, h - 0.24)));
		a = mix(a, a * vec3(0.52, 0.50, 0.47), mur * mi * 0.75 * smoothstep(0.48, 0.80, coul) * smoothstep(0.4, 3.0, v_o.y)); a *= 1.0 - 0.12 * bas; ROUGHNESS = 0.92; SPECULAR = 0.2;
	} else if (m == 5 || m == 6) {      // bois : planches debout, ou poutre dans le fil
		vec2 u = m == 5 ? q : (g.y > 0.6 ? q : q.yx), ux = m == 5 || g.y > 0.6 ? qx : qx.yx, uy = m == 5 || g.y > 0.6 ? qy : qy.yx; float e = m == 5 ? 1.0 / 1.5 : (g.y > 0.6 ? 1.0 / 1.4 : 0.22); vec3 t = textureGrad(planches, u * e, ux * e, uy * e).rgb;
		a *= mix(1.0, t.b * 2.0, 0.9); vec2 s = (t.rg * 2.0 - 1.0) * vec2(1.0, -1.0) * 0.7 * mi; k = m == 5 || g.y > 0.6 ? s : s.yx; a = mix(a, vec3(dot(a, vec3(0.3, 0.55, 0.15))) * vec3(1.02, 1.0, 0.98), 0.24 + 0.30 * bas * mur + 0.25 * smoothstep(0.45, 0.8, air_noise(q * vec2(1.3, 0.6)))); a *= 1.0 - 0.28 * mur * smoothstep(0.55, 0.85, coul) * mi; ROUGHNESS = 0.90; SPECULAR = 0.15;
	} else if (m == 7) {      // vitre : intérieur sombre, un peu de buée givrée en bas
		vec3 o = air_noise_d(q * 0.9), r = (INV_VIEW_MATRIX * vec4(reflect(-VIEW, normalize(n + (T * o.y + B * o.z) * 0.02)), 0.0)).xyz; float fz = 0.16 + 0.84 * pow(1.0 - clamp(dot(VIEW, n), 0.0, 1.0), 4.0);
		a = mix(vec3(0.020, 0.028, 0.034) * (0.7 + 0.9 * smoothstep(0.3, 0.7, o.x)), reflet(r, 0.06), fz); a = mix(a, vec3(0.42, 0.47, 0.53), 0.16 * smoothstep(0.55, 0.85, air_noise(q * vec2(3.0, 1.2)))); ROUGHNESS = 0.08; SPECULAR = 0.5; givre = 0.0;
	} else if (m == 8) {      // neige posée : la même que dehors
		vec3 w = air_noise_d(q * 1.9), w2 = mi > 0.0 ? air_noise_d(mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8)) * q * 8.0 + 3.0) : vec3(0.5, 0.0, 0.0); k = (w.yz * 0.07 + w2.yz * 0.07 * mi) * -1.0; if (pr > 0.0) k -= air_noise_d(q * 27.0).yz * 0.05 * pr; a = cr_blanc(clamp(0.55 - w.x * 0.35 - w2.x * 0.18 + (1.0 - jour) * 0.5, 0.0, 1.0), 0.0); v_sol = g_soleil; ROUGHNESS = 0.75; SPECULAR = 0.0; givre = 0.0; jour = mix(1.0, jour, 0.6);
	} else if (m == 9) { EMISSION = a.r > 0.95 ? vec3(1.0, 0.50, 0.18) * (0.10 + 0.9 * (1.0 - v_sunlit) + 5.0 * g_mood.z) : a * 0.85; givre = 0.0; }
	else if (m == 10) { float l = max(px, 0.004); vec2 f = abs(fract(q / vec2(0.034, 0.10)) - 0.5) * vec2(0.034, 0.10); float b = max(smoothstep(l * 1.6, l * 0.5, f.x), smoothstep(l * 1.6, l * 0.5, f.y)); a *= mix(0.36, mix(0.10, 1.0, b), pr); ROUGHNESS = 0.5; givre *= 0.6; }
	else { a *= 0.80 + 0.4 * air_noise(q * vec2(1.6, 5.0)); k = vec2(air_noise(q * vec2(2.0, 6.0)) - 0.5, air_noise(q * vec2(2.0, 6.0) + 9.0) - 0.5) * 0.25 * mi; a = mix(a, vec3(0.40), 0.22 * bas); ROUGHNESS = 0.8; SPECULAR = 0.2; }
	v_mat = m == 3 || m == 4 || m == 5 || m == 6 || m == 11 ? 0.12 : (m <= 1 ? 0.6 : 1.0);
	n = normalize(n - T * k.x - B * k.y);
	if (lisse > 0.0 && g_beau > 0.5 && jour > 0.35) { vec3 r = (INV_VIEW_MATRIX * vec4(reflect(-VIEW, n), 0.0)).xyz; float fz = lisse * (0.08 + 0.72 * pow(1.0 - clamp(dot(VIEW, n), 0.0, 1.0), 4.0)) * smoothstep(0.35, 0.55, jour); a = mix(a, reflet(r, 0.22) * mix(0.3, 1.0, jour), fz); }
	float gi = givre * smoothstep(0.55, 0.92, ny) * smoothstep(0.66, 0.86, jour);
	if (gi > 0.0) { gi *= smoothstep(0.30, 0.52, air_noise(q * 3.1) * 0.6 + air_noise(q * 11.0) * 0.4); a = mix(a, cr_blanc(0.2, 0.0), gi); v_sol = mix(v_sol, g_soleil, gi); ROUGHNESS = mix(ROUGHNESS, 0.8, gi); }      // un reste de neige sur ce qui est à découvert
	ALBEDO = a * mix(0.55, 1.0, jour); AO = mix(0.22, 1.0, jour); NORMAL = n; FOG = v_air;
}
