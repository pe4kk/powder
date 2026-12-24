// Façades : UV = mètres le long du mur et en hauteur, UV2 = (tirage du bâtiment, hauteur du mur).
shader_type spatial;
#include "res://shaders/air.gdshaderinc"
varying vec4 v_air;
uniform float flat_deck = 1.0;      // balcons dessinés à plat (au loin) ; près des pistes, ils sont en relief (Station._balconies)
global uniform vec3 g_mood;
#include "res://shaders/ombre.gdshaderinc"
global uniform float g_beau;          // 1 en qualité Haute
varying flat vec2 v_b;      // constant par façade : interpolé, le tirage des vitres grésillait
void vertex() { v_b = UV2; if (!IN_SHADOW_PASS) { vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; v_air = air_objet(w, CAMERA_POSITION_WORLD); v_sunlit = au_soleil(w); } }
float hash12(vec2 p) { vec3 p3 = fract(vec3(p.xyx) * 0.1031); p3 += dot(p3, p3.yzx + 33.33); return fract((p3.x + p3.y) * p3.z); }
void fragment() {
	vec3 c = COLOR.rgb;
	float style = hash12(vec2(v_b.x * 37.0, 4.0));
	float fl = UV.y / 2.9, bay = UV.x / mix(2.7, 4.4, style);
	vec2 f = vec2(fract(bay), fract(fl)); vec2 id = floor(vec2(bay, fl));
	float fade = 1.0 - smoothstep(0.25, 0.9, max(fwidth(bay), fwidth(fl)));
	float ok = step(0.0, UV.y) * step(UV.y, v_b.y - 1.2) ;
	float win = smoothstep(0.16 - fwidth(bay), 0.16 + fwidth(bay), f.x) * smoothstep(0.84 + fwidth(bay), 0.84 - fwidth(bay), f.x) * smoothstep(0.30 - fwidth(fl), 0.30 + fwidth(fl), f.y) * smoothstep(0.80 + fwidth(fl), 0.80 - fwidth(fl), f.y) * ok;
	float af = max(fwidth(bay), 0.001), av = max(fwidth(fl), 0.001);
	float fr = smoothstep(0.12 - af, 0.12 + af, f.x) * smoothstep(0.88 + af, 0.88 - af, f.x) * smoothstep(0.25 - av, 0.25 + av, f.y) * smoothstep(0.85 + av, 0.85 - av, f.y) * ok;      // encadrement en bois
	float hb = hash12(id + v_b.x * 19.0);
	win *= step(0.13, hb);                                                       // quelques travées pleines
	win *= 1.0 - step(0.47, f.x) * step(f.x, 0.53) * step(0.45, style);          // fenêtres à deux battants
	float balc = flat_deck * step(0.55, style) * step(f.y, 0.40) * step(0.13, f.y) * ok * step(0.5, fl) * step(0.35, hash12(vec2(id.y, v_b.x * 53.0)));      // garde-corps en bois
	float slab = step(f.y, 0.13) * ok * step(0.5, fl);
	float h = hash12(id + v_b.x * 71.0);
	vec3 glass = mix(vec3(0.05, 0.085, 0.13), vec3(0.16, 0.24, 0.33), h);
	vec3 avg = mix(c, vec3(0.10, 0.13, 0.17), 0.30 * ok);
	vec3 lit = vec3(1.0, 0.55, 0.20);
	float on = step(mix(0.93, 0.62, g_mood.z), h); glass = mix(glass, lit * 0.5, on);
	float hb2 = hash12(id * 1.7 + v_b.x * 31.0); lit = mix(vec3(1.0, 0.27, 0.05), vec3(1.0, 0.50, 0.17), hb2) * mix(0.6, 2.4, hb2 * hb2);      // lampes chaudes ou claires, fortes ou tamisées
	lit *= 1.0 - 0.55 * step(f.y, 0.30 + 0.5 * fract(hb2 * 7.3)) * step(0.6, fract(hb2 * 13.1));      // rideaux, meubles
	EMISSION = lit * on * win * fade * (0.12 + 0.30 * (1.0 - v_sunlit) + 0.9 * g_mood.z);
	fr *= step(0.13, hb);
	vec3 wood = vec3(0.24, 0.125, 0.065) * (0.85 + 0.15 * step(0.5, fract(UV.x * 5.0)));
	vec3 wall = mix(mix(c, c * 0.62, slab), wood, step(UV.y, 1.05));                       // soubassement en bois
	float near = 0.0;
	if (g_beau > 0.5) {      // Haute : crépi, planches une à une, coulures, vitres qui reflètent le ciel
		float px = max(fwidth(UV.x), fwidth(UV.y)); near = 1.0 - smoothstep(0.02, 0.10, px);
		vec2 q = UV + v_b.x * 90.0; float pl = floor(q.x * 5.0), pv = hash12(vec2(pl, 7.0 + floor(q.y / 2.9))), jx = abs(fract(q.x * 5.0) - 0.5);
		float crepi = (air_noise(q * 1.3) - 0.5) * 0.16 + (air_noise(q * 9.0) - 0.5) * 0.10 * near, coule = smoothstep(0.35, 0.9, air_noise(vec2(q.x * 3.1, q.y * 0.35))) * smoothstep(1.0, 0.55, f.y) * step(0.5, fl);
		float bois = step(UV.y, 1.05); wall *= mix(1.0, 0.72, smoothstep(0.35, 0.75, dot(c, vec3(0.333))));      // un mur blanc reste moins clair que la neige
		wall *= mix(1.0 + crepi - 0.10 * coule, (0.72 + 0.56 * pv) * (1.0 - 0.45 * smoothstep(0.43, 0.49, jx) * near) * (0.88 + 0.24 * air_noise(vec2(q.x * 26.0, q.y * 1.6))), bois);
		wood *= (0.72 + 0.56 * pv) * (0.88 + 0.24 * air_noise(vec2(q.x * 26.0, q.y * 1.6)));
		vec3 r = (INV_VIEW_MATRIX * vec4(reflect(-VIEW, NORMAL), 0.0)).xyz; float fz = 0.16 + 0.84 * pow(1.0 - clamp(dot(VIEW, NORMAL), 0.0, 1.0), 4.0);
		vec3 ciel = mix(g_far.rgb, g_haze.rgb * 0.75, smoothstep(0.0, 0.45, r.y + (air_noise(q * 0.45) - 0.5) * 0.10)); ciel = mix(g_haze.rgb * 0.28, ciel, smoothstep(-0.04, 0.03, r.y + (air_noise(vec2(q.x * 0.7, h * 9.0)) - 0.5) * 0.16));      // la montagne d'en face, puis le ciel
		glass = mix(glass, ciel, fz * (1.0 - 0.6 * on));
	}
	vec3 det = mix(mix(wall, wood * 0.8, fr), glass, win);
	det = mix(det, mix(vec3(0.30, 0.16, 0.08), c * 0.8, 0.35) * (0.86 + 0.14 * step(0.5, fract(UV.x * 4.0))), balc);
	if (g_beau > 0.5) {
		det *= 1.0 - 0.38 * fr * (1.0 - win) * smoothstep(0.80, 0.85, f.y) * near;                                   // ombre du linteau
		det *= 1.0 - 0.30 * win * smoothstep(0.66, 0.80, f.y) * near;                                               // vitre en retrait
		float bord = 0.012 + 0.02 * air_noise(vec2(UV.x * 2.3, id.y * 5.0 + v_b.x * 60.0));                           // neige sur les appuis de fenêtre et les garde-corps
		float ns = fr * step(0.13, hb) * smoothstep(0.25 - av, 0.25, f.y) * smoothstep(0.268 + bord + av, 0.268 + bord, f.y) + balc * smoothstep(0.40 - bord * 1.4 - av, 0.40 - bord * 1.4, f.y);
		float pied = 0.10 + 0.55 * air_noise(vec2(UV.x * 0.42 + v_b.x * 40.0, 3.0)) + 0.10 * air_noise(vec2(UV.x * 2.7, 9.0));      // neige soufflée au pied du mur
		ns = max(clamp(ns, 0.0, 1.0), smoothstep(pied + 0.05, pied - 0.05, UV.y) * step(0.0, UV.y));
		det = mix(det, vec3(0.80, 0.85, 0.93), ns); win *= 1.0 - ns; EMISSION *= 1.0 - ns;
		det *= mix(0.74, 1.0, smoothstep(-0.2, 2.2, UV.y) + ns * 0.5);                                               // le sol masque une part du ciel
	}
	float eave = 1.0 - 0.42 * step(v_b.y - 2.1, UV.y) * fade;                         // ombre sous l'avant-toit
	ALBEDO = mix(avg, det, fade) * eave;
	ROUGHNESS = mix(0.85, 0.12, win * fade); SPECULAR = 0.5; FOG = v_air;
}
