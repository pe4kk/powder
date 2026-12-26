// Casques et bonnets (models/casques.glb, scripts/casques.gd). COLOR.r : matière ; COLOR.g : ombre des creux.
// Les motifs suivent les UV du modèle, jamais la position : ils sont peints sur la coque. UV : tour de tête (0,5 = devant), hauteur ; UV2 : travers et avant-arrière, en décimètres.
shader_type spatial;
render_mode cull_back;
uniform vec3 coque : source_color = vec3(0.05);
uniform vec3 second : source_color = vec3(0.10);      // l'autre couleur du motif
uniform vec3 piece : source_color = vec3(0.05);       // visière, panneau, barre de menton, revers
uniform vec3 sangle : source_color = vec3(0.04);
uniform int motif = 0;                                // 0 uni, 1 deux tons, 2 bandes de course, 3 facettes, 4 vague, 5 courbes de niveau, 6 rayures (laine)
uniform float mat_ = 1.0;                             // 1 mat, 0 brillant
global uniform float g_beau;
global uniform vec4 g_haze;
#include "res://shaders/lisere.gdshaderinc"
uniform float neige = 0.0;                            // poudre restée sur le dessus
#ifndef LEGER
#include "res://shaders/givre.gdshaderinc"
#endif
varying vec3 wn;
float h21(vec2 p) { vec3 q = fract(vec3(p.xyx) * vec3(0.1031, 0.1030, 0.0973)); q += dot(q, q.yzx + 33.33); return fract((q.x + q.y) * q.z); }
float vn(vec2 p) { vec2 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f); return mix(mix(h21(i), h21(i + vec2(1, 0)), f.x), mix(h21(i + vec2(0, 1)), h21(i + vec2(1, 1)), f.x), f.y); }
float trait(float d, float l, float w) { return 1.0 - smoothstep(l - w, l + w, abs(d)); }
void vertex() { wn = (MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz; }
void fragment() {
	int z = int(COLOR.r * 5.0 + 0.5); float ao = COLOR.g, rough = 0.5, coat = 0.0; vec3 c = coque; vec3 n = vec3(0.5, 0.5, 1.0); float az = UV.x - 0.5, cote = abs(az) * 2.0;
	vec2 tour = vec2(sin(UV.x * 6.28319), cos(UV.x * 6.28319)) * (1.02 - UV.y) * 2.3;      // la coque dépliée à plat depuis son sommet : pas d'étirement sur les côtés (devant : y < 0)
	if (z == 0) {
		if (motif == 1) { float d = UV.y - (0.50 + 0.17 * smoothstep(0.10, 0.75, cote)), w = max(fwidth(UV.y), 0.001); c = mix(coque, second, smoothstep(-w, w, d)); c *= 1.0 - 0.55 * trait(d, 0.006, w); }
		else if (motif == 2) { float w = max(fwidth(UV2.x), 0.0015); c = mix(c, second, trait(abs(UV2.x) - 0.20, 0.085, w)); c = mix(c, piece, trait(abs(UV2.x) - 0.335, 0.014, w)); }
		else if (motif == 3) {
			vec2 p = tour * 3.1 + 0.3, k = floor(p + (p.x + p.y) * 0.3660254), a = p - k + (k.x + k.y) * 0.2113249; float h = h21(k * 1.7 + (a.x > a.y ? 11.0 : 47.0));
			c = mix(coque, second, h * 0.95 * smoothstep(0.62, -0.75, tour.y * 0.5 + 0.12 * h)); }
		else if (motif == 4) { float d = 0.24 + 0.62 * smoothstep(0.30, 0.95, cote) - UV.y, w = max(fwidth(d), 0.001); c = mix(c, second, smoothstep(-w, w, d)); c = mix(c, piece, trait(d + 0.045, 0.011, w)); }
		else if (motif == 5) { vec2 p = tour * 1.35 + 4.0; float h = (vn(p) * 0.62 + vn(p * 2.1 + 5.0) * 0.28 + vn(p * 4.3) * 0.10) * 13.0, w = fwidth(h); float d = abs(fract(h) - 0.5); c = mix(c, second, (1.0 - smoothstep(0.035, 0.035 + max(w, 0.02), d)) * 0.9 * (1.0 - smoothstep(0.16, 0.50, w))); }
		if (COLOR.b > 0.5) { float d = abs(UV2.x) - 0.385 - 0.10 * smoothstep(1.05, 0.0, UV2.y), w = max(fwidth(d), 0.001); c = mix(c, piece, 1.0 - smoothstep(-w, w, d)); c *= 1.0 - 0.5 * trait(d - 0.02, 0.018, w); }
		rough = mix(0.16, 0.62, mat_); coat = 0.9 * (1.0 - mat_);
		if (mat_ > 0.5) { float g = vn(UV2 * 210.0) - 0.5; n.xy += g * 0.05 * (1.0 - smoothstep(0.002, 0.008, fwidth(UV2.x))); }
	} else if (z == 1) { c = piece; rough = mix(0.18, 0.55, mat_); coat = 0.8 * (1.0 - mat_); }
	else if (z == 2) { c = vec3(0.020, 0.021, 0.025); rough = 0.42; }
	else if (z == 3) { c = vec3(0.016, 0.016, 0.018); rough = 0.95; }
	else if (z == 4) { c = sangle; rough = 0.86; float px = fwidth(UV.x) * 0.8 + fwidth(UV.y) * 0.25; float t = sin(UV.x * 1900.0) * sin(UV.y * 620.0); c *= 1.0 + 0.22 * t * (1.0 - smoothstep(0.0006, 0.0020, px)); 
#ifndef LEGER
		float hs = UV.y * 0.25, li = 1.0 - smoothstep(0.0006, 0.0006 + max(fwidth(hs), 0.0003), abs(abs(fract(hs * 125.0) - 0.5) - 0.28) / 125.0); c = mix(c, c * 0.45, li * 0.8); rough = mix(rough, 0.34, li);      // filets de silicone : ils empêchent la sangle de glisser
#endif
	}
	else {      // maille : côtes verticales en V, revers plus serré ; tout s'efface de loin
		float co = UV.x * 84.0, w = fwidth(co), x = fract(co) - 0.5, pres = 1.0 - smoothstep(0.25, 0.9, w); float r = UV.y * 58.0 + abs(x) * 1.3, y = fract(r) - 0.5, py = 1.0 - smoothstep(0.25, 0.8, fwidth(r));
		c = coque;
		if (motif == 6) { float b = fract(UV.y * 5.2 - 0.12), wb = fwidth(UV.y * 5.2) + 0.01; c = mix(coque, second, smoothstep(0.5 - wb, 0.5 + wb, b)); }
		float creux = smoothstep(0.30, 0.5, abs(x)); c *= 1.0 - 0.55 * creux * pres - 0.22 * smoothstep(0.25, 0.5, abs(y)) * py; n.xy += vec2(-sin(x * 6.2832) * 0.30 * pres, sin(y * 6.2832) * 0.10 * py); c *= 0.92 + 0.16 * vn(UV * vec2(900.0, 260.0)); rough = 0.96;
	}
#ifndef LEGER
	if (z < 3) { float us = 1.0 - smoothstep(0.0025, 0.0100, fwidth(UV2.x) + fwidth(UV2.y)); if (us > 0.0) { float r = smoothstep(0.83, 0.95, vn(vec2(UV2.x + UV2.y * 0.35, UV2.y - UV2.x * 0.35) * vec2(260.0, 9.0))) * smoothstep(0.50, 0.75, vn(UV2 * 3.1 + 2.0)); c = mix(c, c * 1.35 + 0.012, r * us * 0.7); rough = mix(rough, 0.70, r * us * 0.6); } }      // fines rayures d'usage, par endroits
	if (neige > 0.0) { vec2 gv = givre(UV2 * 0.1, neige * smoothstep(0.45, 0.95, normalize(wn).y) * 0.75, (fwidth(UV2.x) + fwidth(UV2.y)) * 0.07); c = mix(c, vec3(0.86, 0.90, 0.96), gv.x); rough = mix(rough, 0.92, gv.x); coat *= 1.0 - gv.x; }
#endif
	ALBEDO = c * mix(0.45, 1.0, ao); AO = ao; AO_LIGHT_AFFECT = 0.35; ROUGHNESS = rough; SPECULAR = z >= 3 ? 0.18 : 0.45; NORMAL_MAP = n;
	CLEARCOAT = coat; CLEARCOAT_ROUGHNESS = 0.07;
	RIM = z > 3 ? 0.35 : z == 3 ? 0.06 : 0.25; RIM_TINT = 0.3;
	if (g_beau > 0.5) { vec3 no = normalize(wn); EMISSION = (c * 0.7 + 0.008) * mix(vec3(0.55, 0.52, 0.50), g_haze.rgb, 0.5 + 0.5 * no.y) * (0.35 + 0.65 * no.y * no.y) * ao * 0.55 + lisere(NORMAL, VIEW, (VIEW_MATRIX * vec4(g_sun, 0.0)).xyz) * 0.45; }      // Haute : renvoi de la neige et du ciel, comme la tenue
}
