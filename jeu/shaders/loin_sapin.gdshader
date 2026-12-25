// Arbres au-delà du bord de la zone skiable (scripts/loin.gd), hors qualité Haute : sapins à facettes de huit triangles, sans image, donc très peu chers. Éclairés par loin_soleil.
// Ils s'enfoncent peu à peu avec la distance dans la forêt peinte de loin.gdshader (même réglage « portee »).
shader_type spatial;
render_mode cull_back, shadows_disabled, specular_disabled;
#include "res://shaders/carte.gdshaderinc"
#include "res://shaders/air.gdshaderinc"
global uniform vec3 g_mood;
uniform sampler2D loin_soleil : filter_linear, repeat_disable;
uniform float portee = 0.6;
varying flat vec4 v_air;
varying flat float v_soleil;
void vertex() {
	vec3 o = MODEL_MATRIX[3].xyz; vec2 r = fract(o.xz * vec2(0.37, 0.61)); float d = distance(CAMERA_POSITION_WORLD.xz, o.xz), t = fract(r.x + r.y);
	bool nu = t > 0.90; float a0 = t * 6.2832, l = (0.46 + 0.16 * r.y) * (nu ? 0.62 : 1.0); mat2 tour = mat2(vec2(cos(a0), sin(a0)), vec2(-sin(a0), cos(a0))); NORMAL.xz = tour * NORMAL.xz; VERTEX.xz = tour * VERTEX.xz;
	VERTEX *= vec3(l, 1.0, l) * (1.0 - smoothstep((1000.0 + 300.0 * r.x) * portee, (1500.0 + 300.0 * r.x) * portee, d));
	if (max(COLOR.r, COLOR.b) < 0.5) COLOR.rgb = nu ? vec3(0.110, 0.084, 0.070) : COLOR.rgb * (0.55 + 0.4 * r.x);      // quelques mélèzes nus
	v_air = air_objet(o, CAMERA_POSITION_WORLD); vec2 q = o.xz - CORE_AT, a = abs(q);
	v_soleil = smoothstep(0.25, 0.80, dot(textureLod(loin_soleil, 0.5 + sign(q) * (min(a, core_half) / 6.0 + log(1.0 + max(a - core_half, 0.0) * 0.00192 / 6.0) / 0.00192) / 4096.0, 0.0).rgb, g_mood));
}
void fragment() { ALBEDO = COLOR.rgb; ROUGHNESS = 0.9; SPECULAR = 0.0; FOG = v_air; }
void light() { DIFFUSE_LIGHT += LIGHT_COLOR * ATTENUATION * v_soleil * max(dot(NORMAL, LIGHT), 0.0) / PI; }
