// Maquettes de neige : g_neige 1 cristal, 2 velours, 3 diamant (0 : neige actuelle)
global uniform float g_neige;
global uniform float g_haut;      // 720 / hauteur de la vue en pixels
#define NB_ECHELLE g_haut
float nb_h(vec2 p) { vec3 q = fract(vec3(p.xyx) * vec3(0.1031, 0.1030, 0.0973)); q += dot(q, q.yzx + 33.33); return fract((q.x + q.y) * q.z); }
vec3 nb_h3(vec2 p) { vec3 q = fract(vec3(p.xyx) * vec3(0.1031, 0.1030, 0.0973)); q += dot(q, q.yxz + 33.33); return fract((q.xxy + q.yzz) * q.zyx); }
// bruit de pentes (x : valeur -1..1, yz : dérivées) : ni cases ni traînées, contrairement au bruit de valeurs
vec3 nb_g(vec2 p) {
	vec2 i = floor(p), f = fract(p), u = f * f * f * (f * (f * 6.0 - 15.0) + 10.0), du = 30.0 * f * f * (f * (f - 2.0) + 1.0);
	vec2 ga = nb_h3(i).xy * 2.0 - 1.0, gb = nb_h3(i + vec2(1, 0)).xy * 2.0 - 1.0, gc = nb_h3(i + vec2(0, 1)).xy * 2.0 - 1.0, gd = nb_h3(i + vec2(1, 1)).xy * 2.0 - 1.0;
	float a = dot(ga, f), b = dot(gb, f - vec2(1, 0)), c = dot(gc, f - vec2(0, 1)), d = dot(gd, f - vec2(1, 1));
	return vec3(a + u.x * (b - a) + u.y * (c - a) + u.x * u.y * (a - b - c + d), ga + u.x * (gb - ga) + u.y * (gc - ga) + u.x * u.y * (ga - gb - gc + gd) + du * (u.yx * (a - b - c + d) + vec2(b, c) - a)) * 1.5;
}
const mat2 NB_V = mat2(vec2(0.86, -0.50), vec2(0.50, 0.86));      // repère du vent : x en long, y en travers
// relief fin de la neige : pente à ajouter à la normale ; creux : 0 sur les dos, 1 au fond. px : taille d'un pixel au sol
vec2 nb_relief(vec2 p, float px, float piste, out float creux) {
	vec2 s = vec2(0.0); creux = 0.0; float hp = 1.0 - piste; vec2 w = NB_V * p, k = vec2(0.0); float v;
	float vent = smoothstep(-0.35, 0.45, nb_g(p / 27.0).x);
	// coussins : grandes ondulations molles de la poudreuse
	v = (1.0 - smoothstep(0.12, 0.75, px)) * hp * (0.35 + 0.65 * smoothstep(-0.45, 0.35, nb_g(p / 21.0 + 60.0).x)); if (v > 0.01) {
		vec3 a = nb_g(p / 7.5 + 3.1), b = nb_g(p / 3.1 + a.yz * 0.10 + 11.0); float f = g_neige < 1.5 ? 0.40 : (g_neige < 2.5 ? 0.85 : 0.36);
		s += (a.yz * 0.60 + b.yz * 0.45 * (1.0 - smoothstep(0.05, 0.22, px))) * f * v; creux += (0.5 - a.x * 0.5 - b.x * 0.4) * v * 0.55; }
	// rides de vent : dos arrondi, face abrupte sous le vent
	v = (1.0 - smoothstep(0.05, 0.24, px)) * (g_neige < 1.5 ? 0.30 : (g_neige < 2.5 ? 0.10 : 1.20)) * mix(vent, 0.12, piste) * (0.55 + 0.45 * smoothstep(-0.4, 0.5, nb_g(p / 9.0 + 40.0).x)); if (v > 0.01) {
		vec3 g = nb_g(w * vec2(0.16, 0.35) + 5.0); vec2 q = w * vec2(0.34, 1.35) + vec2(0.0, g.x * 1.7 + nb_g(p / 11.0 + 23.0).x * 1.5); vec3 r = nb_g(q), r2 = nb_g(q * vec2(1.9, 2.3) + 17.0);
		float d = 1.0 - abs(r.x) * 1.6, sg = -sign(r.x) * smoothstep(0.0, 0.10, abs(r.x)); vec2 e = r.yz * vec2(0.34, 1.35) * sg * 0.30 + r2.yz * vec2(0.65, 3.1) * 0.055 * (1.0 - smoothstep(0.03, 0.10, px));
		e.y *= e.y > 0.0 ? 1.35 : 0.75; k += e * v; creux += (1.0 - d) * 0.55 * v; }
	// grain : petites cuvettes et grumeaux
	v = 1.0 - smoothstep(0.010, 0.045, px); if (v > 0.01) { vec3 a = nb_g(p * 5.3), b = nb_g(p * 13.0 + 7.0); s += (a.yz * 0.11 + b.yz * 0.085) * v * (g_neige < 1.5 ? 1.25 : (g_neige < 2.5 ? 0.65 : 1.0)) * mix(1.0, 0.45, piste); creux += -a.x * 0.22 * v; }
	v = 1.0 - smoothstep(0.003, 0.012, px); if (v > 0.01) s += (nb_g(p * 41.0).yz * 0.16 + nb_g(p * 23.0 + 5.0).yz * 0.10) * v * (g_neige < 2.5 && g_neige > 1.5 ? 0.6 : 1.0);
	creux = clamp(creux, 0.0, 1.0); return s + k * NB_V;
}
// couleur propre de la neige : presque neutre, froide au creux ; le chaud ne vient que du soleil
vec3 nb_blanc(float creux, float piste) {
	vec3 b = g_neige < 1.5 ? vec3(0.61, 0.665, 0.73) : (g_neige < 2.5 ? vec3(0.665, 0.675, 0.70) : vec3(0.53, 0.58, 0.66));
	vec3 o = g_neige < 1.5 ? vec3(0.80, 0.90, 1.0) : (g_neige < 2.5 ? vec3(0.88, 0.92, 1.0) : vec3(0.74, 0.86, 1.0));
	return b * mix(vec3(1.0), o, creux) * mix(vec3(0.985, 0.99, 1.0), vec3(1.075, 1.07, 1.06), piste);
}
// cristaux : une case, un grain, un petit miroir au hasard. Il s'allume quand il renvoie le soleil vers l'œil : en skiant, ils s'allument et s'éteignent tout seuls.
// Rend la couleur (rgb) à multiplier par le soleil. dx, dy : dérivées du sol à l'écran, pour que l'éclat garde sa taille et que l'étoile reste droite
vec3 nb_eclats(vec3 p, vec3 v, vec3 n, float dist, vec3 soleil, vec2 dx, vec2 dy) {
	vec3 h = normalize(v + soleil), o = vec3(0.0); float al = max(dot(n, h), 0.0), voie = al * al; voie *= voie; voie = voie * voie;      // plus nombreux dans le chemin de lumière
	float dens = g_neige < 1.5 ? 0.022 + 0.115 * voie : (g_neige < 2.5 ? 0.010 + 0.14 * voie * voie : 0.022 + 0.115 * voie);
	float base = g_neige < 1.5 ? 13.0 : (g_neige < 2.5 ? 9.0 : 6.5), oc = log2(max(max(length(dx), length(dy)) * 0.20 / (NB_ECHELLE * 0.0065), 1.0)), o0 = floor(oc), det = dx.x * dy.y - dx.y * dy.x;
	float loin = 1.0 - smoothstep(150.0, 420.0, dist);
	for (float j = 0.0; j < 2.0; j += 1.0) {
		float sc = base / exp2(o0 + j), a = j < 0.5 ? 1.0 - (oc - o0) : oc - o0; vec2 g = p.xz * sc, c = floor(g); vec3 r = nb_h3(c + (o0 + j) * 31.0);
		vec2 q = (c + 0.25 + 0.5 * r.yz) / sc; vec3 hc = normalize(normalize(vec3(p.x + v.x * dist - q.x, v.y * dist, p.z + v.z * dist - q.y)) + soleil);      // angle vu au centre du grain : il s'allume en entier
		float ph = fract(r.x * 91.7 + dot(hc, vec3(9.0, 5.0, 11.0)) * (0.6 + r.y)), on = smoothstep(1.0 - dens, 1.0 - dens * 0.45, ph); if (on <= 0.0) continue;
		vec2 d = q - p.xz, e = vec2(d.x * dy.y - d.y * dy.x, d.y * dx.x - d.x * dx.y) / det;      // écart en pixels
		e *= NB_ECHELLE; float gros = fract(r.z * 57.0); gros *= gros * gros; float l = length(e), t0 = 0.30 + 0.34 * gros, t = max(t0, 0.52 * NB_ECHELLE), f = exp(-l * l / (t * t)) * min(1.0, 1.25 * t0 / t);      // de vrais petits grains : un à deux points à l'écran, jamais plus fins qu'un point (ils clignoteraient)
	
		if (gros > 0.72) f += (gros - 0.72) * (g_neige > 2.5 ? 1.3 : 0.8) * (exp(-abs(e.x) * 4.5) * exp(-abs(e.y) * 1.05) + exp(-abs(e.y) * 4.5) * exp(-abs(e.x) * 1.05));      // de rares grains font une toute petite étoile
		vec3 co = vec3(1.0); if (g_neige > 2.5) co = mix(vec3(1.0), 0.45 + 0.75 * cos(6.2832 * (vec3(0.0, 0.33, 0.67) + r.y * 1.7 + ph * 9.0)), 0.62); else if (g_neige > 1.5) co = mix(vec3(1.0, 0.86, 0.62), vec3(1.0, 0.98, 0.94), r.y); else co = mix(vec3(0.86, 0.94, 1.0), vec3(1.0), r.y);
		o += max(co, vec3(0.0)) * f * on * a * (0.6 + 3.6 * gros);
	}
	return o * loin;
}

// lumière du soleil sur la neige : l'or du soleil garde une place, mais la neige reste blanche
vec3 nb_soleil(vec3 l) { float y = dot(l, vec3(0.30, 0.55, 0.15)); return mix(l, y * vec3(0.99, 1.0, 1.03), g_neige < 1.5 ? 0.80 : (g_neige < 2.5 ? 0.30 : 0.70)); }
