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
global uniform vec3 g_mood;
uniform sampler2D sun_core : filter_linear, repeat_disable;
varying flat float v_sunlit;
varying flat vec4 v_air;
varying vec3 v_w;
varying float v_ecart;     // de combien le bloc a suivi le sol affiché : la photo, elle, ne glisse pas
#if !defined(PAROI) || defined(CARREAU)
varying float v_corr;       // hauteur de la neige affichée ici = ro_h(point) + v_corr
#endif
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
// TRAIT : force du relief photographié ; SOMBRE, CLAIR : la pierre ; TIENT : pente où la neige tient ; LISSE : effacement des triangles des parois
const float TRAIT = 0.75, TIENT = 0.61, LISSE = 0.45; const vec3 SOMBRE = vec3(0.036, 0.041, 0.055), CLAIR = vec3(0.125, 0.136, 0.158);
#ifdef PAROI
#ifdef BANCS
varying vec3 v_lit;         // où lire le relief fin
varying vec2 v_sur;         // part de la deuxième lecture ; force du relief ici (0 au loin)
uniform float nu = 0.0;                  // les triangles nus commencent à cette distance (en deçà : carreaux)
uniform float tuile_lod = 1.0;
uniform float maillon = 0.0;             // 1 : dernière finesse, son relief s'efface au bout
#endif
varying vec3 v_bord;       // distance aux trois côtés libres du triangle, en mètres / 31,9 (tools/make_bords_parois.py)
varying vec3 v_lisse;       // pente du relief, sans les triangles
#else
uniform float serre = 1.0;               // modèle rétréci, pour les ombres
varying flat float v_plein; // 0 : bloc fondu dans la neige du fond
varying flat float v_r;
#if !defined(LEGER) && !defined(TALUS)
uniform sampler2D roche_relief : filter_linear_mipmap, repeat_enable;      // bancs et fissures des grands blocs (tools/make_parois.py)
#endif
varying flat vec3 v_ta;     // talus du bloc : centre (x, z) et hauteur (0 : pas de talus)
// hauteur du talus de neige au-dessus du sol, en rayons du bloc : même formule que Rocks._haut ; p : position autour du bloc, en rayons
float ta_haut(vec2 p) {
	p = vec2(dot(p, vec2(0.86, 0.50)), dot(p, vec2(-0.50, 0.86))); float a = atan(p.y, p.x), ab = 0.5 + 0.5 * cos(a), loin = mix(1.45, 2.2, ab * ab) * (1.0 + 0.07 * sin(a * 3.0 + 1.0) + 0.05 * sin(a * 5.0)), t = clamp((length(p) - 0.42) / (loin - 0.42), 0.0, 1.0);
	return mix(0.24, 0.42, ab) * (0.9 + 0.16 * sin(a * 4.0 + 2.0)) * pow(1.0 - t, 1.6) * smoothstep(0.0, 0.22, t);
}
#endif
#endif
void vertex() {
	vec3 o = MODEL_MATRIX[3].xyz;
#ifdef CARREAU
	vec3 g = o + (MODEL_MATRIX[0].xyz + MODEL_MATRIX[1].xyz + MODEL_MATRIX[2].xyz) / 3.0; float dg = distance(g, g_eye); mat3 f = mat3(MODEL_MATRIX);
	if (dg < plage.x || dg >= plage.y || dot(g - CAMERA_POSITION_WORLD, -INV_VIEW_MATRIX[2].xyz) < -40.0) { VERTEX = vec3(0.0); POSITION = vec4(2.0, 2.0, 2.0, 1.0); }
	else {
		v_w = o + f * VERTEX; float h = ro_h(v_w.xz), ecart = ro_affiche(v_w.xz, h) - h; const float e = 6.0; v_ecart = ecart; v_corr = ecart; v_teinte = 0.5; v_bord = vec3(1.0);
		v_lisse = normalize(vec3(h - ro_h(v_w.xz + vec2(e, 0.0)), e, h - ro_h(v_w.xz + vec2(0.0, e))));
		// d'une finesse à l'autre, chaque point glisse vers le milieu de ses deux voisins que la suivante garde : ni saut, ni jour entre deux carreaux
		vec3 ou; float w; float d = distance(v_w, g_eye), t = smoothstep(mix(plage.y, plage.x, 0.55), plage.y - 11.0, d), y = pa_relief(v_w, v_lisse, pa_bord(v_w.xz), h, tuile_lod, ou, w); v_lit = ou; v_sur.x = w;
		if (maillon > 0.5) { y = mix(y, pa_loin(v_lisse), t); v_sur.y = 1.0 - t; }
		else { v_sur.y = 1.0; if (t > 0.0 && UV != vec2(0.0)) { vec3 k, u = f * vec3(UV, -UV.x - UV.y); float l; y = mix(y, 0.5 * (pa_relief(v_w + u, v_lisse, pa_bord(v_w.xz + u.xz), h, tuile_lod, k, l) + pa_relief(v_w - u, v_lisse, pa_bord(v_w.xz - u.xz), h, tuile_lod, k, l)), t); } }
		v_w += v_lisse * y; v_w.y += ecart; vec3 q = (VIEW_MATRIX * vec4(v_w, 1.0)).xyz; float l = length(q); VERTEX = q; NORMAL = mat3(VIEW_MATRIX) * v_lisse;
		vec4 a = PROJECTION_MATRIX * vec4(q, 1.0), b = PROJECTION_MATRIX * vec4(q * (1.0 - clamp((l - 50.0) * 0.008, 0.0, 1.6) / l), 1.0); POSITION = vec4(a.xy, b.z / b.w * a.w, a.w); o = v_w;
	}
#elif defined(PAROI)
	v_w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; vec3 v_brut = v_w; float h = ro_h(v_w.xz), ecart = ro_affiche(v_w.xz, h) - h; v_ecart = ecart; v_w.y += ecart; VERTEX.y += ecart; o = v_w;
	v_bord = CUSTOM0.a > 0.5 ? CUSTOM0.rgb : vec3(1.0); v_teinte = fract(dot(NORMAL, vec3(37.1, 91.7, 53.3)));
	const float e = 6.0;
#ifdef LEGER
	v_lisse = NORMAL;
#else
	v_lisse = normalize(vec3(h - ro_h(v_w.xz + vec2(e, 0.0)), e, h - ro_h(v_w.xz + vec2(0.0, e))));
#endif
	// une paroi suit le sol à quelques décimètres : loin, on la rapproche un peu de l'œil (sans la déplacer à l'écran), sinon la neige du sol la traverse par taches qui bougent
	vec3 q = (VIEW_MATRIX * vec4(v_w, 1.0)).xyz; float l = length(q); vec4 a = PROJECTION_MATRIX * vec4(q, 1.0), b = PROJECTION_MATRIX * vec4(q * (1.0 - clamp((l - 50.0) * 0.008, 0.0, 1.6) / l), 1.0);
	POSITION = IN_SHADOW_PASS ? a : vec4(a.xy, b.z / b.w * a.w, a.w);
#ifdef BANCS
	vec3 ou; float w; pa_relief(v_w - vec3(0.0, ecart, 0.0), v_lisse, 9.0, -1e4, 4.0, ou, w); v_lit = ou; v_sur = vec2(w, 0.0);
	{ vec3 av = v_lisse * pa_loin(v_lisse); v_w += av; VERTEX += av; o = v_w; q = (VIEW_MATRIX * vec4(v_w, 1.0)).xyz; l = length(q); a = PROJECTION_MATRIX * vec4(q, 1.0); b = PROJECTION_MATRIX * vec4(q * (1.0 - clamp((l - 50.0) * 0.008, 0.0, 1.6) / l), 1.0); POSITION = IN_SHADOW_PASS ? a : vec4(a.xy, b.z / b.w * a.w, a.w); }
	if (nu > 0.0 && distance(v_brut + CUSTOM1.xyz, g_eye) < nu) POSITION = vec4(2.0, 2.0, 2.0, 1.0);      // un carreau le dessine
#endif
#else
	float r = length(MODEL_MATRIX[1].xyz), d = distance(o, g_eye); bool vu = d >= plage.x * 0.85 && d < plage.y * 1.15;
#ifndef TALUS
	v_plein = 1.0; float taille = serre;
	if (serre == 1.0) taille = mix(0.90, 1.0, smoothstep(plage.x * 0.85, plage.x + 0.001, d) * (1.0 - smoothstep(plage.y, plage.y * 1.15, d)));      // d'une finesse à l'autre : la nouvelle grandit dans l'ancienne, puis l'ancienne rétrécit dans la nouvelle ; rien ne change d'un coup
	if (vu && !IN_SHADOW_PASS) { v_plein = ro_taille(r, d, r * abs(PROJECTION_MATRIX[1][1]) * VIEWPORT_SIZE.y * 0.5 / max(d, 0.1), fin); vu = v_plein > 0.0; }
#endif
	if (!vu) { VERTEX = vec3(0.0); POSITION = vec4(2.0, 2.0, 2.0, 1.0); }      // une autre finesse le dessine : rien d'autre à calculer
	else {
		float h = ro_h(o.xz), e = ro_affiche(o.xz, h) - h; v_ecart = e; v_corr = o.y + e + INSTANCE_CUSTOM.a - h;
#ifdef TALUS
		// le talus épouse la neige du sol et rentre dedans au loin : ni bord visible, ni disparition d'un coup
		float f = 1.0 - smoothstep(fin * 0.6, fin, d), q = min(1.0, 4.0 / r); v_w = (MODEL_MATRIX * vec4(VERTEX.x, 0.0, VERTEX.z, 1.0)).xyz; vec3 g = mat3(MODEL_MATRIX) * NORMAL / r, s = ro_sol(v_w.xz);
		v_w.y = ro_h(v_w.xz) + v_corr + r * q * mix(-0.06, VERTEX.y, f); v_n = normalize(vec3(s.x / s.y + g.x / g.y * f * q, 1.0, s.z / s.y + g.z / g.y * f * q));
#else
		v_w = (MODEL_MATRIX * vec4(VERTEX * taille, 1.0)).xyz + vec3(0.0, e, 0.0);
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
	ALBEDO = ro_neige(v_w, normalize(v_n), vue, dist, CR_ECHELLE, nw); NORMAL = normalize((VIEW_MATRIX * vec4(nw, 0.0)).xyz);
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
	float t2 = dist < 60.0 ? air_noise(q0.xz * 6.5 + q0.y * 3.0) : 0.5;
#ifdef PAROI
	// la neige mord sur les bords libres, inégalement ; on ne voit plus les triangles
	vec3 lit = pa_lit(v_lit, v_sur.x, max(0.0, log2(max(fwidth(v_lit.z), 0.5 * fwidth(v_lit.x + v_lit.y)) * 512.0 + 1e-6) - 0.7));
	float b1 = pa_bord(v_w.xz), f1 = max(0.10, fwidth(b1)), pied = 0.0; if (b1 < 7.5) { float a = -0.25 + (7.0 * lit.g * lit.g + 0.4 * t2) * nm.y * nm.y; pied = (1.0 - smoothstep(a - f1, a + f1, b1)) * (1.0 - v_sur.y); }
#ifdef CARREAU
	float haut = v_w.y - ro_h(v_w.xz) - v_corr, flou = max(0.04, fwidth(haut)), large = 0.05 + 0.30 * t2 * lit.g; pied = max(pied, 1.0 - smoothstep(large - flou, large + flou, haut));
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
		vec3 g = texture(bancs, p / 41.0 + 0.37, 2.2).rgb, m = texture(bancs, p / 11.0, 1.4).rgb; float teinte = 0.6 + 0.8 * lit.g;
#else
		vec3 g = texture(bancs, p / 27.0 + 0.37).rgb, m = texture(dalle, p / 3.6, 0.7).rgb; float teinte = v_teinte;
#endif
		vec2 d = (g.xy - 0.5) * 1.5 + (m.xy - 0.5) * 1.9; float l = m.b * 2.0 * mix(1.0, g.b * 2.0, 0.65);
#ifndef PAROI
		// grand bloc : ses faces font un ou deux mètres ; les bancs et les fissures plus fins sont dans la lumière
		float gr = smoothstep(2.6, 4.5, v_r) * (1.0 - smoothstep(110.0, 220.0, dist));
		if (gr > 0.0) {
			const float C = 15.0; vec2 k = p / C + v_teinte * 7.3; float u = max(fwidth(p.x) + fwidth(p.y), C / 200.0) * 0.6; vec3 r0 = texture(roche_relief, k).rgb;
			vec2 pe = clamp((vec2(texture(roche_relief, k + vec2(u / C, 0.0)).r, texture(roche_relief, k + vec2(0.0, u / C)).r) - r0.r) * 0.42 / u, vec2(-1.3), vec2(1.3));
			d += vec2(-pe.x, pe.y) * gr / TRAIT; ao *= mix(1.0, clamp(0.12 + 1.6 * r0.b, 0.0, 1.2), gr);
		}
#endif
#ifdef PAROI
		// bancs et cassures plus fins que les mailles : dans la lumière, à toute distance ; plus de grands triangles unis
		vec2 pu = max(vec2(fwidth(v_lit.x + v_lit.y) * 0.5, fwidth(v_lit.z)), vec2(1.0 / 512.0)) * 0.7; float pl = max(0.0, log2(max(pu.x, pu.y) * 512.0));
		vec2 pg = (vec2(pa_lit(v_lit + vec3(pu.x, pu.x, 0.0), v_sur.x, pl).r, pa_lit(v_lit + vec3(0.0, 0.0, pu.y), v_sur.x, pl).r) - lit.r) / (pu * PA_FIN) * 2.2; pg = clamp(pg, vec2(-1.5), vec2(1.5));
		float replat = max(0.0, (pa_lit(v_lit + vec3(0.0, 0.0, 0.014), v_sur.x, max(pl, 3.0)).r - pa_lit(v_lit - vec3(0.0, 0.0, 0.004), v_sur.x, max(pl, 3.0)).r) * 4.0);      // haut des grands bancs, vu à 50 cm près
#endif
		if (dist < 45.0) {
#ifdef PAROI
			vec3 f = texture(dalle, p / 2.9).rgb;
#else
			vec3 f = texture(bancs, p.yx / 1.7).rgb;
#endif
			float k = 1.0 - smoothstep(15.0, 45.0, dist); d += (f.xy - 0.5) * 1.2 * k; l *= mix(1.0, f.b * 2.0, 0.7 * k);
		}
		nr = n + (t * d.x + b * d.y) * TRAIT; l = mix(1.0, l, 0.35 + 0.65 * TRAIT);
#ifdef PAROI
		nr += vec3(-pg.x * (1.0 - v_sur.x), pg.y, -pg.x * v_sur.x);
#endif
		nr = normalize(nr);
		c = mix(SOMBRE, CLAIR, smoothstep(0.15, 1.9, l)) * (0.80 + 0.40 * teinte) * mix(vec3(1.0), vec3(1.08, 1.0, 0.92), smoothstep(0.35, 0.75, g.b)) * mix(0.40, 1.0, ao) * rouille;
		c *= mix(vec3(1.0), vec3(1.22, 1.08, 0.94), 1.0 - v_sunlit * smoothstep(-0.05, 0.25, dot(n, g_sun)));      // à l'ombre, un gris moins bleu
		// neige sur les replats, vrais et photographiés : elle suit les bancs ; loin, le bord s'adoucit au lieu de scintiller
#ifdef PAROI
		d = (g.xy - 0.5) * 1.5 + (texture(bancs, p / 11.0, 3.2).xy - 0.5) * 2.4;      // la neige suit les bancs, jamais le grain : une tache à peine plus grande qu'un point de l'écran clignoterait
#endif
#ifdef PAROI
		vec3 nb = n + (t * d.x + b * d.y) * TRAIT + vec3(0.0, replat, 0.0);
#else
		vec3 nb = n + (t * d.x + b * d.y) * TRAIT;
#endif
		float e = mix(n.y, normalize(nb).y, 0.62) - TIENT + (air_noise(v_w.xz / 17.0) - 0.5) * 0.16;
#ifndef PAROI
		e -= 0.10;
#endif
		float w = max(0.035 + 0.14 * smoothstep(30.0, 160.0, dist) + 0.06 * smoothstep(200.0, 900.0, dist), 1.6 * fwidth(e)); s = smoothstep(-w, w, e); ns = normalize(mix(nr, vec3(0.0, 1.0, 0.0), 0.35));
	}
#endif
	s = max(max(s, pied), 1.0 - plein);
	if (s > 0.0) {
#ifdef PAROI
		ns = normalize(mix(ns, normalize(v_lisse), 0.75));
#elif defined(LEGER)
		if (haut < 0.9 || plein < 1.0) ns = normalize(mix(ns, normalize(vec3(hs - ro_h(v_w.xz + vec2(3.0, 0.0)), 3.0, hs - ro_h(v_w.xz + vec2(0.0, 3.0)))), max(1.0 - plein, 1.0 - smoothstep(0.1, 0.9, haut))));
#else
		if (haut < 0.9 || plein < 1.0) ns = normalize(mix(ns, ro_sol(v_w.xz), max(1.0 - plein, 1.0 - smoothstep(0.1, 0.9, haut))));
#endif
		vec3 sn = ro_neige(v_w, ns, vue, dist, CR_ECHELLE, nw); c = mix(c, sn, s); nr = normalize(mix(nr, nw, s));
	}
	ALBEDO = c; v_neige = s; NORMAL = normalize((VIEW_MATRIX * vec4(nr, 0.0)).xyz);
#endif
}
#ifdef TALUS
void light() { DIFFUSE_LIGHT += ro_lumiere(LIGHT_COLOR * ATTENUATION * v_sunlit, dot(NORMAL, LIGHT), 1.0); }
#else
void light() { DIFFUSE_LIGHT += ro_lumiere(LIGHT_COLOR * ATTENUATION * v_sunlit, dot(NORMAL, LIGHT), v_neige); }
#endif
