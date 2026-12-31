// Ultra : touffes d'herbe rousse qui percent la neige soufflée, givrées au bout (cailloux.gd). COLOR.r : hauteur dans la touffe, COLOR.g : clarté du brin
shader_type spatial;
render_mode cull_disabled;
#include "res://shaders/carte.gdshaderinc"
#include "res://shaders/air.gdshaderinc"
#include "res://shaders/cristal.gdshaderinc"
#include "res://shaders/roche.gdshaderinc"
global uniform vec3 g_mood;
uniform sampler2D sun_core : filter_linear, repeat_disable;
uniform float fin = 60.0;
varying flat float v_sunlit; varying flat vec4 v_air; varying flat float v_reste; varying flat float v_givre;
void vertex() {
	vec3 o = MODEL_MATRIX[3].xyz; float a = TIME * 2.3 + dot(o.xz, vec2(0.7, 0.9)); VERTEX.xz += COLOR.r * COLOR.r * 0.05 * vec2(sin(a), sin(a * 1.37 + 1.0)); NORMAL = normalize(mix(NORMAL, vec3(0.0, 1.0, 0.0), 0.6));
	v_reste = 1.0 - smoothstep(fin * 0.7, fin, distance(o, g_eye)); v_givre = INSTANCE_CUSTOM.r; if (v_reste <= 0.0) VERTEX = vec3(0.0);
	v_air = air_objet(o, CAMERA_POSITION_WORLD); v_sunlit = smoothstep(0.31, 0.85, dot(textureLod(sun_core, core_uv(o.xz), 0.0).rgb, g_mood));
}
void fragment() {
	float h = COLOR.r, g = smoothstep(0.25, 0.95, h + (COLOR.g - 0.5) * 0.7 + v_givre * 0.5 + 0.05); vec3 brin = mix(vec3(0.085, 0.052, 0.028), vec3(0.27, 0.195, 0.115), COLOR.g) * (0.55 + 0.45 * h);
	ALBEDO = mix(brin, snow_sun * 0.86, g * 0.85); ROUGHNESS = 0.9; SPECULAR = 0.0; FOG = v_air; if (!FRONT_FACING) NORMAL = -NORMAL;
	if (v_reste < 1.0 && fract(52.9829189 * fract(dot(floor(FRAGCOORD.xy), vec2(0.06711056, 0.00583715)))) >= v_reste) discard;
}
void light() { DIFFUSE_LIGHT += ro_lumiere(LIGHT_COLOR * ATTENUATION * v_sunlit, abs(dot(NORMAL, LIGHT)) * 0.7 + 0.3, 0.3); }
