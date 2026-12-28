// Film de couleur des itinéraires (scripts/voie.gd), dessiné en deux passages : voie.gdshader teinte la neige, voie_lueur.gdshader ajoute un peu de lumière.
// UV.x : écart à l'axe (1 = bord), UV.y : mètres depuis le départ ; COLOR.r : présence (bouts, bord d'une piste, itinéraire voisin).
#include "res://shaders/carte.gdshaderinc"
global uniform vec3 g_mood;
global uniform vec4 g_haze;
uniform sampler2D sun_core : filter_linear, repeat_disable;
uniform int genre = 1;                  // 0 film, 1 deux bords, 2 vagues
uniform float milieu = 0.27;            // deux bords : ce qui éclaire l'espace entre eux
uniform vec3 teinte = vec3(0.34, 1.0, 0.58);      // premier passage : par quoi la neige est multipliée (relief, ombres, traces et cristaux restent)
uniform vec3 teinte_jour = vec3(0.22, 1.0, 0.36); // la même en plein soleil, plus franche : la neige y est presque blanche
uniform vec3 lueur = vec3(0.0, 0.27, 0.05);       // second passage : lumière ajoutée, sans quoi rien ne se verrait à l'ombre, où la neige est bleue
uniform vec3 eclat = vec3(0.06, 0.20, 0.07);      // lumière de l'espace entre les deux bords, à l'ombre
uniform float large = 3.6;              // demi-largeur (m)
uniform vec3 moi;                       // le skieur
uniform vec2 loin = vec2(90.0, 170.0);  // de là à là, le film s'éteint
instance uniform float force = 1.0;
varying float v_a;
varying float v_j;      // 1 au soleil, 0 à l'ombre des montagnes
void vertex() {
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; float d = distance(w, moi);
	v_j = smoothstep(0.31, 0.85, dot(textureLod(sun_core, core_uv(w.xz), 0.0).rgb, g_mood));
	v_a = COLOR.r * force * (1.0 - smoothstep(loin.x, loin.y, d)) * smoothstep(0.5, 2.8, d) * exp(-d * g_haze.w);
	// tiré vers l'œil le long du regard : rien ne bouge à l'écran, mais la neige ne le traverse jamais, même là où son maillage devient plus gros
	vec3 v = (MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz; float l = length(v); POSITION = PROJECTION_MATRIX * vec4(v * (1.0 - min(0.05 + 0.008 * l, 0.5 * l) / l), 1.0);
}
void fragment() {
	float x = abs(UV.x), px = max(fwidth(UV.x), 0.0005), a, c0 = 0.0;
	if (genre == 0) a = (1.0 - smoothstep(0.55, 1.0, x)) * 0.78 + 0.34 * exp(-((x - 0.70) / 0.14) * ((x - 0.70) / 0.14));      // à peine plus dense vers les bords : le passage se lit sans trait
	else if (genre == 1) {
		float t = max(0.045, px * 0.7), q = (x - 0.84) / t;
		a = exp(-q * q) * 0.045 / t * 1.25 + 0.42 * exp(-((x - 0.84) / 0.20) * ((x - 0.84) / 0.20)) ;
		// entre les bords : une lueur. À l'ombre la neige est bleue, la teinter d'orange l'assombrirait en mauve : on y ajoute plutôt une lumière chaude
		c0 = milieu * (1.0 - smoothstep(0.7, 1.0, x)); a += c0 * mix(0.25, 1.0, v_j);
	} else {
		float f = fract((UV.y + x * large * 0.75) / 6.0), pf = max(fwidth(UV.y) / 6.0, 0.004), c = smoothstep(0.0, 0.26, f) * (1.0 - smoothstep(0.42 - pf, 0.44 + pf, f));
		c = mix(c, 0.30, smoothstep(0.10, 0.35, pf)); a = (1.0 - smoothstep(0.42, 0.74, x)) * (0.24 + 0.80 * c);
	}
	a = clamp(a * v_a, 0.0, 1.0);
#ifdef LUEUR
	ALBEDO = lueur * (1.0 - 0.35 * v_j) * a + eclat * c0 * v_a * (1.0 - v_j);
#else
	ALBEDO = mix(vec3(1.0), mix(teinte, teinte_jour, v_j), a);
#if CURRENT_RENDERER == RENDERER_MOBILE
	ALBEDO *= 2.0;      // rendu simplifié : couleurs rangées divisées par deux
#endif
#endif
}
