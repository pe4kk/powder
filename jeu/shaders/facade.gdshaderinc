// Façades, inclus par building.gdshader (murs et dessus de balcons), balcon.gdshader (BALCON) et relief.gdshader (RELIEF : l'épaisseur des murs proches, Reliefs).
// UV = mètres depuis le début de la façade et en hauteur ; UV2 = (numéro de façade = bâtiment * 32 + côté, nombre de travées) ; CUSTOM0 = (longueur, abscisse du faîte, sa hauteur, pente du toit).
// Tout tirage passe par hachi(), le même calcul entier que Reliefs.hachi : le relief tombe exactement sur les fenêtres dessinées. COLOR.a = genre (Station.GENRES) :
// 0 immeuble moderne (bardage sombre, grandes baies), 0,4 village (socle de pierre, crépi, volets), 0,7 chalet (pierre et bois), 1 boiserie en relief (balcons ; blanc : la neige posée dessus), 0,95 neige de toit, 0,9 uni, 0,85 glace.
#include "res://shaders/air.gdshaderinc"
varying vec4 v_air;
uniform float flat_deck = 1.0;      // balcons dessinés à plat (au loin) ; près des pistes, ils sont en relief (Station._balconies)
uniform sampler2D bardage : filter_linear_mipmap_anisotropic, repeat_enable;      // matières (tools/make_murs.py) : rouge et vert la pente, bleu la clarté ; lues en Haute seulement
uniform sampler2D planches : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D pierre : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D crepi : filter_linear_mipmap_anisotropic, repeat_enable;
global uniform vec3 g_mood;
#define MUR
#define SOL
varying vec3 v_sol;      // correction du soleil : la neige posée est du même blanc que le sol (cristal.gdshaderinc)
varying float v_mat;
global uniform vec3 g_soleil;
const vec3 BLANC = vec3(0.61, 0.665, 0.73);
#include "res://shaders/ombre.gdshaderinc"
global uniform float g_beau;          // 1 en qualité Haute
global uniform vec3 g_eye;
uniform float relief = 0.0;          // portée du relief, en mètres (0 : aucun) ; il s'aplatit peu à peu sur le mur avant cette distance
varying vec2 v_w;
varying flat vec2 v_b;      // constant par façade : interpolé, le tirage des vitres grésillait
varying flat vec4 v_f;
varying flat float v_genre;
varying flat vec3 v_n;
float epais(vec2 w) { return relief > 0.0 ? 1.0 - smoothstep(relief * 0.62, relief * 0.97, distance(w, g_eye.xz)) : 0.0; }
void vertex() {
	v_b = UV2; v_f = CUSTOM0; v_genre = COLOR.a; v_n = (MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz;
#ifdef RELIEF
	VERTEX -= CUSTOM1.xyz * 0.92 * (1.0 - epais((MODEL_MATRIX * vec4(VERTEX, 1.0)).xz));
#endif
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; v_w = w.xz; if (!IN_SHADOW_PASS) { v_air = air_objet(w, CAMERA_POSITION_WORLD); v_sunlit = au_soleil(w); }
}
float hachi(int x, int y, int z, int k) { uint h = uint(x) * 73856093u ^ uint(y) * 19349663u ^ uint(z) * 83492791u ^ uint(k) * 2654435761u; h ^= h >> 13u; h *= 1274126177u; h ^= h >> 16u; return float(h & 65535u) / 65535.0; }
float h2_(float x) { return fract(x * 17.31); }
float toit(float x) { return v_f.z - v_f.w * abs(x - v_f.y); }      // hauteur du toit au-dessus de cette façade
// 1 dans le rectangle |x| < hx, y0 < y < y1 ; a : un pixel, en mètres
float cadre(vec2 p, float hx, float y0, float y1, vec2 a) { return smoothstep(hx + a.x, hx - a.x, abs(p.x)) * smoothstep(y0 - a.y, y0 + a.y, p.y) * smoothstep(y1 + a.y, y1 - a.y, p.y); }
void fragment() {
	vec3 c = COLOR.rgb; vec2 dx = dFdx(UV), dy = dFdy(UV), a = max(fwidth(UV), vec2(0.001)) * 0.7; float px = max(a.x, a.y), near = (1.0 - smoothstep(0.02, 0.10, px)) * g_beau;
	vec3 up = vec3(0.0, 1.0, 0.0), tw = vec3(-v_n.z, 0.0, v_n.x), alb; vec2 k = vec2(0.0); float lisse = 0.0, blanc = 0.0;
#ifdef BALCON
	if (v_b.x > 0.5 && g_beau > 0.5 && px < 0.05 && !IN_SHADOW_PASS && UV.y > 0.24 && UV.y < 0.96 && fract(UV.x / 0.16) > 0.52) discard;      // barreaux
#endif
	if (v_genre > 0.8 && v_genre < 0.97) { alb = c; blanc = step(0.93, v_genre); lisse = v_genre < 0.87 ? 0.9 : 0.0; }      // neige de toit, uni, glace
	else if (v_genre > 0.9) {      // boiseries : planches debout, neige
		blanc = step(0.6, c.b); alb = c;
		if (blanc > 0.5) alb = BLANC;
		else if (g_beau > 0.5) { vec3 t = textureGrad(planches, UV / 1.4, dx / 1.4, dy / 1.4).rgb; alb *= t.b * 2.0; k = (t.rg * 2.0 - 1.0) * vec2(1.0, -1.0) * 0.8 * near * step(abs(v_n.y), 0.5); }
		else alb *= 0.90 + 0.10 * step(0.5, fract(UV.x * 4.0));
	} else {
		int fac = int(v_b.x + 0.5), bat = fac / 32; float style = hachi(bat, 1, 0, 1), tir = hachi(bat, 2, 0, 1), graine = fract(float(bat) * 0.377), mod_ = step(v_genre, 0.2), vil = step(0.2, v_genre) * step(v_genre, 0.55), cha = 1.0 - mod_ - vil;
		float larg = v_f.x / max(v_b.y, 1.0); vec2 g = vec2(UV.x / larg, UV.y / 2.9), id = floor(g), p = vec2((fract(g.x) - 0.5) * larg, fract(g.y) * 2.9); int ix = int(id.x), iy = int(id.y);      // travée et étage ; p en mètres dans la case ; les travées remplissent la façade
		float ok = step(0.0, UV.y) * step(0.0, id.x) * step(id.x, v_b.y - 0.5), fade = 1.0 - smoothstep(0.35, 1.0, px), hb = hachi(ix, iy, fac, 3), h = hachi(ix, iy, fac, 4), haut = step(0.5, id.y);
		// fenêtres : grandes baies (moderne), porte-fenêtre ou fenêtre à volets (village, chalet)
		int lg = style < 0.4 ? 2 : (style < 0.7 ? 3 : 5), dec = style < 0.55 ? (iy % 2) * (lg / 2) : 0;
		float balcon = haut * step(hachi((ix + dec) / lg, iy, fac, 5), mix(0.45, 0.8, fract(style * 7.0))), porte = max(mod_ * haut, balcon), hx = mix(mix(0.56, 0.62, vil), larg * 0.5 - 0.24, mod_), y0 = mix(0.92, mix(0.16, 0.26, mod_), porte), y1 = mix(2.12, 2.36, mod_);
		ok *= step(mix(0.12, 0.05, mod_), hb); float avec = step(hx * 4.0 + 0.16, larg), dem = mix(hx + 0.2, hx * 2.0 + 0.08, avec * (1.0 - mod_)), xc = UV.x - p.x; ok *= step(id.y * 2.9 + y1 + 0.45, min(toit(xc - dem), toit(xc + dem)));      // pas de fenêtre coupée par le toit
		vec2 q = p; vec3 vt = vec3(0.0, 0.0, 1.0);
		if (near > 0.0) { float creux = 0.17 * near * (1.0 - (1.0 - flat_deck) * epais(v_w)); vec3 vw = (INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz; vt = vec3(dot(vw, tw), vw.y, max(dot(vw, v_n), 0.12)); q -= vt.xy / vt.z * creux; }      // la vitre est 17 cm derrière le mur ; de près, c'est le mur qui prend de l'épaisseur
		float trou = cadre(p, hx, y0, y1, a) * ok, fond = cadre(q, hx, y0, y1, a), vitre = trou * cadre(q, hx - 0.07, y0 + 0.08, y1 - 0.07, a);
		float mont = mix(abs(q.x), abs(abs(q.x) - hx * 0.33), mod_); vitre *= smoothstep(0.030 - a.x, 0.030 + a.x, mont); vitre *= 1.0 - (1.0 - mod_) * (1.0 - porte) * smoothstep(0.022 + a.y, 0.022 - a.y, abs(q.y - mix(y0, y1, 0.58)));      // montants, petit bois
		float volet = (1.0 - mod_) * avec * ok * cadre(vec2(abs(p.x) - hx * 1.5 - 0.05, p.y), hx * 0.5, y0 - 0.03, y1 + 0.03, a), tour = (1.0 - mod_) * cadre(p, hx + 0.11, y0 - 0.12, y1 + 0.15, a) * ok * (1.0 - trou);
		// matière du mur
		float hp = mix(mix(tir < 0.45 ? 0.8 : 2.9, 2.9, vil), 0.75, mod_), socle = step(UV.y, hp), dalle = mod_ * haut * step(p.y, 0.24);
		float bois_haut = max(cha, max(mod_, vil * step(0.4, tir) * step(v_f.z - 4.6 - v_f.w * v_f.x * 0.25, UV.y))); vec3 bois = mix(c, vec3(0.235, 0.135, 0.080), vil), mur = mix(c, bois, bois_haut), pie = mix(vec3(0.33, 0.305, 0.275), vec3(0.36, 0.355, 0.345), mod_), cadreb = mix(vec3(0.20, 0.115, 0.065), c * 0.55, 0.3);
		mur = mix(mur, vec3(0.27, 0.262, 0.25), dalle); mur = mix(mur, pie, socle);
		vec3 volc = tir < 0.35 ? vec3(0.17, 0.095, 0.055) : (tir < 0.6 ? vec3(0.075, 0.12, 0.085) : (tir < 0.8 ? vec3(0.24, 0.055, 0.040) : vec3(0.27, 0.19, 0.12)));
		if (g_beau > 0.5) {
			vec3 t; float f = 0.0; vec2 u = UV + graine * 37.0;
			if (volet + tour > 0.5) { t = textureGrad(planches, u / 1.1, dx / 1.1, dy / 1.1).rgb; f = 0.7; }
			else if (socle * (1.0 - mod_) > 0.5) { t = textureGrad(pierre, u / 2.3, dx / 2.3, dy / 2.3).rgb; f = 1.5; }
			else if (max(dalle, max(socle, 1.0 - bois_haut)) > 0.5) { t = textureGrad(crepi, u / 2.6, dx / 2.6, dy / 2.6).rgb; f = 0.8; }
			else if (style < 0.5 && mod_ < 0.5) { t = textureGrad(planches, u / 1.9, dx / 1.9, dy / 1.9).rgb; f = 0.9; }
			else { t = textureGrad(bardage, u * vec2(1.0, -1.0) / 1.57, dx * vec2(1.0, -1.0) / 1.57, dy * vec2(1.0, -1.0) / 1.57).rgb; f = 1.0; }
			k = (t.rg * 2.0 - 1.0) * vec2(1.0, -1.0) * f * (1.0 - smoothstep(0.01, 0.06, px)); mur *= t.b * 2.0; volc *= t.b * 2.0; if (tour > 0.5) cadreb *= t.b * 2.0;
			float usure = air_noise(u * vec2(0.55, 0.16)), coule = smoothstep(0.35, 0.9, air_noise(vec2(u.x * 3.1, u.y * 0.35))) * smoothstep(1.2, 2.8, p.y + 1.6 * haut);      // le bois grise au soleil, l'eau coule sous les appuis
			mur *= 0.86 + 0.28 * usure; mur = mix(mur, vec3(dot(mur, vec3(0.35, 0.45, 0.20))) * vec3(1.03, 1.0, 0.96), bois_haut * (1.0 - socle) * 0.26 * usure); mur *= 1.0 - 0.13 * coule;
		} else if (px < 0.12) mur *= 1.0 - 0.13 * bois_haut * (1.0 - socle) * step(0.5, fract(UV.y * 2.5));
		// derrière la vitre
		vec3 verre = mix(vec3(0.035, 0.05, 0.07), vec3(0.10, 0.13, 0.16), h * h); float on = step(mix(0.985, 0.62, g_mood.z), h), hb2 = hachi(ix, iy, fac, 6), rid = step(0.45, hb2) * smoothstep(hx * 0.52 - a.x, hx * 0.52 + a.x, abs(q.x + (hb2 - 0.7) * 0.3 * hx));
		verre = mix(verre, vec3(0.30, 0.28, 0.25) * (0.75 + 0.25 * sin(q.x * 55.0) * near), rid * 0.55);
		vec3 lampe = mix(vec3(1.0, 0.27, 0.05), vec3(1.0, 0.50, 0.17), hb2) * mix(0.6, 2.4, hb2 * hb2) * (1.0 - 0.55 * step(p.y, 0.9 + fract(hb2 * 7.3)) * step(0.6, fract(hb2 * 13.1))) * (1.0 - 0.35 * rid);      // lampes chaudes ou claires, rideaux, meubles
		vec3 piece = vec3(1.0);
		if (g_beau > 0.5 && near > 0.0 && vitre > 0.01) {      // une vraie pièce derrière la vitre : murs, plafond, sol, un meuble, un cadre, une lampe ; elle se décale quand on passe
			vec3 rd = vec3(-vt.xy / vt.z, -1.0); rd.xy += step(abs(rd.xy), vec2(1e-3)) * 1e-3; float hp2 = 2.62, tx = (sign(rd.x) * larg * 0.5 - q.x) / rd.x, ty = ((rd.y > 0.0 ? hp2 : 0.02) - q.y) / rd.y, tz = 3.4, t = min(min(tx, ty), tz); vec3 s = vec3(q, 0.0) + rd * t, teinte = mix(vec3(0.78, 0.66, 0.50), mix(vec3(0.62, 0.40, 0.24), vec3(0.72, 0.70, 0.64), hb2), step(0.4, hb));
			vec3 pc = t == tz ? teinte : (t == tx ? teinte * 0.82 : (rd.y > 0.0 ? vec3(0.86, 0.82, 0.74) : vec3(0.36, 0.22, 0.12)));
			if (t == tz) { float x = s.x - (hb2 - 0.5) * larg * 0.5; pc = mix(pc, vec3(0.20, 0.11, 0.06), step(abs(x), 0.62) * step(s.y, 0.5 + 1.4 * step(0.6, h2_(hb2)))); pc = mix(pc, vec3(0.16, 0.22, 0.26), step(abs(x + 0.2), 0.30) * step(abs(s.y - 1.62), 0.20) * step(h2_(hb2), 0.6)); }
			vec3 lp = vec3((hb - 0.5) * larg * 0.6, 1.75, -1.9) - s; piece = mix(vec3(1.0), pc * mix(1.1 * exp(-0.42 * t), 0.45 + 2.3 / (1.0 + dot(lp, lp) * 0.9), on), near);
			verre = mix(verre, pc * 0.16 * exp(-0.55 * t), 0.75 * near * (1.0 - on)); lampe *= piece;
		}
		verre = mix(verre, vec3(0.5, 0.275, 0.10) * piece, on * mix(mix(0.30, 0.75, near), 0.8, g_mood.z)); EMISSION = lampe * on * vitre * fade * (0.12 + 0.30 * (1.0 - v_sunlit) + 0.9 * g_mood.z);
		if (g_beau > 0.5) {      // reflet : la montagne d'en face, puis le ciel ; chaque vitre un rien de travers
			vec3 r = (INV_VIEW_MATRIX * vec4(reflect(-VIEW, NORMAL), 0.0)).xyz; r.y += (hb - 0.5) * 0.10; float fz = 0.10 + 0.90 * pow(1.0 - clamp(dot(VIEW, NORMAL), 0.0, 1.0), 4.0);
			vec3 ciel = mix(g_far.rgb, g_haze.rgb * 0.75, smoothstep(0.0, 0.45, r.y + (air_noise(UV * 0.45) - 0.5) * 0.10)); ciel = mix(g_haze.rgb * 0.28, ciel, smoothstep(-0.04, 0.03, r.y + (air_noise(vec2(UV.x * 0.7, h * 9.0)) - 0.5) * 0.16));
			verre = mix(verre, ciel, fz * (1.0 - 0.6 * on));
		}
		float balc = flat_deck * balcon * ok * step(p.y, 1.1);      // garde-corps dessinés, au loin
		alb = mix(mur, cadreb, tour); alb = mix(alb, volc, volet); alb = mix(alb, mix(mix(cadreb, mur, mod_) * 0.55, cadreb * 1.15, fond), trou); alb = mix(alb, verre, vitre); alb = mix(alb, bois * 0.9, balc); lisse = vitre * (1.0 - balc); k *= 1.0 - trou;
		if (g_beau > 0.5) {
			alb *= 1.0 - 0.45 * trou * smoothstep(y1 - 0.45, y1, p.y) * near; alb *= 1.0 - 0.35 * (1.0 - trou) * smoothstep(0.10, 0.0, abs(p.x) - hx - 0.11 - hx * (1.0 - mod_)) * smoothstep(0.10, 0.0, y0 - 0.12 - p.y) * smoothstep(y0, y0 - 0.12, p.y) * ok * near;      // ombre du linteau, dessous de l'appui
			float bord = 0.03 + 0.06 * air_noise(vec2(UV.x * 2.3, id.y * 5.0 + graine * 60.0)), ns = cadre(p, hx + 0.08, y0 - 0.02, y0 + bord, a) * ok * (1.0 - porte), pied = 0.06 + 0.30 * air_noise(vec2(UV.x * 0.42 + graine * 40.0, 3.0)) + 0.08 * air_noise(vec2(UV.x * 2.7, 9.0));
			ns = max(ns, smoothstep(pied + 0.05, pied - 0.05, UV.y) * step(0.0, UV.y)); alb = mix(alb, BLANC, ns); blanc = ns; lisse *= 1.0 - ns; EMISSION *= 1.0 - ns; k *= 1.0 - ns;      // neige sur les appuis et au pied du mur
			alb *= mix(0.74, 1.0, smoothstep(-0.2, 2.2, UV.y) + ns * 0.5);                                               // le sol masque une part du ciel
		}
		vec3 moy = mix(mix(mix(c, bois, bois_haut), pie, socle), vec3(0.08, 0.095, 0.115), (0.16 + 0.38 * mod_) * step(UV.y, toit(UV.x) - 1.2)); alb = mix(moy, alb, fade); lisse *= fade;
		alb *= 1.0 - 0.45 * smoothstep(-2.6, -0.8, UV.y - toit(UV.x));                         // ombre sous l'avant-toit
	}
	v_sol = mix(vec3(1.0), g_soleil, blanc); v_mat = 1.0;
	if (blanc > 0.5 && (v_genre > 0.8)) {      // neige en relief : modelé rond, creux bleutés, grain ; jamais un aplat à facettes
		alb = BLANC; if (g_beau > 0.5) { vec2 u = v_w; vec3 o = air_noise_d(u * 1.6), p = air_noise_d(mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8)) * u * 7.0 + 3.0); float w = clamp(px * 14.0, 0.0, 1.0);
			alb *= mix(vec3(1.0), vec3(0.84, 0.92, 1.0), clamp(0.75 - o.x * 0.7 - p.x * 0.3 * (1.0 - w) * smoothstep(0.35, 0.85, v_n.y), 0.0, 1.0)); vec2 s = (o.yz * 0.10 + p.yz * 0.045 * (1.0 - w) + (near > 0.0 ? air_noise_d(u * 24.0).yz * 0.03 * near : vec2(0.0))) * smoothstep(0.35, 0.85, v_n.y);
			NORMAL = normalize(NORMAL - (VIEW_MATRIX * vec4(s.x, 0.0, s.y, 0.0)).xyz); }
	} else if (near > 0.0) NORMAL = normalize((VIEW_MATRIX * vec4(normalize(v_n - (tw * k.x + up * k.y) * (1.0 - lisse)), 0.0)).xyz);
	ALBEDO = alb; ROUGHNESS = mix(0.92, 0.12, lisse); SPECULAR = mix(0.12, 0.5, lisse);      // bois et crépi mats : à contre-soleil, ils ne blanchissent pas
	FOG = v_air;
}
