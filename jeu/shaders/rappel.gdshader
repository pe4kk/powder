// Neige vive : un ancien sillon (morceau de wake.gd) entre de nouveau dans l'image des creux. Seule la bande qui vient d'entrer est redessinée : le reste y est déjà.
// VERTEX : x, z du monde ; UV.x : écart au milieu de la course ; CUSTOM0 : skis ; CUSTOM1 : neige, et 1 si c'est une chute (le corps a ses propres creux, corps.gdshader)
shader_type canvas_item;
render_mode unshaded, blend_mix;
#include "res://shaders/profil.gdshaderinc"
uniform float px_m = 40.0;             // points par mètre
uniform vec3 neuf = vec3(0.0);         // milieu et demi-côté de l'image
uniform vec3 vieux = vec3(0.0);        // les mêmes avant le déplacement (demi-côté nul : rien n'y était)
varying vec2 v_p; varying vec4 v_s; varying vec4 v_k;
void vertex() { v_p = VERTEX; v_s = CUSTOM0; v_k = CUSTOM1; VERTEX *= px_m; }
void fragment() {
	vec2 a = abs(v_p - neuf.xy), b = abs(v_p - vieux.xy); if (v_k.w > 0.5 || max(a.x, a.y) > neuf.z || max(b.x, b.y) < vieux.z) discard;
	vec3 h = pf_coupe(UV.x, v_s, v_k.xyz, vec3(pf_b(v_p * 2.3), pf_b(v_p * 6.1 + 7.0), pf_b(v_p * 15.0 + 3.0)), pf_b(v_p * 8.0 + 21.0));
	COLOR = vec4(max(-h.x, 0.0) * 2.0, h.y, max(h.x, 0.0) * 2.0, h.z * (1.0 - smoothstep(1.25, 1.55, abs(UV.x))));
}
