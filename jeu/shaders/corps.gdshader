// Corps tombé dans la poudreuse (neige_vive.gd) : chaque membre est une capsule qui pousse la neige. Elle tasse un peu à chaque passage, sans dépasser le fond, et repousse la neige devant elle et sur les côtés.
// Un membre qui passe après un autre ne rebouche donc jamais son creux. VERTEX : x, z du monde ; UV : rayons aux deux bouts ; CUSTOM0 : les deux bouts (x, z) ; CUSTOM1 : sens de la marche, neige repoussée (m), et fond en mm (partie entière) + tassement 0..1
shader_type canvas_item;
render_mode unshaded, blend_premul_alpha;
#include "res://shaders/profil.gdshaderinc"
uniform float px_m = 40.0;
uniform vec3 neuf = vec3(0.0, 0.0, 1e9);
uniform vec3 vieux = vec3(0.0);
varying vec2 v_p; varying flat vec4 v_ab; varying flat vec4 v_k; varying flat vec2 v_r;
void vertex() { v_p = VERTEX; v_ab = CUSTOM0; v_k = CUSTOM1; v_r = UV; VERTEX *= px_m; }
void fragment() {
	vec2 a = abs(v_p - neuf.xy), b = abs(v_p - vieux.xy); if (max(a.x, a.y) > neuf.z || max(b.x, b.y) < vieux.z) discard;
	vec2 e = v_ab.zw - v_ab.xy, q = v_p - v_ab.xy; float t = clamp(dot(q, e) / max(dot(e, e), 1e-5), 0.0, 1.0); q -= e * t; float r = mix(v_r.x, v_r.y, t), n1 = pf_b(v_p * 3.1 + 11.0), n2 = pf_b(v_p * 8.3 + 5.0), l = length(q), d = l + 0.040 * n1 + 0.012 * n2;
	float fond = floor(v_k.w) * 0.001, c = 1.0 - smoothstep(r * 0.45, r + 0.07, d), tasse = c * fract(v_k.w);
	// la neige chassée s'entasse devant et sur les côtés, en paquets ; derrière, il n'en reste guère
	float x = (d - r - 0.12) / 0.10, sens = clamp(0.45 + 0.75 * dot(q / max(l, 1e-3), v_k.xy), 0.0, 1.2), m = v_k.z * exp(-x * x * (x < 0.0 ? 1.4 : 0.55)) * sens * clamp(0.65 + 0.8 * n1 + 0.25 * n2, 0.0, 1.8) * (1.0 - c);
	float re = clamp(fond * 5.0, 0.12, 1.0);
	COLOR = vec4(fond * 2.0 * tasse, re * tasse + m * 9.0 * re, m * 2.0, tasse);
}
