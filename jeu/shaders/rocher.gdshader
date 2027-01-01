// Rochers posés. Rocks._matieres ajoute PAROI (parois : maillage unique, triangles de data/cliffs.bin), PAROI et CARREAU (les mêmes, de près, découpés fin et mis en relief : parois.gd) ou TALUS (neige soufflée au pied d'un bloc), puis FIN (neige au plus haut : photos filtrées de biais) ou LEGER (neige au plus bas).
// Une couleur changée dans une version doit l'être dans l'autre.
shader_type spatial;
#include "res://shaders/carte.gdshaderinc"
#include "res://shaders/air.gdshaderinc"
#include "res://shaders/cristal.gdshaderinc"
#include "res://shaders/roche.gdshaderinc"
#if defined(PAROI) && !defined(LEGER)
#include "res://shaders/paroi.gdshaderinc"
#define BANCS
#endif
#ifdef ULTRA
#include "res://shaders/feuillets.gdshaderinc"
#endif
global uniform vec3 g_mood;
uniform sampler2D sun_core : filter_linear, repeat_disable;
varying flat float v_sunlit;
varying flat vec4 v_air;
varying vec3 v_w;
varying float v_ecart;     // de combien le bloc a suivi le sol affiché : la photo, elle, ne glisse pas
#if !defined(PAROI) || defined(CARREAU)
varying float v_corr;       // hauteur de la neige affichée ici = ro_h(point) + v_corr ; CARREAU : hauteur de la roche au-dessus de la neige
#endif
// D'une finesse à l'autre, la roche ne bouge jamais : chaque modèle reste immobile, et l'un se fond dans l'autre point par point. Avant, le relief glissait et les blocs grandissaient : on voyait les rochers bouger devant soi.
#ifndef CARREAU
varying flat vec2 v_fondu;  // part déjà laissée à la finesse suivante ; part prise à la précédente
#endif
float grain(vec2 p) { return fract(52.9829189 * fract(dot(floor(p), vec2(0.06711056, 0.00583715)))); }
uniform float fin = 700.0;               // distance où l'objet a fini de s'effacer
uniform vec2 plage = vec2(0.0, 1e6);     // distances entre lesquelles ce modèle est dessiné (plusieurs finesses, choisies bloc par bloc)
#ifdef TALUS
varying vec3 v_n;           // normale du sol et du talus réunis
#else
#ifndef FIN
uniform sampler2D bancs : filter_linear_mipmap, repeat_enable;
uniform sampler2D dalle : filter_linear_mipmap, repeat_enable;
#else
uniform sampler2D bancs : filter_linear_mipmap_anisotropic, repeat_enable;      // roche photographiée : rouge et vert la pente, bleu la clarté (sources dans README)
uniform sampler2D dalle : filter_linear_mipmap_anisotropic, repeat_enable;
#endif
varying flat float v_teinte;
varying float v_neige;
#ifdef ULTRA
varying float v_marge;      // manteau de neige : distance à son bord, en mètres ; 9 ailleurs
#endif
// TRAIT : force du relief photographié ; SOMBRE, CLAIR : la pierre ; TIENT : pente où la neige tient ; LISSE : effacement des triangles des parois
const float TRAIT = 0.75, TIENT = 0.61, LISSE = 0.45; const vec3 SOMBRE = vec3(0.036, 0.041, 0.055), CLAIR = vec3(0.125, 0.136, 0.158);
#ifdef PAROI
#ifdef BANCS
varying vec3 v_lit;         // où lire le relief fin
varying vec2 v_sur;         // part de la deuxième lecture ; force du relief ici (0 au loin)
uniform float nu = 0.0;                  // les triangles nus commencent à cette distance (en deçà : carreaux)
uniform float tuile_lod = 1.0;
const float PA_RELAIS = 0.80;            // chaque finesse commence à se fondre dans la suivante à cette part de sa portée
#endif
varying vec3 v_bord;       // distance aux trois côtés libres du triangle, en mètres / 31,9 (tools/make_bords_parois.py)
varying vec3 v_lisse;       // pente du relief, sans les triangles
#else
uniform float souffle = 0.0;             // Ultra, cailloux : pierres soufflées, presque sans neige
uniform float serre = 1.0;               // modèle rétréci, pour les ombres
varying flat float v_plein; // 0 : bloc fondu dans la neige du fond
varying flat float v_r;
#if !defined(LEGER) && !defined(TALUS)
uniform sampler2D roche_pente : filter_linear_mipmap, repeat_enable;      // bancs et fissures des grands blocs (tools/make_parois.py)
#endif
varying flat vec3 v_ta;     // talus du bloc : centre (x, z) et hauteur (0 : pas de talus)
// hauteur du talus de neige au-dessus du sol, en rayons du bloc : même formule que Rocks._haut ; p : position autour du bloc, en rayons
float ta_haut(vec2 p) {
	p = vec2(dot(p, vec2(0.86, 0.50)), dot(p, vec2(-0.50, 0.86))); float a = atan(p.y, p.x), ab = 0.5 + 0.5 * cos(a), loin = mix(1.45, 2.2, ab * ab) * (1.0 + 0.07 * sin(a * 3.0 + 1.0) + 0.05 * sin(a * 5.0)), t = clamp((length(p) - 0.42) / (loin - 0.42), 0.0, 1.0);
	return mix(0.24, 0.42, ab) * (0.9 + 0.16 * sin(a * 4.0 + 2.0)) * pow(1.0 - t, 1.6) * smoothstep(0.0, 0.22, t);
}
#endif
#endif
#if defined(ULTRA) && !defined(PAROI) && !defined(TALUS)
float ma_bosse(vec3 q) { return air_noise(q.xz * 0.95 + q.y * 0.5) * 0.7 + air_noise(q.xz * 2.6 - q.y * 1.4) * 0.3; }      // creux et bosses d'un manteau de neige
#endif
void vertex() {
	vec3 o = MODEL_MATRIX[3].xyz;
#ifdef CARREAU
	vec3 g = o + (MODEL_MATRIX[0].xyz + MODEL_MATRIX[1].xyz + MODEL_MATRIX[2].xyz) / 3.0; float dg = distance(g, g_eye); mat3 f = mat3(MODEL_MATRIX);
	float rt = sqrt(max(dot(f[0], f[0]), max(dot(f[1], f[1]), dot(f[2], f[2]))));
	if (dg + rt < plage.x * PA_RELAIS || dg - rt >= plage.y || dot(g - CAMERA_POSITION_WORLD, -INV_VIEW_MATRIX[2].xyz) < -40.0) { VERTEX = vec3(0.0); POSITION = vec4(2.0, 2.0, 2.0, 1.0); }
	else {
		v_w = o + f * VERTEX; float h = ro_h(v_w.xz), ecart = ro_affiche(v_w.xz, h) - h; const float e = 6.0; v_ecart = ecart; v_teinte = 0.5; v_bord = vec3(1.0);
		v_lisse = normalize(vec3(h - ro_h(v_w.xz + vec2(e, 0.0)), e, h - ro_h(v_w.xz + vec2(0.0, e))));
		vec3 ou; float w, y = pa_relief(v_w, v_lisse, pa_bord(v_w.xz), h, tuile_lod, ou, w); v_lit = ou; v_sur = vec2(w, 1.0);
		v_w += v_lisse * y; v_corr = v_w.y - ro_h(v_w.xz); v_w.y += ecart; vec3 q = (VIEW_MATRIX * vec4(v_w, 1.0)).xyz; float l = length(q); VERTEX = q; NORMAL = mat3(VIEW_MATRIX) * v_lisse;
		vec4 a = PROJECTION_MATRIX * vec4(q, 1.0), b = PROJECTION_MATRIX * vec4(q * (1.0 - clamp((l - 50.0) * 0.008, 0.0, 1.6) / l), 1.0); POSITION = vec4(a.xy, b.z / b.w * a.w, a.w); o = v_w;
	}
#elif defined(PAROI)
	v_w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
#ifdef BANCS
	if (nu > 0.0 && distance(v_w + CUSTOM1.xyz, g_eye) < nu * PA_RELAIS - 37.0) { VERTEX = vec3(0.0); POSITION = vec4(2.0, 2.0, 2.0, 1.0); }      // un carreau le dessine, même au coin le plus loin du triangle : rien d'autre à calculer
	else {
#else
	{
#endif
		float h = ro_h(v_w.xz), ecart = ro_affiche(v_w.xz, h) - h; v_ecart = ecart; v_bord = CUSTOM0.a > 0.5 ? CUSTOM0.rgb : vec3(1.0); v_teinte = fract(dot(NORMAL, vec3(37.1, 91.7, 53.3)));
#ifdef LEGER
		v_lisse = NORMAL; vec3 av = vec3(0.0, ecart, 0.0);
#else
		const float e = 6.0; v_lisse = normalize(vec3(h - ro_h(v_w.xz + vec2(e, 0.0)), e, h - ro_h(v_w.xz + vec2(0.0, e)))); float w; v_lit = pa_lieu(v_w, v_lisse, w); v_sur = vec2(w, 0.0);
		vec3 av = v_lisse * pa_loin(v_lisse) + vec3(0.0, ecart, 0.0);
#endif
		// une paroi suit le sol à quelques décimètres : loin, on la rapproche un peu de l'œil (sans la déplacer à l'écran), sinon la neige du sol la traverse par taches qui bougent
		v_w += av; VERTEX += av; o = v_w; vec3 q = (VIEW_MATRIX * vec4(v_w, 1.0)).xyz; float l = length(q); vec4 a = PROJECTION_MATRIX * vec4(q, 1.0), b = PROJECTION_MATRIX * vec4(q * (1.0 - clamp((l - 50.0) * 0.008, 0.0, 1.6) / l), 1.0);
		POSITION = IN_SHADOW_PASS ? a : vec4(a.xy, b.z / b.w * a.w, a.w);
	}
#else
	float r = length(MODEL_MATRIX[1].xyz), d = distance(o, g_eye); bool vu = d >= plage.x * 0.85 && d < plage.y * 1.15;
#ifndef TALUS
	v_plein = 1.0; float taille = serre;
	if (serre == 1.0 && IN_SHADOW_PASS) taille = mix(0.90, 1.0, smoothstep(plage.x * 0.85, plage.x + 0.001, d) * (1.0 - smoothstep(plage.y, plage.y * 1.15, d)));      // les ombres, elles, ne se fondent pas : la nouvelle grandit dans l'ancienne, puis l'ancienne rétrécit dans la nouvelle
	v_fondu = vec2(0.0, 1.0);
	if (vu && !IN_SHADOW_PASS) { v_plein = ro_taille(r, d, r * abs(PROJECTION_MATRIX[1][1]) * VIEWPORT_SIZE.y * 0.5 / max(d, 0.1), fin); vu = v_plein > 0.0; }
#endif
	if (!IN_SHADOW_PASS) v_fondu = vec2(smoothstep(plage.y * 0.85, plage.y * 1.15, d), plage.x > 0.0 ? smoothstep(plage.x * 0.85, plage.x * 1.15, d) : 1.0);
	if (!vu) { VERTEX = vec3(0.0); POSITION = vec4(2.0, 2.0, 2.0, 1.0); }      // une autre finesse le dessine : rien d'autre à calculer
	else {
		float h = ro_h(o.xz), e = ro_affiche(o.xz, h) - h; v_ecart = e; v_corr = o.y + e + INSTANCE_CUSTOM.a - h;
#ifdef TALUS
		// le talus épouse la neige du sol et rentre dedans au loin : ni bord visible, ni disparition d'un coup
		float f = 1.0 - smoothstep(fin * 0.6, fin, d), q = min(1.0, 4.0 / r); v_w = (MODEL_MATRIX * vec4(VERTEX.x, 0.0, VERTEX.z, 1.0)).xyz; vec3 g = mat3(MODEL_MATRIX) * NORMAL / r, s = ro_sol(v_w.xz);
		v_w.y = ro_h(v_w.xz) + v_corr + r * q * mix(-0.06, VERTEX.y, f); v_n = normalize(vec3(s.x / s.y + g.x / g.y * f * q, 1.0, s.z / s.y + g.z / g.y * f * q));
#else
		v_w = (MODEL_MATRIX * vec4(VERTEX * taille, 1.0)).xyz + vec3(0.0, e, 0.0);
#ifdef ULTRA
		if (plage.x == 0.0 && COLOR.g < 0.5 && r > 1.2 && !IN_SHADOW_PASS) v_w += normalize((v_w - o) * vec3(1.0, 0.3, 1.0) + vec3(1e-4)) * fe_avance(v_w - vec3(0.0, e, 0.0)) * smoothstep(1.2, 3.0, r);      // vers le dehors du bloc, pas le long des faces : les mailles restent jointes
		v_marge = 9.0;
		if (COLOR.g > 0.5 && COLOR.b > 0.5 && CUSTOM0.w + dot(CUSTOM0.xyz, CUSTOM0.xyz) > 0.0 && r > 0.5) {      // manteau de neige (Rocks._manteau) : dessus bombé, gros bord rond et inégal qui déborde sur la pierre
			vec3 q = v_w - vec3(0.0, e, 0.0), ou = normalize(mat3(MODEL_MATRIX) * CUSTOM0.xyz), no = normalize(mat3(MODEL_MATRIX) * NORMAL), t1 = normalize(cross(no, vec3(0.31, 0.12, 0.94))), t2 = cross(no, t1); float gros = min(r / 3.0, 1.0), m = CUSTOM0.w * r / gros;
			float x = clamp(m / 0.55, 0.0, 1.0), y = clamp(m / 1.7, 0.0, 1.0), b0 = ma_bosse(q), dome = sqrt(1.0 - (1.0 - x) * (1.0 - x)); const float pa = 0.22; v_marge = m;
			float lobe = (air_noise(q.xz * 0.42 + q.y * 0.3) - 0.5) * 2.6 + (air_noise(q.xz * 1.25 - q.y * 0.7) - 0.5) * 1.1 + (air_noise(q.xz * 3.3 + q.y * 1.9) - 0.5) * 0.35;      // le contour avance et recule d'un bon demi-mètre
			vec2 pb = (vec2(ma_bosse(q + t1 * pa), ma_bosse(q + t2 * pa)) - b0) / pa;
			v_w += gros * (ou * (1.0 - y) * (1.0 - y) * clamp(lobe, -0.8, 0.22) + no * (dome * 0.09 + (b0 - 0.5) * 0.24 * x) - vec3(0.0, 0.07, 0.0) * (1.0 - x));
			float so = v_w.y - ro_h(v_w.xz) - v_corr; if (so > 0.0 && so < 0.6) v_w.y -= so * (1.0 - smoothstep(0.0, 0.6, so)) * 0.8;      // le pied du manteau s'évase dans la neige du sol au lieu de la couper
			NORMAL = normalize(no + ou * (1.0 - x) * 1.3 - (t1 * pb.x + t2 * pb.y) * 0.24 * x) * mat3(MODEL_MATRIX) / r;
		}
#endif
		v_teinte = INSTANCE_CUSTOM.r; v_r = r; v_ta = vec3(o.xz, INSTANCE_CUSTOM.b * min(r, 4.0) * (1.0 - smoothstep(280.0, 420.0, d)));
#endif
		VERTEX = transpose(mat3(MODEL_MATRIX)) * (v_w - o) / (r * r); POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(v_w, 1.0);
	}
#endif
	if (!IN_SHADOW_PASS) {                    // l'air et le soleil ne servent à rien dans les passes d'ombre ; une seule évaluation par bloc suffit
		v_air = air_objet(o, CAMERA_POSITION_WORLD); v_sunlit = smoothstep(0.31, 0.85, dot(textureLod(sun_core, core_uv(o.xz), 0.0).rgb, g_mood));
	}
}
void fragment() {
	vec3 vue = CAMERA_POSITION_WORLD - v_w, nw; float dist = length(vue); vue /= dist; ROUGHNESS = 0.9; SPECULAR = 0.0; FOG = v_air;
#ifdef TALUS
	ALBEDO = ro_neige(v_w, normalize(v_n), vue, dist, CR_ECHELLE, v_sunlit, nw); NORMAL = normalize((VIEW_MATRIX * vec4(nw, 0.0)).xyz);
#else
	vec3 n = NORMAL;
#ifndef PAROI
	if (COLOR.b < 0.5) { n = normalize(cross(dFdx(VERTEX), dFdy(VERTEX))); n *= sign(dot(n, VIEW)); }      // pierre à facettes, aux sommets partagés ; la neige posée dessus garde son arrondi
#endif
	n = normalize((INV_VIEW_MATRIX * vec4(n, 0.0)).xyz); vec3 nr = n, ns = n, c = vec3(0.0);
#ifdef PAROI
	float ao = 1.0, s = 0.0, plein = 1.0;
#ifdef CARREAU
	n = cross(dFdx(VERTEX), dFdy(VERTEX)); n = normalize((INV_VIEW_MATRIX * vec4(n * sign(dot(n, VIEW)), 0.0)).xyz);      // la cassure franche des mailles fines ; vue de l'œil : loin de l'origine du monde, v_w est trop grossier et la neige grésille
#endif
	n = normalize(mix(n, normalize(v_lisse), LISSE)); nr = n;
#else
	float ao = COLOR.r, s = step(0.5, COLOR.g), plein = v_plein;
#ifdef ULTRA
	float tient = 1.0;      // le modèle penche avec la pente : son manteau finit parfois sur une face où la neige ne tient pas ; là, il est troué, et l'on voit la vraie roche dessous
	if (s > 0.5 && v_r > 0.5) { vec3 q = v_w - vec3(0.0, v_ecart, 0.0); float u = dot(q, FE_PENTE); tient = n.y - 0.56 + (air_noise(vec2(u * 1.7, (q.x - q.z) * 0.33)) - 0.5) * 0.52 + (air_noise(q.xz * 2.3 + q.y * 1.7) - 0.5) * 0.24 + (air_noise(q.xz * 7.0 - q.y * 5.0) - 0.5) * 0.10 - 0.22 * (1.0 - smoothstep(0.0, 0.7, v_marge)) * (1.0 - smoothstep(0.75, 0.92, n.y)); }
#endif
#endif
	// la photo est posée à plat sur la face : quatre orientations de murs, ou le dessus ; les bancs penchent tous du même côté
#ifdef BANCS
	vec3 nm = normalize(v_lisse);      // l'orientation de la photo suit la pente d'ensemble : pas de collage d'un triangle à l'autre
#else
	vec3 nm = n;
#endif
	vec3 an = abs(nm), t = nm.y > 0.78 ? vec3(1.0, 0.0, 0.0) : an.x > 2.414 * an.z ? vec3(0.0, 0.0, 1.0) : an.z > 2.414 * an.x ? vec3(1.0, 0.0, 0.0) : nm.x * nm.z > 0.0 ? vec3(0.7071, 0.0, -0.7071) : vec3(0.7071, 0.0, 0.7071);
	vec3 q0 = v_w - vec3(0.0, v_ecart, 0.0); vec2 p = nm.y > 0.78 ? q0.xz : vec2(dot(q0, t), -q0.y); p = vec2(p.x * 0.966 - p.y * 0.259, p.x * 0.259 + p.y * 0.966);
	vec3 rouille = mix(vec3(1.0), vec3(1.60, 0.90, 0.60), 1.0 - smoothstep(420.0, 900.0, distance(v_w.xz, vec2(3760.0, 4090.0))));      // la roche rouille qui donne son nom à l'Aiguille Rouge
#ifndef PAROI
	float hs = ro_h(v_w.xz), haut = v_w.y - hs - v_corr;
#endif
#ifdef LEGER
	// une seule lecture de la photo, pas de bruit : sa clarté sert aussi à rendre irrégulier le bord de la neige
#ifdef PAROI
	float g = texture(bancs, p / 30.0, 2.0).b, b = min(v_bord.x, min(v_bord.y, v_bord.z)) * 31.9, a = 0.15 + 5.0 * g * g, f = max(0.10, fwidth(b)), pied = 1.0 - smoothstep(a - f, a + f, b);
	float e = n.y - TIENT + (g - 0.45) * 0.35, w = max(0.05 + 0.10 * smoothstep(120.0, 900.0, dist), fwidth(e)); s = smoothstep(-w, w, e); float teinte = 0.8 + 0.4 * fract(v_teinte * 7.0);
#else
	float g = texture(bancs, p / 9.0 + 0.37).b, a = 0.08 + min(0.30, v_r * 0.10) * (0.5 + 0.8 * g), f = max(0.05, fwidth(haut)), pied = 1.0 - smoothstep(a - f, a + f, haut), teinte = v_teinte;
	if (s < 0.5) { float e = n.y - TIENT - 0.10 + (g - 0.45) * 0.35, w = max(0.05, fwidth(n.y)); s = smoothstep(-w, w, e); }
#endif
	c = mix(SOMBRE, CLAIR, smoothstep(0.15, 1.9, g * 2.0)) * (0.80 + 0.40 * teinte) * mix(0.40, 1.0, ao) * rouille;
	c *= mix(vec3(1.0), vec3(1.22, 1.08, 0.94), 1.0 - v_sunlit * smoothstep(-0.05, 0.25, dot(n, g_sun)));
#else
	// raccord : la neige du sol remonte un peu sur la pierre, d'un bord irrégulier, avec sa couleur et sa pente ; plus de coupure nette à l'intersection
#ifdef CARREAU
	float t2 = v_corr < 0.6 && dist < 60.0 ? air_noise(q0.xz * 6.5 + q0.y * 3.0) : 0.5;
#else
	float t2 = dist < 60.0 ? air_noise(q0.xz * 6.5 + q0.y * 3.0) : 0.5;
#endif
#ifdef PAROI
	// la neige mord sur les bords libres, inégalement ; on ne voit plus les triangles
	vec4 lit = pa_pente(v_lit, v_sur.x);
	float b1 = v_sur.y > 0.99 ? 9.0 : pa_bord(v_w.xz), f1 = max(0.10, fwidth(b1)), pied = 0.0; if (b1 < 7.5) { float dx = pa_lit(v_lit, v_sur.x, 1.0).g, a = -0.25 + (7.0 * dx * dx + 0.4 * t2) * nm.y * nm.y; pied = (1.0 - smoothstep(a - f1, a + f1, b1)) * (1.0 - v_sur.y); }
#ifdef CARREAU
	float haut = v_corr, flou = max(0.04, fwidth(haut)), large = 0.05 + 0.15 * t2; pied = max(pied, 1.0 - smoothstep(large - flou, large + flou, haut));
#endif
	ao = clamp(0.15 + 1.5 * lit.b, 0.0, 1.25);
#else
	if (v_ta.z > 0.0 && haut < v_ta.z * 0.45) haut -= v_ta.z * ta_haut((v_w.xz - v_ta.xy) / v_r);
	float flou = max(0.03, fwidth(haut)), large = 0.03 + 0.10 * t2, pied = 1.0; if (haut < 0.55) { large += min(0.30, v_r * 0.10) * (0.2 + 1.2 * air_noise(v_w.xz * 1.4)); pied = 1.0 - smoothstep(large - flou, large + flou, haut); } else pied = 0.0;
#endif
	if (s < 0.5 && pied < 0.999) {
		vec3 b = normalize(vec3(0.0, 1.0, 0.0) - n * n.y + vec3(0.0, 1e-4, 0.0)); if (n.y > 0.78) b = vec3(0.0, 0.0, -1.0);
		t = normalize(t - n * dot(t, n)); vec3 t1 = t * 0.966 + b * 0.259; b = b * 0.966 - t * 0.259; t = t1;
#ifdef PAROI
		vec3 m = texture(bancs, p / 11.0, 0.8).rgb, g = vec3(0.5, 0.5, 0.25 + 0.5 * lit.b); float teinte = 0.6 + 0.8 * g.b;
#else
		vec3 g = texture(bancs, p / 27.0 + 0.37).rgb, m = texture(dalle, p / 3.6, 0.7).rgb; float teinte = v_teinte;
#endif
#ifdef ULTRA
		vec3 fet, fec, fed = fe_roche(q0, n, length(fwidth(q0)) * 0.7, fet, fec);
#endif
		vec2 d = (g.xy - 0.5) * 1.5 + (m.xy - 0.5) * 1.9; float l = m.b * 2.0 * mix(1.0, g.b * 2.0, 0.65);
#ifndef PAROI
		// grand bloc : ses faces font un ou deux mètres ; les bancs et les fissures plus fins sont dans la lumière
		float gr = smoothstep(2.6, 4.5, v_r) * (1.0 - smoothstep(110.0, 220.0, dist));
		if (gr > 0.0) {
			vec4 r0 = texture(roche_pente, p / 15.0 + v_teinte * 7.3); vec2 pe = (r0.xy - 0.5) * 1.8; d += vec2(-pe.x, pe.y) * gr / TRAIT; ao *= mix(1.0, clamp(0.12 + 1.6 * r0.b, 0.0, 1.2), gr);
		}
#endif
#ifdef PAROI
		// bancs et cassures plus fins que les mailles : dans la lumière, à toute distance ; plus de grands triangles unis
		vec2 pg = (lit.xy - 0.5) * 3.0;
#endif
		if (dist < 28.0) {
#ifdef PAROI
			vec3 f = texture(dalle, p / 2.9).rgb;
#else
			vec3 f = texture(bancs, p.yx / 1.7).rgb;
#endif
			float k = 1.0 - smoothstep(10.0, 28.0, dist); d += (f.xy - 0.5) * 1.2 * k; l *= mix(1.0, f.b * 2.0, 0.7 * k);
		}
		nr = n + (t * d.x + b * d.y) * TRAIT; l = mix(1.0, l, 0.35 + 0.65 * TRAIT);
#ifdef PAROI
		nr += vec3(-pg.x * (1.0 - v_sur.x), pg.y, -pg.x * v_sur.x);
#endif
#ifdef ULTRA
		nr += fed; l *= fet.x; ao *= fet.z;
#endif
		nr = normalize(nr);
		c = mix(SOMBRE, CLAIR, smoothstep(0.15, 1.9, l)) * (0.80 + 0.40 * teinte) * mix(vec3(1.0), vec3(1.08, 1.0, 0.92), smoothstep(0.35, 0.75, g.b)) * mix(0.40, 1.0, ao) * rouille;
#ifdef ULTRA
#ifndef PAROI
		ao *= mix(0.45, 1.0, smoothstep(0.0, 0.9, COLOR.a));      // pierre à l'abri du manteau
#endif
		c *= fec * 1.45 * mix(0.45, 1.0, clamp(ao, 0.0, 1.0));
		c = mix(vec3(dot(c, vec3(0.3, 0.55, 0.15))), c, 0.62) * vec3(0.90, 0.89, 0.88);      // parois et cailloux de la même roche que les pierres scannées (scan.gdshader), moins orange
#endif
		c *= mix(vec3(1.0), vec3(1.22, 1.08, 0.94), 1.0 - v_sunlit * smoothstep(-0.05, 0.25, dot(n, g_sun)));      // à l'ombre, un gris moins bleu
#ifndef PAROI
		c *= 1.0 + 0.55 * smoothstep(45.0, 130.0, dist) * (1.0 - 0.6 * v_sunlit);
#endif
		// neige sur les replats, vrais et photographiés : elle suit les bancs ; loin, le bord s'adoucit au lieu de scintiller
#ifdef PAROI
		d = (texture(bancs, p / 23.0, 2.6).xy - 0.5) * 3.2;      // la neige suit les bancs, jamais le grain : une tache à peine plus grande qu'un point de l'écran clignoterait
#endif
#ifdef PAROI
		vec3 nb = n + (t * d.x + b * d.y) * TRAIT + vec3(0.0, lit.a, 0.0);
#else
		vec3 nb = n + (t * d.x + b * d.y) * TRAIT;
#endif
		float e = mix(n.y, normalize(nb).y, 0.62) - TIENT + (air_noise(v_w.xz / 17.0) - 0.5) * 0.16;
#ifndef PAROI
		e -= 0.10 - 0.20 * smoothstep(45.0, 130.0, dist);      // les modèles simples de loin n'ont plus leurs petits replats : sans cela, des éclats noirs sans neige
#endif
#ifdef ULTRA
		float parse = air_noise(q0.xz * 0.8 + q0.y * 0.5) * 0.6 + air_noise(vec2(q0.x + q0.z, q0.y) * 4.5) * 0.4;      // soufflée : des marches pleines, d'autres nues
		e += fet.y * (0.55 * smoothstep(0.30, 0.55, parse)) + (parse - 0.5) * 0.22 - (1.0 - fet.z) * 0.25;
#ifndef PAROI
		e += 0.62 * smoothstep(0.0, 0.85, 1.0 - COLOR.a + (parse - 0.5) * 0.5) - souffle;
		if (souffle == 0.0) e += 0.75 * smoothstep(0.30, 0.75, dot(n, ro_sol(v_w.xz))) * (1.0 - smoothstep(0.15, 0.95, haut + (parse - 0.5) * 0.9));      // la neige remonte un peu sur ce qui sort à peine de la pente
#endif
#endif
		float w = max(0.035 + 0.14 * smoothstep(30.0, 160.0, dist) + 0.06 * smoothstep(200.0, 900.0, dist), 1.6 * fwidth(e)); s = smoothstep(-w, w, e); ns = normalize(mix(nr, vec3(0.0, 1.0, 0.0), 0.35));
	}
#endif
	s = max(max(s, pied), 1.0 - plein);
	if (s > 0.02) {
#ifdef PAROI
		ns = normalize(mix(ns, normalize(v_lisse), 0.75));
#elif defined(LEGER)
		if (haut < 0.9 || plein < 1.0) ns = normalize(mix(ns, normalize(vec3(hs - ro_h(v_w.xz + vec2(3.0, 0.0)), 3.0, hs - ro_h(v_w.xz + vec2(0.0, 3.0)))), max(1.0 - plein, 1.0 - smoothstep(0.1, 0.9, haut))));
#else
		if (haut < 0.9 || plein < 1.0) ns = normalize(mix(ns, ro_sol(v_w.xz), max(1.0 - plein, 1.0 - smoothstep(0.1, 0.9, haut))));
#endif
#if defined(PAROI) || defined(LEGER)
		vec3 sn = ro_neige(v_w, ns, vue, dist, CR_ECHELLE, v_sunlit, nw);
#else
		float nh = max(dot(n.xz, n.xz), 1e-3); vec3 sn = ro_neige(v_w - vec3(n.x, 0.0, n.z) * clamp(haut, 0.0, 12.0) * (1.0 - n.y) / nh, ns, vue, dist, CR_ECHELLE, v_sunlit, nw);      // relief de la neige déroulé le long de la face : lu à plat, il s'y étirait en rayures verticales
#endif
#if defined(ULTRA) && !defined(PAROI)
		if (v_marge < 1.0 || tient < 0.2) sn *= mix(vec3(0.66, 0.75, 0.87), vec3(1.0), min(smoothstep(-0.05, 0.30, v_marge), smoothstep(-0.02, 0.10, tient)));      // sous le bourrelet, moins de ciel
#endif
		c = mix(c, sn, s); nr = normalize(mix(nr, nw, s));
	}
#ifdef ULTRA
	AO = ro_penombre(v_w.xz, v_w.y - ro_h(v_w.xz), dist);
#endif
	ALBEDO = c; v_neige = s; NORMAL = normalize((VIEW_MATRIX * vec4(nr, 0.0)).xyz);
#if defined(ULTRA) && !defined(PAROI)
	if (tient < 0.0) discard;
#endif
#endif
	// au bout seulement : un point retiré plus tôt fausse les pentes et les photos de ses voisins, la roche pâlissait pendant le fondu
#ifdef CARREAU
	{ float d = distance(v_w, g_eye); if (d > plage.y * PA_RELAIS || d < plage.x) { float g = grain(FRAGCOORD.xy); if (g < smoothstep(plage.y * PA_RELAIS, plage.y, d) || (plage.x > 0.0 && g >= smoothstep(plage.x * PA_RELAIS, plage.x, d) + 0.05)) discard; } }      // 0,05 : les deux reliefs ne sont pas tout à fait à la même distance ; mieux vaut deux fois la roche qu'un trou
#elif defined(BANCS)
	if (nu > 0.0) { float d = distance(v_w, g_eye); if (d < nu && grain(FRAGCOORD.xy) >= smoothstep(nu * PA_RELAIS, nu, d) + 0.05) discard; }
#elif !defined(PAROI)
	if (v_fondu.x > 0.0 || v_fondu.y < 1.0) { float g = grain(FRAGCOORD.xy); if (g < v_fondu.x || g >= v_fondu.y) discard; }
#endif
}
#ifdef TALUS
void light() { DIFFUSE_LIGHT += ro_lumiere(LIGHT_COLOR * ATTENUATION * v_sunlit, dot(NORMAL, LIGHT), 1.0); }
#else
void light() { DIFFUSE_LIGHT += ro_lumiere(LIGHT_COLOR * ATTENUATION * v_sunlit, dot(NORMAL, LIGHT), v_neige); }
#endif
