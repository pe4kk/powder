// Terrain des Arcs, style à facettes : le relief est réellement taillé (tools/make_lowpoly_terrain.py), les couleurs sont des aplats.
// Maillage en anneaux concentriques (clipmap) déplacés dans le vertex shader. Aucune photo : tout est calculé.
shader_type spatial;
render_mode cull_back, depth_draw_opaque;

#include "res://shaders/carte.gdshaderinc"
#include "res://shaders/air.gdshaderinc"
#include "res://shaders/cristal.gdshaderinc"
global uniform float g_beau;          // 1 en qualité Haute
global uniform vec3 g_mood;
uniform sampler2D sun_core : filter_linear, repeat_disable;    // ombres des montagnes, une ambiance par canal
uniform sampler2D sun_mid : filter_linear, repeat_disable;
uniform sampler2D sun_far : filter_linear, repeat_disable;

uniform sampler2D core_h : filter_linear, repeat_disable;   // 4096², 2 m
uniform sampler2D mid_h : filter_linear, repeat_disable;    // 1024², ±8192 m
uniform sampler2D far_h : filter_linear, repeat_disable;    // 2048², ±40960 m
uniform float mid_half = 8192.0;
uniform float far_half = 40960.0;
uniform sampler2D glow_map : filter_linear, repeat_disable;
uniform sampler2D core_mask : filter_linear_mipmap, repeat_disable;   // R piste, G forêt, B Mont-Blanc, A bâtiments (R et G seulement en version légère)
uniform sampler2D mogul : filter_linear, repeat_disable;              // bosses, aspérités, rebords à 1 m, par pages de 64 m + 2 m de marge : R hauteur / 1,2 m, A zone de bosses
uniform sampler2D mogul_at : filter_nearest, repeat_disable;          // numéro de page sur 16 bits (0 : rien)
uniform sampler2D mogul_near : filter_linear, repeat_disable;         // présence à proximité, carrés de 8 m
uniform sampler2D mid_forest : filter_linear_mipmap, repeat_disable;
uniform sampler2D groom : filter_linear, repeat_disable;              // R distance signée à l'axe de piste, G validité
uniform sampler2D core_tint : filter_nearest, repeat_disable;         // une teinte par facette
uniform sampler2D mid_tint : filter_nearest, repeat_disable;
uniform float sous_bois = 0.38;       // forêt au loin : ombre que les sapins font sur la neige, là où les ombres portées ne sont plus calculées (Forest.SHADE)
uniform sampler2D woods : filter_linear, repeat_disable;       // vrais sapins par carré de 32 m (Forest)
uniform vec3 snow_sun : source_color = vec3(0.945, 0.95, 0.965);
uniform vec3 snow_cool : source_color = vec3(0.86, 0.905, 0.965);
uniform vec3 rock_dark : source_color = vec3(0.36, 0.355, 0.385);
uniform vec3 rock_light : source_color = vec3(0.475, 0.455, 0.465);

instance uniform vec4 level_info;    // x = taille de maille, y = demi-étendue
instance uniform vec4 inner_info;    // centre et demi-étendue de l'anneau plus fin
varying vec3 v_world;
varying float v_mog;     // champ de bosses à proximité
varying float v_sunlit;
varying float v_sheen;   // voile brillant face au soleil
#ifndef LEGER
varying float v_couvert;   // part du ciel cachée par les arbres : l'ombre d'une forêt est plus profonde que celle d'une montagne
varying vec3 v_eclat;    // cristaux allumés (SPECULAR_AMOUNT est la force de la lampe, pas celle du matériau)
#endif
varying float v_soft;     // 1 = neige : lumière douce qui traverse un peu

float hash12(vec2 p) { vec3 p3 = fract(vec3(p.xyx) * 0.1031); p3 += dot(p3, p3.yzx + 33.33); return fract((p3.x + p3.y) * p3.z); }
float vnoise(vec2 p) {
	vec2 i = floor(p), f = fract(p); vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash12(i), hash12(i + vec2(1, 0)), u.x), mix(hash12(i + vec2(0, 1)), hash12(i + vec2(1, 1)), u.x), u.y);
}
// bruit doux et sa pente (x : valeur, yz : dérivées), en quatre tirages seulement
vec3 bruit_d(vec2 p) {
	vec2 i = floor(p), f = fract(p), u = f * f * (3.0 - 2.0 * f), du = 6.0 * f * (1.0 - f); float a = hash12(i), b = hash12(i + vec2(1, 0)), c = hash12(i + vec2(0, 1)), d = hash12(i + vec2(1, 1));
	return vec3(a + (b - a) * u.x + (c - a) * u.y + (a - b - c + d) * u.x * u.y, du * (vec2(b - a, c - a) + (a - b - c + d) * u.yx));
}
float core_reach(vec2 p) { p = abs(p - CORE_AT); return max(p.x, p.y); }
float Hc(vec2 p) { return textureLod(core_h, core_uv(p), 0.0).r; }
float H(vec2 p) {
	float m = core_reach(p);
	// le raccord avec le relief lointain se fait hors de la zone skiable (Skier.EDGE) : partout où l'on skie, le sol vu est le sol joué
	if (m < core_half - 38.0) return Hc(p);
	float wc = 1.0 - smoothstep(core_half - 38.0, core_half - 6.0, m);
	float ma = max(abs(p.x), abs(p.y));
	float wm = 1.0 - smoothstep(mid_half - 900.0, mid_half - 100.0, ma);
	float h = wm < 1.0 ? textureLod(far_h, (p + far_half) / (2.0 * far_half), 0.0).r : 0.0;
	if (wm > 0.0) h = mix(h, textureLod(mid_h, (p + mid_half) / (2.0 * mid_half), 0.0).r, wm);
	if (wc > 0.0) h = mix(h, Hc(p), wc);
	return h - smoothstep(far_half - 6000.0, far_half, ma) * 400.0;      // bord du monde
}

// place de p dans la planche (texels), ou x < 0 s'il n'y a rien ; jusqu'à 1,5 m autour, on reste dans la même page. Valeurs aux mètres entiers, comme HeightField.
vec2 mogul_uv(vec2 p) {
	vec2 q = p - CORE_AT + core_half; ivec2 k = ivec2(floor(q / 64.0));
	if (k.x < 0 || k.y < 0 || k.x > 127 || k.y > 127) return vec2(-1.0);
	ivec2 b = ivec2(texelFetch(mogul_at, k, 0).rg * 255.0 + 0.5); int i = b.x + b.y * 256 - 1;
	return i < 0 ? vec2(-1.0) : vec2(float(i % 60), float(i / 60)) * 68.0 + q - vec2(k) * 64.0 + 2.5;
}
#ifdef VIVE
// Carré de neige fine autour du skieur (neige_vive.gd) : même sol, mêmes teintes, plus les creux laissés par les skis et la neige soulevée devant les tibias.
uniform sampler2D empreinte : filter_linear, repeat_enable, hint_default_transparent;      // R creux, B bourrelets (en demi-mètres), G neige remuée
uniform float fenetre = 25.6;
uniform float maille = 0.125;
uniform vec2 milieu = vec2(0.0);
uniform vec4 marche_a = vec4(0.0, 0.0, 0.0, 1.0);      // milieu des skis, sens de la marche
uniform vec4 etrave = vec4(0.0);      // écart de chaque jambe, force, côté où part la neige (signé, avec l'appui)
uniform float ouvre = 0.0;
uniform vec4 lames = vec4(0.0);      // avant des skis : écart de chacun à la chaussure, et par mètre en avant
uniform vec2 plonge = vec2(0.0);      // profondeur des skis à la chaussure, et ce qu'elle perd par mètre en avant
// hauteur de neige ajoutée au sol en p ; remue : 0 neige vierge, 1 neige brassée
float vive_h(vec2 p, float lisse, out float remue) {      // lisse : demi-maille, pour les sommets ; une crête plus fine que la maille ferait des dents de scie
	vec2 k = abs(p - milieu); float dans = 1.0 - smoothstep(5.6, 6.7, max(k.x, k.y));      // au-delà, le sol ordinaire est dessous, au même endroit : aucune fente
	vec2 o = vec2(lisse, lisse * 0.4); vec3 e = lisse > 0.0 ? 0.25 * (textureLod(empreinte, (p + o) / fenetre, 0.0).rgb + textureLod(empreinte, (p - o) / fenetre, 0.0).rgb + textureLod(empreinte, (p + vec2(-o.y, o.x)) / fenetre, 0.0).rgb + textureLod(empreinte, (p + vec2(o.y, -o.x)) / fenetre, 0.0).rgb) : textureLod(empreinte, p / fenetre, 0.0).rgb; e.z = e.z > 0.44 ? 0.44 + (e.z - 0.44) / (1.0 + (e.z - 0.44) * 3.5) : e.z; float h = (e.z - e.x) * 0.5; remue = clamp(e.y, 0.0, 1.0);
	vec2 q = p - marche_a.xy; float u = dot(q, marche_a.zw), v = dot(q, vec2(marche_a.w, -marche_a.z));
	if (u > -1.7 && u < 1.2 && abs(v) < 1.5) {
		h *= mix(1.0, h < 0.0 ? 1.0 - smoothstep(-0.36, 0.02, u) : 1.0 - 0.5 * smoothstep(-0.9, 0.0, u), ouvre);      // le creux s'ouvre derrière les chaussures, il n'y tombe pas à pic
		if (ouvre > 0.0 && u > -1.05) {      // la spatule tasse la neige avant la chaussure : les skis sortent peu à peu, à demi couverts ; derrière, le talon a creusé sa place
			vec2 x = abs(vec2(v) - lames.xy - lames.zw * u) + 0.02 * cr_g(p * 7.0 + 9.0).x; float la = lisse > 0.0 ? 0.12 + 1.6 * lisse : 0.20, l = max(1.0 - smoothstep(0.03 + lisse * 0.8, la, x.x), 1.0 - smoothstep(0.03 + lisse * 0.8, la, x.y)) * ouvre * smoothstep(-1.05, -0.80, u) * (1.0 - smoothstep(0.95, 1.12, u));
			h = min(h, -l * max(plonge.x - plonge.y * u + 0.03, 0.0) * mix(1.0, clamp(0.80 + 0.55 * cr_g(p * 5.0 + 1.0).x + 0.35 * u, 0.0, 1.0), smoothstep(-0.1, 0.15, u))); remue = max(remue, l * 0.7 * step(0.02, plonge.x - plonge.y * u));
		}
		if (etrave.z > 0.01) {      // étrave : la neige bute sur chaque tibia, monte, puis s'ouvre en deux et retombe dans les bourrelets
			float w = 0.0, m = 0.85 + 0.70 * cr_g(p * 4.1).x + 0.18 * cr_g(p * 9.0 + 4.0).x;
			for (int i = 0; i < 2; i++) {
				float c = v - (i == 0 ? etrave.x : etrave.y), b = max(0.22 - u, 0.0), pic = 0.05 + 0.34 * pow(b, 0.85), l = 0.075 + 0.13 * b, x = (abs(c) - pic) / l;
				float bras = exp(-x * x) * exp(-b * 1.9) * smoothstep(0.42, 0.10, u) * (1.0 + 0.9 * clamp(c * 6.0, -1.0, 1.0) * etrave.w);
				w = max(w, bras);
			}
			w *= etrave.z * max(m, 0.0); h += 0.115 * w; remue = max(remue, clamp(w * 2.2, 0.0, 1.0));
		}
	}
	if (remue > 0.02) h += remue * (cr_g(p * 9.0 + 2.0).x * 0.014 + cr_g(p * 21.0).x * 0.006);      // mottes
	remue *= dans; return h * dans;
}
void vive_neige(vec2 p, float dist, vec2 soleil, inout vec3 nw, inout vec3 alb, inout float remue) {
	float r1, r2, h = vive_h(p, 0.0, remue); if (remue < 0.004 && abs(h) < 0.0015) return;
	float e = max(0.018, dist * 0.0016); vec2 g = (vec2(vive_h(p + vec2(e, 0.0), 0.0, r1), vive_h(p + vec2(0.0, e), 0.0, r2)) - h) / e;
	g += (cr_g(p * 34.0).yz * 0.11 + cr_g(p * 71.0 + 5.0).yz * 0.08 * (1.0 - smoothstep(3.0, 9.0, dist))) * remue * (1.0 - smoothstep(6.0, 18.0, dist));      // grumeaux
	nw = normalize(mix(nw, vec3(0.0, 1.0, 0.0) * nw.y + vec3(nw.x, 0.0, nw.z) * 0.8, remue)); nw = normalize(nw / max(nw.y, 0.3) - vec3(g.x, 0.0, g.y));
	float fond = smoothstep(0.0, 0.26, -h), a = -dot(g, soleil); alb = mix(alb, cr_blanc(clamp(0.30 - 0.25 * cr_g(p * 6.7 + 3.0).x, 0.0, 1.0), 0.0) * cr_modele(clamp(a * 0.7, -1.0, 1.0)), remue * 0.85);
	alb *= mix(vec3(1.0), vec3(0.70, 0.80, 0.93), fond * 0.75);      // au fond, moins de ciel : la neige bleuit
}
#endif
varying vec4 v_air;      // calculés par sommet, car ils varient lentement : air, pente, nuance lente et grands pans, gauchissement des facettes
varying vec3 v_nrm;
varying vec4 v_big;
varying vec3 v_ondes;   // grandes ondes de neige (cr_ondes)
varying float v_bois;    // part de sous-bois sombre, d'après les vrais sapins et la distance
// hauteur du sol affiché, bosses comprises ; mog : champ de bosses à proximité
float sol(vec2 p, float cd, out float mog) {
	float h = H(p); mog = 0.0;
	if (core_reach(p) < core_half - 10.0 && cd < 420.0) {
		mog = textureLod(mogul_near, core_uv(p), 0.0).r;
		if (mog > 0.0 && cd < 180.0) {
			vec2 mu = mogul_uv(p);
			if (mu.x >= 0.0) h += textureLod(mogul, mu / vec2(textureSize(mogul, 0)), 0.0).r * 1.6 * (1.0 - smoothstep(110.0, 180.0, cd));
		}
	}
	return h;
}
vec3 pente(vec2 p, float o) { return vec3(H(p - vec2(o, 0.0)) - H(p + vec2(o, 0.0)), 2.0 * o, H(p - vec2(0.0, o)) - H(p + vec2(0.0, o))); }
void vertex() {
	float s = level_info.x, e = level_info.y;
	vec2 c = MODEL_MATRIX[3].xz;
#ifdef VIVE
	s = 1.0; vec3 w = vec3(VERTEX.x + c.x, 0.0, VERTEX.z + c.y);
#else
	vec3 w = vec3(VERTEX.x * s + c.x, 0.0, VERTEX.z * s + c.y);
	// transition douce vers la maille deux fois plus grosse au bord de l'anneau (pas de fissures)
	vec2 d = abs(w.xz - c) / e;
	float morph = smoothstep(0.78, 0.97, max(d.x, d.y));
	w.xz -= (w.xz - floor(w.xz / (2.0 * s) + 0.5) * (2.0 * s)) * morph;
#endif
	float cd = length(CAMERA_POSITION_WORLD.xz - w.xz);
#ifdef VIVE
	// exactement les triangles d'un mètre que ce carré remplace, puis les creux
	vec2 i = floor(w.xz), f = w.xz - i, k0, k1, k2; vec3 po; if (f.x + f.y < 1.0) { k0 = i; k1 = i + vec2(1, 0); k2 = i + vec2(0, 1); po = vec3(1.0 - f.x - f.y, f.x, f.y); } else { k0 = i + vec2(1, 1); k1 = i + vec2(0, 1); k2 = i + vec2(1, 0); po = vec3(f.x + f.y - 1.0, 1.0 - f.x, 1.0 - f.y); }
	float m0, m1, m2, h = dot(po, vec3(sol(k0, cd, m0), sol(k1, cd, m1), sol(k2, cd, m2))), rem; v_mog = dot(po, vec3(m0, m1, m2)); h += vive_h(w.xz, maille * 0.55, rem);
#else
	float mo, h = sol(w.xz, cd, mo); v_mog = mo;
	// l'anneau grossier déborde de trois mailles sous le fin : ces sommets-là plongent. Bord commun intact, donc aucune fente, et plus aucun « discard »,
	// qui empêchait la carte graphique d'écarter d'avance les pixels cachés (et lui faisait calculer deux fois le sol en rendu complet)
	vec2 ou = abs(w.xz - inner_info.xy); if (max(ou.x, ou.y) < inner_info.z - 0.5 * s) h -= s;
#endif
	VERTEX = vec3(w.x - c.x, h, w.z - c.y);
	v_world = vec3(w.x, h, w.z);
	if (!IN_SHADOW_PASS) {
	float o = max(s, 2.0); bool ici = core_reach(w.xz) < core_half - 4.0; float fm = ici ? 38.0 : (max(abs(w.x), abs(w.z)) < mid_half - 100.0 ? 440.0 : 1200.0);
#if defined(VIVE) && !defined(LEGER)
	v_nrm = pente(k0, o) * po.x + pente(k1, o) * po.y + pente(k2, o) * po.z;
#else
	v_nrm = pente(w.xz, o);
#endif
	v_big = vec4(vnoise(w.xz / 240.0), vnoise(w.xz / vec2(55.0, 140.0)), (vec2(vnoise(w.xz / fm), vnoise(w.xz / fm + 9.7)) - 0.5) * (ici ? 14.0 : fm * 0.475));
	float bois = ici ? smoothstep(0.6, 4.6, textureLod(woods, core_uv(w.xz), 0.0).r) : 0.0; v_bois = sous_bois * bois * smoothstep(260.0, 900.0, cd) * (0.72 + 0.4 * v_big.x);
#ifndef LEGER
	v_couvert = bois * (1.0 - smoothstep(260.0, 900.0, cd));
#endif
	v_ondes = ici && cd < 2000.0 ? cr_ondes(w.xz, cd) : vec3(0.0);
	v_air = air_objet(v_world, CAMERA_POSITION_WORLD); }
}

// Bord de piste : la dameuse a coupé la poudreuse. Le relief joué est une pente douce de 1,3 m ; l'œil, lui, voit une vraie marche : le rayon du regard est prolongé jusqu'à elle (replat, tranche
// inclinée, dessus). Vue de la poudreuse, la tranche est donc cachée derrière l'arête ; vue de la piste, on la voit en entier.
// nb : normale du sol sans la marche, h : hauteur du sol au-dessus de la piste, H : hauteur de la marche, gl : pente, aval : vers la piste, v : vers l'œil. Rend x tranche, y arête arrondie, z pied, w ombre portée de la marche ;
// q : x hauteur sur la tranche (0 pied, 1 arête), y part de neige damée, z distance au pied (m)
vec4 bord(float h, float H, float gl, vec2 aval, vec3 v, vec3 nb, float dist, float ech, float grain, out vec3 q) {
	const float L = 0.20; h = clamp(h, 0.0, H); float dc = (h - 0.45 * H) / gl + grain * 0.07 * (1.0 - smoothstep(12.0, 45.0, dist)), vu = -dot(v.xz, aval) * mix(1.0, 0.35, smoothstep(18.0, 60.0, dist)), vn = max(v.y + dot(v.xz, nb.xz) / nb.y, 0.16), px = dist * 0.0013 * ech;
	float a = 0.012 + px * (1.0 + abs(vu) / vn), u0 = dc + vu * (H - h) / vn, uf = dc - vu * h / vn + L;      // où le regard touche le dessus, et la piste (0 = pied de la tranche)
	float des = smoothstep(-a, a, u0), sol = min(1.0 - smoothstep(-a, a, uf), 1.0 - des), t = (h - H * (dc + L) / L) / max(vn - H / L * vu, 0.05); q = vec3(clamp((h - vn * t) / H, 0.0, 1.0), sol, sol > 0.0 ? max(-uf, 0.0) : 9.0);
	float su = -dot(g_sun.xz, aval), om = clamp(H * su / max(g_sun.y, 0.2), 0.0, 0.55), pale = min(1.0, 0.30 / a);
	return vec4(1.0 - des - sol, des * (1.0 - smoothstep(0.0, 0.34 + a, u0)) * pale, sol * exp(-q.z / (0.20 + a)) * pale, om > 0.02 ? sol * (1.0 - smoothstep(om * 0.6, om + 0.06 + a, q.z)) : 0.0);
}
// clair : 1 au soleil (la lumière fait déjà le relief), 0 à l'ombre, où seule la teinte peut le montrer : face un peu plus sombre au pied, arête claire
vec3 teinte_bord(vec4 b, float q, float clair) {
	vec3 bas = mix(vec3(0.66, 0.73, 0.82), vec3(0.80, 0.85, 0.92), clair), haut = mix(vec3(0.88, 0.91, 0.95), vec3(0.97, 0.98, 1.0), clair);
	return (1.0 - (1.0 - mix(bas, haut, q)) * b.x) * (1.0 + mix(0.13, 0.075, clair) * b.y) * (1.0 - vec3(0.15, 0.115, 0.06) * mix(1.5, 1.0, clair) * b.z);
}

const vec3 CR_ACCORD = vec3(0.89, 0.895, 0.88);      // qualités sans le modelé de Haute : même blanc que « Cristal »
#ifdef LEGER
// Version « Très légère » (Terrain.light) : mêmes couleurs, mêmes facettes, même bord de piste ; trois lectures du relief par pixel au lieu de sept à dix,
// ce qui varie lentement est calculé par sommet, et le grain de près (velours, rainures, rides de vent, paillettes) disparaît.
vec3 facette(vec2 p, vec2 gauchi, float T, bool pres, out vec2 nid) {
	vec2 u = (p + gauchi) / T, i = floor(u + (u.x + u.y) * 0.3660254), v0 = i - (i.x + i.y) * 0.2113249, a = u - v0, o = a.x > a.y ? vec2(1.0, 0.0) : vec2(0.0, 1.0);
	vec2 q0 = v0 * T - gauchi, e1 = (o - 0.2113249) * T, e2 = vec2(0.5773503) * T; nid = v0 + o * 3.7;
	float h0 = pres ? Hc(q0) : H(q0); vec3 t1 = vec3(e1.x, (pres ? Hc(q0 + e1) : H(q0 + e1)) - h0, e1.y), t2 = vec3(e2.x, (pres ? Hc(q0 + e2) : H(q0 + e2)) - h0, e2.y);
	vec3 n = normalize(cross(t2, t1)); return n * sign(n.y);
}
void fragment() {
	vec3 p = v_world;
	float dist = length(CAMERA_POSITION_WORLD - p), m8 = max(abs(p.x), abs(p.z)), mc = core_reach(p.xz);
	bool in_core = mc < core_half - 4.0, in_mid = m8 < mid_half - 100.0; vec2 cu = core_uv(p.xz), mu = (p.xz + mid_half) / (2.0 * mid_half), nid;
	vec4 m = in_core ? texture(core_mask, cu) : vec4(0.0);
	float piste = smoothstep(0.40, 0.60, m.r), id, pan = 0.0, slope, mog = 0.0, bshade = 0.0, ombre = 0.0, forest = 0.0, ground = 0.0, rock = 0.0; vec4 bd = vec4(0.0); vec3 bq = vec3(0.0, 0.0, 9.0); vec2 brel = vec2(0.0);
	vec3 n = normalize(v_nrm), nw, vis;
	float fac = in_core ? (1.0 - smoothstep(0.04, 0.25, m.r)) * (1.0 - smoothstep(600.0, 1000.0, dist)) : 0.0;
	if (in_core) {
		id = texture(core_tint, cu).r; vis = texture(sun_core, cu).rgb;
		vec2 mm = v_mog > 0.01 ? mogul_uv(p.xz) : vec2(-1.0);
		if (mm.x >= 0.0) {      // bosses, aspérités, rebords : pente en avant seulement (trois lectures au lieu de quatre)
			vec2 iz = 1.0 / vec2(textureSize(mogul, 0)); float bs = clamp(dist * 0.003, 0.7, 1.4), w = 0.035 + dist * 0.0012;
			vec2 mb = textureLod(mogul, mm * iz, 0.0).ra; mog = mb.y; float bh = mb.x * 1.6;
			vec2 bg = (mb.x - vec2(textureLod(mogul, (mm + vec2(bs, 0.0)) * iz, 0.0).r, textureLod(mogul, (mm + vec2(0.0, bs)) * iz, 0.0).r)) * (1.6 / bs) * (1.0 - smoothstep(300.0, 420.0, dist));
			float marche = (1.0 - smoothstep(0.0, 0.1, mog)) * smoothstep(0.0, 0.05, bh), gl = length(bg), net = marche * smoothstep(0.14, 0.24, gl) * (1.0 - smoothstep(0.66, 0.90, m.r)) * (1.0 - smoothstep(90.0, 200.0, dist));
			if (net > 0.0) { bd = net * bord(bh, 0.40, gl, bg / gl, normalize(CAMERA_POSITION_WORLD - p), n, dist, CR_ECHELLE, 0.0, bq); piste = mix(piste, bq.y, net); }      // marche de hauteur moyenne : deux lectures de moins
			n = normalize(n / n.y + vec3(bg.x, 0.0, bg.y) * mix(1.5, 0.75 * (1.0 - net), marche) + vec3(bg.x, 0.0, bg.y) / max(gl, 0.05) * (0.95 * bd.x + 0.42 * bd.y)); fac *= (1.0 - smoothstep(0.03, 0.15, bh)) * (1.0 - step(0.01, mog));
			brel = vec2(dot(bg, normalize(g_sun.xz)), length(bg)) * (1.0 - smoothstep(0.0, 0.1, mog));
			brel *= (1.0 - 0.6 * marche) * (1.0 - net);
			if (mog > 0.0) bshade = 0.62 * smoothstep(0.10 - w, 0.10 + w, -dot(bg, normalize(g_sun.xz))) + 0.38 * (1.0 - smoothstep(0.14 - w, 0.14 + w, bh));
		} else if (dist > 700.0) {      // au loin, les pans taillés du relief se lisent au pixel : la normale par sommet serait molle
			float st = max(2.0, dist * 0.0016), h0 = Hc(p.xz); n = normalize(vec3(h0 - Hc(p.xz + vec2(st, 0.0)), st, h0 - Hc(p.xz + vec2(0.0, st))));
		}
		slope = mog > 0.0 ? min(1.0 - n.y, 0.2) : 1.0 - n.y;
		if (fac > 0.01) {
			vec3 nf = facette(p.xz, v_big.zw, 8.0, true, nid); vec2 tj = vec2(hash12(nid), hash12(nid * 1.7 + 31.0)) - 0.5;
			nf = normalize(nf + vec3(tj.x, 0.0, tj.y) * 0.20); pan = tj.x * fac; n = normalize(mix(n, nf, 0.85 * fac));
			float fine = fac * (1.0 - smoothstep(35.0, 90.0, dist));
			if (fine > 0.01) {      // éclats de près
				vec2 uf = (p.xz * vec2(1.0, 0.7) + sin(p.zx * 0.9) * 0.9) / 2.6, jf = floor(uf + (uf.x + uf.y) * 0.3660254), af = uf - jf + (jf.x + jf.y) * 0.2113249, k2 = jf * 1.7 + (af.x > af.y ? 11.0 : 47.0), tf = vec2(hash12(k2), hash12(k2 + 23.0)) - 0.5;
				n = normalize(n + vec3(tf.x, 0.0, tf.y) * 0.17 * fine); pan += tf.x * 0.8 * fine;
			}
		}
		forest = m.g * smoothstep(2150.0, 2400.0, dist);      // relève des vrais sapins, qui s'arrêtent à 2 400 m dans cette version
		ombre = v_bois * smoothstep(0.30, 0.70, m.g);
	} else {
		vis = in_mid ? texture(sun_mid, mu).rgb : texture(sun_far, (p.xz + far_half) / (2.0 * far_half)).rgb;
		vec3 nf = facette(p.xz, v_big.zw, in_mid ? 110.0 : 300.0, false, nid); id = hash12(nid); slope = 1.0 - nf.y; n = normalize(mix(n, nf, 0.78));
		forest = texture(mid_forest, mu).r * (1.0 - smoothstep(mid_half - 600.0, mid_half, m8));
		forest = max(forest, 0.10 * (1.0 - smoothstep(1100.0, 2600.0, mc - core_half)) * (1.0 - smoothstep(1700.0, 1950.0, p.y)));
		float line = 1000.0 + 250.0 * (v_big.x - 0.5) + 150.0 * max(0.0, n.z);
		ground = (1.0 - smoothstep(line - 90.0, line + 90.0, p.y + (id - 0.5) * 160.0)) * smoothstep(1800.0, 5200.0, mc - core_half);
	}
	vec2 on = v_ondes.xy * (1.0 - 0.62 * piste); n = nw = normalize(n - vec3(on.x, 0.0, on.y));      // grandes ondes, calculées par sommet
	vec3 alb = mix(snow_cool, snow_sun, 0.35 + 0.4 * v_big.x + 0.25 * id) * mix(vec3(0.89, 0.93, 0.985) * (0.93 + 0.09 * id), vec3(1.0), piste);
	alb *= mix(vec3(0.86, 0.90, 0.965), vec3(1.05), smoothstep(-0.35, 0.80, dot(n.xz, normalize(g_sun.xz)) + pan * 0.45)) * (0.955 + 0.06 * smoothstep(0.47, 0.53, v_big.y));
	float mk = mog * (1.0 - smoothstep(300.0, 420.0, dist)); alb *= mix(vec3(1.0), mix(vec3(1.03), vec3(0.74, 0.82, 0.95), bshade), mk);
	alb *= 1.0 + (clamp(brel.x * 1.5, -0.17, 0.06) - min(brel.y, 0.10)) * vec3(1.2, 1.0, 0.6); alb *= teinte_bord(bd, bq.x, smoothstep(0.31, 0.85, dot(vis, g_mood)));
	alb *= CR_ACCORD * (1.0 - clamp(dot(on, normalize(g_sun.xz)) * 2.5, -0.35, 0.9) * vec3(0.30, 0.18, 0.02));
	float dame = piste * (1.0 - smoothstep(0.1, 0.4, mog));
	if (dame > 0.01) {      // bandes de dameuse et joints
		vec2 g = texture(groom, cu).rg, fall = normalize(n.xz + vec2(1e-4)); float across = mix(dot(p.xz, vec2(-fall.y, fall.x)), g.r, step(0.5, g.g)), fw = fwidth(across), lane = abs(fract(across / 5.2) - 0.5) * 5.2;
		float seam = (1.0 - smoothstep(0.05, 0.05 + max(0.10, fw), lane)) * (1.0 - smoothstep(0.4, 1.6, fw)), band = step(0.5, fract(across / 10.4)) * (1.0 - smoothstep(2.0, 7.0, fw));
		alb *= mix(1.0, 0.99 - 0.095 * band - 0.07 * seam, dame);
	}
#ifdef VIVE
	float remue = 0.0; vive_neige(p.xz, dist, normalize(g_sun.xz), nw, alb, remue);
#endif
	if (dist < 14.0) alb *= 1.0 + (hash12(floor(p.xz * 60.0)) - 0.5) * 0.05 * (1.0 - smoothstep(4.0, 14.0, dist));      // grain
	if (in_core && m.r > 0.10 && m.r < 0.52 && dist > 110.0 && dist < 300.0) {      // bord du damage au loin : arête franche (de près, la vraie marche de neige)
		float ts = 1.2 / (2.0 * core_half); vec2 gr = vec2(texture(core_mask, cu + vec2(ts, 0.0)).r - m.r, texture(core_mask, cu + vec2(0.0, ts)).r - m.r); float gl = length(gr);
		if (gl > 0.01) nw = normalize(nw + vec3(gr.x, 0.0, gr.y) / gl * smoothstep(0.10, 0.22, m.r) * (1.0 - smoothstep(0.50, 0.52, m.r)) * (m.r < 0.36 ? -0.42 : 0.42) * (1.0 - smoothstep(100.0, 300.0, dist)));
	}
	if (!(in_core && dist < 2300.0) && abs(mc - core_half) >= 60.0) rock = step(in_core ? 0.325 : 0.235, slope + 0.10 * (id - 0.5)) * (1.0 - step(0.10, m.r));
	alb = mix(alb, mix(rock_dark, rock_light, id) * (0.90 + 0.16 * step(0.42, fract((p.y + p.x * 0.12) / (in_core ? 6.5 : 60.0) + id * 0.3))), rock);
	alb *= 1.0 - vec3(1.0, 0.86, 0.70) * ombre * (1.0 - rock);      // sous-bois
	if (forest > 0.02) {
		float cover = smoothstep(0.38, 0.52, forest + (vnoise(p.xz / 60.0) - 0.5) * 0.6);
		if (!in_core && mc - core_half < 2600.0) {      // juste après le dernier vrai sapin : la même forêt, dessinée arbre par arbre
			vec2 tq = p.xz / 13.0, tc = floor(tq); float fwt = max(fwidth(tq.x), fwidth(tq.y)), th = hash12(tc), dens = (0.16 + 0.75 * forest) * smoothstep(0.30, 0.62, 0.5 + 0.35 * forest) * (1.0 - smoothstep(1650.0, 1950.0, p.y));
			float r = 0.13 + 0.10 * fract(th * 23.0), dot_ = step(th, dens) * (1.0 - smoothstep(r, r + 0.04 + max(0.06, fwt), length((fract(tq) - 0.5 - (vec2(fract(th * 57.0), fract(th * 91.0)) - 0.5) * 0.4) * vec2(1.0, 1.25))));
			cover = mix(cover, mix(dot_, dens * 0.22, smoothstep(0.25, 0.7, fwt)), 1.0 - smoothstep(1100.0, 2600.0, mc - core_half));
		}
		alb = mix(alb, vec3(0.048, 0.090, 0.091) * (0.85 + 0.3 * id), cover * (1.0 - rock));
	}
	alb = mix(alb, mix(vec3(0.27, 0.28, 0.19), vec3(0.38, 0.35, 0.25), id), ground * (1.0 - forest * 0.7));
	ALBEDO = alb; ROUGHNESS = 0.9; SPECULAR = 0.0; v_sheen = 0.0;
	v_sunlit = smoothstep(0.31, 0.85, dot(vis, g_mood)) * (1.0 - 0.62 * bshade * mk) * (1.0 - 0.60 * bd.w); v_soft = (1.0 - rock) * (1.0 - ground);
	FOG = g_cloud_low.a > 0.01 ? air(p, CAMERA_POSITION_WORLD) : v_air;      // mer de nuages : elle garde son relief
	if (g_mood.z > 0.5) {      // crépuscule : sommets embrasés, lueur des fenêtres
		EMISSION = vec3(1.0, 0.30, 0.17) * 0.55 * smoothstep(2700.0, 4000.0, p.y) * smoothstep(-0.1, 0.6, dot(n, g_sun)) * (1.0 - 0.6 * rock);
		if (in_core && dist < 1800.0) EMISSION += vec3(1.0, 0.36, 0.07) * alb * 3.2 * texture(glow_map, cu).r * (1.0 - 0.75 * v_sunlit);
	}
	NORMAL = normalize((VIEW_MATRIX * vec4(nw, 0.0)).xyz);
}
#else
void fragment() {
	vec3 p = v_world;
	float dist = length(CAMERA_POSITION_WORLD - p);
	float m8 = max(abs(p.x), abs(p.z));
	float mc = core_reach(p.xz);
	bool in_core = mc < core_half - 4.0;
	bool in_mid = m8 < mid_half - 100.0;
	vec4 m = in_core ? texture(core_mask, core_uv(p.xz)) : vec4(0.0);
	float piste = smoothstep(0.40, 0.60, m.r);
	// normale au pixel : arêtes franches entre facettes
	float st = in_core ? mix(1.0, 2.5, smoothstep(0.02, 0.3, m.r)) : (in_mid ? 9.0 : 24.0);
	st = max(st, dist * 0.0012);
	// là où la maille est fine, ou quand la normale des facettes la remplace, celle des sommets suffit : quatre lectures du relief en moins
	vec3 n = in_core && (level_info.x <= 2.0 || (m.r < 0.04 && dist < 600.0)) ? normalize(v_nrm) : normalize(vec3(H(p.xz - vec2(st, 0)) - H(p.xz + vec2(st, 0)), 2.0 * st, H(p.xz - vec2(0, st)) - H(p.xz + vec2(0, st))));
	// bosses : relief fin ajouté à la normale, creux bleutés et crêtes claires
	float mog = 0.0, bh = 0.0, bshade = 0.0, marche = 0.0, net = 0.0; vec4 bd = vec4(0.0); vec3 bq = vec3(0.0, 0.0, 9.0); vec2 aval = vec2(0.0); vec2 brel = vec2(0.0); vec3 nc = n;
	vec2 mu = v_mog > 0.01 && in_core ? mogul_uv(p.xz) : vec2(-1.0);
	if (mu.x >= 0.0) {
		vec2 iz = 1.0 / vec2(textureSize(mogul, 0)); float bs = clamp(dist * 0.0025, 0.5, 1.4);
		vec2 m0 = textureLod(mogul, (mu - vec2(bs, 0.0)) * iz, 0.0).ra, m1 = textureLod(mogul, (mu + vec2(bs, 0.0)) * iz, 0.0).ra, m2 = textureLod(mogul, (mu - vec2(0.0, bs)) * iz, 0.0).ra, m3 = textureLod(mogul, (mu + vec2(0.0, bs)) * iz, 0.0).ra, mb = (m0 + m1 + m2 + m3) * 0.25;
		mog = mb.y; bh = mb.x * 1.6;
		vec2 bg = vec2(m0.x - m1.x, m2.x - m3.x) * (0.8 / bs) * (1.0 - smoothstep(300.0, 420.0, dist));
		marche = (1.0 - smoothstep(0.0, 0.1, mog)) * smoothstep(0.0, 0.05, bh); n = normalize(n / n.y + vec3(bg.x, 0.0, bg.y) * mix(1.5, 0.75, marche)); nc = mix(n, nc, marche);
		// bord de piste : la dameuse a coupé la poudreuse (voir bord()) ; hauteur de la marche lue de part et d'autre
		float gl = length(bg); n = normalize(mix(n, nc, (1.0 - smoothstep(0.05, 0.13, gl)) * (1.0 - smoothstep(0.66, 0.90, m.r))));      // derrière le bord, la pente meurt si doucement que les 256 paliers de l'image y dessinaient un quadrillage
		net = marche * smoothstep(0.05, 0.13, gl) * (1.0 - smoothstep(0.66, 0.90, m.r)) * (1.0 - smoothstep(110.0, 260.0, dist));
		if (net > 0.0) {
			aval = bg / gl; float haut = textureLod(mogul, (mu - aval * 1.3) * iz, 0.0).r * 1.6, pied_ = textureLod(mogul, (mu + aval * 1.3) * iz, 0.0).r * 1.6; net *= smoothstep(0.13, 0.22, haut - pied_);
			vec2 lg = vec2(-aval.y, aval.x) * 1.3; float hm = (mb.x * 2.0 + textureLod(mogul, (mu + lg) * iz, 0.0).r + textureLod(mogul, (mu - lg) * iz, 0.0).r) * 0.4;      // moyenne le long du bord : le trait file, sans zigzag
			bd = bord(hm - pied_, max(haut - pied_, 0.12), gl, aval, normalize(CAMERA_POSITION_WORLD - p), nc, dist, CR_ECHELLE, vnoise(p.xz / 0.9) - 0.5, bq); bd *= net; piste = mix(piste, bq.y, net);
			n = normalize(mix(n, nc, net) + vec3(aval.x, 0.0, aval.y) * (0.95 * bd.x + 0.42 * bd.y));      // replat et dessus sont plats : la pente douce jouée ne se voit plus
		}
		// aplats à bords francs : flanc opposé au soleil, et fond du creux
		float w = 0.035 + dist * 0.0012;
		brel = vec2(dot(bg, normalize(g_sun.xz)), gl) * (1.0 - smoothstep(0.0, 0.1, mog)) * (1.0 - net) * mix(1.0, smoothstep(0.05, 0.13, gl), marche * (1.0 - smoothstep(0.66, 0.90, m.r)));
		if (mog > 0.0) bshade = 0.62 * smoothstep(0.10 - w, 0.10 + w, -dot(bg, normalize(g_sun.xz))) + 0.38 * (1.0 - smoothstep(0.14 - w, 0.14 + w, bh));
	}
	float id = in_core ? texture(core_tint, core_uv(p.xz)).r : (in_mid ? texture(mid_tint, (p.xz + mid_half) / (2.0 * mid_half)).r : hash12(floor(p.xz / 330.0)));
	float low = v_big.x;
	vec3 n0 = n; float pan = 0.0;
	// neige non damée taillée en facettes : normale d'un triangle d'environ 8 m (grille tordue pour casser la régularité)
	float fac = in_core ? (1.0 - smoothstep(0.04, 0.25, m.r)) * (1.0 - smoothstep(0.03, 0.15, bh)) * (1.0 - step(0.01, mog)) * (1.0 - smoothstep(600.0, 1000.0, dist)) : 0.0;
	if (fac > 0.01) {
		vec2 wq = v_big.zw; const float FS = 8.0;
		vec2 u = (p.xz + wq) / FS, i = floor(u + (u.x + u.y) * 0.3660254), v0 = i - (i.x + i.y) * 0.2113249, a = u - v0;
		vec2 o = a.x > a.y ? vec2(1.0, 0.0) : vec2(0.0, 1.0);
		vec2 q0 = v0 * FS - wq, e1 = (o - 0.2113249) * FS, e2 = vec2(0.5773503) * FS;
		float h0 = Hc(q0); vec3 t1 = vec3(e1.x, Hc(q0 + e1) - h0, e1.y), t2 = vec3(e2.x, Hc(q0 + e2) - h0, e2.y);
		vec3 nf = normalize(cross(t2, t1)); nf *= sign(nf.y);
		vec2 tj = vec2(hash12(v0 * 1.37 + o * 5.3), hash12(v0 * 2.11 + o * 9.1 + 31.0)) - 0.5;      // chaque pan de neige penche un peu à sa façon
		nf = normalize(nf + vec3(tj.x, 0.0, tj.y) * 0.20); pan = tj.x * fac;
		n = normalize(mix(n, nf, mix(0.85, 0.45, g_beau) * fac));
		// de près : éclats plus petits dans la poudreuse vierge (aucune lecture de texture)
		float fine = fac * (1.0 - smoothstep(45.0, 120.0, dist));
		if (fine > 0.01) {
			vec2 ws = (vec2(vnoise(p.xz / 6.0), vnoise(p.xz / 6.0 + 5.3)) - 0.5) * 4.0; vec2 uf = (p.xz * vec2(1.0, 0.7) + ws) / 2.6, jf = floor(uf + (uf.x + uf.y) * 0.3660254), vf = jf - (jf.x + jf.y) * 0.2113249, af = uf - vf;
			vec2 k2 = jf * 1.7 + (af.x > af.y ? 11.0 : 47.0), tf = vec2(hash12(k2), hash12(k2 + 23.0)) - 0.5;
			n = normalize(n + vec3(tf.x, 0.0, tf.y) * 0.17 * fine); pan += tf.x * 0.8 * fine;
		}
	}
	// montagnes lointaines : mêmes facettes franches, en plus grand (la roche suit les pans)
	if (!in_core && dist < 26000.0) {
		float FM = in_mid ? 110.0 : 300.0; vec2 wm = v_big.zw;
		vec2 u = (p.xz + wm) / FM, i = floor(u + (u.x + u.y) * 0.3660254), v0 = i - (i.x + i.y) * 0.2113249, a = u - v0;
		vec2 o = a.x > a.y ? vec2(1.0, 0.0) : vec2(0.0, 1.0), q0 = v0 * FM - wm, e1 = (o - 0.2113249) * FM, e2 = vec2(0.5773503) * FM;
		float h0 = H(q0); vec3 t1 = vec3(e1.x, H(q0 + e1) - h0, e1.y), t2 = vec3(e2.x, H(q0 + e2) - h0, e2.y);
		vec3 nf = normalize(cross(t2, t1)); nf *= sign(nf.y); n = normalize(mix(n, nf, 0.78)); n0 = nf; id = hash12(v0 + o * 3.7);
	}
	float teinte = mix(id, 0.5, 0.7 * g_beau);      // Haute : une nuance par facette, mais discrète (on voyait des pans de papier superposés)
	if (g_beau > 0.5 && !in_core && dist < 45000.0) {      // Haute : arêtes, couloirs et barres rocheuses des montagnes lointaines, plus fins que le relief enregistré
		vec2 g = vec2(0.0); float a = 1.0, L = 620.0; vec2 q = p.xz + v_big.zw * 0.8;
		for (int k = 0; k < 4; k++) {
			float vu = 1.0 - smoothstep(0.10, 0.34, dist * 0.0011 / L); if (vu <= 0.0) break;
			vec3 b = bruit_d(q / L + float(k) * 7.3); float s = b.x * 2.0 - 1.0; g += b.yz * (s > 0.0 ? 1.0 : -1.0) * a * vu; a *= 0.72; L *= 0.41; q = vec2(q.x * 0.8 - q.y * 0.6, q.x * 0.6 + q.y * 0.8);
		}
		float raide = smoothstep(0.012, 0.16, 1.0 - n0.y); n = normalize(n + vec3(g.x, 0.0, g.y) * 0.46 * raide); n0 = normalize(n0 + vec3(g.x, 0.0, g.y) * 0.34 * raide);
	}
	float slope = 1.0 - n0.y; if (mog > 0.0) slope = min(slope, 0.2);      // une bosse n'est pas un rocher

	// ombre portée des montagnes
	vec3 vis = in_core ? texture(sun_core, core_uv(p.xz)).rgb : (in_mid ? texture(sun_mid, (p.xz + mid_half) / (2.0 * mid_half)).rgb : texture(sun_far, (p.xz + far_half) / (2.0 * far_half)).rgb);
	float clair = smoothstep(0.31, 0.85, dot(vis, g_mood));
	// --- neige : une nuance par facette
	vec3 alb = mix(snow_cool, snow_sun, 0.35 + 0.4 * low + 0.25 * teinte);
	alb *= mix(vec3(0.89, 0.93, 0.985) * (0.93 + 0.09 * teinte), vec3(1.0), piste);        // hors piste plus froid : la piste se lit d'un coup d'œil
	// la pente se lit : versants tournés vers le soleil plus clairs, et grands pans de neige plus ou moins tassée
	alb *= mix(vec3(0.86, 0.90, 0.965), vec3(1.05), smoothstep(-0.35, 0.80, dot(nc.xz, normalize(g_sun.xz)) + pan * 0.45));      // au soleil la neige plafonnait : la plage va maintenant jusqu'aux pentes raides
	alb *= 0.955 + 0.06 * smoothstep(0.47, 0.53, v_big.y);
	alb *= CR_ACCORD; vec3 alb0 = alb;
	float rough = 0.72, drift = 0.0;
	vec3 nw = n;
	if (g_beau < 0.5) { vec2 on = v_ondes.xy * (1.0 - 0.62 * piste); nw = n = normalize(n - vec3(on.x, 0.0, on.y)); alb *= cr_modele(clamp(-dot(on, normalize(g_sun.xz)) * mix(4.5, 2.5, clair), -1.0, 1.0)); }      // grandes ondes, lisibles de loin
	// --- piste damée : bandes de dameuse et velours, bord net
	alb *= mix(vec3(1.0), mix(vec3(1.03), vec3(0.74, 0.82, 0.95), bshade), mog * (1.0 - smoothstep(300.0, 420.0, dist)));
	alb *= 1.0 + (clamp(brel.x * 1.5, -0.17, 0.06) - min(brel.y * 1.0, 0.10)) * vec3(1.2, 1.0, 0.6) * (1.0 - 0.35 * marche);      // aspérités et bords : flancs un peu bleutés, crête claire, à l'ombre aussi
	if (g_beau < 0.5) alb *= teinte_bord(bd, bq.x, clair);
	float dame = piste * (1.0 - smoothstep(0.1, 0.4, mog));          // pas de trace de dameuse dans les bosses
	if (dame > 0.01) {
		vec2 g = texture(groom, core_uv(p.xz)).rg;
		vec2 fall = normalize(n.xz + vec2(1e-4));
		float across = mix(dot(p.xz, vec2(-fall.y, fall.x)), g.r, step(0.5, g.g));
		float fw = fwidth(across);
		// velours seulement où la distance à l'axe est régulière : ailleurs (croisements, virages) il faisait des chevrons
		float cord = 0.0, vel = 0.0;
		if (dist < 34.0 && fw < 0.05) {      // au-delà, il est éteint : pas de lecture pour rien
			float te = 4.0 / (2.0 * core_half); vec2 gu = core_uv(p.xz);
			vec2 gd = vec2(textureLod(groom, gu + vec2(te, 0.0), 0.0).r - textureLod(groom, gu - vec2(te, 0.0), 0.0).r, textureLod(groom, gu + vec2(0.0, te), 0.0).r - textureLod(groom, gu - vec2(0.0, te), 0.0).r) / 8.0;
			float net = mix(1.0, smoothstep(0.15, 0.45, length(gd)), step(0.5, g.g));
			if (g_beau > 0.5) {      // Haute : vrai velours, un sillon étroit tous les 6 cm, plus ou moins marqué selon le passage de la machine
				float x = across / 0.062, f = abs(fract(x) - 0.5) * 2.0, aa = min(fw / 0.031, 1.0); net *= mix(smoothstep(0.80, 0.96, length(gd)) * smoothstep(1.35, 1.12, length(gd)), 1.0, step(g.g, 0.5)); cord = net * mix(0.70 - 1.7 * smoothstep(0.62 - aa * 0.5, 0.92 + aa * 0.3, f), 0.0, smoothstep(0.30, 0.66, aa));
				cord *= (0.55 + 0.45 * smoothstep(0.25, 0.6, vnoise(p.xz / vec2(3.7, 2.9)))) * (0.8 + 0.4 * hash12(vec2(floor(x), 5.0))); vel = net * sin(fract(x) * 6.2832) * (1.0 - smoothstep(0.26, 0.62, aa));
			} else cord = net * cos(across * 42.0) * (1.0 - smoothstep(0.015, 0.05, fw)) * (1.0 - smoothstep(12.0, 34.0, dist));
		}
		float lane = abs(fract(across / 5.2) - 0.5) * 5.2;                          // joint entre deux passages
		float seam = (1.0 - smoothstep(0.05, 0.05 + max(0.10, fw), lane)) * (1.0 - smoothstep(0.4, 1.6, fw));
		float band = step(0.5, fract(across / 10.4)) * (1.0 - smoothstep(2.0, 7.0, fw));
		// passages de skis : fines rainures qui serpentent, et neige un peu ramenée par plaques
		float ski = 0.0;
		if (dist < 90.0 && fw < 0.3) {
			float wav = (vnoise(p.xz / 24.0) - 0.5) * 7.0 + (vnoise(p.xz / 9.0 + 7.0) - 0.5) * 1.5, c0 = (across + wav) * 1.9, id0 = floor(c0), sf = abs(fract(c0) - 0.5) / 1.9, on = step(0.52, hash12(vec2(id0, 7.0))) * smoothstep(0.42, 0.58, vnoise(p.xz / 17.0 + id0 * 3.1));
			ski = on * (1.0 - smoothstep(0.035, 0.035 + max(0.05, fw), abs(sf - 0.10))) * (1.0 - smoothstep(35.0, 90.0, dist)) * (1.0 - smoothstep(0.1, 0.3, fw));
		}
		float worn = dist > 160.0 ? 0.0 : smoothstep(0.50, 0.68, vnoise(p.xz / vec2(6.5, 9.0) + 3.0) * 0.7 + vnoise(p.xz / 1.7) * 0.3) * (1.0 - smoothstep(60.0, 160.0, dist));
		cord *= 1.0 - 0.85 * max(ski, worn); vel *= 1.0 - 0.85 * max(ski, worn);
		alb *= mix(1.0, 0.99 - 0.095 * band - 0.07 * seam + (0.060 + 0.015 * g_beau) * cord + 0.022 * worn, dame) * (1.0 - vec3(0.13, 0.095, 0.05) * ski * dame);
		nw = normalize(n + vec3(-fall.y, 0.0, fall.x) * mix(cord * 0.10, vel * 0.16, g_beau) * max(0.45, smoothstep(0.08, 0.45, g_sun.y)) * dame);
	} else if (g_beau < 0.5) {
		// neige travaillée par le vent hors piste : crêtes fines couchées dans le même sens, puis grain, de près seulement
		float k = 1.0 - smoothstep(14.0, 80.0, dist);
		if (k > 0.0) {
			vec2 wq = vec2(p.x * 0.86 + p.z * 0.50, p.z * 0.86 - p.x * 0.50); wq += (vnoise(p.xz / 5.0) - 0.5) * vec2(1.0, 2.6);
			vec2 r0 = wq * vec2(0.42, 1.9); float w0 = vnoise(r0), w1 = vnoise(r0 + vec2(0.0, 0.30)), zone = smoothstep(0.35, 0.65, vnoise(p.xz / 14.0 + 21.0)), rg = 1.0 - abs(2.0 * w0 - 1.0);
			nw = normalize(n + vec3(-0.50, 0.0, 0.86) * (w0 - w1) * (0.10 + 0.34 * zone) * (1.0 + 0.7 * g_beau) * k);
			alb *= 1.0 + (0.045 * smoothstep(0.80, 0.93, rg) - 0.05 * smoothstep(0.55, 0.30, w0)) * zone * k;
		}
	}
	// Haute : relief fin de la neige (coussins, rides de vent, grain) ; des traces de la dameuse et des skis on ne garde que la marque, pas la teinte
	vec3 v = normalize(CAMERA_POSITION_WORLD - p);
	if (g_beau > 0.5) {
		vec3 dv = dame > 0.01 ? nw - n : vec3(0.0), nb = in_core ? normalize(mix(n0, n, max(0.22, max(smoothstep(0.0, 0.1, mog), smoothstep(0.03, 0.25, m.r))))) : n; float creux;
		vec2 pe = cr_relief(p.xz, dist * (0.0004 + 0.0009 * CR_ECHELLE) / max(abs(dot(n0, v)), 0.12), piste, v_ondes, creux) * (1.0 - 0.6 * smoothstep(0.0, 0.2, mog)) * (1.0 - 0.6 * marche);
		nw = normalize(nb + dv - vec3(pe.x, 0.0, pe.y)); alb = cr_blanc(creux, piste) * mix(vec3(1.0), alb / alb0, piste);
		if (mog > 0.0) alb *= mix(vec3(1.0), vec3(0.80, 0.88, 0.98), bshade * mog);
		// à l'ombre, la lumière du ciel est la même partout : c'est la teinte seule qui montre le relief, d'où un modelé plus appuyé ; la pente générale compte peu, sinon elle écrase le détail
		float cl = clair * (1.0 - 0.65 * v_couvert), mo = dot(nb.xz, normalize(g_sun.xz)) * 0.6 * (1.0 - net) - dot(pe, normalize(g_sun.xz)) * mix(3.2, 1.7, cl);      // cl : sous les arbres aussi
		mo /= 0.75 + 0.5 * abs(mo); alb *= mix(vec3(1.0 + 0.17 * mo) * vec3(1.0, 1.0 - 0.02 * mo, 1.0 - 0.06 * mo), cr_modele(mo), cl);
		alb *= teinte_bord(bd, bq.x, clair);
	}
#ifdef VIVE
	float remue = 0.0; vive_neige(p.xz, dist, normalize(g_sun.xz), nw, alb, remue);
#endif
	if (bq.z < 1.0 && bq.y > 0.5 && dist < 38.0) {      // boulettes de neige tombées de la coupe : beaucoup au pied, de moins en moins vers la piste
		float k = 1.0 - smoothstep(10.0, 38.0, dist), dens = 0.34 * (1.0 - smoothstep(0.0, 1.0, bq.z)) * smoothstep(0.30, 0.62, vnoise(p.xz / 1.1 + 5.0));
		for (float t = 0.0; t < 2.0; t += 1.0) {
			float sc = t < 0.5 ? 6.5 : 14.0; vec2 q = p.xz * sc + t * 13.7, c = floor(q); float h = hash12(c); if (h > dens) continue;
			float an = h * 91.0; vec2 ax = vec2(cos(an), sin(an)), o = q - c - 0.5 - (vec2(hash12(c + 3.1), hash12(c + 7.9)) - 0.5) * 0.4; o = vec2(dot(o, ax), dot(o, vec2(-ax.y, ax.x)) * 1.35);
			float ra = 0.15 + 0.17 * fract(h * 57.0), l = max(max(abs(o.x), abs(o.y)), (abs(o.x) + abs(o.y)) * 0.74) / ra, in_ = 1.0 - smoothstep(0.80, 1.05, l);      // petits blocs à pans coupés
			vec2 pn = abs(o.x) > abs(o.y) ? ax * sign(o.x) : vec2(-ax.y, ax.x) * sign(o.y); nw = normalize(nw + vec3(pn.x, 0.0, pn.y) * 0.75 * smoothstep(0.30, 0.60, l) * in_ * k); alb *= 1.0 + 0.05 * in_ * k;
		}
	}
	// en altitude, le vent fait courir des serpents de neige au ras du sol
	float gale = smoothstep(2380.0, 2900.0, p.y) * (1.0 - smoothstep(120.0, 260.0, dist));
	if (gale > 0.01) {
		vec2 q = vec2(dot(p.xz, vec2(-0.50, 0.86)), dot(p.xz, vec2(0.86, 0.50))); q.y += (vnoise(q / 13.0 - vec2(TIME * 0.35, 0.0)) - 0.5) * 3.4;
		float gust = smoothstep(0.42, 0.72, vnoise(vec2(q.x / 46.0 - TIME * 0.30, q.y / 11.0 + 3.0)));
		float snake = smoothstep(0.50, 0.86, vnoise(vec2(q.x / 7.5 - TIME * 1.75, q.y / 0.75)) * 0.65 + vnoise(vec2(q.x / 2.6 - TIME * 4.4, q.y / 0.34)) * 0.35);
		drift = gust * snake * gale * (1.0 - smoothstep(0.35, 0.60, slope));
		alb = mix(alb, vec3(0.93, 0.96, 1.0), drift * 0.45); nw = normalize(mix(nw, vec3(0.0, 1.0, 0.0), drift * 0.6));
	}
	if (dist < 16.0 && g_beau < 0.5) alb *= 1.0 + (vnoise(p.xz * 23.0) * 0.6 + hash12(floor(p.xz * 90.0)) * 0.4 - 0.5) * 0.075 * (1.0 - smoothstep(4.0, 16.0, dist));      // grain
	// bord du damage : bourrelet de neige repoussée par la dameuse, arête franche
	if (in_core && m.r > 0.10 && m.r < 0.52 && dist > 110.0 && dist < 400.0) {      // de loin seulement (de près, la vraie marche de neige) ; le bourrelet n'existe qu'entre ces deux valeurs
		vec2 cu = core_uv(p.xz); float ts = 1.2 / (2.0 * core_half);
		vec2 gr = vec2(texture(core_mask, cu + vec2(ts, 0.0)).r - texture(core_mask, cu - vec2(ts, 0.0)).r, texture(core_mask, cu + vec2(0.0, ts)).r - texture(core_mask, cu - vec2(0.0, ts)).r);
		float side = smoothstep(0.10, 0.22, m.r) * (1.0 - smoothstep(0.50, 0.52, m.r)) * (m.r < 0.36 ? -1.0 : 1.0);
		float gl = length(gr);
		if (gl > 0.02) nw = normalize(nw + vec3(gr.x, 0.0, gr.y) / gl * side * 0.42 * smoothstep(110.0, 180.0, dist) * (1.0 - smoothstep(180.0, 400.0, dist)));
	}
	// --- roche : facettes raides, strates horizontales
	float lim = in_core ? 0.325 : 0.235;
	float rs = slope + 0.10 * (id - 0.5), rock = (g_beau > 0.5 && !in_core ? smoothstep(lim - 0.012, lim + 0.012, rs - 0.035) : step(lim, rs)) * (1.0 - step(0.10, m.r)) * (1.0 - step(0.3, m.a));
	bool near_cliff = in_core && dist < 3300.0;
	if (near_cliff) rock *= step(lim + 0.24, slope);       // de près, les parois sont de vrais triangles (data/cliffs.bin) ; dessous, roche sombre dans les joints
	vec3 rc = mix(rock_dark, rock_light, id);
	float strata = fract((p.y + p.x * 0.12) / (in_core ? 6.5 : 60.0) + id * 0.3);
	rc *= 0.90 + 0.16 * step(0.42, strata);
	if (near_cliff || abs(mc - core_half) < 60.0) rock = 0.0;
	alb = mix(alb, rc, rock);
	nw = mix(nw, n, rock);
	// --- forêts lointaines et fond de vallée
	float forest = in_core ? m.g * smoothstep(2900.0, 3300.0, dist) : texture(mid_forest, (p.xz + mid_half) / (2.0 * mid_half)).r * (1.0 - smoothstep(mid_half - 600.0, mid_half, m8));
	if (!in_core) forest = max(forest, 0.10 * (1.0 - smoothstep(1100.0, 2600.0, mc - core_half)) * (1.0 - smoothstep(1700.0, 1950.0, p.y)));
	if (in_core) alb *= 1.0 - vec3(1.0, 0.86, 0.70) * v_bois * smoothstep(0.30, 0.70, m.g) * (1.0 - rock);      // sous-bois
	if (forest > 0.02) {
		// masses pleines à lisière déchiquetée, percées de clairières
		float e = vnoise(p.xz / 85.0) * 0.55 + vnoise(p.xz / 26.0) * 0.25 + mix(vnoise(p.xz / 4.0), 0.5, smoothstep(2500.0, 7000.0, dist)) * 0.20;
		// couloirs : la forêt s'ouvre dans les creux du vrai relief, le long de la pente
		float gully = in_core ? 0.0 : (H(p.xz + vec2(70.0, 0.0)) + H(p.xz - vec2(70.0, 0.0)) + H(p.xz + vec2(0.0, 70.0)) + H(p.xz - vec2(0.0, 70.0))) * 0.25 - p.y;
		forest *= 1.0 - 0.8 * smoothstep(1.5, 7.0, gully);
		float cover = smoothstep(0.38, 0.52, forest + (e - 0.5) * 0.75);
		if (!in_core) {      // juste après le dernier vrai sapin : la même forêt clairsemée, dessinée arbre par arbre
			float ring = 1.0 - smoothstep(1100.0, 2600.0, mc - core_half); vec2 tq = p.xz / 13.0, tc = floor(tq); float fwt = max(fwidth(tq.x), fwidth(tq.y)), th = hash12(tc), dens = (0.16 + 0.75 * forest) * smoothstep(0.30, 0.62, vnoise(p.xz / 120.0) + 0.35 * forest) * (1.0 - smoothstep(1650.0, 1950.0, p.y));
			float dot_ = step(th, dens) * (1.0 - smoothstep(0.13 + 0.10 * fract(th * 23.0), 0.17 + 0.10 * fract(th * 23.0) + max(0.06, fwt), length((fract(tq) - 0.5 - (vec2(fract(th * 57.0), fract(th * 91.0)) - 0.5) * 0.4) * vec2(1.0, 1.25))));
			cover = mix(cover, mix(dot_, dens * 0.22, smoothstep(0.25, 0.7, fwt)), ring);
		}
		alb = mix(alb, mix(vec3(0.042, 0.082, 0.085), vec3(0.055, 0.100, 0.098), step(0.5, vnoise(p.xz / 210.0))) * mix(vec3(1.0), vec3(1.12, 0.92, 0.70), g_beau) * (0.85 + 0.3 * id), cover * (1.0 - rock));
	}
	float line = 1000.0 + 250.0 * (low - 0.5) + 150.0 * max(0.0, n.z);
	float ground = in_core ? 0.0 : 1.0 - smoothstep(line - 90.0, line + 90.0, p.y + (id - 0.5) * 160.0);
	ground *= smoothstep(1800.0, 5200.0, mc - core_half);      // pas de terre nue au pied des pistes
	alb = mix(alb, mix(vec3(0.27, 0.28, 0.19), vec3(0.38, 0.35, 0.25), id), ground * (1.0 - forest * 0.7));

	ALBEDO = alb; EMISSION = vec3(0.30, 0.36, 0.48) * drift * 0.35 * (1.0 - rock);
	ROUGHNESS = mix(rough, 0.95, max(rock, ground)); AO = 1.0 - v_couvert * (0.18 - 0.12 * piste);
	SPECULAR = 0.0;
	v_sunlit = clair; v_soft = (1.0 - rock) * (1.0 - ground);
	float mk = mog * (1.0 - smoothstep(300.0, 420.0, dist));
	EMISSION *= mix(0.25, 1.0, v_sunlit);      // les serpents de neige ne s'allument qu'au soleil
	v_sunlit *= (1.0 - 0.62 * bshade * mk) * (1.0 - 0.60 * bd.w); v_sheen = v_soft * (1.0 - 0.85 * mk);      // le flanc est vraiment à l'ombre, sans voile brillant
	FOG = g_cloud_low.a > 0.01 ? air(p, CAMERA_POSITION_WORLD) : v_air;      // l'air seul varie lentement ; la mer de nuages se calcule au pixel
	// crépuscule : les plus hauts sommets restent embrasés quand la vallée est déjà bleue
	if (g_mood.z > 0.5) EMISSION += vec3(1.0, 0.30, 0.17) * 0.55 * smoothstep(2700.0, 4000.0, p.y) * smoothstep(-0.1, 0.6, dot(n, g_sun)) * (1.0 - 0.6 * rock);
	// crépuscule : la lueur des fenêtres se pose sur la neige autour des immeubles (tools/bake_glow.py)
	if (g_mood.z > 0.5 && in_core && dist < 1800.0) {
		EMISSION += vec3(1.0, 0.36, 0.07) * alb * 3.2 * texture(glow_map, core_uv(p.xz)).r * (1.0 - 0.75 * v_sunlit);
	}
	NORMAL = normalize((VIEW_MATRIX * vec4(nw, 0.0)).xyz);
	v_eclat = rock < 0.5 && drift < 0.3 && in_core ? cr_eclats(p, v, nw, dist, mix(60.0, 200.0, g_beau), g_sun, dFdx(p.xz), dFdy(p.xz), CR_ECHELLE) * (1.0 - 0.45 * piste) * (1.0 - smoothstep(0.1, 0.4, forest)) : vec3(0.0);
}
#endif

void light() {
	float nl = dot(NORMAL, LIGHT), w = 0.10 * v_soft, k = max(0.0, (nl + w) / (1.0 + w));
	vec3 l = LIGHT_COLOR * mix(vec3(1.0), g_soleil, v_soft) * ATTENUATION * v_sunlit;
#ifdef LEGER
	DIFFUSE_LIGHT += l * k / PI;
#else
	DIFFUSE_LIGHT += l * k * mix(vec3(1.0), vec3(0.86, 0.98, 1.16), v_soft * (1.0 - smoothstep(0.0, 0.5, nl))) / PI;      // la neige diffuse la lumière dans sa masse : le passage à l'ombre est un peu plus doux, et glacé
	// chemin de lumière sous le soleil, rasants qui s'allument à contre-jour, cristaux
	float f = 1.0 - max(dot(NORMAL, VIEW), 0.0), ct = max(dot(-VIEW, LIGHT), 0.0);
	SPECULAR_LIGHT += mix(l, LIGHT_COLOR * ATTENUATION * v_sunlit, 0.6) * v_soft * (k * pow(max(dot(NORMAL, normalize(VIEW + LIGHT)), 0.0), 14.0) * 0.12 * v_sheen + f * f * ct * ct * ct * 0.26) + l * smoothstep(0.0, 0.15, nl) * v_eclat * 2.6;      // le reflet garde l'or du soleil que la neige, elle, ne prend pas
#endif
}
