// Neige arrachée aux crêtes : un ruban par panache, couché dans le vent et tourné vers l'œil, rongé par un bruit étiré qui file. Il naît net sur l'arête et s'effiloche.
// SOL : les mêmes rubans, courts et rasants, dans un carré qui suit l'œil : la neige qui file au ras du sol, en altitude seulement.
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, shadows_disabled, unshaded;
#include "res://shaders/air.gdshaderinc"
#include "res://shaders/carte.gdshaderinc"
global uniform vec3 g_mood;
global uniform vec3 g_soleil;
uniform sampler2D sun_core : filter_linear, repeat_disable;
uniform vec3 lit_low = vec3(1.5, 1.45, 1.5);
uniform vec3 lit_top = vec3(2.6, 2.4, 2.2);
uniform float force = 1.0;
uniform sampler2D core_h : filter_linear, repeat_disable;
#define LONG 2.1                 // panaches : longueur et densité
#define DENSE 0.74
const vec3 VENT = vec3(0.8645, 0.0, 0.5026);
varying vec2 v_m;                 // mètres le long du ruban, et part de sa hauteur (-1 à 1)
varying flat vec4 v_g;            // force, longueur, graine, jour
varying float v_sol;                // hauteur au-dessus de la neige : le ruban s'efface avant d'y entrer, sinon il s'y coupe net
varying flat vec2 v_c;            // contre-jour, hauteur au bout
varying vec4 v_air;
void vertex() {
	float u = UV.x, v = UV.y * 2.0 - 1.0, seed = INSTANCE_CUSTOM.z, L = INSTANCE_CUSTOM.y, k = INSTANCE_CUSTOM.x; vec3 o = MODEL_MATRIX[3].xyz;
#ifdef SOL
	const float B = 90.0; vec2 q = o.xz * B + VENT.xz * TIME * 5.0 * (0.7 + 0.6 * seed); o.xz = CAMERA_POSITION_WORLD.xz + (fract((q - CAMERA_POSITION_WORLD.xz) / B) - 0.5) * B;
	o.y = textureLod(core_h, core_uv(o.xz), 0.0).r; float bord = 1.0 - smoothstep(0.30 * B, 0.48 * B, distance(o.xz, CAMERA_POSITION_WORLD.xz));
	k *= bord * smoothstep(2250.0, 2650.0, o.y) * smoothstep(0.35, 0.75, air_noise(o.xz / 38.0 + VENT.xz * -TIME * 0.35)); float H = 0.16 + 0.22 * seed;
	vec3 p = o + VENT * u * L; p.y = textureLod(core_h, core_uv(p.xz), 0.0).r + 0.12;
#else
	float raf = smoothstep(0.18, 0.72, air_noise(vec2(TIME * 0.11 - dot(o.xz, VENT.xz) * 0.004, dot(o.xz, vec2(-VENT.z, VENT.x)) * 0.006)));      // rafales : la crête s'allume par morceaux
	k *= mix(0.25, 1.0, raf); L *= LONG * mix(0.55, 1.0, raf); float H = 1.0 + 0.19 * L * pow(u, 0.75);
	vec3 p = o + VENT * u * L; p.y += 0.3 + H * 0.55 - 0.05 * L * u * u + sin(u * 5.0 - TIME * 1.7 + seed * 40.0) * 0.03 * L * u;
#endif
	vec3 r = o + VENT * L * 0.4 - CAMERA_POSITION_WORLD; float d = length(r); r /= d;
	vec3 s = cross(VENT, r); float sl = length(s); s = sl > 0.001 ? s / sl : vec3(0.0, 1.0, 0.0); if (s.y < 0.0) s = -s;
#ifdef SOL
	s = normalize(mix(s, vec3(0.0, 1.0, 0.0), 0.75)); k *= smoothstep(2.0, 5.0, d);
#else
	k *= smoothstep(0.42, 0.85, sl) *      // vu dans l'axe du vent, un panache raccourci ressemblait à une pointe blanche plantée sur la crête
		 smoothstep(10.0, 45.0, d) * (1.0 - smoothstep(4500.0, 7000.0, d));
#endif
	p += s * v * H * 0.5; k *= force;
#ifndef SOL
	v_sol = (p.y - textureLod(core_h, core_uv(p.xz), 0.0).r) / (0.6 + 0.30 * H * smoothstep(0.0, 0.25, u));
#endif
	float jour = 1.0; vec2 cu = core_uv(o.xz); jour = smoothstep(0.31, 0.85, dot(textureLod(sun_core, cu, 0.0).rgb, g_mood));
	v_m = vec2(u * L, v); v_g = vec4(k, L, seed * 57.0, jour); v_c = vec2(pow(max(dot(r, g_sun), 0.0), 4.0), H);
	v_air = air_objet(o, CAMERA_POSITION_WORLD); POSITION = k < 0.01 ? vec4(2.0, 2.0, 2.0, 1.0) : PROJECTION_MATRIX * VIEW_MATRIX * vec4(p, 1.0);
}
void fragment() {
	float u = v_m.x / v_g.y, v = v_m.y, e = 1.0 - v * v; if (e * v_g.x < 0.01) discard;
#ifdef SOL
	float x = v_m.x - TIME * 9.0, n = air_noise(vec2(x / 1.6, v * 1.4 + v_g.z)) * 0.6 + air_noise(vec2(x / 0.5, v * 3.0 - v_g.z)) * 0.4;
	float a = smoothstep(0.35, 0.85, n) * e * smoothstep(0.0, 0.25, u) * (1.0 - smoothstep(0.6, 1.0, u)) * 0.42;
#else
	float x = v_m.x - TIME * 15.0, h = v * (0.6 + 1.3 * u);      // les filets s'écartent en s'éloignant de la crête
	float n = air_noise(vec2(x / 13.0, h * 1.6 + v_g.z)) * 0.50 + air_noise(vec2(x / 5.0 + 3.0, h * 4.2 - v_g.z)) * 0.32 + air_noise(vec2(x / 1.7, h * 9.0 + v_g.z)) * 0.18;
	n += 0.10 * (air_noise(vec2(x / 34.0 + v_g.z, h * 0.9)) - 0.5); float a = (smoothstep(0.12 + 0.42 * u, 0.62 + 0.36 * u, n) + 0.30 * n * (1.0 - u) * (1.0 - u)) * smoothstep(0.0, 0.55, e) * smoothstep(0.0, 0.03, u) * (1.0 - smoothstep(0.45, 1.0, u)) * DENSE * smoothstep(0.0, 1.0, v_sol);
#endif
	vec3 bl = mix(vec3(1.0), g_soleil, 0.3), c = mix(lit_low, lit_top, clamp(0.55 + 0.45 * v + 0.5 * v_c.x, 0.0, 1.0)) * bl * (0.92 + 0.9 * v_c.x);
	ALBEDO = mix(vec3(0.33, 0.52, 1.02) * 0.8, c, v_g.w); ALPHA = min(a, 0.92) * v_g.x; FOG = v_air;
}
