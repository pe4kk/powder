// Tables et kickers du snowpark : même neige et même lumière que terrain.gdshader, peignée dans le sens de l'élan, marquée au colorant.
shader_type spatial;
render_mode cull_disabled;
#include "res://shaders/carte.gdshaderinc"
#include "res://shaders/air.gdshaderinc"
#include "res://shaders/cristal.gdshaderinc"
global uniform vec3 g_mood;
uniform float neige_fine = 1.0;      // réglage « Neige détaillée » sur Oui (Terrain.beau)
uniform sampler2D sun_core : filter_linear, repeat_disable;
uniform vec3 snow_sun : source_color = vec3(0.945, 0.95, 0.965);
uniform vec3 snow_cool : source_color = vec3(0.86, 0.905, 0.965);
instance uniform vec3 teinte = vec3(0.02, 0.2, 0.85);
instance uniform vec4 cotes;      // longueur du plat, début, forme (1 table, 0,25 module à lèvre, 0 élan de rail, -1 module sans lèvre), demi-largeur du kicker
varying vec3 v_world; varying vec3 v_n; varying float v_sunlit; varying vec4 v_air; varying vec3 v_eclat; varying float v_neige;
float hash12(vec2 p) { vec3 p3 = fract(vec3(p.xyx) * 0.1031); p3 += dot(p3, p3.yzx + 33.33); return fract((p3.x + p3.y) * p3.z); }
float vnoise(vec2 p) { vec2 i = floor(p), j = floor(i + 1.5), f = fract(p), u = f * f * (3.0 - 2.0 * f); return mix(mix(hash12(i), hash12(vec2(j.x, i.y)), u.x), mix(hash12(vec2(i.x, j.y)), hash12(j), u.x), u.y); }
void vertex() {
	v_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; v_n = NORMAL; v_air = air(v_world, CAMERA_POSITION_WORLD);
	v_sunlit = smoothstep(0.31, 0.85, dot(textureLod(sun_core, core_uv(v_world.xz), 0.0).rgb, g_mood));
}
void fragment() {
	vec3 n = normalize(v_n), p = v_world; float dist = length(CAMERA_POSITION_WORLD - p), low = vnoise(p.xz / 240.0), v = UV.x, u = UV.y, dedans = UV2.x;
	vec3 alb = mix(snow_cool, snow_sun, 0.48 + 0.4 * low) * mix(vec3(0.86, 0.90, 0.965), vec3(1.05), smoothstep(-0.35, 0.80, dot(n.xz, normalize(g_sun.xz))));
	alb *= 0.955 + 0.06 * smoothstep(0.47, 0.53, vnoise(p.xz / vec2(55.0, 140.0)));
	float top = smoothstep(-0.10, 0.0, dedans), ac = mix(u, v, top), fw = fwidth(ac), k = (1.0 - smoothstep(0.015, 0.05, fw)) * (1.0 - smoothstep(12.0, 34.0, dist)) * mix(0.18, 1.0, top);      // coups de râteau : en long dessus, en travers et à peine visibles sur les flancs (le soleil rasant les changeait en rayures d'ombre)
	float cord = cos(ac * 42.0 + (vnoise(vec2(ac * 1.3, (top > 0.5 ? u : v) * 0.5)) - 0.5) * 1.6) * k;
	alb *= 1.0 + 0.055 * cord - 0.05 * (1.0 - top) * smoothstep(0.35, 0.65, vnoise(p.xz / 1.7));
	vec2 dir = normalize(vec2(dFdx(ac), dFdy(ac)) + 1e-6); n = normalize(n + (INV_VIEW_MATRIX * vec4(dir, 0.0, 0.0)).xyz * cord * 0.05);
	alb *= vec3(0.87, 0.875, 0.86);
	// colorant : bande à la lèvre, filets le long de l'élan, rupture de la réception et repères tous les 4 m
	float aa = max(fwidth(u), 0.012), ab = max(fwidth(dedans), 0.012), wob = (vnoise(vec2(v * 2.3, 3.0)) - 0.5) * 0.05, g = 0.0;
	#define BANDE(x, a, b, e) (smoothstep(a - e, a + e, x) * (1.0 - smoothstep(b - e, b + e, x)))
	g = max(g, BANDE(u + wob, -0.42, -0.06, aa) * top * step(-0.5, cotes.z));
	if (cotes.z < -0.5 || (cotes.z > 0.1 && cotes.z < 0.5)) g = max(g, BANDE(dedans, 0.14, 0.26, ab) * smoothstep(cotes.y + 2.0, cotes.y + 4.0, u) * (1.0 - smoothstep(cotes.x - 1.0, cotes.x + 1.0, u)) * 0.6);      // modules : un seul filet de chaque côté, plus pâle
	if (cotes.z > 0.5) {
		g = max(g, BANDE(dedans, 0.14, 0.30, ab) * BANDE(u, cotes.y + 5.0, -0.42, aa));
		g = max(g, BANDE(u + wob, cotes.x - 0.55, cotes.x - 0.20, aa) * top * 0.9);
		float r = mod(u - cotes.x, 4.0); g = max(g, BANDE(dedans, 0.0, 1.3, ab) * BANDE(r, 1.86, 2.10, aa) * step(cotes.x + 1.0, u) * step(u, cotes.x + 15.0) * 0.8);
	}
	g *= 0.80 + 0.35 * (vnoise(p.xz * 9.0) - 0.5) + 0.2 * (vnoise(p.xz * 31.0) - 0.5);
	g = clamp(g * 1.15, 0.0, 1.0) * 0.95; alb = mix(alb, teinte * 0.55, g); v_neige = 1.0 - g; v_eclat = vec3(0.0);
	if (neige_fine > 0.5) {      // Haute : même teinte que la neige autour, surface soufflée et marquée par les passages au lieu d'un carton blanc
		vec3 cl = normalize(vec3(g_sun.x, 0.55, g_sun.z)); float a = clamp((dot(v_n, cl) - cl.y) * 1.6, -1.0, 1.0), kd = 1.0 - smoothstep(60.0, 230.0, dist);
		float w0 = vnoise(p.xz * vec2(0.45, 0.8)), w1 = vnoise(p.xz * vec2(0.45, 0.8) + vec2(0.12, 0.12)), f0 = vnoise(vec2(u * 0.35, v * 5.0)), f1 = vnoise(vec2(u * 0.35, v * 21.0));
		alb *= vec3(0.93, 0.955, 0.985) * (a < 0.0 ? mix(vec3(1.0), vec3(0.88, 0.92, 0.97), -a) : mix(vec3(1.0), vec3(1.06, 1.03, 1.0), a));
		alb *= mix(vec3(1.0), vec3(0.88, 0.925, 0.975), kd * (0.6 * smoothstep(0.35, 0.70, w0) + top * (0.55 * smoothstep(0.55, 0.75, f0) + 0.45 * smoothstep(0.62, 0.80, f1) * (1.0 - smoothstep(20.0, 60.0, dist)))));
		// flancs taillés à la pelle : couches de neige tassée à peu près horizontales, coups de lame inclinés, creux bleutés
		float fl = (1.0 - top) * kd, y = p.y + (vnoise(p.xz * 0.5) - 0.5) * 0.35, co = vnoise(vec2(y * 5.5, dot(p.xz, vec2(0.08)))), la = vnoise(vec2(dot(p.xz, vec2(0.8, -0.6)) * 3.2 + p.y * 1.4, y * 0.6));
		alb *= mix(vec3(1.0), vec3(0.80, 0.87, 0.96), fl * (0.12 + 0.75 * smoothstep(0.38, 0.66, co) + 0.35 * smoothstep(0.50, 0.75, la) * (1.0 - smoothstep(25.0, 70.0, dist))));
		n = normalize(n + vec3(w0 - w1, 0.0, w0 - w1) * 0.5 * kd + vec3(la - 0.5, (co - 0.5) * 0.7, 0.5 - la) * 0.22 * fl * (1.0 - smoothstep(25.0, 70.0, dist)));
	}
	if (neige_fine > 0.5) v_eclat = cr_eclats(p, normalize(CAMERA_POSITION_WORLD - p), n, dist, 200.0, g_sun, dFdx(p.xz), dFdy(p.xz), CR_ECHELLE) * 0.55 * v_neige;
	if (dist < 16.0) alb *= 1.0 + (vnoise(p.xz * 23.0) * 0.6 + hash12(floor(p.xz * 90.0)) * 0.4 - 0.5) * 0.075 * (1.0 - smoothstep(4.0, 16.0, dist));
	ALBEDO = alb; ROUGHNESS = 0.72; SPECULAR = 0.0; FOG = v_air; NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
}
void light() {
	float nl = dot(NORMAL, LIGHT), k = max(0.0, (nl + 0.10) / 1.10); vec3 l = LIGHT_COLOR * mix(vec3(1.0), g_soleil, v_neige) * ATTENUATION * v_sunlit;
	DIFFUSE_LIGHT += l * k * mix(vec3(1.0), vec3(0.86, 0.98, 1.16), 1.0 - smoothstep(0.0, 0.5, nl)) / PI; SPECULAR_LIGHT += l * (k * pow(max(dot(NORMAL, normalize(VIEW + LIGHT)), 0.0), 14.0) * 0.05 + smoothstep(0.0, 0.15, nl) * v_eclat * 2.6);
}
