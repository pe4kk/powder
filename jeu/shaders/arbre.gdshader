// Arbres réalistes de près (qualité Haute) : branches scannées sur cartes pliées, neige posée dessus (tools/make_arbres.py).
// Relève des niveaux, comme sapin.gdshader : branche par branche entre « près », « moyen » et « tuile » (r_in, r_out) ; arbre par arbre, en fondu, vers les images de loin (r_loin).
// Variantes choisies par Arbres.matieres : PRES (aiguilles en relief), FONDU (s'efface entre l'œil et le skieur), RELAIS (niveau « tuile »), SEUL (aucun arbre détaillé à côté).
shader_type spatial;
render_mode cull_disabled, alpha_to_coverage;
//DEFINIR
#include "res://shaders/carte.gdshaderinc"
#include "res://shaders/air.gdshaderinc"
#include "res://shaders/arbre.gdshaderinc"
global uniform vec3 g_mood;
global uniform vec3 g_eye;
uniform sampler2D sun_core : filter_linear, repeat_disable;
uniform sampler2D t_col : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D t_nor : filter_linear_mipmap, repeat_disable;
uniform sampler2D t_eco : source_color, filter_linear_mipmap, repeat_enable;
uniform float r_in = 0.0;
uniform float r_out = 0.0;
uniform float shadow_all = 0.0;
uniform float r_loin = 120.0;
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
varying flat vec4 v_arbre;      // soleil, clarté, tirage, neige en plus
varying flat vec2 v_show;
varying float v_h;
varying vec3 v_n;
varying float v_blanc; varying float v_bout;
varying flat float v_pin;
void vertex() {
	v_pin = INSTANCE_CUSTOM.r >= 0.0 && INSTANCE_CUSTOM.a < 0.0 ? 1.0 : 0.0; v_h = COLOR.b * 0.96 + 0.02; vec3 o = MODEL_MATRIX[3].xyz; float d = distance(o.xz, g_eye.xz), t = fract(o.x * 0.37 + o.z * 0.61);
#ifndef JEUNE
	vec2 off = (MODEL_MATRIX * vec4(VERTEX.x, 0.0, VERTEX.z, 0.0)).xz; VERTEX.y += dot(INSTANCE_CUSTOM.gb, off) / length(MODEL_MATRIX[1].xyz) * (1.0 - smoothstep(0.02, 0.10, VERTEX.y));
#endif
#ifdef FONDU
	VERTEX = branches(MODEL_MATRIX, VERTEX);
#endif
	v_show = vec2(r_in > 0.0 ? smoothstep(r_in - 2.0, r_in + 2.0, d) : 1.0, r_out > 0.0 ? smoothstep(r_out - 2.0, r_out + 2.0, d) : 0.0);
	if (IN_SHADOW_PASS) v_show = vec2(shadow_all > 0.5 ? 1.0 : step(0.5, v_show.x), step(0.5, v_show.y));
#ifndef SEUL
	if (v_h >= v_show.x || v_h < v_show.y) VERTEX = vec3(0.0);
#endif
#ifdef RELAIS
	v_loin = arbre_relais(d, r_loin, t); if (v_loin >= 1.0) VERTEX = vec3(0.0);
#endif
	if (!IN_SHADOW_PASS) {
		v_n = normalize(MODEL_NORMAL_MATRIX * NORMAL); v_air = air_objet(o, CAMERA_POSITION_WORLD);
		v_arbre = vec4(smoothstep(0.31, 0.85, dot(textureLod(sun_core, core_uv(o.xz), 0.0).rgb, g_mood)), abs(INSTANCE_CUSTOM.r), t, (fract(t * 7.13) - 0.5) * 0.22);
	}
}
void fragment() {
#ifdef FONDU
	{ vec3 w = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz - eye, d = focus - eye; float l = length(d); d /= l; float a = dot(w, d); if (!IN_SHADOW_PASS && a < l + 0.4 && v_h < 1.02 * (1.0 - smoothstep(0.9, 2.1, length(w - d * a)))) discard; }
#endif
#ifdef RELAIS
	if (v_loin > arbre_grain(FRAGCOORD.xy)) discard;
#endif
	vec3 n = normalize(v_n), c, c0 = vec3(0.0); float s = 0.0, occ = COLOR.r;
	if (COLOR.a > 0.25) {
		vec4 t = texture(t_col, UV); float neige = texture(t_nor, UV).b; vec2 ux = dFdx(UV) * vec2(4096.0, 2048.0), uy = dFdy(UV) * vec2(4096.0, 2048.0);
		float nu = step(COLOR.a, 0.75), a = t.a * (1.0 + (0.42 - 0.06 * v_pin) * max(0.0, 0.5 * log2(max(dot(ux, ux), dot(uy, uy)))));      // de loin, l'image réduite perd ses aiguilles fines : on les lui rend
		s = smoothstep(0.0, 0.16, neige - 0.15 * step(COLOR.a, 0.75) + COLOR.g * 0.62 + v_arbre.w - 0.74) * step(0.001, COLOR.g) * step(0.08, neige); a = max(a, s * mix(0.95, smoothstep(0.05, 0.4, t.a), max(nu, v_pin * 0.8)));
		a *= smoothstep(0.04, 0.26, abs(dot(normalize(cross(dFdx(VERTEX), dFdy(VERTEX))), VIEW)));      // carte vue par la tranche : effacée
		ALPHA = a;      // bords adoucis par le lissage de l'image (4 points par pixel en Haute)
		c0 = t.rgb; c = COLOR.a > 0.75 ? arbre_vert(t.rgb, COLOR.b, v_arbre.z, v_arbre.y) * (1.0 + 0.8 * v_pin) : t.rgb * vec3(0.60, 0.67, 0.78) * mix(0.75, 1.15, COLOR.b);
#ifdef PRES
		vec3 w = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz, dx = dFdx(w), dy = dFdy(w), T = normalize(dx * uy.y - dy * ux.y + 1e-6), B = normalize(dy * ux.x - dx * uy.x + 1e-6); vec2 q = (texture(t_nor, UV).rg * 2.0 - 1.0) * (1.0 - 0.75 * s);
		n = normalize(n + (T * q.x - B * q.y) * sign(ux.x * uy.y - ux.y * uy.x) * 0.75);
		if (s > 0.0) { vec3 r = air_noise_d((w.xz + w.y * vec2(0.6, 0.4)) * 9.0); n = normalize(mix(n, normalize(vec3(n.x * 0.5, 1.0, n.z * 0.5) - vec3(r.y, 0.0, r.z) * 0.20), s)); }
#else
		n = normalize(mix(n, vec3(n.x * 0.5, 1.0, n.z * 0.5), s * 0.7));
#endif
	} else { ALPHA = 1.0; c0 = texture(t_eco, UV).rgb; c = c0 * 0.95; s = 0.7 * smoothstep(0.86, 1.04, dot(n.xz, vec2(-0.75, 0.55)) + c.g * 2.4); }
	ALPHA_SCISSOR_THRESHOLD = 0.32; ALPHA_ANTIALIASING_EDGE = 0.36; ALPHA_TEXTURE_COORDINATE = UV;
	ALBEDO = mix(c * mix(0.30, 1.0, occ), arbre_neige(occ), s); AO = mix(0.28, 1.0, occ); AO_LIGHT_AFFECT = 0.35; v_blanc = s; v_bout = occ * occ;
#ifdef CUISSON
	vec3 q = cuit == 0 ? pow(c0 * mix(0.72, 1.15, COLOR.b), vec3(1.0 / 2.2)) : cuit == 1 ? vec3(n.xy * 0.5 + 0.5, 1.0) : vec3(s, occ, 1.0); ALBEDO = pow(q, vec3(2.2));      // pour tools/bake_arbres_loin.gd
#endif
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz); ROUGHNESS = 0.9; SPECULAR = 0.0; FOG = v_air;
}
void light() { DIFFUSE_LIGHT += LIGHT_COLOR * v_arbre.x * arbre_lumiere(NORMAL, LIGHT, VIEW, v_blanc, ATTENUATION, v_bout); }
