// Fumée de cheminée : un ruban qui monte et se couche dans le vent, rongé par un bruit qui défile ; légère, jamais opaque. VERTEX.x : côté (-1, 1), VERTEX.y : 0 à la souche, 1 en haut.
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, shadows_disabled, specular_disabled, unshaded;
#include "res://shaders/air.gdshaderinc"
global uniform vec3 g_soleil;
global uniform vec3 g_mood;
varying vec2 v_p;
varying flat float v_s;
varying float v_a;
varying vec3 v_c;
vec3 axe(float t, float s) { float w = TIME * 0.5 + s * 40.0; return vec3(2.6, 0.0, 1.5) * t * t * (1.0 + 0.25 * sin(w * 0.37)) + vec3(sin(w + t * 4.0), 0.0, cos(w * 0.8 + t * 3.3)) * 0.30 * t + vec3(0.0, 5.2 * t * (1.0 - 0.28 * t), 0.0); }
void vertex() {
	float t = VERTEX.y, s = INSTANCE_CUSTOM.r; v_s = s; v_p = vec2(VERTEX.x, t); vec3 o = MODEL_MATRIX[3].xyz, c = o + axe(t, s), d = normalize(axe(min(t + 0.05, 1.05), s) - axe(t - 0.05, s)), e = CAMERA_POSITION_WORLD - c; float l = length(e);
	vec3 w = c + normalize(cross(d, e)) * VERTEX.x * (0.22 + 1.25 * pow(t, 0.8)); VERTEX = (inverse(MODEL_MATRIX) * vec4(w, 1.0)).xyz;
	v_a = (1.0 - smoothstep(420.0, 690.0, l)) * smoothstep(2.0, 6.0, l); vec3 dir = -e / l; float dos = pow(max(dot(dir, g_sun), 0.0), 4.0);
	v_c = mix(vec3(0.42, 0.48, 0.58), vec3(0.80, 0.84, 0.90) * (1.0 + 0.5 * dos), 1.0 - 0.6 * g_mood.z); vec4 ai = air_objet(w, CAMERA_POSITION_WORLD); v_c = mix(v_c, ai.rgb, ai.a);
}
void fragment() {
	float t = v_p.y, r = abs(v_p.x), d = TIME * 0.42 + v_s * 60.0; vec2 q = vec2(v_p.x * (0.5 + t), t * 4.2);
	float n = air_noise(q * 1.7 + vec2(v_s * 30.0, -d * 1.7)) * 0.62 + air_noise(q * 4.3 + vec2(-d * 0.3, -d * 4.3)) * 0.38;
	float a = smoothstep(0.28, 0.80, n + 0.32 * (1.0 - t)) * (1.0 - smoothstep(0.25, 1.0, r + (n - 0.5) * 0.5)) * smoothstep(0.0, 0.05, t) * pow(max(1.0 - t, 0.0), 1.3);
	ALBEDO = v_c * (0.88 + 0.24 * n); ALPHA = clamp(a * 0.62 * v_a, 0.0, 1.0);
}
