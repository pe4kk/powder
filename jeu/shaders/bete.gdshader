// Animaux (tools/make_betes.py, scripts/betes.gd) : objet à facettes dont les pattes marchent. Rien n'est rejoué : à chaque sommet, la hanche suit le corps,
// le sabot suit la neige, et le genou se déduit des deux. Pendant l'appui le sabot recule exactement à la vitesse de l'animal : il ne patine pas.
shader_type spatial;
#include "res://shaders/air.gdshaderinc"
varying flat vec4 v_air;
global uniform vec3 g_mood;
#include "res://shaders/ombre.gdshaderinc"
uniform vec3 ha; uniform vec3 ka; uniform vec3 fa;      // patte avant au repos : épaule, genou, sabot (x : écart)
uniform vec3 hb; uniform vec3 kb; uniform vec3 fb;      // patte arrière : hanche, jarret, sabot
uniform vec4 off = vec4(0.42, 0.54, 0.0, 0.10);         // décalage de chaque patte dans la foulée
uniform float duty = 0.24;                              // part de la foulée où un sabot est posé
uniform float emax = 0.5;                               // plus grand appui (m)
uniform float leve = 0.22;                              // hauteur des sabots en l'air
uniform float bond = 0.07;                              // montée et descente du corps
uniform vec3 nuque;                                     // pied du cou
uniform float broute = 1.2;                             // tête baissée (rad)
vec2 tourne(vec2 a, vec2 b) { return vec2(a.x * b.x - a.y * b.y, a.x * b.y + a.y * b.x); }      // rotation dans le plan (z, y)
vec2 vers(vec2 a, vec2 b) { return normalize(vec2(a.x * b.x + a.y * b.y, a.x * b.y - a.y * b.x)); }      // celle qui mène de a à b
void vertex() {
	vec4 c = INSTANCE_CUSTOM; float ph = fract(c.x), bas = floor(c.x) / 16.0, pas = max(c.y, 0.0), e = clamp(pas / emax, 0.0, 1.0), regard = c.y < 0.0 ? -c.y - 2.0 : 0.0;
	int part = int(UV.x + 0.5); float t = UV.y; vec3 p = VERTEX, nr = NORMAL;
	float cy = hb.y + 0.08, tg = 0.10 * e * cos(TAU * (ph - 0.12)), dy = bond * e * cos(TAU * (ph - 0.90)) - 0.35 * bond * e; vec2 rot = vec2(cos(tg), sin(tg));
	if (part == 0 || part == 5) {
		if (part == 5) {
			float w = smoothstep(0.0, 1.0, t), a = -broute * bas * w - 0.18 * e * w; vec2 q = vec2(cos(a), sin(a)); p.zy = nuque.zy + tourne(q, p.zy - nuque.zy); nr.zy = tourne(q, nr.zy);
			float y = regard * w; mat2 r = mat2(vec2(cos(y), -sin(y)), vec2(sin(y), cos(y))); p.xz = vec2(0.0, nuque.z) + r * (p.xz - vec2(0.0, nuque.z)); nr.xz = r * nr.xz;
		}
		p.zy = vec2(0.0, cy) + tourne(rot, p.zy - vec2(0.0, cy)) + vec2(0.0, dy); nr.zy = tourne(rot, nr.zy);
		p.y += c.w * clamp(p.z, fb.z, fa.z) + 0.5 * c.z * p.x;
	} else {
		bool av = part <= 2; float s = (part == 1 || part == 3) ? -1.0 : 1.0; vec3 h3 = av ? ha : hb, k3 = av ? ka : kb, f3 = av ? fa : fb; vec2 H = h3.zy, K = k3.zy, F = f3.zy;
		vec2 h = vec2(0.0, cy) + tourne(rot, H - vec2(0.0, cy)) + vec2(0.0, dy); h.y += c.w * clamp(h.x, fb.z, fa.z) + 0.5 * c.z * s * h3.x;
		float g = fract(ph + off[part - 1]), u = max(0.0, g - duty) / (1.0 - duty); bool pose = g < duty;
		vec2 f = F + (pose ? vec2(pas * (0.5 - g / duty), 0.0) : vec2(pas * (smoothstep(0.0, 1.0, u) - 0.5), leve * e * sin(PI * u))); f.y += c.w * f.x + c.z * s * f3.x;
		float l1 = length(K - H), l2 = length(F - K), lm = (l1 + l2) * 0.998; vec2 D = f - h; float d = length(D); if (d > lm) { D *= lm / d; d = lm; }
		vec2 di = D / d, r0 = F - H, r1 = K - H; float a = acos(clamp((l1 * l1 + d * d - l2 * l2) / (2.0 * l1 * d), -1.0, 1.0)) * sign(r0.x * r1.y - r0.y * r1.x);
		vec2 k = h + l1 * tourne(di, vec2(cos(a), sin(a))), q1 = vers(K - H, k - h), q2 = vers(F - K, h + D - k), A = t < 0.5 ? mix(H, K, t * 2.0) : mix(K, F, t * 2.0 - 1.0), B = t < 0.5 ? mix(h, k, t * 2.0) : mix(k, h + D, t * 2.0 - 1.0);
		vec2 q = normalize(mix(q1, q2, smoothstep(0.36, 0.62, t))); vec2 plat = normalize(vec2(1.0, c.w)); q = normalize(mix(q, plat, (pose || e < 0.01 ? 1.0 : 0.3) * smoothstep(0.86, 0.92, t)));      // le sabot épouse la pente
		p.zy = B + tourne(q, p.zy - A); nr.zy = tourne(q, nr.zy); p.y += 0.5 * c.z * (p.x - s * f3.x) * (1.0 - t);
	}
	VERTEX = p; NORMAL = nr;
	if (!IN_SHADOW_PASS) { vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; v_air = air_objet(w, CAMERA_POSITION_WORLD); v_sunlit = au_soleil(w); }
}
void fragment() { ALBEDO = COLOR.rgb; ROUGHNESS = 0.80; SPECULAR = 0.25; FOG = v_air;
	EMISSION = COLOR.rgb * vec3(0.20, 0.25, 0.34); }      // la neige tout autour les éclaire par en dessous : jamais noirs à l'ombre
