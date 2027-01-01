// Arbres à facettes : couleur par sommet, une teinte par exemplaire. Les niveaux de détail se fondent l'un dans l'autre, arbre par arbre (r_in, r_out : distances en m).
shader_type spatial;
#include "res://shaders/carte.gdshaderinc"
#include "res://shaders/air.gdshaderinc"
#include "res://shaders/bois.gdshaderinc"
global uniform vec3 g_mood;
uniform sampler2D sun_core : filter_linear, repeat_disable;
//INCLURE
varying flat vec4 v_air;
varying flat float v_sunlit;
uniform float r_in = 0.0;
uniform float r_out = 0.0;                // 0 : pas de limite
uniform float ample = 0.0;                // élargissement de 60 à 200 m, repris ensuite par sapin_loin.gdshader (le pin cembro est déjà assez plein)
uniform float shadow_all = 0.0;          // 1 : porte aussi l'ombre du niveau plus fin
global uniform vec3 g_eye;
varying flat vec2 v_show;
varying vec3 v_tint;
global uniform float g_beau; varying float v_bas;      // Haute : cœur et bas de l'arbre plus sombres, bouts de branches clairs
varying flat float v_h;                  // tirage de la facette : les arbres apparaissent et s'effacent facette par facette, sans tramage de points
varying float v_vert; varying float v_pied;      // v_pied : bourrelet au pied, même blanc que le sol
global uniform vec3 g_soleil;      // voir cristal.gdshaderinc
// Haute : vert d'épicéa (sombre, un peu olive) au lieu du bleu-vert, écorce gris-brun au lieu du rouge
vec3 verts(vec3 c) { float l = dot(c, vec3(0.30, 0.59, 0.11)); return c.g > c.r ? mix(c, l * vec3(0.72, 1.08, 0.50), 0.62) * 0.92 : mix(c, l * vec3(1.12, 0.98, 0.84), 0.55); }
void vertex() { v_h = fract(dot(round(NORMAL * 60.0), vec3(0.6180, 0.3247, 0.7549)) + dot(COLOR.rgb, vec3(71.3, 137.1, 291.7))); float v = abs(INSTANCE_CUSTOM.r); v_tint = vec3(v, v * bois_vert(INSTANCE_CUSTOM.a), v * 0.98);      // signes : espèce, pour les modèles de loin
	v_pied = 1.0 - smoothstep(0.055, 0.075, VERTEX.y);
	if (g_cloud_low.a < 0.0 && NORMAL.y > -0.15 && fract(v_h * 7.31) < (COLOR.g > COLOR.r ? 0.28 : 0.60 * step(0.035, length(VERTEX.xz))) * air_frais()) COLOR.rgb = vec3(0.76, 0.80, 0.865);      // il vient de neiger : des facettes de plus sont blanches
	VERTEX = bois_facette(VERTEX, bois_nu(INSTANCE_CUSTOM.a), COLOR.r > COLOR.g && COLOR.b < 0.5 && length(VERTEX.xz) < 0.05 && (INSTANCE_CUSTOM.r >= 0.0 || INSTANCE_CUSTOM.a >= 0.0 || VERTEX.y < 0.06));
	// le pied (bourrelet de neige, bas du tronc) suit la pente du terrain
	vec2 off = (MODEL_MATRIX * vec4(VERTEX.x, 0.0, VERTEX.z, 0.0)).xz; VERTEX.y += dot(INSTANCE_CUSTOM.gb, off) / length(MODEL_MATRIX[1].xyz) * (1.0 - smoothstep(0.055, 0.075, VERTEX.y));
	v_bas = mix(1.0, 0.62 + 0.42 * smoothstep(0.05, 0.85, VERTEX.y) + 1.5 * min(length(VERTEX.xz), 0.2), g_beau);
	vec3 o = MODEL_MATRIX[3].xyz; float d = distance(o.xz, g_eye.xz);
	VERTEX.xz *= 1.0 + ample * smoothstep(60.0, 200.0, d) * (INSTANCE_CUSTOM.r > 0.0 && INSTANCE_CUSTOM.a < 0.0 ? 0.0 : 1.0);
	//BRANCHES
	v_show = vec2(r_in > 0.0 ? smoothstep(r_in - 2.0, r_in + 2.0, d) : 1.0, r_out > 0.0 ? smoothstep(r_out - 2.0, r_out + 2.0, d) : 0.0);
	if (IN_SHADOW_PASS) v_show = vec2(shadow_all > 0.5 ? 1.0 : step(0.5, v_show.x), step(0.5, v_show.y));
	if (v_h >= v_show.x || v_h < v_show.y) VERTEX = vec3(0.0);
	if (!IN_SHADOW_PASS && v_h < v_show.x && v_h >= v_show.y) {                    // facette effacée : rien à calculer ; l'air et le soleil ne servent à rien dans les passes d'ombre
	v_air = air_objet(o, CAMERA_POSITION_WORLD); v_sunlit = smoothstep(0.31, 0.85, dot(textureLod(sun_core, core_uv(o.xz), 0.0).rgb, g_mood)); } }
void fragment() {
	//AIGUILLES
	vec3 c = COLOR.rgb; float white = step(0.5, min(c.r, min(c.g, c.b)));
	ALBEDO = c * mix(v_tint * v_bas, mix(1.0, v_bas, 0.3) * mix(vec3(0.90, 0.92, 0.94), mix(vec3(0.86, 0.87, 0.88), vec3(0.74, 0.78, 0.82), g_beau), v_pied), white); v_vert = 1.0 - white;
	if (g_beau > 0.5 && white < 0.5) ALBEDO = verts(ALBEDO);
	if (g_beau > 0.5 && white > 0.5) {      // Haute, de près : la neige des branches est gonflée et grumeleuse, pas pliée comme du carton
		vec3 w = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz; float pr = 1.0 - smoothstep(0.008, 0.045, fwidth(w.x) + fwidth(w.y));
		if (pr > 0.0) {
			vec2 q = w.xz + w.y * vec2(0.7, 0.4); float h = air_noise(q * 5.0) + 0.45 * air_noise(q * 14.0); vec2 d = vec2(air_noise((q + vec2(0.05, 0.0)) * 5.0) + 0.45 * air_noise((q + vec2(0.05, 0.0)) * 14.0), air_noise((q + vec2(0.0, 0.05)) * 5.0) + 0.45 * air_noise((q + vec2(0.0, 0.05)) * 14.0)) - h;
			vec3 n = (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz; n = normalize(mix(n, vec3(0.0, 1.0, 0.0), 0.30 * pr) - vec3(d.x, 0.0, d.y) * 1.7 * pr); NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
			ALBEDO *= mix(vec3(1.0), vec3(0.80, 0.86, 0.96), pr * smoothstep(0.85, 0.35, h));
		}
		vec3 nn = (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz, cl = normalize(vec3(g_sun.x, 0.55, g_sun.z)); float a = clamp((dot(nn, cl) - cl.y) * 1.3, -1.0, 1.0);      // à l'ombre aussi, chaque pan prend la couleur du ciel qu'il regarde
		ALBEDO *= (a < 0.0 ? mix(vec3(1.0), vec3(0.62, 0.72, 0.88), -a) : mix(vec3(1.0), vec3(1.05, 1.03, 1.0), a)) * mix(vec3(0.60, 0.70, 0.86), vec3(1.0), smoothstep(-0.7, 0.35, nn.y));
	}
	ROUGHNESS = 0.9;
	SPECULAR = 0.0; FOG = v_air;
}
void light() {
	DIFFUSE_LIGHT += LIGHT_COLOR * mix(g_soleil, vec3(1.0), v_vert) * ATTENUATION * v_sunlit * max(dot(NORMAL, LIGHT), 0.0) / PI;
	if (g_beau > 0.5) { float b = max(dot(-VIEW, LIGHT), 0.0); b *= b; DIFFUSE_LIGHT += LIGHT_COLOR * ATTENUATION * v_sunlit * vec3(0.9, 1.0, 0.55) * b * b * 0.10 * v_vert; }      // aiguilles éclairées par derrière
}
