// Empreinte dans la poudreuse (neige_vive.gd) : une tranche du sillon, dessinée une seule fois derrière les chaussures dans l'image des creux (R : creux et B : bosse, en demi-mètres, G : neige remuée 0..1 ; jamais de valeur négative, le rendu simplifié les perd).
// UV.x : écart au milieu de la course (m), UV.y : 0 tranche d'avant, 1 tranche d'aujourd'hui. La place dans le monde vient des quatre coins.
shader_type canvas_item;
render_mode unshaded, blend_mix;
#include "res://shaders/profil.gdshaderinc"
uniform vec4 coins_a = vec4(0.0);      // place dans le monde (x, z) des bouts gauche et droit de la tranche d'avant
uniform vec4 coins_b = vec4(0.0);
uniform vec4 skis_a = vec4(0.0);       // par ski : écart, demi-largeur balayée
uniform vec4 skis_b = vec4(0.0);
uniform vec4 neige_a = vec4(0.0);      // profondeur, bourrelet côté -, bourrelet côté +
uniform vec4 neige_b = vec4(0.0);
uniform float large = 1.6;
void fragment() {
	float v = UV.x, t = UV.y; vec2 p = mix(mix(coins_a.xy, coins_a.zw, v / (2.0 * large) + 0.5), mix(coins_b.xy, coins_b.zw, v / (2.0 * large) + 0.5), t);
	vec3 h = pf_coupe(v, mix(skis_a, skis_b, t), mix(neige_a, neige_b, t).xyz, vec3(pf_b(p * 2.3), pf_b(p * 6.1 + 7.0), pf_b(p * 15.0 + 3.0)), pf_b(p * 8.0 + 21.0));
	COLOR = vec4(max(-h.x, 0.0) * 2.0, h.y, max(h.x, 0.0) * 2.0, h.z * (1.0 - smoothstep(large * 0.8, large, abs(v))));
}
