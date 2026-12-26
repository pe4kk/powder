// Relief des parois : bancs, blocs, fissures. La même formule est dans parois.gd (relief) pour la physique : changer les deux.
// À inclure après roche.gdshaderinc.
uniform sampler2D paroi_bord : filter_linear, repeat_disable;
uniform sampler2D roche_relief : filter_linear_mipmap, repeat_enable;
const float PA_FIN = 32.0, PA_GRAND = 113.0;
float pa_bord(vec2 p) { return textureLod(paroi_bord, core_uv(p), 0.0).r * 10.0 - 2.0; }
vec3 pa_lit(vec3 c, float w, float lod) { return w <= 0.0 ? textureLod(roche_relief, c.xz, lod).rgb : w >= 1.0 ? textureLod(roche_relief, c.yz, lod).rgb : mix(textureLod(roche_relief, c.xz, lod).rgb, textureLod(roche_relief, c.yz, lod).rgb, w); }
// q : point du triangle ; n : pente du relief sans les triangles ; b : distance au bord libre. Rend de combien la roche avance (m, vers le haut) ; c, w : où lire le relief fin
float pa_relief(vec3 q, vec3 n, float b, float lod, out vec3 c, out float w) {
	w = smoothstep(0.3, 0.7, n.x * n.x / (n.x * n.x + n.z * n.z + 1e-5)); c = vec3(q.x, q.z + 11.0, -q.y - dot(q.xz, vec2(0.13, -0.19)));
	vec3 g = pa_lit(c / PA_GRAND + 0.3, w, max(0.0, lod - 1.8)); c.z += (g.g - 0.5) * 6.0; c /= PA_FIN;
	vec3 f = pa_lit(c, w, lod); float raide = 1.0 - smoothstep(0.38, 0.62, n.y), a = 0.4 + 7.0 * f.g * f.g;
	float v = ((f.r - 0.55) * mix(0.55, 1.10, raide) + (g.r - 0.5) * mix(0.60, 1.10, raide) + mix(-0.02, 0.10, raide) - 1.2 * (1.0 - smoothstep(-0.3, a, b))) / max(n.y, 0.34);
	return v / (1.0 + max(v, 0.0) / 1.5);      // jamais plus d'un mètre au-dessus du triangle : au-delà, les skis entreraient dedans au lieu de monter dessus
}
