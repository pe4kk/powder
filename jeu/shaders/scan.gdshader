// Ultra : rochers d'après de vraies pierres scannées (tools/make_scans.py), avec la neige du jeu posée dessus. Placement, fondu d'une finesse à l'autre et raccord au sol : les mêmes que dans rocher.gdshader, à changer ensemble.
// Chaque sommet porte le repère de sa photo (NORMAL, TANGENT) : la pente lue dans scans_nor est celle de la vraie pierre, même sur un modèle de 80 faces vu de loin.
shader_type spatial;
#define ULTRA
#include "res://shaders/carte.gdshaderinc"
#include "res://shaders/air.gdshaderinc"
#include "res://shaders/cristal.gdshaderinc"
#include "res://shaders/roche.gdshaderinc"
global uniform vec3 g_mood;
uniform sampler2D sun_core : filter_linear, repeat_disable;
uniform sampler2D couleur : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D pente : filter_linear_mipmap_anisotropic, repeat_disable;      // rouge et vert : pente ; bleu : creux
uniform float fin = 700.0;
uniform vec2 plage = vec2(0.0, 1e6);
uniform float serre = 1.0;
varying vec3 v_w;
varying float v_neige;
varying flat float v_sunlit;
varying flat vec4 v_air;
varying flat vec2 v_fondu;
varying flat float v_teinte;
varying flat float v_plein;
varying flat float v_r;
varying flat float v_corr;
varying flat vec3 v_ta;
float grain(vec2 p) { return fract(52.9829189 * fract(dot(floor(p), vec2(0.06711056, 0.00583715)))); }
float ta_haut(vec2 p) {      // rocher.gdshader
	p = vec2(dot(p, vec2(0.86, 0.50)), dot(p, vec2(-0.50, 0.86))); float a = atan(p.y, p.x), ab = 0.5 + 0.5 * cos(a), loin = mix(1.45, 2.2, ab * ab) * (1.0 + 0.07 * sin(a * 3.0 + 1.0) + 0.05 * sin(a * 5.0)), t = clamp((length(p) - 0.42) / (loin - 0.42), 0.0, 1.0);
	return mix(0.24, 0.42, ab) * (0.9 + 0.16 * sin(a * 4.0 + 2.0)) * pow(1.0 - t, 1.6) * smoothstep(0.0, 0.22, t);
}
void vertex() {
	vec3 o = MODEL_MATRIX[3].xyz; float r = length(MODEL_MATRIX[1].xyz), d = distance(o, g_eye); bool vu = d >= plage.x * 0.85 && d < plage.y * 1.15;
	v_plein = 1.0; v_fondu = vec2(0.0, 1.0); float taille = serre;
	if (serre == 1.0 && IN_SHADOW_PASS) taille = mix(0.90, 1.0, smoothstep(plage.x * 0.85, plage.x + 0.001, d) * (1.0 - smoothstep(plage.y, plage.y * 1.15, d)));
	if (vu && !IN_SHADOW_PASS) { v_plein = ro_taille(r, d, r * abs(PROJECTION_MATRIX[1][1]) * VIEWPORT_SIZE.y * 0.5 / max(d, 0.1), fin); vu = v_plein > 0.0; v_fondu = vec2(smoothstep(plage.y * 0.85, plage.y * 1.15, d), plage.x > 0.0 ? smoothstep(plage.x * 0.85, plage.x * 1.15, d) : 1.0); }
	if (!vu) { VERTEX = vec3(0.0); POSITION = vec4(2.0, 2.0, 2.0, 1.0); }
	else {
		float h = ro_h(o.xz), e = ro_affiche(o.xz, h) - h; v_corr = o.y + e + INSTANCE_CUSTOM.a - h; v_w = (MODEL_MATRIX * vec4(VERTEX * taille, 1.0)).xyz + vec3(0.0, e, 0.0);
		v_teinte = INSTANCE_CUSTOM.r; v_r = r; v_ta = vec3(o.xz, INSTANCE_CUSTOM.b * min(r, 4.0) * (1.0 - smoothstep(280.0, 420.0, d)));
		VERTEX = transpose(mat3(MODEL_MATRIX)) * (v_w - o) / (r * r); POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(v_w, 1.0);
	}
	if (!IN_SHADOW_PASS) { v_air = air_objet(o, CAMERA_POSITION_WORLD); v_sunlit = smoothstep(0.31, 0.85, dot(textureLod(sun_core, core_uv(o.xz), 0.0).rgb, g_mood)); }
}
void fragment() {
	vec3 vue = CAMERA_POSITION_WORLD - v_w, nw; float dist = length(vue); vue /= dist; ROUGHNESS = 0.9; SPECULAR = 0.0; FOG = v_air;
	vec3 g = normalize(cross(dFdx(VERTEX), dFdy(VERTEX))); g *= sign(dot(g, VIEW)); g = normalize((INV_VIEW_MATRIX * vec4(g, 0.0)).xyz);      // la face elle-même
	mat3 rep = mat3(INV_VIEW_MATRIX) * mat3(normalize(TANGENT), normalize(BINORMAL), normalize(NORMAL));
	vec3 p = texture(pente, UV).rgb, m = vec3(p.xy * 2.0 - 1.0, 0.0); m.z = sqrt(max(0.02, 1.0 - dot(m.xy, m.xy))); vec3 nr = normalize(rep * m);
	vec3 q = textureLod(pente, UV, max(3.0, log2(length(fwidth(UV)) * 3000.0) + 1.0)).rgb, b = vec3(q.xy * 2.0 - 1.0, 0.0); b.z = sqrt(max(0.02, 1.0 - dot(b.xy, b.xy))); vec3 large = normalize(normalize(rep * b) + g * 0.8);      // les marches de la pierre, sans son grain : c'est là que la neige se pose
	float ao = COLOR.r * mix(0.35, 1.0, p.b), pres = (1.0 - smoothstep(25.0, 60.0, dist)) * step(UV.x, 0.5);
	vec3 c = texture(couleur, UV).rgb;
	if (pres > 0.0) {      // de près, la même pierre relue en plus petit : une photo étirée sur vingt mètres serait floue
		for (int i = 0; i < 2; i++) {
			float k = i == 0 ? pres : 1.0 - smoothstep(4.0, 11.0, dist); if (k <= 0.0) break;
			vec2 u = UV * vec2(2.0, 1.0) * v_r * (i == 0 ? 0.42 : 2.3) + v_teinte * 7.0, pli = fract(u * 0.5) * 2.0, sens = sign(1.0 - pli); u = vec2(0.10, 0.14) + vec2(0.37, 0.74) * abs(1.0 - pli);
			vec3 d = texture(couleur, u).rgb, f = texture(pente, u).rgb; c *= mix(vec3(1.0), clamp(d / 0.19, 0.35, 2.2), 0.60 * k); ao *= mix(1.0, 0.45 + 0.65 * f.b, k); nr = normalize(nr + mat3(rep[0], rep[1], vec3(0.0)) * vec3((f.xy * 2.0 - 1.0) * -sens, 0.0) * 0.55 * k);
		}
	}
	c = mix(vec3(dot(c, vec3(0.3, 0.55, 0.15))), c, 0.62) * 0.72 * (0.80 + 0.35 * v_teinte) * mix(0.42, 1.0, ao);
	float tache = air_noise(v_w.xz / 9.0 + v_w.y / 7.0); c *= mix(vec3(0.97, 0.99, 1.05), vec3(1.10, 0.98, 0.90), smoothstep(0.3, 0.75, tache)); c *= mix(vec3(1.0), vec3(1.22, 0.95, 0.82), 1.0 - smoothstep(420.0, 900.0, distance(v_w.xz, vec2(3760.0, 4090.0))));      // la roche rouille de l'Aiguille Rouge
	float hs = ro_h(v_w.xz), haut = v_w.y - hs - v_corr; if (v_ta.z > 0.0 && haut < v_ta.z * 0.45) haut -= v_ta.z * ta_haut((v_w.xz - v_ta.xy) / v_r);
	float parse = air_noise(v_w.xz * 0.8 + v_w.y * 0.5) * 0.6 + air_noise(vec2(v_w.x + v_w.z, v_w.y) * 4.5) * 0.4;      // soufflée : des marches pleines, d'autres nues
	float e = mix(large.y, nr.y, 0.35) - 0.47 + (parse - 0.5) * 0.30 - (1.0 - p.b) * 0.08, w = max(0.045 + 0.12 * smoothstep(30.0, 200.0, dist), fwidth(e)), s = smoothstep(-w, w, e);
	float pied = 0.06 + min(0.45, v_r * 0.12) * (0.25 + 1.2 * air_noise(v_w.xz * 1.4)) * (0.4 + 0.6 * ro_sol(v_w.xz).y), flou = max(0.05, fwidth(haut)); s = max(max(s, 1.0 - smoothstep(pied - flou, pied + flou, haut)), 1.0 - v_plein);      // la neige du sol remonte un peu sur la pierre
	if (s > 0.02) {
		vec3 ns = normalize(mix(mix(nr, large, 0.75), vec3(0.0, 1.0, 0.0), 0.35)); if (haut < 0.9 || v_plein < 1.0) ns = normalize(mix(ns, ro_sol(v_w.xz), max(1.0 - v_plein, 1.0 - smoothstep(0.1, 0.9, haut))));
		vec3 sn = ro_neige(v_w, ns, vue, dist, CR_ECHELLE, v_sunlit, nw) * mix(0.80, 1.0, ao); c = mix(c, sn, s); nr = normalize(mix(nr, nw, s));
	}
	AO = ro_penombre(v_w.xz, haut, dist); ALBEDO = c; v_neige = s; NORMAL = normalize((VIEW_MATRIX * vec4(nr, 0.0)).xyz);
	if (v_fondu.x > 0.0 || v_fondu.y < 1.0) { float k = grain(FRAGCOORD.xy); if (k < v_fondu.x || k >= v_fondu.y) discard; }
}
void light() { DIFFUSE_LIGHT += ro_lumiere(LIGHT_COLOR * ATTENUATION * v_sunlit, dot(NORMAL, LIGHT), v_neige); }
