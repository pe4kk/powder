// Tenue de ski : tissu technique noir. Le tombé vient d'une simulation (tools/make_tenue.py) ; coutures, zips et poches sont dans « relief »,
// « matiere » donne teinte (R), rugosité (G) et panneaux renforcés (B). COLOR = ombre des creux.
// LEGER (Très légère et Légère) : sans la trame, les grains fins de la neige ni les plis des articulations, trop petits pour s'y voir.
// part : 0 veste, 1 pantalon, 2 gants (COLOR.g : 1 tissu du dessus, 0 cuir de la paume ; .b : sangle du poignet), 3 capuche, 4 tour de cou (maille), 5 sac à dos (COLOR.g : toile, sangle, plastique, mousse ; .b : bout de sangle libre au vent).
// Chaque pièce a sa matière : laque souple de la veste, toile mate du pantalon, cuir lustré des gants, grosse toile du sac. Le noir reste noir : ce sont les reflets qui changent.
shader_type spatial;
render_mode cull_disabled;
uniform int part = 0;
uniform vec3 main_color : source_color = vec3(0.1);
uniform vec3 accent : source_color = vec3(0.07);
uniform sampler2D relief : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D matiere : filter_linear_mipmap_anisotropic, repeat_enable;
uniform float neige = 0.0;      // poudre accrochée, 0..1
uniform float vent = 0.0;       // vitesse, 0..1 : le tissu bat
uniform vec3 air = vec3(0.0, 0.0, -1.0);      // sens de l'air de la course, repère du skieur
uniform vec4 pli[6];            // genoux, coudes, hanches : place, flexion 0..1
uniform vec3 axe[6];            // le long du membre
uniform vec3 creux[6];          // vers l'intérieur de l'articulation
global uniform float g_beau;     // 1 en qualité Haute
global uniform vec4 g_haze;
#include "res://shaders/lisere.gdshaderinc"
#include "res://shaders/givre.gdshaderinc"
varying vec3 rp;
varying vec3 wn;

float h21(vec2 p) { vec3 q = fract(vec3(p.xyx) * vec3(0.1031, 0.1030, 0.0973)); q += dot(q, q.yzx + 33.33); return fract((q.x + q.y) * q.z); }
float vn2(vec2 p) { vec2 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f); return mix(mix(h21(i), h21(i + vec2(1, 0)), f.x), mix(h21(i + vec2(0, 1)), h21(i + vec2(1, 1)), f.x), f.y); }

void vertex() {
	rp = VERTEX;
	wn = (MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz;
	if (part != 2 && part < 4 && PROJECTION_MATRIX[3][3] < 0.5) {      // pas dans l'ombre du soleil (vue sans perspective) : à cette taille, rien ne s'y verrait
		vec3 g = vec3(0.0); float h = 0.0, ample = smoothstep(0.25, 0.85, COLOR.r);
		// tissu dans l'air de la course : plaqué devant, il se gonfle et ondule du côté abrité ; les vagues filent avec le vent. Calculé sur la place du point, sans rupture aux coutures
		if (vent > 0.0) {
			float abri = smoothstep(-0.30, 0.75, dot(NORMAL, air)), a = vent * abri * ample * (part == 3 ? 1.3 : part == 1 ? 1.0 + 0.5 * smoothstep(0.75, 0.25, VERTEX.y) : 1.0), f = dot(VERTEX, air);
			vec3 k1 = air * 28.0 + vec3(9.0, 37.0, 0.0), k2 = air * 52.0 + vec3(-31.0, 63.0, 0.0); float p1 = dot(VERTEX, k1) - TIME * 41.0, p2 = dot(VERTEX, k2) - TIME * 67.0 + 1.7 * sin(f * 9.0 + TIME * 5.3);
			float raf = 0.72 + 0.28 * sin(TIME * 3.1 + 2.0 * sin(TIME * 1.27));      // rafales
			h += a * raf * (0.0085 + 0.0070 * sin(p1) + 0.0026 * sin(p2)) - 0.0015 * vent * (1.0 - abri); g += a * raf * (0.0070 * cos(p1) * k1 + 0.0026 * cos(p2) * k2);
		}
		// plis aux articulations : le tissu se tasse au creux des genoux, des coudes et des hanches, d'autant plus qu'ils sont fléchis
#ifndef LEGER
		if (part < 2) for (int i = 0; i < 6; i++) {
			vec4 c = pli[i]; if (c.w <= 0.02) continue;
			vec3 q = VERTEX - c.xyz; float d2 = dot(q, q); if (d2 > 0.055) continue;
			float w = c.w * exp(-d2 / 0.013) * (0.30 + 0.70 * smoothstep(-0.05, 0.05, dot(q, creux[i]))) * smoothstep(0.1, 0.5, COLOR.r), u = dot(q, axe[i]);
			vec3 t = cross(axe[i], creux[i]); vec3 k = axe[i] * 215.0 + creux[i] * 40.0; float v = dot(q, t), ph = dot(q, k) * (0.82 + 0.10 * sin(float(i) * 2.7)) + 1.9 * sin(v * 23.0 + float(i) * 2.1) + 0.8 * sin(v * 57.0 + u * 40.0);
			w *= 0.72 * (0.28 + 0.72 * smoothstep(-0.7, 0.8, sin(v * 38.0 + u * 61.0 + float(i) * 1.3) + 0.6 * sin(u * 97.0 - v * 21.0)));      // plis inégaux, qui naissent et meurent : jamais des rides d'eau régulières
			h += w * 0.0065 * sin(ph); g += w * 0.0065 * cos(ph) * (k * 0.82 + t * 43.7 * cos(v * 23.0 + float(i) * 2.1));
		}
#endif
		VERTEX += NORMAL * h; NORMAL = normalize(NORMAL - (g - NORMAL * dot(g, NORMAL)));
	}
#ifndef LEGER
	else if (part == 5 && vent > 0.0 && COLOR.b > 0.02) {      // bouts de sangle : ils se couchent dans le vent et claquent, de plus en plus vers le bout
		float w = COLOR.b * COLOR.b * vent, f = TIME * 27.0 - COLOR.b * 5.0 + VERTEX.x * 40.0; VERTEX += air * w * 0.045 + (vec3(0.8, 0.35, 0.25) * sin(f) + vec3(0.2, 0.6, 0.3) * sin(f * 1.7 + 1.0)) * w * 0.011;
	}
#endif
}

void fragment() {
	vec3 n = vec3(0.5, 0.5, 1.0); vec3 k = vec3(0.35355, 0.62, 0.0);
	if (part < 2) { n = texture(relief, UV).xyz; k = texture(matiere, UV).rgb; }
	float tint = k.r * k.r * 8.0;
	vec3 c = mix(main_color, accent, k.b) * tint;
	float rough = clamp(k.g * 0.55 + 0.42 + 0.06 * k.b, 0.0, 1.0), mat = part == 1 ? 0.80 : 1.0;      // mat : force des reflets
	// trame du tissu : fine toile croisée, armature anti-déchirure sur les panneaux ; s'efface avec la distance
	vec2 m = part == 1 ? UV * vec2(0.70, 1.0) : part == 0 ? (UV.y > 0.5 ? UV * vec2(1.26, 1.92) : UV * vec2(0.50, 1.32)) : part == 5 ? UV : part == 3 ? vec2(rp.x, rp.y + rp.z) : vec2(rp.x + rp.z, rp.y);
	int sm = part == 5 ? int(COLOR.g * 3.0 + 0.5) : 0; if (part == 5) { k.b = sm == 0 ? 1.0 : 0.0; c = main_color * (sm == 0 ? 1.0 : sm == 1 ? 0.62 : sm == 2 ? 0.45 : 1.15); rough = sm == 2 ? 0.34 : sm == 1 ? 0.88 : 0.66; if (sm == 3) k.r = 0.62; }
#ifndef LEGER
	float px = max(fwidth(m.x), fwidth(m.y));
	float near = 1.0 - smoothstep(0.0003, 0.0011, px);
	vec2 t = m * 6283.0 / 1.6; float weave = sin(t.x + t.y) * 0.5 + 0.5; vec2 rip = smoothstep(0.86, 1.0, abs(cos(m * 3.14159 / 0.0065)));
	c *= mix(1.0, 0.82 + 0.30 * weave + 0.18 * max(rip.x, rip.y) * k.b, near);
	n.xy += (vec2(cos(t.x + t.y)) * 0.035 + (rip - 0.12) * 0.03 * k.b) * near;
#endif
	if (part == 4) { vec2 q = vec2(atan(rp.x, rp.z) * 0.09, rp.y) / 0.0042; float rib = abs(sin(q.x * 3.14159)); c *= 0.70 + 0.45 * rib * (0.75 + 0.25 * sin(q.y * 6.2832 + 3.14159 * floor(q.x))); rough = 0.95; mat = 0.6; n.x += cos(q.x * 6.2832) * 0.10; }
	if (part == 2) {
#ifdef LEGER
		rough = 0.61;
#else
		float dessus = smoothstep(0.46, 0.54, COLOR.g), sg = smoothstep(0.45, 0.55, COLOR.b), px2 = max(fwidth(UV.x), fwidth(UV.y)), pr = 1.0 - smoothstep(0.0004, 0.0016, px2);
		float cuir = gv_n(UV * vec2(520.0, 430.0)) * 0.6 + gv_n(UV * 1150.0) * 0.4;      // grain du cuir ; dessus en tissu, trame croisée
		vec2 q = UV * 6283.0 / 2.2; float tr = sin(q.x + q.y) * sin(q.x - q.y), coud = 1.0 - smoothstep(0.035, 0.09, abs(COLOR.g - 0.5)), pt = step(0.35, fract((UV.x + UV.y) * 260.0));
		c *= mix(0.86 + 0.34 * (cuir - 0.5) * pr, 1.05 + 0.16 * tr * pr, dessus) * (1.0 - 0.45 * coud) + 0.55 * coud * pt * pr; rough = mix(0.36 + 0.20 * cuir * pr, 0.74, dessus); mat = mix(1.7, 0.8, dessus);
		n.xy += mix(vec2(gv_n(UV * 520.0) - 0.5, gv_n(UV * 520.0 + 9.0) - 0.5) * 0.22, vec2(cos(q.x), cos(q.y)) * 0.05, dessus) * pr;
		c = mix(c, main_color * (0.70 + 0.25 * step(0.5, fract(UV.y * 420.0)) * pr), sg); rough = mix(rough, 0.88, sg); mat = mix(mat, 0.6, sg);
#endif
	}
	if (part == 5 && sm == 1) c *= 0.85 + 0.3 * step(0.5, fract(UV.y * 330.0));
#ifndef LEGER
	if (part == 5) { mat = sm == 1 ? 0.7 : sm == 2 ? 1.2 : 1.35; if (sm == 0 || sm == 3) { vec2 q = UV * 6283.0 / 2.6; float gt = 1.0 - smoothstep(0.0005, 0.0019, px); n.xy += vec2(cos(q.x), cos(q.y)) * 0.10 * gt; c *= 1.0 + 0.22 * sin(q.x) * sin(q.y) * gt; rough = 0.58; } }
#endif
	// tenue noire : bien noire, avec juste assez de reflet pour que les plis se lisent ; les couleurs vives ne changent pas
	float nuit = 1.0 - smoothstep(0.0, 0.07, dot(c, vec3(0.3, 0.5, 0.2)));      // 1 : tissu noir
	if (part != 5 || sm == 0 || sm == 3) { if (g_beau > 0.5) c = c * (1.0 - 0.28 * nuit) + vec3(0.0024, 0.0028, 0.0037) * (0.55 + 0.9 * k.r) * nuit; else { c += vec3(0.0036, 0.0041, 0.0050) * (0.55 + 0.9 * k.r) * nuit; nuit = 0.0; } }      // sans la lumière du ciel de la Haute, le même noir ferait une tache
	float ao = mix(0.35, 1.0, smoothstep(0.05, 0.75, COLOR.r)); if (sm == 1 || sm == 3) ao = max(ao, 0.88);      // bretelles et ceinture : collées à la veste, leur creux mesuré vaut 0, elles devenaient des bandes noires plates
	// poudre accrochée au tissu : motif posé sur les UV (m, en mètres), jamais sur rp, qui suit la pose et ferait glisser les grains
	float ht = 1.06 - UV.y * 0.98, bas = part == 1 ? 1.0 - smoothstep(0.03, 0.46, ht) : 0.0;
	float s = part == 4 ? 0.0 : neige * (bas * 0.88 + 0.30 * smoothstep(0.25, 0.95, wn.y) + 0.10 * (1.0 - ao));      // d'abord le bas des jambes, puis épaules, cuisses et plis
	float sn = 0.0;
#ifndef LEGER
	if (part == 1) s = max(s, 0.26 * (1.0 - smoothstep(0.02, 0.17, ht)));      // sur piste aussi, les skis blanchissent un peu l'ourlet
#endif
	if (s > 0.01) {
		vec2 g = part == 2 || part == 3 ? UV * 0.5 : m;
#ifdef LEGER
		float gros = vn2(g * vec2(24.0, 17.0)) * 0.55 + vn2(g * 58.0 + 7.3) * 0.45, q = gros * 0.62 + 0.19;                               // plaques de quelques centimètres
		sn = max(smoothstep(0.88 - s * 0.95, 1.14 - s * 0.95, q), smoothstep(0.10, 0.90, s) * (0.05 + 0.50 * smoothstep(0.35, 0.80, q)));
#else
		vec2 gv = givre(g + (n.xy - 0.5) * 0.004, clamp(s, 0.0, 1.0), px); sn = gv.x;
		n.xy = mix(n.xy, vec2(0.5) + (vec2(gv_n(g * 71.0 + vec2(8.3, 7.3)), gv_n(g * 71.0 + vec2(7.3, 8.3))) - vec2(gv_n(g * 71.0 + 7.3))) * 0.35, gv.y * 0.8);      // la plaque efface la trame et prend du relief
#endif
	}
	c = mix(c, vec3(0.86, 0.90, 0.96), sn); rough = mix(rough, 0.92, sn);
	ALBEDO = c * (FRONT_FACING ? 1.0 : 0.4);
	AO = ao; AO_LIGHT_AFFECT = 0.55;
	ROUGHNESS = rough; SPECULAR = 0.26 * (1.0 - 0.38 * nuit);
#ifndef LEGER
	SPECULAR = clamp(0.24 * mat, 0.0, 0.5);
#endif
	NORMAL_MAP = n; NORMAL_MAP_DEPTH = part < 2 ? 1.0 + 0.45 * g_beau : 0.6;
	// Haute : la neige renvoie la lumière par dessous et le ciel par dessus ; à contre-jour, plis et coutures restent lisibles au lieu d'une tache d'encre
	if (g_beau > 0.5) { vec3 no = normalize(wn);
#ifndef LEGER
		if (part < 2) no = normalize((INV_VIEW_MATRIX * vec4(TANGENT * (n.x * 2.0 - 1.0) + BINORMAL * (n.y * 2.0 - 1.0) + NORMAL, 0.0)).xyz);      // la lumière du ciel suit aussi les plis et les coutures du relief
#endif
		EMISSION = (c * 0.85 + 0.012) * mix(vec3(0.55, 0.52, 0.50), g_haze.rgb, 0.5 + 0.5 * no.y) * (0.35 + 0.65 * no.y * no.y) * ao * (0.45 + 1.1 * k.r) * (1.0 - sn) + lisere(NORMAL, VIEW, (VIEW_MATRIX * vec4(g_sun, 0.0)).xyz) * (part == 5 ? 0.18 : 0.52) * ao * ao; }
	RIM = 0.42 * (1.0 - sn) * (1.0 - 0.25 * nuit); RIM_TINT = 0.3;      // liseré de lumière du ciel : le noir se détache toujours
}
