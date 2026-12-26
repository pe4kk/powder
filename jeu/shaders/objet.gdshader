// Objets à facettes : couleur par sommet ; le magenta pur est remplacé par la teinte de l'exemplaire.
shader_type spatial;
#include "res://shaders/air.gdshaderinc"
varying vec3 v_tint;
varying flat vec4 v_air;
uniform float alpha = 1.0;
global uniform vec3 g_mood;
global uniform float g_beau;          // 1 en qualité Haute
varying vec3 v_o;
uniform float ciel = 0.0;      // 1 : loin au-dessus du sol, hors de l'ombre des montagnes
#define SOL
varying vec3 v_sol;      // la neige posée (toits, sièges, tables) est du même blanc que le sol
varying float v_mat;
global uniform vec3 g_soleil;
#include "res://shaders/ombre.gdshaderinc"
void vertex() { v_o = VERTEX; v_tint = INSTANCE_CUSTOM.rgb; if (!IN_SHADOW_PASS) { vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; v_air = air_objet(w, CAMERA_POSITION_WORLD); v_sunlit = max(ciel, au_soleil(w)); } }
void fragment() {
	vec3 c = COLOR.rgb;
	ALBEDO = (c.r > 0.9 && c.b > 0.9 && c.g < 0.1) ? v_tint : c;
	if (c.r > 0.9 && c.g > 0.9 && c.b < 0.1) { ALBEDO = vec3(0.75, 0.52, 0.26); EMISSION = vec3(1.0, 0.42, 0.11) * (0.10 + 0.9 * (1.0 - v_sunlit) + 5.0 * g_mood.z); }      // lampe : allumée au crépuscule
	bool neige = c.b > 0.93 && c.r > 0.83 && c.r < 0.93 && c.g > 0.87; v_sol = vec3(1.0); v_mat = 1.0; if (neige) { ALBEDO = vec3(0.61, 0.665, 0.73); v_sol = g_soleil; }
	ROUGHNESS = 0.65; SPECULAR = 0.35; FOG = v_air;
	if (g_beau > 0.5) {      // Haute : le bois a ses planches, les vitres reflètent, la peinture et la neige ne sont plus des aplats
		vec3 g = abs(cross(dFdx(v_o), dFdy(v_o))); vec2 q = g.y > max(g.x, g.z) ? v_o.xz : (g.x > g.z ? v_o.zy : v_o.xy); vec3 a = ALBEDO;
		float px = max(fwidth(q.x), fwidth(q.y)), pr = 1.0 - smoothstep(0.02, 0.10, px), mi = 1.0 - smoothstep(0.10, 0.50, px); if (g.x + g.y + g.z <= 0.0) { pr = 0.0; mi = 0.0; }
		if (neige) {      // coussins mous, petites cuvettes, creux bleutés
			vec3 o = air_noise_d(q * 0.36 + 9.0), w = air_noise_d(q * 1.5), p = mi > 0.0 ? air_noise_d(mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8)) * q * 6.5 + 3.0) : vec3(0.5, 0.0, 0.0);
			float pm = 1.0 - smoothstep(0.35, 1.6, px); if (g.x + g.y + g.z <= 0.0) pm = 0.0; a *= mix(vec3(1.0), vec3(0.84, 0.92, 1.0), clamp(0.95 - o.x * 0.6 - w.x * 0.5 * pm - p.x * 0.25 * mi, 0.0, 1.0));
			if (g.y > max(g.x, g.z)) { vec2 s = (o.yz * 0.10 + w.yz * 0.09 * pm + p.yz * 0.035 * mi + (pr > 0.0 ? air_noise_d(q * 26.0).yz * 0.03 * pr : vec2(0.0))) * smoothstep(0.55, 0.85, g.y / length(g)); NORMAL = normalize(NORMAL - (VIEW_MATRIX * vec4(mat3(MODEL_MATRIX) * vec3(s.x, 0.0, s.y), 0.0)).xyz); }
			ROUGHNESS = 0.85; SPECULAR = 0.0;
		} else if (c.r > 0.08 && c.r < 0.6 && abs(c.g / c.r - 0.53) < 0.09 && abs(c.b / c.r - 0.29) < 0.09) {
			float x = q.x / 0.145, i = floor(x), v = air_hash(vec2(i, 7.0)), f = abs(fract(x) - 0.5);
			a = mix(a, vec3(dot(a, vec3(0.3, 0.55, 0.15))), 0.28) * mix(1.0, (0.70 + 0.55 * v) * (1.0 - 0.60 * smoothstep(0.42, 0.485, f) * pr), mi);
			a *= 1.0 + (air_noise(vec2(q.x * 34.0 + v * 50.0, q.y * 1.7)) - 0.5) * 0.45 * pr; a *= 1.0 - 0.22 * mi * smoothstep(0.45, 0.8, air_noise(vec2(q.x * 1.1, q.y * 0.7) + v * 0.6)); ROUGHNESS = 0.85; SPECULAR = 0.2;
		} else if (c.b > 0.12 && c.b < 0.22 && c.r < 0.4 * c.b) {
			vec3 r = (INV_VIEW_MATRIX * vec4(reflect(-VIEW, NORMAL), 0.0)).xyz; float fz = 0.20 + 0.80 * pow(1.0 - clamp(dot(VIEW, NORMAL), 0.0, 1.0), 4.0), m = air_noise(vec2(q.x * 0.7, 3.0)) - 0.5;
			vec3 cl = mix(g_haze.rgb * 0.22, mix(g_far.rgb, g_haze.rgb * 0.75, smoothstep(0.0, 0.45, r.y)), smoothstep(-0.03, 0.03, r.y + m * 0.2));
			a = mix(vec3(0.018, 0.028, 0.040), cl, fz) * (0.85 + 0.3 * smoothstep(-0.03, 0.03, sin(q.x * 1.1 + q.y * 1.6))); if (c.b < 0.16) a = mix(a, vec3(0.05), pr * smoothstep(0.482, 0.492, abs(fract(q.x / 1.05) - 0.5)));      // montants dessinés, sauf sur les cabines, qui ont les leurs
			 ROUGHNESS = 0.08; SPECULAR = 0.5;
		} else {
			float n = (air_noise(q * 1.6 + 5.0) - 0.5) * 0.10 * mi + (air_noise(q * 13.0) - 0.5) * 0.08 * pr; a *= 1.0 + n;
			if (c.g < 0.02 && c.r > 0.9 || abs(c.r - c.b) < 0.08 && c.r > 0.30 && c.r < 0.70 && c.b > c.r) {      // peinture et acier : le ciel glisse dessus
				vec3 r = (INV_VIEW_MATRIX * vec4(reflect(-VIEW, NORMAL), 0.0)).xyz; float fz = 0.05 + 0.75 * pow(1.0 - clamp(dot(VIEW, NORMAL), 0.0, 1.0), 4.0);
				a = mix(a * (1.0 - 0.10 * smoothstep(0.5, 0.9, air_noise(q * vec2(5.0, 1.3)))), mix(g_haze.rgb * 0.25, mix(g_far.rgb, g_haze.rgb * 0.8, smoothstep(0.0, 0.5, r.y)), smoothstep(-0.15, 0.10, r.y)), fz * mi); ROUGHNESS = 0.32; SPECULAR = 0.5;
			}
		}
		ALBEDO = a;
	}
}
