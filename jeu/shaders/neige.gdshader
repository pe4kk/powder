// Neige remuée par le skieur (bords du sillon) : mêmes teintes et même lumière que la neige du terrain, en facettes nettes.
shader_type spatial;
render_mode cull_disabled;
#include "res://shaders/carte.gdshaderinc"
uniform vec4 carre = vec4(0.0);      // carré de neige vive (neige_vive.gd) : milieu, demi-côté
float hors_carre(vec2 p) { vec2 d = abs(p - carre.xy); return carre.z > 0.0 ? smoothstep(carre.z - 1.4, carre.z - 0.3, max(d.x, d.y)) : 1.0; }
#include "res://shaders/air.gdshaderinc"
#include "res://shaders/cristal.gdshaderinc"
global uniform vec3 g_mood;
global uniform float g_beau;          // 1 en qualité Haute
uniform sampler2D sun_core : filter_linear, repeat_disable;
varying float v_sunlit; varying vec4 v_air;
void vertex() {
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; v_air = air(w, CAMERA_POSITION_WORLD);
	v_sunlit = smoothstep(0.31, 0.85, dot(textureLod(sun_core, core_uv(w.xz), 0.0).rgb, g_mood));
}
void fragment() {
	if (hors_carre((INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xz) < 0.5) discard;
	vec3 n = normalize(cross(dFdx(VERTEX), dFdy(VERTEX))); if (dot(n, VIEW) < 0.0) n = -n; NORMAL = n;
	vec3 nw = (INV_VIEW_MATRIX * vec4(n, 0.0)).xyz; float mie = 0.0;
	if (g_beau > 0.5) {      // Haute : de la neige brassée, en mottes et en miettes, et non des plaques de carton
		vec3 w = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz; vec3 an = abs(nw); vec2 q = (an.y > 0.55 ? w.xz : (an.x > an.z ? w.zy : w.xy));      // mottes jamais étirées, même sur un bord raide
		 float pr = 1.0 - smoothstep(0.01, 0.06, fwidth(w.x) + fwidth(w.z));
		float h = air_noise(q * 9.0) + 0.5 * air_noise(q * 24.0); vec2 d = vec2(air_noise((q + vec2(0.03, 0.0)) * 9.0) + 0.5 * air_noise((q + vec2(0.03, 0.0)) * 24.0), air_noise((q + vec2(0.0, 0.03)) * 9.0) + 0.5 * air_noise((q + vec2(0.0, 0.03)) * 24.0)) - h;
		nw = normalize(mix(nw, vec3(0.0, 1.0, 0.0), 0.80) - vec3(d.x, 0.0, d.y) * 1.3 * pr); NORMAL = normalize((VIEW_MATRIX * vec4(nw, 0.0)).xyz); mie = pr * smoothstep(0.75, 0.30, h);
	}
	float s = dot(nw.xz, normalize(g_sun.xz));
	ALBEDO = vec3(0.625, 0.68, 0.75) * mix(vec3(0.88, 0.92, 0.975), vec3(1.05), smoothstep(-0.35, 0.80, s)) * mix(vec3(1.0), vec3(0.80, 0.865, 0.96), mie);
	ROUGHNESS = 0.9; SPECULAR = 0.0; FOG = v_air;
}
void light() {
	float nl = dot(NORMAL, LIGHT);
	DIFFUSE_LIGHT += cr_soleil(LIGHT_COLOR) * ATTENUATION * v_sunlit * max(0.0, (nl + 0.1) / 1.1) * mix(vec3(1.0), vec3(0.86, 0.98, 1.16), 1.0 - smoothstep(0.0, 0.5, nl)) / PI;
}
