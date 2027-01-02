// Sillon de ski : fond tassé, parois éclairées selon le soleil, bourrelet clair.
// Fusion multiplicative dans le tampon HDR : facteur < 1 assombrit (paroi à l'ombre), > 1 éclaircit (bourrelet au soleil).
shader_type spatial;
render_mode unshaded, blend_mul, depth_draw_never, cull_disabled, shadows_disabled;
#include "res://shaders/carte.gdshaderinc"
uniform vec4 carre = vec4(0.0);      // carré de neige vive (neige_vive.gd) : milieu, demi-côté
float hors_carre(vec2 p) { vec2 d = abs(p - carre.xy); return carre.z > 0.0 ? smoothstep(carre.z - 1.4, carre.z - 0.3, max(d.x, d.y)) : 1.0; }
uniform float bleu = 1.0;      // Ultra : moins, le sillon se lit par son relief, jamais comme un trait d'encre bleue
uniform float miettes = 0.0;      // Haute et Ultra : bords en miettes, plus blancs que la neige autour (ses photos)
uniform vec3 sun_dir = vec3(0.5, 0.5, 0.5);
instance uniform float mien = 0.0;      // nos propres traces : en poudreuse, le sillon creusé les remplace (sillage.gdshader, et neige_vive.gd de près) ; sur piste, elles restent partout. Longueur de UV2 : 1 + part de poudreuse
varying float v_dist; varying vec2 v_xz;
global uniform vec3 g_mood;
uniform sampler2D sun_core : filter_linear, repeat_disable;
varying float v_sunlit;
varying float v_pale;
void vertex() {
	v_xz = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
	v_sunlit = smoothstep(0.31, 0.85, dot(textureLod(sun_core, core_uv((MODEL_MATRIX * vec4(VERTEX, 1.0)).xz), 0.0).rgb, g_mood));
	vec4 vu = MODELVIEW_MATRIX * vec4(VERTEX, 1.0); v_dist = length(vu.xyz); v_pale = 1.0;
	// de loin, le sillon est plus fin qu'un pixel et se hachait en pointillés : élargi pour couvrir un pixel, et plus pâle d'autant
	vec3 cote = vec3(normalize(UV2 + 1e-6).x, 0.0, normalize(UV2 + 1e-6).y) * sign(UV.x) * 0.05; vec4 a = PROJECTION_MATRIX * vu; vec4 b = PROJECTION_MATRIX * (vu + MODELVIEW_MATRIX * vec4(cote, 0.0));
	if (a.w > 1.0 && b.w > 1.0) { float px = length((b.xy / b.w - a.xy / a.w) * VIEWPORT_SIZE) * 0.5; float gros = clamp(0.9 / max(px, 0.02), 1.0, 9.0); VERTEX += cote * (gros - 1.0); v_pale = 1.0 / gros; }
}
float h12(vec2 p) { vec3 q = fract(vec3(p.xyx) * 0.1031); q += dot(q, q.yzx + 33.33); return fract((q.x + q.y) * q.z); }
float bruit(vec2 p) { vec2 i = floor(p), j = floor(i + 1.5), f = fract(p), u = f * f * (3.0 - 2.0 * f); return mix(mix(h12(i), h12(vec2(j.x, i.y)), u.x), mix(h12(vec2(i.x, j.y)), h12(j), u.x), u.y); }
void fragment() {
	float poudre = smoothstep(0.05, 0.45, length(UV2) - 1.0) * mien, k = (1.0 - poudre * (1.0 - hors_carre(v_xz) * mix(0.25, 1.0, smoothstep(110.0, 200.0, v_dist)))) * UV.y; vec2 cote = normalize(UV2); k *= mix(0.55, 1.0, v_sunlit) * (1.0 - smoothstep(120.0, 400.0, v_dist)) * min(1.0, v_pale * 1.8);
	float sy = max(sun_dir.y, 0.25), l = min(fwidth(UV.x), 2.0), f = 0.0;
	float mord = 0.0, paquets = 1.0, pres_m = 0.0, grumes = 0.0;      // sur piste, le bourrelet se fait en petits paquets et l'arête s'effrite : jamais deux traits réglés
#if CURRENT_RENDERER != RENDERER_MOBILE
	float pres = 1.0 - smoothstep(9.0, 26.0, v_dist); if (pres > 0.0) { float b1 = bruit(v_xz * 9.0), b2 = bruit(v_xz * 26.0 + 7.0); mord = (b1 * 0.6 + b2 * 0.4 - 0.5) * 0.42 * pres; paquets = mix(1.0, 0.25 + 1.5 * b1, pres); if (miettes > 0.0) { pres_m = pres; grumes = smoothstep(0.35, 0.62, bruit(v_xz * 38.0 + 3.0) * 0.6 + b2 * 0.4); } }
#endif
	int n = l < 0.25 ? 1 : 5;      // un pixel couvre une bonne part du sillon : moyenne de ce qu'il voit
	for (int i = 0; i < n; i++) {
		float x = clamp(UV.x + l * ((float(i) + 0.5) / float(n) - 0.5), -1.0, 1.0), ax = clamp(abs(x) + mord, 0.0, 1.0);
		float wall = smoothstep(0.02, 0.36, ax) * (1.0 - smoothstep(0.50, 0.74, ax));
		float rim = smoothstep(0.66, 0.82, ax) * (1.0 - smoothstep(0.84, 1.0, abs(x))) * paquets;
		float dz = sign(x) * (wall * 0.75 - rim * 0.26);
		float shade = max(dot(normalize(vec3(-cote.x * dz, 1.0, -cote.y * dz)), sun_dir), 0.0) / sy;
		f += clamp(mix(1.0, shade, 0.75), 0.55, 1.22) * (1.0 - 0.10 * (1.0 - smoothstep(0.20, 0.55, ax)))      + miettes * v_sunlit * pres_m * smoothstep(0.60, 0.80, ax) * (1.0 - smoothstep(0.90, 1.0, abs(x))) * (grumes - 0.35)      /* fond tassé, à l'ombre de ses bords : la trace se lit même quand le soleil la prend en long */;
	}
	f /= float(n);
	float g = max(mix(1.0, f, k), mix(0.70, 0.56, bleu));      // l'ombre du sillon prend le bleu du ciel, comme toutes les autres ombres sur la neige
	ALBEDO = g < 1.0 ? pow(vec3(g), vec3(1.0 + 0.30 * bleu, 1.0, 1.0 - 0.45 * bleu)) : vec3(g);
#if CURRENT_RENDERER == RENDERER_MOBILE
	ALBEDO *= 2.0;      // le rendu simplifié divise ses couleurs par deux avant de les ranger : une multiplication en sortait deux fois trop sombre
#endif
}
