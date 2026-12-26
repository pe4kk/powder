// Relief des parois : bancs, blocs, fissures. La même formule est dans parois.gd (relief) pour la physique : changer les deux.
// À inclure après roche.gdshaderinc.
uniform sampler2D paroi_bord : filter_linear, repeat_disable;
uniform sampler2D roche_relief : filter_linear_mipmap, repeat_enable;
uniform sampler2D roche_pente : filter_linear_mipmap, repeat_enable;      // ses pentes, ses creux et ses replats
const float PA_FIN = 32.0, PA_GRAND = 113.0;
float pa_bord(vec2 p) { return textureLod(paroi_bord, core_uv(p), 0.0).r * 10.0 - 2.0; }
vec3 pa_lit(vec3 c, float w, float lod) { return w <= 0.0 ? textureLod(roche_relief, c.xz, lod).rgb : w >= 1.0 ? textureLod(roche_relief, c.yz, lod).rgb : mix(textureLod(roche_relief, c.xz, lod).rgb, textureLod(roche_relief, c.yz, lod).rgb, w); }
const float PA_LOIN = 0.35;      // de loin, plus de relief : un mur reste seulement un peu en avant de sa neige
float pa_loin(vec3 n) { return PA_LOIN * (1.0 - smoothstep(0.36, 0.50, n.y)); }
vec4 pa_pente(vec3 c, float w) { return w < 0.5 ? texture(roche_pente, c.xz) : texture(roche_pente, c.yz); }
// où lire le relief fin, seulement
vec3 pa_lieu(vec3 q, vec3 n, out float w) {
	w = smoothstep(0.3, 0.7, n.x * n.x / (n.x * n.x + n.z * n.z + 1e-5)); vec3 c = vec3(q.x, q.z + 11.0, -q.y - dot(q.xz, vec2(0.13, -0.19)));
	c.z += ((w < 0.5 ? textureLod(roche_relief, c.xz / PA_GRAND + 0.3, 2.0).g : textureLod(roche_relief, c.yz / PA_GRAND + 0.3, 2.0).g) - 0.5) * 2.5; return c / PA_FIN;
}
// q : point du triangle ; n : pente du relief sans les triangles ; b : distance au bord libre ; h : hauteur de la neige ici. Rend de combien la roche avance (m), le long de n (pa_pousse) ; c, w : où lire le relief fin
// Sur une pente qu'on skie (moins de 60 degrés), elle rentre surtout : la neige y reste de la neige. Raide, la roche ne rentre jamais : la neige n'est qu'à quelques centimètres derrière, elle ressortait en coulures.
float pa_relief(vec3 q, vec3 n, float b, float h, float lod, out vec3 c, out float w) {
	w = smoothstep(0.3, 0.7, n.x * n.x / (n.x * n.x + n.z * n.z + 1e-5)); c = vec3(q.x, q.z + 11.0, -q.y - dot(q.xz, vec2(0.13, -0.19)));
	vec3 g = pa_lit(c / PA_GRAND + 0.3, w, max(0.0, lod - 1.8)); c.z += (g.g - 0.5) * 2.5; c /= PA_FIN;
	vec3 f = pa_lit(c, w, lod); float raide = 1.0 - smoothstep(0.36, 0.50, n.y), a = mix(0.4 + 7.0 * f.g * f.g, 0.15 + 4.0 * f.g * f.g * n.y * n.y, raide);      // b se mesure à plat : sur un mur, la même bande serait trois fois plus haute
	float e = (f.r - 0.55) * mix(0.55, 1.55, raide) + (g.r - 0.5) * mix(0.60, 1.10, raide) + mix(-0.04, 0.62, raide);
	e = mix(e, 0.10 + max(e, 0.0), raide) + clamp((h - q.y) * n.y, 0.0, 0.6) * raide - 1.2 * (1.0 - smoothstep(-0.3 * n.y, a, b));
	e += mix(-0.12, 0.02, smoothstep(-0.06, 0.06, e + (q.y - h) * n.y));      // jamais à fleur de neige : les deux surfaces se mêleraient en franges
	return e > 0.0 ? e / (1.0 + e / (mix(1.5, 1.9, raide) * max(n.y, 0.34))) : e;      // jamais plus d'un mètre ou deux au-dessus du triangle : au-delà, les skis entreraient dedans au lieu de monter dessus
}
