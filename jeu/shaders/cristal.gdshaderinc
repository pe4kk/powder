// Neige « Cristal » (choisie sur maquettes le 2026-12-24) : froide et très blanche, creux bleutés, cristaux très fins qui rapetissent avec la distance.
#define CR_ECHELLE (720.0 / VIEWPORT_SIZE.y)      // les grains se règlent pour une image de 720 lignes et gardent leur finesse sur un grand écran
vec3 cr_h3(vec2 p) { vec3 q = fract(vec3(p.xyx) * vec3(0.1031, 0.1030, 0.0973)); q += dot(q, q.yxz + 33.33); return fract((q.xxy + q.yzz) * q.zyx); }
// bruit de pentes (x : valeur -1..1, yz : dérivées) : ni cases ni traînées, contrairement au bruit de valeurs
vec3 cr_g(vec2 p) {
	vec2 i = floor(p), f = fract(p), u = f * f * f * (f * (f * 6.0 - 15.0) + 10.0), du = 30.0 * f * f * (f * (f - 2.0) + 1.0);
	vec2 ga = cr_h3(i).xy * 2.0 - 1.0, gb = cr_h3(i + vec2(1, 0)).xy * 2.0 - 1.0, gc = cr_h3(i + vec2(0, 1)).xy * 2.0 - 1.0, gd = cr_h3(i + vec2(1, 1)).xy * 2.0 - 1.0;
	float a = dot(ga, f), b = dot(gb, f - vec2(1, 0)), c = dot(gc, f - vec2(0, 1)), d = dot(gd, f - vec2(1, 1));
	return vec3(a + u.x * (b - a) + u.y * (c - a) + u.x * u.y * (a - b - c + d), ga + u.x * (gb - ga) + u.y * (gc - ga) + u.x * u.y * (ga - gb - gc + gd) + du * (u.yx * (a - b - c + d) + vec2(b, c) - a)) * 1.5;
}
const mat2 CR_V = mat2(vec2(0.86, -0.50), vec2(0.50, 0.86));      // repère du vent : x en long, y en travers
// grandes ondes de neige, calculées par sommet (xy : pente, z : creux) : ce qui se lit encore de loin. d : distance ; la plus petite s'éteint avant que la maille ne devienne trop grosse pour elle
vec3 cr_ondes(vec2 p, float d) {
	vec3 a = cr_g(p / 46.0 + 7.7), b = cr_g(CR_V * p / vec2(27.0, 13.0) + a.yz * 0.12 + 31.0); float ka = 1.0 - smoothstep(700.0, 2000.0, d), kb = 1.0 - smoothstep(160.0, 620.0, d);
	return vec3(a.yz * 0.062 * ka + b.yz * vec2(0.5, 1.0) * 0.072 * kb * CR_V, -a.x * 0.45 * ka - b.x * 0.40 * kb);
}
// relief fin : pente à ajouter à la normale ; creux : 0 sur les dos, 1 au fond. px : taille d'un pixel au sol (m). Du plus grand au plus petit, chaque couche entre en scène sur une longue distance,
// avant que la précédente ait fini : aucun endroit où le détail « s'allume », et rien de plus fin qu'un pixel
vec2 cr_relief(vec2 p, float px, float piste, vec3 ondes, out float creux) {
	vec2 s = ondes.xy * (1.0 - 0.62 * piste), k = vec2(0.0); creux = (0.30 + ondes.z) * (1.0 - 0.62 * piste) * 0.8; float v = (1.0 - smoothstep(0.15, 2.4, px)) * (1.0 - piste);      // coussins : ils entrent dès qu'un point de l'écran peut les montrer, et lentement ; plus tard, on voyait des taches bleues pousser devant soi
	if (v > 0.01) {      // coussins : grandes ondulations molles de la poudreuse
		v *= 0.35 + 0.65 * smoothstep(-0.45, 0.35, cr_g(p / 21.0 + 60.0).x); vec3 a = cr_g(p / 7.5 + 3.1), b = cr_g(p / 3.1 + a.yz * 0.10 + 11.0);
		s += (a.yz * 0.24 + b.yz * 0.18 * (1.0 - smoothstep(0.06, 1.0, px))) * v; creux += (0.5 - a.x * 0.5 - b.x * 0.4) * v * 0.55;
	}
	v = (1.0 - smoothstep(0.02, 0.50, px)) * 0.30;
	if (v > 0.01) {      // rides de vent : dos arrondi, face abrupte sous le vent
		v *= mix(smoothstep(-0.35, 0.45, cr_g(p / 27.0).x), 0.12, piste) * (0.55 + 0.45 * smoothstep(-0.4, 0.5, cr_g(p / 9.0 + 40.0).x));
		if (v > 0.01) {
			vec2 w = CR_V * p, q = w * vec2(0.34, 1.35) + vec2(0.0, cr_g(w * vec2(0.16, 0.35) + 5.0).x * 1.7 + cr_g(p / 11.0 + 23.0).x * 1.5); vec3 r = cr_g(q), r2 = cr_g(q * vec2(1.9, 2.3) + 17.0);
			vec2 e = r.yz * vec2(0.34, 1.35) * -sign(r.x) * smoothstep(0.0, 0.10, abs(r.x)) * 0.30 + r2.yz * vec2(0.65, 3.1) * 0.055 * (1.0 - smoothstep(0.02, 0.13, px));
			e.y *= e.y > 0.0 ? 1.35 : 0.75; k = e * v; creux += abs(r.x) * 0.88 * v;
		}
	}
	v = 1.0 - smoothstep(0.004, 0.090, px); if (v > 0.01) { vec3 a = cr_g(CR_V * p * 5.3 + (s + k) * 4.0); s += (a.yz * CR_V * 0.1375 + cr_g(p * 13.0 + 7.0).yz * 0.106 * (1.0 - smoothstep(0.004, 0.036, px))) * v * mix(1.0, 0.45, piste); creux -= a.x * 0.22 * v; }      // petites cuvettes et grumeaux ; tournées et tordues par ce qui précède, sinon leur grille se lit en vue rasante
	v = 1.0 - smoothstep(0.003, 0.012, px); if (v > 0.01) s += (cr_g(p * 41.0).yz * 0.16 + cr_g(p * 23.0 + 5.0).yz * 0.10) * v;      // grain
	creux = clamp(creux, 0.0, 1.0); return s + k * CR_V;
}
// Neige brassée (Ultra) : là où des gens sont passés, paquets aux bords francs, creux et vieilles traces croisées. b : 0 vierge, 1 labourée ; sens : la pente
float cr_bosse(float x) { float t = clamp((x + 0.16) / 0.34, 0.0, 1.0); return t * (1.0 - t) * 4.0; }      // un bord : la pente se concentre là
const vec2 CR_E = vec2(0.24, 0.66);
// hauteur (m, autour de 0) de la neige brassée : sillons interrompus, paquets et mottes aux bords cassés. px : taille d'un pixel au sol
float cr_haut(vec2 q, float px) {
	vec2 w = q + (px < 0.10 ? cr_g(q / 0.33 + 3.0).yz * 0.050 : vec2(0.0)); float fl = 1.0 + px * 6.0;      // bord mordu, adouci de loin
	float a = abs(cr_g(CR_V * w * CR_E + 12.0).x), d = abs(cr_g((w * CR_V).yx * CR_E + 57.0).x), k = cr_g(q / 3.3 + 19.0).x;
	float h = -0.17 * max((1.0 - smoothstep(0.02, 0.15 * fl, a)) * smoothstep(-0.10, 0.15, k), (1.0 - smoothstep(0.02, 0.15 * fl, d)) * smoothstep(0.10, -0.15, k));
	float g = cr_g(w / 1.35 + 33.0).x, m = cr_g(w / 0.60 + 7.0).x; h += 0.12 * smoothstep(-0.05 * fl, 0.06 * fl, g) + g * 0.05 + 0.085 * smoothstep(0.02 - 0.05 * fl, 0.02 + 0.05 * fl, m) + m * 0.03;
	if (px < 0.09) { float n = cr_g(w / 0.25 + 41.0).x; h += (0.050 * smoothstep(0.02, 0.12, n) + n * 0.014) * (1.0 - smoothstep(0.04, 0.09, px)); }
	return h - 0.10;
}
vec2 cr_ici(vec2 p) { return p + cr_g(p / 5.0 + 90.0).yz * 0.45; }
float cr_part(vec2 p, float b) { return b * smoothstep(-0.60, 0.05, cr_g(p / 13.0 + 71.0).x + b * 0.5); }
// soleil : le relief porte sa propre ombre (ombre : 0..1), cherchée en trois pas vers le soleil. Orientations fixes : suivre la pente locale faisait vibrer le dessin
vec2 cr_brasse(vec2 p, float px, float b, vec3 soleil, inout float creux, out float ombre) {
	ombre = 0.0; b = cr_part(p, b); vec2 q = cr_ici(p), s = vec2(0.0); float v = b * (1.0 - smoothstep(0.12, 1.2, px)); if (v < 0.01) return s;
	float e = max(0.02, px), h = cr_haut(q, px); s = (vec2(cr_haut(q + vec2(e, 0.0), px), cr_haut(q + vec2(0.0, e), px)) - h) / e; s *= v * 1.25 / (1.0 + 0.35 * length(s)); creux += (0.16 - h * 2.2) * v;
	vec2 vers = soleil.xz / max(length(soleil.xz), 0.05); float monte = soleil.y / max(length(soleil.xz), 0.05);
	for (int i = 0; i < 3; i++) { float l = 0.07 + 0.13 * float(i * i); ombre = max(ombre, smoothstep(0.0, 0.02 + 0.05 * l, cr_haut(q + vers * l, px) - h - l * monte)); }
	ombre *= v * smoothstep(0.35, 0.85, b);
	v = b * (1.0 - smoothstep(0.010, 0.09, px)); if (v > 0.01) { vec3 c = cr_g(q / 0.105 + s * 0.3), g = cr_g(q / 0.043 + 9.0); s += c.yz * (0.24 + 0.30 * smoothstep(-0.1, 0.3, c.x)) * v + g.yz * 0.26 * v * (1.0 - smoothstep(0.006, 0.035, px)); creux -= (c.x * 0.30 + g.x * 0.14) * v; }      // miettes et grain : sans eux, un papier froissé
	creux = clamp(creux, 0.0, 1.0); return s;
}
// pente p, vue du soleil : le relief fin ne creuse pas d'ombre franche dans une neige que le soleil frôle déjà (sinon, des taches bleues sans volume). nl : éclairement sans ce relief ; px : taille d'un pixel au sol. De loin en vue rasante, les creux restent pâles : ils ne bleuissent qu'en arrivant dessus, peu à peu
vec2 cr_rase(vec2 p, float nl, vec3 soleil, float px) {
	float c = length(soleil.xz), e = dot(p, soleil.xz) / c, l = max(nl, 0.06) * mix(0.24, 0.48, smoothstep(0.10, 0.42, nl)) * mix(1.0, 0.30, smoothstep(0.10, 0.42, px)) * (e > 0.0 ? 1.0 : 1.6) / c, d = max(abs(e) - l, 0.0); return p - soleil.xz / c * sign(e) * d * d / (l + d);      // des deux côtés : ni ombre franche, ni pastille claire
}
// couleur propre de la neige : presque neutre, froide au creux ; le chaud ne vient que du soleil
vec3 cr_blanc(float creux, float piste) { return vec3(0.61, 0.665, 0.73) * mix(vec3(1.0), vec3(0.80, 0.90, 1.0), creux) * mix(vec3(0.985, 0.99, 1.0), vec3(1.075, 1.07, 1.06), piste); }
// Haute : le modelé se lit aussi à l'ombre. a : -1 dos au soleil, 1 face au soleil
vec3 cr_modele(float a) { return a < 0.0 ? mix(vec3(1.0), vec3(0.72, 0.84, 1.0), -a) : mix(vec3(1.0), vec3(1.10, 1.08, 1.05), a); }
// lumière du soleil sur la neige : l'or garde une petite place, mais la neige reste blanche
global uniform vec3 g_soleil;      // correction calculée une fois par ambiance (Mood.apply)
vec3 cr_soleil(vec3 l) { return l * g_soleil; }
// Cristaux : une case, un grain, un petit miroir au hasard. Il s'allume quand il renvoie le soleil vers l'œil : en skiant, ils s'allument et s'éteignent tout seuls.
// Haute mélange deux tailles de cases ; en dessous (portee < 100 m), une seule suffit.
// p : point du sol, v : vers l'œil, dx et dy : dérivées du sol à l'écran, ech : CR_ECHELLE. Rend la couleur à multiplier par le soleil.
vec3 cr_eclats(vec3 p, vec3 v, vec3 n, float dist, float portee, vec3 soleil, vec2 dx, vec2 dy, float ech) {
	float loin = 1.0 - smoothstep(portee * 0.15, portee, dist), pres = 1.0 - smoothstep(2.0, 70.0, dist); pres *= pres; if (loin <= 0.0) return vec3(0.0);      // pres : 1 aux pieds du skieur, 0 au fond, où il ne reste qu'un frémissement de points minuscules
	vec3 h = normalize(v + soleil), o = vec3(0.0); float al = max(dot(n, h), 0.0); al *= al; al *= al; al *= al; float dens = 0.022 + 0.115 * al;      // plus nombreux dans le chemin de lumière
	float oc = log2(max(max(length(dx), length(dy)) * 13.0 * 2.367 / ech * mix(0.80, 1.0, pres), 1.0)), fin = step(100.0, portee), o0 = floor(oc + 0.5 - 0.5 * fin), det = dx.x * dy.y - dx.y * dy.x; det = abs(det) < 1e-12 ? 1e-12 : det;
	for (float j = 0.0; j < 1.0 + fin; j += 1.0) {
		float sc = 13.0 / exp2(o0 + j), a = fin < 0.5 ? 1.0 : (j < 0.5 ? 1.0 - (oc - o0) : oc - o0); vec2 c = floor(p.xz * sc); vec3 r = cr_h3(c + (o0 + j) * 31.0);
		vec2 d = (c + 0.25 + 0.5 * r.yz) / sc - p.xz, e = vec2(d.x * dy.y - d.y * dy.x, d.y * dx.x - d.x * dx.y) / det * ech; float gros = fract(r.z * 57.0); gros *= gros * gros * pres;      // écart en pixels
		float l = length(e), t0 = (0.30 + 0.26 * gros) * mix(0.45, 1.0, pres), t = max(t0, 0.52 * ech); if (l > 2.2 * t && gros <= 0.72) continue;      // aucun grain sous ce point : le cas le plus fréquent
		vec3 hc = normalize(normalize(v * dist - vec3(d.x, 0.0, d.y)) + soleil);      // angle vu au centre du grain : il s'allume en entier
		float ph = fract(r.x * 91.7 + dot(hc, vec3(9.0, 5.0, 11.0)) * (0.6 + r.y)), on = smoothstep(1.0 - dens, 1.0 - dens * 0.45, ph); if (on <= 0.0) continue;
		float k = t0 / t, f = exp(-l * l / (t * t)) * min(1.0, 1.25 * k * mix(k, 1.0, pres));      // jamais plus fin qu'un point de l'écran (il clignoterait) : au-delà, il pâlit
		if (gros > 0.72) f += (gros - 0.72) * 0.5 * (exp(-abs(e.x) * 4.5 - abs(e.y) * 1.05) + exp(-abs(e.y) * 4.5 - abs(e.x) * 1.05));      // de rares grains, tout près, font une toute petite étoile
		o += mix(vec3(0.86, 0.94, 1.0), vec3(1.0), r.y) * f * on * a * (0.6 + 3.6 * gros);
	}
	return o * loin;
}
