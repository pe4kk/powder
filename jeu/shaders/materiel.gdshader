// Skis, fixations, chaussures et bâtons (models/gear.glb, tools/make_materiel.py), Moyenne et Haute ; en dessous, la matière simple du modèle. COLOR.rgb : teinte, creux compris ; COLOR.a : rugosité.
// Tout est fixé à l'objet, qui est rigide : VERTEX n'y suit aucune pose. genre : 0 plastique, 1 métal, 2 dessus du ski.
shader_type spatial;
uniform int genre = 0;
uniform sampler2D dessin : source_color, filter_linear_mipmap_anisotropic;
uniform float neige = 0.0;
uniform float colle = 1.0;                 // la neige tient mal sur un bâton
global uniform float g_beau;
global uniform vec4 g_haze;
#include "res://shaders/lisere.gdshaderinc"
#include "res://shaders/givre.gdshaderinc"
varying vec3 v_p;
varying vec3 v_n;
varying vec3 wn;
void vertex() { v_p = VERTEX; v_n = NORMAL; wn = (MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz; }
void fragment() {
	vec3 c = COLOR.rgb * (genre == 0 ? 0.55 : 1.0), no = normalize(wn), a = abs(v_n); float rough = COLOR.a; vec2 p = a.y > max(a.x, a.z) ? v_p.xz : a.x > a.z ? v_p.zy : v_p.xy; float px = length(fwidth(v_p)) * 0.7;
	if (genre == 2) { c = texture(dessin, UV).rgb; rough = 0.44; }
	// usure : fines rayures le long de l'objet, plus mates et un peu plus claires ; elles s'effacent de loin
	float pres = 1.0 - smoothstep(0.0012, 0.0050, px);
	if (pres > 0.0) { vec2 q = genre == 2 ? vec2(p.x + p.y * 0.045, p.y) : p + p.yx * 0.31; float r = smoothstep(0.80, 0.93, gv_n(q * (genre == 2 ? vec2(850.0, 7.0) : vec2(60.0, 640.0)))) * smoothstep(0.45, 0.75, gv_n(p * 14.0 + 3.0)) * pres; c = mix(c, c * 1.5 + 0.018, r * 0.6); rough = mix(rough, 0.62, r * 0.7); rough += (gv_n(p * 90.0) - 0.5) * 0.10 * pres; }
	// neige posée : sur ce qui regarde le ciel, davantage autour des fixations et vers les bords du ski, comme elle y reste vraiment
	float haut = smoothstep(0.30, 0.85, no.y), s = neige * colle * haut;
	if (genre == 2) s *= 0.50 + 0.75 * exp(-((abs(v_p.z + 0.02) - 0.31) / 0.13) * ((abs(v_p.z + 0.02) - 0.31) / 0.13)) + 0.35 * smoothstep(0.55, 1.0, abs(UV.x - 0.5) * 2.0) - 0.30 * smoothstep(0.45, 0.85, v_p.z);
	else s = s * 0.8 + neige * colle * 0.18;
	vec2 g = s > 0.01 ? givre(p * vec2(1.0, genre == 2 ? 0.55 : 1.0), clamp(s, 0.0, 1.0), px) : vec2(0.0);
	c = mix(c, vec3(0.86, 0.90, 0.96), g.x); rough = mix(clamp(rough, 0.12, 1.0), 0.92, g.x);
	ALBEDO = c; ROUGHNESS = rough; METALLIC = genre == 1 ? 0.9 * (1.0 - g.x) : 0.0; SPECULAR = genre == 1 ? 0.45 : mix(0.42, 0.14, smoothstep(0.30, 0.75, rough)) + 0.3 * g.x;      // gomme et plastique mat : sans cela, le soleil les rend beiges
	if (genre == 2) { SPECULAR = 0.34; CLEARCOAT = 0.22 * (1.0 - g.x); CLEARCOAT_ROUGHNESS = 0.30; }
	if (g_beau > 0.5 && genre != 1) EMISSION = (c * 0.7 + 0.006) * mix(vec3(0.55, 0.52, 0.50), g_haze.rgb, 0.5 + 0.5 * no.y) * (0.35 + 0.65 * no.y * no.y) * 0.5 * (1.0 - g.x) + lisere(NORMAL, VIEW, (VIEW_MATRIX * vec4(g_sun, 0.0)).xyz) * 0.35;
}
