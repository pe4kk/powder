// Ciel peint : dégradé, disque et halo du soleil, longs nuages d'altitude à bords nets. Sans animation : rien à recalculer à chaque image.
shader_type sky;
#include "res://shaders/air.gdshaderinc"
global uniform float g_beau;          // 1 en qualité Haute
uniform vec3 zenith; uniform vec3 middle; uniform vec3 streak; uniform float streaks = 0.6; uniform float power = 1.0; uniform float high = 0.0;      // altitude : 0 dans la vallée, 1 au sommet
float nues(vec2 p, int n) { float a = 0.5, s = 0.0; for (int i = 0; i < n; i++) { s += a * air_noise(p); p = vec2(p.x * 1.62 - p.y * 1.22, p.x * 1.22 + p.y * 1.62) + 3.7; a *= 0.5; } return s; }
void sky() {
	vec3 d = EYEDIR; float h = max(d.y, 0.0);
	vec3 low = air_color(d, 40000.0);
	vec3 c = mix(low, middle, smoothstep(0.0, 0.20, h)); c = mix(c, zenith * mix(vec3(1.0), vec3(0.52, 0.60, 0.74), high), smoothstep(0.12, mix(0.75, 0.60, high), h));
	float s = max(dot(d, g_sun), 0.0);
	if (g_beau > 0.5) {      // Haute : voiles d'altitude effilochés par le vent, en vraie perspective, avec un côté au soleil et un côté à l'ombre
		if (h > 0.012) {
			vec2 q = d.xz / (h + 0.16) + streaks * 23.0, v = vec2(dot(q, vec2(0.83, 0.56)), dot(q, vec2(-0.56, 0.83))); v += (vec2(air_noise(q * 0.55 + 4.0), air_noise(q * 0.55 + 27.0)) - 0.5) * vec2(1.1, 1.5);
			float place = air_noise(q * 0.33 + 8.4), gros = nues(v * vec2(0.85, 1.40), 5), fil = nues(v * vec2(2.4, 7.5) + gros * 2.6, 4);
			float a = smoothstep(0.63, 1.08, gros + (place - 0.5) * 0.62 + (fil - 0.47) * 0.42); a = a * (0.62 + 0.75 * fil) * smoothstep(0.012, 0.10, h) * (1.0 - 0.55 * smoothstep(0.45, 0.95, h));
			vec2 ls = normalize(vec2(dot(g_sun.xz, vec2(0.83, 0.56)), dot(g_sun.xz, vec2(-0.56, 0.83)))); float om = clamp(0.62 + (gros - nues(v * vec2(0.85, 1.40) + ls * 0.20, 3)) * 2.6, 0.0, 1.0);
			c = mix(c, mix(mix(mix(streak, middle, 0.55) * 1.05, mix(streak, vec3(1.0), 0.25) * 1.75, om), g_glow * 2.1, s * s * s * 0.7), clamp(a, 0.0, 1.0) * min(1.0, streaks * 1.1 + 0.25));
		}
	} else if (h > 0.03 && h < 0.48) {      // plus bas et plus haut, aucune bande
		// bandes horizontales enroulées autour du ciel (aucune convergence vers l'horizon)
		// inclinées et gondolées : à hauteur constante elles faisaient des anneaux autour du soleil
		vec2 q = normalize(d.xz + 1e-5); float hh = h + 0.055 * dot(q, vec2(0.8, 0.6)) + 0.04 * (air_noise(q * 1.3 + 5.0) - 0.5);
		vec2 p = q * 2.7 + vec2(0.25, 1.0) * hh * 12.0;
		float n = air_noise(p + 3.0) * 0.50 + air_noise(p * vec2(2.6, 2.1) + 9.0) * 0.29 + air_noise(p * vec2(6.5, 4.0) + 4.0) * 0.12 + air_noise(p * vec2(15.0, 9.0) + 2.0) * 0.05 - 0.05 * smoothstep(0.55, 0.75, air_noise(q * 1.1 + 31.0));
		float k = (smoothstep(0.57, 0.68, n) * 0.6 + smoothstep(0.66, 0.74, n) * 0.4) * smoothstep(0.03, 0.16, h) * (1.0 - smoothstep(0.22, 0.48, h));
		c = mix(c, mix(mix(mix(streak, middle, 0.35) * 1.35, streak * 1.6, smoothstep(0.66, 0.70, n)), g_glow * 1.6, s * s * 0.6), k * streaks);
	}
	if (g_beau > 0.5) {      // Haute : soleil plus petit, qui se fond dans son éclat
		c += g_glow * (pow(s, 24.0) * 0.16 + pow(s, 260.0) * 0.45 + pow(s, 2600.0) * 1.9);
		c = mix(c, vec3(7.5, 6.9, 5.9) * g_glow, smoothstep(0.99966, 0.99990, s));
	} else {
		c += g_glow * (pow(s, 40.0) * 0.35 + pow(s, 400.0) * 0.8);
		c = mix(c, vec3(6.0, 5.4, 4.4) * g_glow, smoothstep(0.99955, 0.9997, s));
	}
	COLOR = mix(c, low, step(d.y, 0.0)) * power;
}
