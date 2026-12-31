// Arbres réalistes de près (qualité Haute) : branches scannées sur cartes pliées, neige en coussins posés dessus (tools/make_arbres.py).
// COLOR.a : 0,30 neige posée sur un rameau et 0,38 neige au pied du tronc (Ultra), 0 écorce, 0,5 mélèze, 0,8 coussin de neige (seulement de près ; 0,72 au bord de sa maille), 1 aiguilles.
// Relève des niveaux, comme sapin.gdshader : branche par branche entre « près », « moyen » et « tuile » (r_in, r_out), étalée sur 10 m ; arbre par arbre, en fondu, vers les images de loin (r_loin).
// Variantes choisies par Arbres.matieres : PRES (aiguilles en relief), FONDU (s'efface entre l'œil et le skieur), RELAIS (niveau « tuile »), SEUL (aucun arbre détaillé à côté).
shader_type spatial;
render_mode cull_disabled, alpha_to_coverage;
//DEFINIR
#include "res://shaders/carte.gdshaderinc"
#include "res://shaders/air.gdshaderinc"
#include "res://shaders/arbre.gdshaderinc"
uniform vec3 g_mood;
global uniform vec3 g_eye;
uniform sampler2D sun_core : filter_linear, repeat_disable;
uniform sampler2D t_col : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D t_nor : filter_linear_mipmap, repeat_disable;
uniform sampler2D t_aig : filter_linear_mipmap_anisotropic, repeat_enable;      // Ultra : aiguilles une par une, vues de près (tools/make_aiguilles.py)
uniform sampler2D t_nei : filter_linear_mipmap, repeat_disable;      // neige : pente x, y, épaisseur dans alpha
uniform sampler2D t_eco : source_color, filter_linear_mipmap, repeat_enable;
uniform float r_in = 0.0;
uniform float r_out = 0.0;
uniform float shadow_all = 0.0;
uniform float r_ombre = 1e6;
uniform float r_loin = 120.0;
uniform int essence = -1;       // réglage « Sapins » : une seule essence partout (-1 : mêlées)
uniform vec3 eye;
#ifdef FONDU
#include "res://shaders/branches.gdshaderinc"
#endif
uniform vec3 focus;
varying flat float v_loin;
#ifdef CUISSON
uniform int cuit = 0;
#endif
varying flat vec4 v_air;
varying flat vec4 v_arbre;      // soleil, clarté, tirage, essence
varying float v_tas;            // neige : seuil au-dessus duquel elle se voit (épaisseur lue dans t_nei)
varying float v_sol;            // tronc : hauteur au-dessus de la neige, en mètres
varying flat vec2 v_show;
varying float v_h;
varying vec3 v_n;
varying float v_blanc; varying float v_bout;
varying flat float v_pin;
void vertex() {
	v_pin = (essence >= 0 ? essence == 2 : INSTANCE_CUSTOM.r >= 0.0 && INSTANCE_CUSTOM.a < 0.0) ? 1.0 : 0.0; v_h = COLOR.b * 0.96 + 0.02; vec3 o = MODEL_MATRIX[3].xyz; float d = distance(o.xz, g_eye.xz), t = fract(o.x * 0.37 + o.z * 0.61); vec2 off = (MODEL_MATRIX * vec4(VERTEX.x, 0.0, VERTEX.z, 0.0)).xz;
	v_tas = arbre_seuil(COLOR.g, t, off / max(length(off), 0.3));
	if (v_pin > 0.5) v_tas = 0.74 - 0.62 * COLOR.g - (fract(t * 7.13) - 0.5) * 0.22;      // pin : neige peinte sur les aiguilles (image t_nor, bleu), sans coussin
#ifndef PRES
	v_tas -= 0.10 * (1.0 - plaques);      // Ultra : autant de neige à mi-distance que de près
#endif
	float frais = air_frais(); v_tas -= 0.30 * frais;
	if (abs(COLOR.a - 0.76) < 0.1) VERTEX.y += 0.05 * frais / length(MODEL_MATRIX[1].xyz);      // coussins plus épais
	v_sol = VERTEX.y * length(MODEL_MATRIX[1].xyz) - 0.4;
#ifdef CUISSON
	v_sol = VERTEX.y * 16.0 - 0.4;
#endif
#ifndef JEUNE
	VERTEX.y += dot(INSTANCE_CUSTOM.gb, off) / length(MODEL_MATRIX[1].xyz) * (1.0 - smoothstep(0.02, 0.10, VERTEX.y));
#endif
#ifdef FONDU
	VERTEX = branches(MODEL_MATRIX, VERTEX);
#endif
	v_show = vec2(r_in > 0.0 ? smoothstep(r_in - 5.0, r_in + 5.0, d) : 1.0, r_out > 0.0 ? smoothstep(r_out - 5.0, r_out + 5.0, d) : 0.0);
	if (IN_SHADOW_PASS) v_show = vec2(shadow_all > 0.5 ? 1.0 : step(0.5, v_show.x), max(step(0.5, v_show.y), smoothstep(r_ombre - 4.0, r_ombre + 4.0, d)));      // l'ombre aussi passe branche par branche aux triangles pleins (Arbres.OMBRE)
#ifndef SEUL
	if (v_h >= v_show.x || v_h < v_show.y) VERTEX = vec3(0.0);
#endif
#ifdef PRES
	if (IN_SHADOW_PASS && (abs(COLOR.a - 0.76) < 0.1 || abs(COLOR.a - 0.34) < 0.06)) VERTEX = vec3(0.0);      // coussin de neige : sa branche fait déjà l'ombre
#endif
#ifdef RELAIS
	v_loin = arbre_relais(d, r_loin, t); if (v_loin >= 1.0) VERTEX = vec3(0.0);
#endif
	if (!IN_SHADOW_PASS) {
		v_n = normalize(MODEL_NORMAL_MATRIX * NORMAL); v_air = air_objet(o, CAMERA_POSITION_WORLD);
		v_arbre = vec4(smoothstep(0.31, 0.85, dot(textureLod(sun_core, core_uv(o.xz), 0.0).rgb, g_mood)), abs(INSTANCE_CUSTOM.r), t, 0.0);
	}
}
#define AIG(u) vec2(-(u).y * 14.0, (u).x * 28.0)      // la tuile fait 0,5 m, une branche 3,5 m environ
void fragment() {
#ifdef FONDU
	{ vec3 w = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz - eye, d = focus - eye; float l = length(d); d /= l; float a = dot(w, d); if (!IN_SHADOW_PASS && a < l + 0.4 && v_h < 1.02 * (1.0 - smoothstep(0.9, 2.1, length(w - d * a)))) discard; }
#endif
#ifdef RELAIS
	if (v_loin > arbre_grain(FRAGCOORD.xy)) discard;
#endif
	vec3 n = normalize(v_n), c, c0 = vec3(0.0); float s = 0.0, occ = COLOR.r, dessous = 0.0, creux = 1.0;
#ifndef JEUNE
	if (abs(COLOR.a - 0.30) < 0.02) {      // Ultra : la neige d'un rameau. Son bord est celui des aiguilles, épaissi : des doigts, jamais une plaque
		vec2 ux = dFdx(UV) * vec2(4096.0, 2048.0), uy = dFdy(UV) * vec2(4096.0, 2048.0), e = vec2(1.0 / 4096.0, 1.0 / 2048.0) * 11.0; float lod = max(0.5 * log2(max(dot(ux, ux), dot(uy, uy))) + 0.6, 3.3), pr = 1.0 - smoothstep(9.0, 20.0, -VERTEX.z);
		vec3 w = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz; vec3 b = pr > 0.0 ? air_noise_d((w.xz + w.y * vec2(0.6, 0.4)) * 9.0) : vec3(0.5, 0.0, 0.0), bp = air_noise_d((w.xz + w.y * vec2(0.8, 0.5)) * 3.4);      // bp : la neige tient en paquets de 30 cm, séparés par des creux
		float fin = texture(t_col, UV).a, f0 = textureLod(t_col, UV, lod).a, fu = textureLod(t_col, UV + vec2(e.x, 0.0), lod).a - textureLod(t_col, UV - vec2(e.x, 0.0), lod).a, fv = textureLod(t_col, UV + vec2(0.0, e.y), lod).a - textureLod(t_col, UV - vec2(0.0, e.y), lod).a;
		float kd = 1.0 - smoothstep(6.0, 15.0, -VERTEX.z); vec4 ai = kd > 0.0 ? texture(t_aig, AIG(UV)) : vec4(0.5);
		float cov = f0 * 1.15 + 0.30 * (fin - 0.6) * pr + 0.75 * (texture(t_nei, UV).a - v_tas) + (b.x - 0.5) * 0.42 + (bp.x - 0.53) * 1.15 - (ai.g - 0.62) * 0.85 * kd; s = 1.0; c = vec3(1.0); ALPHA = smoothstep(0.42, 0.66, cov);
		vec3 dx = dFdx(w), dy = dFdy(w), T = normalize(dx * uy.y - dy * ux.y + 1e-6), B = normalize(dy * ux.x - dx * uy.x + 1e-6); float sens = sign(ux.x * uy.y - ux.y * uy.x);
		vec4 ne = texture(t_nei, UV); vec2 q = vec2(fu, fv) * 2.6 + (ne.rg - 0.5) * 2.2; n -= (T * q.x + B * q.y) * sens + vec3(bp.y, 0.0, bp.z) * 0.75; if (pr > 0.0) { vec3 b2 = air_noise_d((w.xz * 1.2 + w.y * vec2(0.5, 0.8)) * 27.0); n -= vec3(b.y, 0.0, b.z) * 0.38 * pr + vec3(b2.y, 0.0, b2.z) * 0.30 * pr; } n = normalize(n); if (kd > 0.0) { vec3 b3 = air_noise_d((w.xz + w.y * vec2(0.7, 0.9)) * 85.0); n = normalize(n - vec3(b3.y, 0.0, b3.z) * 0.30 * kd); }
		float vu = smoothstep(-0.10, 0.95, n.y) * mix(0.50, 1.0, smoothstep(0.45, 1.30, cov)) * mix(0.55, 1.0, occ) * mix(0.72, 1.0, smoothstep(0.25, 0.65, bp.x)); c = mix(vec3(0.34, 0.43, 0.60), vec3(1.05), vu);      // part du ciel que voit chaque bosse : à l'ombre, c'est elle seule qui donne le volume
	} else if (abs(COLOR.a - 0.38) < 0.02) {      // neige au pied du tronc
		vec3 w = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz; float p1 = 1.0 - smoothstep(8.0, 22.0, -VERTEX.z), p2 = 1.0 - smoothstep(3.0, 9.0, -VERTEX.z); vec3 b1 = air_noise_d((w.xz + w.y * vec2(0.6, 0.4)) * 7.0), b2 = air_noise_d((w.xz + w.y * vec2(0.5, 0.7)) * 34.0);
		n = normalize(n - vec3(b1.y, 0.0, b1.z) * 0.30 * p1 - vec3(b2.y, 0.0, b2.z) * 0.24 * p2); vec3 b3 = air_noise_d(w.xz * 62.0 + w.y * 40.0); n = normalize(n - vec3(b3.y, 0.0, b3.z) * 0.30 * p2); c = vec3(1.0 + (b3.x - 0.5) * 0.10 * p2); s = 1.0; c *= 1.0 - clamp(dot((b1.yz * 0.10 * p1 + b2.yz * 0.10 * p2 + b3.yz * 0.05 * p2), vec2(0.86, 0.50)), -0.10, 0.20) * vec3(1.2, 1.0, 0.7); float ronge = UV.x * 1.6 + (b1.x - 0.5) * 0.55 + (b2.x - 0.5) * 0.60 * p1; creux = mix(0.62, 1.0, smoothstep(-0.25, 0.80, n.y)) * mix(0.80, 1.0, smoothstep(0.10, 0.70, ronge)); ALPHA = smoothstep(0.12, 0.42, ronge);      // bord rongé par les aiguilles
	} else
#endif
	if (COLOR.a > 0.25) {
		vec3 g = normalize(cross(dFdx(VERTEX), dFdy(VERTEX))); float face = dot(g, VIEW); g *= sign(face); dessous = step(dot(g, (VIEW_MATRIX * vec4(n, 0.0)).xyz), -0.08) * step(0.001, COLOR.g) * (1.0 - v_pin) * 0.15;      // branche vue par-dessous : la neige est de l'autre côté, mais on la devine entre les aiguilles ; cachée tout à fait, le haut des sapins devenait noir
		bool cou = abs(COLOR.a - 0.8) < 0.1; vec4 t = cou ? vec4(0.0, 0.0, 0.0, 1.0) : texture(t_col, UV); vec3 nei = COLOR.g < 0.001 ? vec3(0.0) : v_pin > 0.5 ? vec3(texture(t_nor, UV).b, 0.5, 0.5) : texture(t_nei, UV).arg;      // chaque triangle ne lit que ce qui lui sert
		 vec2 ux = dFdx(UV) * vec2(4096.0, 2048.0), uy = dFdy(UV) * vec2(4096.0, 2048.0);
		float nu = step(COLOR.a, 0.6), a = t.a * (1.0 + (0.42 - 0.06 * v_pin) * max(0.0, 0.5 * log2(max(dot(ux, ux), dot(uy, uy)))));      // de loin, l'image réduite perd ses aiguilles fines : on les lui rend
		vec3 bosse = vec3(0.5, 0.0, 0.0); float loupe = 0.0;
#ifdef PRES
		vec3 w = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz; if (cou) { loupe = 1.0 - smoothstep(9.0, 16.0, -VERTEX.z); if (loupe > 0.0) bosse = air_noise_d((w.xz + w.y * vec2(0.6, 0.4)) * 6.0); }      // de tout près, le coussin a des creux et des bosses : sans eux, une plaque lisse
#endif
		float bord = cou ? max(0.8 - COLOR.a, 0.0) * 12.5 : 0.0, e = (nei.r - v_tas + 0.13 * v_pin * (1.0 - plaques) - 0.15 * nu - 0.9 * bord * bord * bord + (bosse.x - 0.5) * (0.34 + 0.40 * air_frais()) * loupe) * step(0.001, COLOR.g) * step(0.08, nei.r); s = smoothstep(0.0, 0.10 + 0.06 * v_pin, e); e = clamp(e / (cou ? 0.42 : 0.30), 0.0, 1.0);
#ifdef PRES
		vec3 dx = dFdx(w), dy = dFdy(w), T = normalize(dx * uy.y - dy * ux.y + 1e-6), B = normalize(dy * ux.x - dx * uy.x + 1e-6); float sens = sign(ux.x * uy.y - ux.y * uy.x);
		vec2 pente = (nei.gb - 0.5) * (cou ? 5.0 : 5.5) * (1.0 - e) / sqrt(e * (2.0 - e) + 0.04);      // coussin arrondi : la pente de son épaisseur
		if (cou) {
			a = s * smoothstep(0.03, 0.16, abs(face)) * smoothstep(1.8, 3.2, -VERTEX.z); s = 1.0; creux = mix(0.74, 1.0, smoothstep(0.0, 0.55, e)) * (1.0 - 1.5 * dessous); dessous = 0.0;
			vec2 r = bosse.yz * (0.8 + 0.5 * air_frais()) * loupe; if (a > 0.05 && VERTEX.z > -8.0) r += air_noise_d((w.xz * 1.3 + w.y * vec2(0.5, 0.7)) * 31.0).yz * 0.22 * (1.0 - smoothstep(4.0, 8.0, -VERTEX.z));
			n = normalize(n - (T * pente.x + B * pente.y) * sens - vec3(r.x, 0.0, r.y)); creux *= mix(0.62, 1.0, smoothstep(-0.05, 0.92, n.y));      // un flanc voit moins de ciel que le dessus : le coussin garde son volume à l'ombre
		} else if (v_pin > 0.5) {
			vec2 q = (texture(t_nor, UV).rg * 2.0 - 1.0) * (1.0 - 0.75 * s); n = normalize(n + (T * q.x - B * q.y) * sens * 0.75); a = max(a, s * mix(0.95, smoothstep(0.05, 0.4, t.a), 0.8));
			if (s > 0.0) { vec3 r = air_noise_d((w.xz + w.y * vec2(0.6, 0.4)) * 9.0); n = normalize(mix(n, normalize(vec3(n.x * 0.5, 1.0, n.z * 0.5) - vec3(r.y, 0.0, r.z) * 0.20), s)); }
		} else {      // aiguilles : la neige est dans le coussin ; ici, il n'en reste que du givre, et de l'ombre sous elle
			vec2 q = texture(t_nor, UV).rg * 2.0 - 1.0; n = normalize(n + (T * q.x - B * q.y) * sens * 0.75);
			float kd = (1.0 - plaques) * (1.0 - nu) * (1.0 - smoothstep(6.0, 15.0, -VERTEX.z));
			if (kd > 0.0) {      // de près : chaque aiguille a sa clarté, son bord et sa pente ; la photo de la branche ne donne plus que la forme et la teinte générales
				vec4 ai = texture(t_aig, AIG(UV)); vec4 fl = textureLod(t_col, UV, 3.0); a = mix(a, smoothstep(0.34, 0.62, fl.a + (ai.g - 0.55) * 0.95), kd); t.rgb = mix(t.rgb, fl.rgb / max(fl.a, 0.35) * (0.12 + 1.85 * ai.r * ai.r + 0.35 * ai.r), kd); occ *= mix(1.0, 0.45 + 0.65 * ai.g, kd);
				vec2 qa = ai.ba * 2.0 - 1.0; n = normalize(n + (T * qa.y - B * qa.x) * sens * 0.85 * kd);
			}
			if (nu < 0.5) { float colle = plaques * (1.0 - smoothstep(1.8, 3.2, -VERTEX.z)); a = max(a, 0.95 * s * colle); s *= mix(0.92 * smoothstep(-0.03, 0.10, t.g), 1.0, colle); a = max(a, 0.9 * s); creux = 1.0 - 0.20 * smoothstep(0.0, 0.5, e) * (1.0 - colle); } else a = max(a, s * 0.95 * smoothstep(0.02, 0.20, t.a));
		}
#else
		a = max(a, s * mix(0.95, smoothstep(0.05, 0.4, t.a), max(nu, v_pin * 0.8))); n = normalize(mix(n, vec3(n.x * 0.5, 1.0, n.z * 0.5), s * 0.7)); creux = mix(1.0, mix(0.80, 1.0, smoothstep(0.0, 0.5, e)), s * (1.0 - v_pin));
#endif
		a *= smoothstep(0.04, 0.26, abs(face));      // carte vue par la tranche : effacée
		ALPHA = min(a, 1.0);      // jamais plus de 1 : l'adoucissement compare au point voisin, un écart trop grand perçait la neige de points noirs ; bords adoucis par le lissage de l'image (4 points par pixel en Haute)
		c0 = t.rgb; s = max(s, nu * (1.0 - plaques) * 0.62 * smoothstep(-0.5, 0.5, n.y)); c = nu < 0.5 ? arbre_vert(t.rgb, COLOR.b, v_arbre.z, v_arbre.y) * (1.0 + v_pin * mix(0.45, 0.8, plaques)) : t.rgb * vec3(0.60, 0.67, 0.78) * mix(0.75, 1.15, COLOR.b);
		s = max(s, nu * air_frais() * 0.85 * smoothstep(-0.7, 0.25, n.y));      // mélèzes : chaque rameau est blanc
		c = mix(c, mix(c * 0.85, vec3(0.16, 0.20, 0.27), s * (1.0 - t.a)), dessous); s *= 1.0 - dessous; n = normalize(n * mix(1.0, -0.35, dessous) + vec3(0.0, 0.001, 0.0));
	} else {      // tronc : écorce en relief, neige plaquée du côté du vent et amassée au pied
		ALPHA = 1.0; c0 = texture(t_eco, UV).rgb; float bruit = air_noise(vec2(UV.x * 9.0, v_sol * 3.0)) * 0.6 + air_noise(vec2(UV.x * 26.0, v_sol * 11.0)) * 0.4, au_vent = dot(normalize(n.xz + 1e-4), VENTE);
#ifdef CUISSON
		au_vent = 0.0;
#endif
#ifdef PRES
		vec3 w = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz; vec3 cote = normalize(vec3(-n.z, 0.0, n.x) + 1e-4); vec2 pas = vec2(0.004, 0.0); vec2 q = vec2(texture(t_eco, UV + pas.xy).g - texture(t_eco, UV - pas.xy).g, texture(t_eco, UV + pas.yx).g - texture(t_eco, UV - pas.yx).g) * (1.0 - smoothstep(5.0, 16.0, -VERTEX.z));
		n = normalize(n - cote * q.x * 4.0 + vec3(0.0, q.y * 2.0, 0.0));
#endif
		c = c0 * 0.95 * mix(vec3(1.0), vec3(0.92, 1.12, 0.84), 0.6 * smoothstep(0.55, 0.72, bruit));      // lichens
		float colle = COLOR.g * (0.34 + 0.16 * smoothstep(3.0, 0.0, v_sol)); s = max((0.85 + 0.13 * COLOR.g) * smoothstep(1.02, 1.22, au_vent * (0.62 + 0.25 * COLOR.g) + c0.g * 1.6 + bruit * (0.55 + 0.55 * COLOR.g) + colle - (1.0 - plaques) * (1.45 - 1.0 * air_noise(vec2(UV.x * 5.0, v_sol * 0.9))) + 0.22 * air_frais()), smoothstep(-0.05, 0.05, bruit * 0.34 - 0.03 + 0.10 * au_vent - v_sol));
#ifdef PRES
		if (plaques < 0.5 && s > 0.0) { vec3 b = air_noise_d(vec2(UV.x * 16.0, v_sol * 5.0)), b2 = air_noise_d(vec2(UV.x * 60.0, v_sol * 22.0)); creux = mix(1.0, 0.66 + 0.30 * b.x + 0.16 * b2.x, s); n = normalize(n - (cote * b.y + vec3(0.0, b.z, 0.0)) * 0.35 * s - (cote * b2.y + vec3(0.0, b2.z, 0.0)) * 0.12 * s); }      // neige collée au tronc : bosselée, jamais une plaque lisse
#endif
	}
	ALPHA_SCISSOR_THRESHOLD = 0.32; ALPHA_ANTIALIASING_EDGE = 0.36; ALPHA_TEXTURE_COORDINATE = UV;
	ALBEDO = mix(c * mix(mix(0.58, 0.30, plaques), 1.0, occ), abs(COLOR.a - 0.38) < 0.02 ? c * vec3(0.545, 0.625, 0.770) : abs(COLOR.a - 0.30) < 0.02 ? c * vec3(0.71, 0.775, 0.855) : arbre_neige(occ), s) * creux; AO = mix(mix(0.48, 0.28, plaques), 1.0, occ); AO_LIGHT_AFFECT = 0.35; v_blanc = s; v_bout = occ * occ * (1.0 - 0.5 * dessous);
#ifdef CUISSON
	vec3 q = cuit == 0 ? pow(c0 * mix(0.72, 1.15, COLOR.b), vec3(1.0 / 2.2)) : cuit == 1 ? vec3(n.xy * 0.5 + 0.5, 1.0) : vec3(s, occ, 1.0); ALBEDO = pow(q, vec3(2.2));      // pour tools/bake_arbres_loin.gd
#endif
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz); ROUGHNESS = 0.9; SPECULAR = 0.0; FOG = v_air;
}
void light() { DIFFUSE_LIGHT += LIGHT_COLOR * v_arbre.x * arbre_lumiere(NORMAL, LIGHT, VIEW, v_blanc, ATTENUATION, v_bout); }
