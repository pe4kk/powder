// Boules de neige qui roulent derrière un virage en pente raide (boulettes.gd) : petites pelotes irrégulières, même blanc que la neige projetée.
shader_type spatial;
render_mode shadows_disabled, specular_disabled;
#include "res://shaders/carte.gdshaderinc"
global uniform vec3 g_mood;
global uniform vec3 g_soleil;
uniform sampler2D sun_core : filter_linear, repeat_disable;
varying flat float v_sunlit; varying vec3 v_n;
void vertex() {
	vec3 h = vec3(float(INSTANCE_ID) * 1.7); VERTEX *= 1.0 + 0.22 * sin(VERTEX.x * 3.1 + h.x) * sin(VERTEX.y * 2.7 + h.x * 2.0) + 0.12 * sin(VERTEX.z * 6.3 + h.x);
	v_sunlit = smoothstep(0.31, 0.85, dot(textureLod(sun_core, core_uv(MODEL_MATRIX[3].xz), 0.0).rgb, g_mood)); v_n = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}
void fragment() { ALBEDO = vec3(0.61, 0.665, 0.73) * mix(vec3(0.95, 1.02, 1.12), vec3(1.08), smoothstep(-0.7, 0.5, v_n.y)); ROUGHNESS = 1.0; }
void light() { DIFFUSE_LIGHT += LIGHT_COLOR * g_soleil * ATTENUATION * v_sunlit * max(0.0, (dot(NORMAL, LIGHT) + 0.6) / 1.6) / PI; }
