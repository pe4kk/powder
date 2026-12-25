// Sapin réaliste : branches scannées sur cartes pliées, neige posée dessus. (maquette)
shader_type spatial;
render_mode cull_disabled, depth_prepass_alpha;
#include "res://shaders/carte.gdshaderinc"
#include "res://shaders/air.gdshaderinc"
global uniform vec3 g_mood; global uniform vec3 g_soleil;
uniform sampler2D sun_core : filter_linear, repeat_disable;
uniform sampler2D t_col : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D t_nor : filter_linear_mipmap_anisotropic, repeat_disable;
uniform float neige = 1.0; uniform bool tronc = false;
uniform sampler2D t_eco : source_color, filter_linear_mipmap, repeat_enable;
varying flat vec4 v_air; varying flat float v_sunlit; varying vec3 v_n; varying flat float v_ton; varying float v_y; varying flat float v_t2; varying float v_blanc;
void vertex() {
	vec3 o = MODEL_MATRIX[3].xyz; v_ton = abs(INSTANCE_CUSTOM.r); v_y = VERTEX.y; v_t2 = fract(o.x * 0.37 + o.z * 0.61);
	v_n = normalize(MODEL_NORMAL_MATRIX * NORMAL);
	v_air = air_objet(o, CAMERA_POSITION_WORLD); v_sunlit = smoothstep(0.31, 0.85, dot(textureLod(sun_core, core_uv(o.xz), 0.0).rgb, g_mood));
}
void fragment() {
	vec3 w = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz, n = normalize(v_n); vec3 c; float s, occ = COLOR.r;
	vec3 dx = dFdx(w), dy = dFdy(w); vec2 ux = dFdx(UV), uy = dFdy(UV);
	if (!tronc) {
		vec4 t = texture(t_col, UV); vec3 q = texture(t_nor, UV).rgb; float lod = max(0.0, log2(max(length(ux), length(uy)) * 2048.0));
		float a = t.a * (1.0 + 0.28 * lod); vec3 face = normalize(cross(dx, dy)); if (face.y < 0.0) face = -face;
		// neige : les amas des zones denses, seulement sur ce qui regarde le ciel ; au bout des branches il en reste moins
		float m = q.b, k = COLOR.g * neige; float g = air_noise(w.xz * 2.3 + w.y * 1.7) * 0.5 + air_noise(w.xz * 7.0 - w.y * 5.0) * 0.28;
		s = smoothstep(0.0, 0.16, m + k * 0.62 + (g - 0.4) * 0.35 - 0.74) * step(0.001, k) * step(0.08, m); a = max(a, s * 0.95);
		ALPHA = a; ALPHA_SCISSOR_THRESHOLD = 0.42;
		vec3 T = normalize(dx * uy.y - dy * ux.y + 1e-6), B = normalize(dy * ux.x - dx * uy.x + 1e-6); float sg = sign(ux.x * uy.y - ux.y * uy.x); vec2 d = (q.rg * 2.0 - 1.0) * (1.0 - 0.75 * s); n = normalize(n + (T * d.x - B * d.y) * sg * 0.75);
		c = t.rgb; float l = dot(c, vec3(0.30, 0.59, 0.11)); c = mix(c, l * vec3(0.74, 1.10, 0.62), 0.60) * mix(0.72, 1.15, COLOR.b) * mix(vec3(0.92, 1.0, 1.02), vec3(1.05, 1.0, 0.86), v_t2) * mix(0.8, 1.0, v_ton) * 1.25;
		if (s > 0.0) { vec2 z = w.xz + w.y * vec2(0.6, 0.4); vec3 r = air_noise_d(z * 9.0); n = normalize(mix(n, normalize(vec3(n.x * 0.5, 1.0, n.z * 0.5) - vec3(r.y, 0.0, r.z) * 0.20), s)); }
	} else {
		c = texture(t_eco, UV).rgb * 0.50; vec3 nn = n; s = smoothstep(0.62, 0.80, dot(nn.xz, vec2(-0.75, 0.55)) + air_noise(vec2(w.y * 2.0, w.x * 3.0)) * 0.55 - 0.22) * 0.9;
	}
	vec3 blanc = vec3(0.80, 0.83, 0.87); ALBEDO = mix(c * mix(0.30, 1.0, occ), blanc * mix(0.72, 1.0, occ), s); AO = mix(0.28, 1.0, occ); AO_LIGHT_AFFECT = 0.35;
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz); ROUGHNESS = 0.85; SPECULAR = 0.15; FOG = v_air; SSS_STRENGTH = 0.0; v_blanc = s;
}
void light() {
	float d = dot(NORMAL, LIGHT); float e = mix(clamp(d * 0.8 + 0.2, 0.0, 1.0), max(d, 0.0), v_blanc);
	DIFFUSE_LIGHT += LIGHT_COLOR * mix(vec3(1.0), g_soleil, v_blanc) * ATTENUATION * v_sunlit * e / PI;
	float b = max(dot(-VIEW, LIGHT), 0.0); b *= b; DIFFUSE_LIGHT += LIGHT_COLOR * ATTENUATION * v_sunlit * vec3(0.95, 1.0, 0.45) * b * b * 0.16 * (1.0 - v_blanc);
}
