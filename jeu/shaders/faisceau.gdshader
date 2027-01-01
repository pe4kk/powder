// Colonne de lumière au-dessus d'un ping (scripts/repere.gd) : un plan debout qui se tourne vers l'œil. Affichage seulement, la montagne la cache.
// Mélangée et non ajoutée : sur la neige, presque blanche, une lumière ajoutée ne se verrait pas.
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
uniform vec3 teinte : source_color = vec3(0.93, 0.13, 0.47);
uniform float force = 0.0;
const float HAUT = 420.0;
const float LARGE = 3.0;                // demi-largeur du halo (m) ; de loin, jamais plus fine que quelques pixels
void vertex() {
	vec3 o = MODEL_MATRIX[3].xyz; float h = UV.y; vec3 v = CAMERA_POSITION_WORLD - o; float d = length(v.xz);
	vec3 c = normalize(vec3(v.z, 0.0, -v.x) + vec3(1e-4, 0.0, 0.0));
	VERTEX = c * (UV.x * 2.0 - 1.0) * max(LARGE, d * 0.020) + vec3(0.0, h * HAUT - 2.0, 0.0);
	NORMAL = vec3(0.0, 1.0, 0.0);
}
void fragment() {
	float x = abs(UV.x * 2.0 - 1.0), h = UV.y * HAUT;
	float coeur = exp(-x * x * 38.0), halo = exp(-x * x * 5.0) * (1.0 - smoothstep(0.7, 1.0, x));
	float haut = pow(1.0 - UV.y, 1.2), pied = exp(-h / 14.0);
	ALBEDO = mix(teinte * 1.15, mix(teinte, vec3(1.0), 0.62) * 1.6, coeur * (0.50 + 0.25 * pied));
	ALPHA = clamp((halo * 0.74 + coeur * 0.36) * haut * (1.0 + 0.35 * pied), 0.0, 0.95) * force;
}
