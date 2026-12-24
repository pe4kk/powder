// Végétation à facettes : couleur par sommet, une teinte par exemplaire. Les rochers ont le leur (rocher.gdshader).
shader_type spatial;
#include "res://shaders/carte.gdshaderinc"
#include "res://shaders/air.gdshaderinc"
#include "res://shaders/cristal.gdshaderinc"
global uniform vec3 g_mood;
global uniform float g_beau;          // 1 en qualité Haute
uniform sampler2D sun_core : filter_linear, repeat_disable;
varying flat vec4 v_air;
varying flat float v_sunlit;
varying vec3 v_tint;
varying vec3 v_w;
varying float v_neige;      // part de neige : même blanc et même lumière que le sol
void vertex() { v_tint = INSTANCE_CUSTOM.rgb; v_w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	if (!IN_SHADOW_PASS) {                    // l'air et le soleil ne servent à rien dans les passes d'ombre
	vec3 o = MODEL_MATRIX[3].xyz;       // une seule évaluation par exemplaire suffit
	v_air = air_objet(o, CAMERA_POSITION_WORLD); v_sunlit = smoothstep(0.31, 0.85, dot(textureLod(sun_core, core_uv(o.xz), 0.0).rgb, g_mood)); } }
void fragment() {
	vec3 c = COLOR.rgb;
	float white = step(0.5, min(c.r, min(c.g, c.b)));
	c *= mix(v_tint, vec3(1.0), white);
	if (g_beau > 0.5 && white < 0.5) { float l = dot(c, vec3(0.30, 0.59, 0.11)); c = c.g > c.r ? mix(c, l * vec3(0.72, 1.08, 0.50), 0.62) * 0.75 : mix(c, l * vec3(1.12, 0.98, 0.84), 0.55); }      // jeunes sapins : mêmes verts que sapin.gdshader
	vec3 eclat = vec3(0.0, 1.0, 0.0);
	if (g_beau > 0.5 && white > 0.4) {      // Haute : un manteau de neige soufflé, arrondi, au lieu d'un pan de papier blanc
		vec2 q = v_w.xz; float px = max(fwidth(q.x), fwidth(q.y)), pr = 1.0 - smoothstep(0.05, 0.4, px);
		vec2 e = vec2(0.12, 0.0); float h = air_noise(q * vec2(0.9, 0.55)) + 0.35 * air_noise(q * 2.6 + 9.0);
		vec2 d = vec2(air_noise((q + e.xy) * vec2(0.9, 0.55)) + 0.35 * air_noise((q + e.xy) * 2.6 + 9.0) - h, air_noise((q + e.yx) * vec2(0.9, 0.55)) + 0.35 * air_noise((q + e.yx) * 2.6 + 9.0) - h) / e.x;
		vec3 n = (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz; n = normalize(mix(n, vec3(0.0, 1.0, 0.0), 0.45) - vec3(d.x, 0.0, d.y) * 0.24 * pr); eclat = n;
		NORMAL = normalize(mix(NORMAL, (VIEW_MATRIX * vec4(n, 0.0)).xyz, white));
	}
	ALBEDO = c;
	if (g_beau > 0.5 && white > 0.4) {      // même teinte que la neige du sol autour
		vec3 cl = normalize(vec3(g_sun.x, 0.55, g_sun.z)); float a = clamp((dot(eclat, cl) - cl.y) * 1.6, -1.0, 1.0);
		vec3 sn = vec3(0.70, 0.765, 0.88) * mix(vec3(0.86, 0.90, 0.965), vec3(1.05), smoothstep(-0.35, 0.80, dot(eclat.xz, normalize(g_sun.xz)))) * (a < 0.0 ? mix(vec3(1.0), vec3(0.76, 0.84, 0.95), -a) : mix(vec3(1.0), vec3(1.06, 1.03, 1.0), a));
		ALBEDO = mix(ALBEDO, sn, smoothstep(0.4, 1.0, white));
	}
	v_neige = white; ALBEDO *= mix(vec3(1.0), vec3(0.87, 0.875, 0.86), v_neige);
	ROUGHNESS = 0.9;
	SPECULAR = 0.0; FOG = v_air;
}
void light() {
	DIFFUSE_LIGHT += LIGHT_COLOR * mix(vec3(1.0), g_soleil, v_neige) * ATTENUATION * v_sunlit * max(dot(NORMAL, LIGHT), 0.0) / PI;
}
