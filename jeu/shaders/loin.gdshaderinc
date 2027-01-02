// Paysage lointain, partagé par les montagnes du fond (loin.gdshader) et par la zone skiable vue de loin (terrain.gdshader). Images écrites par tools/make_loin.py.
// Il faut avoir inclus carte.gdshaderinc et cristal.gdshaderinc, et déclaré neige_fine, snow_sun et snow_cool.
#ifdef LEGER
#define LO_FILTRE filter_linear_mipmap
#else
#define LO_FILTRE filter_linear_mipmap_anisotropic
#endif
uniform sampler2D loin_pente : LO_FILTRE, repeat_disable;      // pente du vrai relief (R est, G sud)
uniform sampler2D loin_sol : filter_linear_mipmap, repeat_disable;        // R roche, G forêt, B part de ciel visible
uniform sampler2D loin_soleil : filter_linear, repeat_disable;                        // ombres des montagnes, une ambiance par canal
// place dans ces images : 6 m par point sur la zone skiable et à son bord, puis de plus en plus large avec la distance (G0, GK et NT de make_loin.py)
// Ces images sont réglées sur le premier domaine, sans l'annexe : son milieu (2048, 2048), son demi-côté 4096.
vec2 loin_uv(vec2 p) {
	const float g0 = 6.0, k = 0.00192, demi = 4096.0; vec2 q = p - 2048.0, a = abs(q);
	return 0.5 + sign(q) * (min(a, demi) / g0 + log(1.0 + max(a - demi, 0.0) * k / g0) / k) / 4096.0;
}
// lecture d'une image lointaine ; version allégée : un seul niveau de détail lu presque partout, avec un passage bref de l'un à l'autre
#ifdef LEGER
float lo_niveau(vec2 u) { vec2 a = dFdx(u) * 4096.0, b = dFdy(u) * 4096.0; float l = 0.5 * log2(max(max(dot(a, a), dot(b, b)), 1.0)); return floor(l) + smoothstep(0.3, 0.7, fract(l)); }
#define LO_LIT(image, u, l) textureLod(image, u, l)
#define LO_FIN 0.20
#else
float lo_niveau(vec2 u) { return 0.0; }
#define LO_LIT(image, u, l) texture(image, u)
#define LO_FIN 0.36
#endif
vec3 lo_pente(vec2 p) { vec2 e = 1.0 - texture(loin_pente, loin_uv(p)).rg * 2.0; return vec3(-e.x, sqrt(max(1.0 - dot(e, e), 0.02)), -e.y); }
float lo_h(vec2 p) { vec3 p3 = fract(vec3(p.xyx) * 0.1031); p3 += dot(p3, p3.yzx + 33.33); return fract((p3.x + p3.y) * p3.z); }
// bruit et sa pente (x : 0 à 1, yz : dérivées)
vec3 lo_b(vec2 p) {
	vec2 i = floor(p), j = floor(i + 1.5), f = fract(p), u = f * f * (3.0 - 2.0 * f), du = 6.0 * f * (1.0 - f); float a = lo_h(i), b = lo_h(vec2(j.x, i.y)), c = lo_h(vec2(i.x, j.y)), d = lo_h(j);
	return vec3(a + (b - a) * u.x + (c - a) * u.y + (a - b - c + d) * u.x * u.y, du * (vec2(b - a, c - a) + (a - b - c + d) * u.yx));
}
const vec3 LO_SAPIN = vec3(0.022, 0.037, 0.030);
// Couleur du sol lointain. s : loin_sol ; px : taille d'un pixel au sol (m) ; n : normale, à laquelle le grain s'ajoute ; soleil : sens du soleil à plat ; bas : altitude où la neige tient, ou 0.
// L'image dit quelle part de la surface est rocheuse ou boisée ; le grain la découpe en vraies taches tant qu'il se voit, puis rend la part moyenne : rien ne clignote, rien n'apparaît d'un coup.
// matiere : x roche, y forêt, z terre
vec3 loin_teinte(vec3 p, vec3 s, float px, vec2 soleil, float clair, float bas, inout vec3 n, out vec3 matiere) {
	float d = 0.0, tot = 0.0, a = 1.0, L = 74.0, gros = 0.5; vec2 g = vec2(0.0), q = vec2(p.x * 0.8 - p.z * 0.6, p.x * 0.6 + p.z * 0.8) + p.y * vec2(0.13, -0.09);      // de biais : les carreaux du grain ne s'alignent avec rien
	for (int k = 0; k < LO_COUCHES; k++) {      // arêtes et couloirs plus fins que l'image, du plus grand au plus petit
		float vu = 1.0 - smoothstep(0.08, LO_FIN, px / L); if (vu <= 0.0) break;
		vec3 b = lo_b(q / L + float(k) * 7.3); float r = 1.0 - abs(b.x * 2.0 - 1.0) * 1.6; d += r * a * vu; tot += a; g += b.yz * (b.x > 0.5 ? -1.0 : 1.0) * a * vu; if (k == 0) gros = mix(0.5, b.x, vu); a *= 0.74; L *= 0.40; q = vec2(q.x * 0.8 - q.y * 0.6, q.x * 0.6 + q.y * 0.8);
	}
	g = vec2(g.x * 0.8 + g.y * 0.6, g.y * 0.8 - g.x * 0.6);
	float net = min(tot / 2.2, 1.0); d /= max(tot, 1.0);
	float banc = sin((p.y + (gros - 0.5) * 60.0 + p.x * 0.10) * 0.21) * (1.0 - smoothstep(4.0, 14.0, px));      // bancs de roche, où la neige s'accroche
	float roche = s.r, r2 = smoothstep(-0.16, 0.16, (s.r - 0.5) * 1.35 + d * 0.62 + banc * 0.15); roche = mix(roche, r2, net * smoothstep(0.015, 0.10, s.r) * (1.0 - smoothstep(0.95, 1.0, s.r)));
	float bois = s.g;
	#ifndef LEGER
	{      // arbre par arbre tant qu'ils sont plus grands qu'un pixel
		float vu = 1.0 - smoothstep(1.2, 5.0, px); if (vu > 0.0 && bois > 0.02) { vec2 c = p.xz / 8.5; float t = lo_b(c).x * 0.65 + lo_b(c * 2.3 + 5.0).x * 0.35; bois = mix(bois, smoothstep(-0.10, 0.10, (bois - 0.5) * 0.95 + (t - 0.5) * 1.1), vu * 0.85); }
	}
	#else
	bois = mix(bois, smoothstep(0.30, 0.70, bois + (gros - 0.5) * 0.45), 1.0 - smoothstep(4.0, 12.0, px));      // lisière nette tant que l'image manque de finesse
	#endif
	bois *= 1.0 - roche * 0.7;
	// neige : la même que sous les skis, plus bleue au fond des couloirs
	float mo = dot(n.xz, soleil) * 0.6; mo /= 0.75 + 0.5 * abs(mo); float creux = clamp(0.62 - 0.55 * s.b - 0.22 * d * net, 0.0, 1.0);
	vec3 alb = neige_fine > 0.5 ? cr_blanc(creux, 0.0) * mix(vec3(1.0 + 0.17 * mo) * vec3(1.0, 1.0 - 0.02 * mo, 1.0 - 0.06 * mo), cr_modele(mo), clair)
		: mix(snow_cool, snow_sun, 0.68) * mix(vec3(0.86, 0.90, 0.965), vec3(1.05), smoothstep(-0.35, 0.80, dot(n.xz, soleil))) * vec3(0.77, 0.81, 0.845) * mix(vec3(1.04), vec3(0.82, 0.91, 1.0), creux);      // autres qualités : le blanc de terrain.gdshader
	// vallée : la neige se fait rare, prés et terre par plaques
	float terre = 0.0;
	if (bas > 0.0) { float l = bas + (gros - 0.5) * 260.0 + 220.0 * dot(n.xz, soleil) + d * 90.0; terre = (1.0 - smoothstep(l - 170.0, l + 110.0, p.y)) * 0.86; alb = mix(alb, mix(vec3(0.115, 0.105, 0.058), vec3(0.190, 0.155, 0.095), gros), terre); }
	vec3 rc = mix(vec3(0.050, 0.049, 0.053), vec3(0.165, 0.150, 0.138), clamp(0.42 + 0.55 * (gros - 0.5) + 0.35 * d + 0.10 * banc, 0.0, 1.0)); rc = mix(rc, alb, 0.10 + 0.10 * (1.0 - net));      // roche sèche, un peu poudrée
	roche *= 1.0 - 0.30 * air_frais(); alb = mix(alb, rc, roche);
#ifdef LEGER
	vec3 fo = LO_SAPIN * (0.88 + 0.30 * gros) * vec3(1.07, 1.015, 0.94);
#else
	vec3 fo = LO_SAPIN * (0.72 + 0.62 * gros) * mix(vec3(1.0), vec3(1.25, 1.05, 0.80), smoothstep(0.45, 0.7, lo_b(p.xz / 310.0).x) * 0.6);
#endif
	fo = mix(fo, vec3(0.42, 0.47, 0.54), smoothstep(1300.0, 2150.0, p.y) * 0.075 + 0.30 * air_frais());      // sapins, mélèzes roux par taches, givrés en altitude
	alb = mix(alb, fo, bois);
	n = normalize(n + vec3(g.x, 0.0, g.y) * (0.05 + 0.62 * roche) * (1.0 - bois) * smoothstep(0.02, 0.25, 1.0 - n.y + roche * 0.3)); matiere = vec3(roche, bois, terre * (1.0 - bois));
	return alb;
}
