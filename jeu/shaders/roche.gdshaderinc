// Rochers et parois : posés sur le sol tel qu'il est AFFICHÉ, raccordés à la neige, sans rien de plus fin qu'un point de l'écran.
// À inclure après carte, air et cristal.
global uniform vec3 g_eye;                // caméra du jeu, juste aussi dans les passes d'ombre
global uniform float g_beau;              // 1 en qualité Haute
uniform sampler2D core_h : filter_linear, repeat_disable;
uniform float maille = 160.0;             // Terrain.N : mailles par anneau
uniform vec3 snow_sun : source_color = vec3(0.945, 0.95, 0.965);      // teintes de la neige du sol (Mood.apply)
uniform vec3 snow_cool : source_color = vec3(0.86, 0.905, 0.965);
float ro_h(vec2 p) { return textureLod(core_h, core_uv(p), 0.0).r; }
float ro_tri(vec2 p, float s) {      // même découpe en triangles que Terrain._block
	vec2 u = p / s, i = floor(u), f = u - i; float b = ro_h((i + vec2(1.0, 0.0)) * s), c = ro_h((i + vec2(0.0, 1.0)) * s);
	return f.x + f.y <= 1.0 ? ro_h(i * s) * (1.0 - f.x - f.y) + b * f.x + c * f.y : ro_h((i + 1.0) * s) * (f.x + f.y - 1.0) + c * (1.0 - f.x) + b * (1.0 - f.y);
}
// Au loin, le sol est dessiné avec des mailles de plus en plus grosses : sa surface s'écarte du vrai relief (jusqu'à 4 m), et bouge quand on avance.
// Hauteur du sol affiché, ici (h : hauteur vraie) : les rochers s'y posent, sinon ils s'enterrent, flottent, et clignotent avec la neige.
float ro_affiche(vec2 p, float h) {
	vec2 a = abs(p - g_eye.xz); float demi = maille * 0.5, m = max(a.x, a.y); if (m < demi * 0.75) return h;
	float s = exp2(max(0.0, ceil(log2(m / (demi * 0.97))))), k = m / (demi * s);      // les anneaux du sol avancent par à-coups de deux mailles ; ici, sans à-coup : le bloc ne sautille jamais, à un dixième de l'écart près
	float t = smoothstep(0.78, 0.97, k), v = ro_tri(p, s); return t > 0.0 ? mix(v, ro_tri(p, 2.0 * s), t) : v;
}
// Pente de la neige du sol, au pied des rochers
vec3 ro_sol(vec2 p) { const float o = 2.0; return normalize(vec3(ro_h(p - vec2(o, 0.0)) - ro_h(p + vec2(o, 0.0)), 2.0 * o, ro_h(p - vec2(0.0, o)) - ro_h(p + vec2(0.0, o)))); }
// La neige des rochers est celle du sol : mêmes couleurs, même relief fin (terrain.gdshader). n : normale lisse ; rend la couleur, et la normale à éclairer dans nw.
vec3 ro_neige(vec3 p, vec3 n, vec3 v, float dist, float ech, out vec3 nw) {
	vec2 so = normalize(g_sun.xz);
	if (g_beau > 0.5) {
		float creux = 0.0, plat = smoothstep(0.40, 0.80, n.y); vec2 pe = vec2(0.0);      // relief lu à plat : sur un pan raide, il s'étirerait en rayures ; rien à calculer là
		if (plat > 0.0) { pe = plat * cr_relief(p.xz, dist * (0.0004 + 0.0009 * ech) / max(abs(dot(n, v)), 0.12), 0.0, cr_ondes(p.xz, dist), creux); creux *= plat; }
		nw = normalize(n - vec3(pe.x, 0.0, pe.y)); return cr_blanc(creux, 0.0) * cr_modele(clamp(dot(nw.xz - n.xz * 0.5, so) * 1.5, -1.0, 1.0));
	}
	nw = n; return mix(snow_cool, snow_sun, 0.55) * vec3(0.761, 0.799, 0.832) * mix(vec3(0.86, 0.90, 0.965), vec3(1.05), smoothstep(-0.35, 0.80, dot(n.xz, so)));
}
// lumière du soleil : l = couleur × ombre, neige = part de neige
vec3 ro_lumiere(vec3 l, float nl, float neige) {
	float w = 0.10 * neige; return l * mix(vec3(1.0), g_soleil, neige) * max(0.0, (nl + w) / (1.0 + w)) * mix(vec3(1.0), vec3(0.86, 0.98, 1.16), neige * (1.0 - smoothstep(0.0, 0.5, nl))) / PI;
}
// Bloc trop petit pour être dessiné sans scintiller, ou au bout de sa distance d'affichage : 1 plein, 0 disparu. px : rayon en points d'écran
float ro_taille(float r, float d, float px, float bout) { return smoothstep(0.9, 2.6, px) * (1.0 - smoothstep(bout * 0.80, bout, d)); }
