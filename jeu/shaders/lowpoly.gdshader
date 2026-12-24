// Végétation et rochers à facettes : couleur par sommet, une teinte par exemplaire ; la neige se pose sur les faces tournées vers le ciel.
shader_type spatial;
#include "res://shaders/carte.gdshaderinc"
#include "res://shaders/air.gdshaderinc"
#include "res://shaders/cristal.gdshaderinc"
global uniform vec3 g_mood;
global uniform float g_beau;          // 1 en qualité Haute
uniform sampler2D sun_core : filter_linear, repeat_disable;
varying flat vec4 v_air;
varying flat float v_sunlit;
uniform float cliff = 0.0;               // 1 pour les parois (maillage unique, teinte tirée de l'orientation de la face)
varying flat float v_id;
uniform float snow_on_top = 0.0;        // 1 pour les rochers
varying vec3 v_tint;
varying vec3 v_w;
varying float v_neige;      // part de neige : même blanc et même lumière que le sol
void vertex() { v_tint = INSTANCE_CUSTOM.rgb; v_w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	if (!IN_SHADOW_PASS) {                    // l'air et le soleil ne servent à rien dans les passes d'ombre
	if (cliff > 0.5) { v_tint = vec3(1.0); v_id = fract(dot(NORMAL, vec3(37.1, 91.7, 53.3))); }
	vec3 o = cliff > 0.5 ? (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz : MODEL_MATRIX[3].xyz;       // une seule évaluation par exemplaire suffit
	v_air = air_objet(o, CAMERA_POSITION_WORLD); v_sunlit = smoothstep(0.31, 0.85, dot(textureLod(sun_core, core_uv(o.xz), 0.0).rgb, g_mood)); } }
void fragment() {
	vec3 c = COLOR.rgb;
	if (cliff > 0.5) c = mix(vec3(0.105, 0.102, 0.122), vec3(0.205, 0.192, 0.20), v_id);
	float white = step(0.5, min(c.r, min(c.g, c.b)));
	c *= mix(v_tint, vec3(1.0), white);
	if (g_beau > 0.5 && snow_on_top + cliff < 0.5 && white < 0.5) { float l = dot(c, vec3(0.30, 0.59, 0.11)); c = c.g > c.r ? mix(c, l * vec3(0.72, 1.08, 0.50), 0.62) * 0.75 : mix(c, l * vec3(1.12, 0.98, 0.84), 0.55); }      // jeunes sapins : mêmes verts que sapin.gdshader
	c *= mix(vec3(1.0), vec3(0.62, 0.69, 0.82), max(cliff, snow_on_top) * (1.0 - white));      // schiste froid : le soleil le réchauffe assez
	c *= mix(vec3(1.0), vec3(1.60, 0.90, 0.60), max(cliff, snow_on_top) * (1.0 - white) * (1.0 - smoothstep(420.0, 900.0, distance(v_w.xz, vec2(3760.0, 4090.0)))));      // la roche rouille qui donne son nom à l'Aiguille Rouge
	float vire = 0.0, casse = 0.0; vec3 eclat = vec3(0.0, 1.0, 0.0);
	float rk = max(cliff, snow_on_top) * (1.0 - white);
	if (rk > 0.0) {      // schiste : bancs inclinés, clairs et sombres, et à l'ombre un gris moins bleu
		// épaisseurs inégales, décalées d'un pan à l'autre et interrompues : à pas régulier, on lisait du bardage
		float y = v_w.y + v_w.x * 0.22 - v_w.z * 0.13 + v_id * cliff * 5.0 + (air_noise(v_w.xz / 6.0) - 0.5) * 1.3; y += 1.1 * sin(y * 0.8);
		if (g_beau > 0.5) y += (air_noise(v_w.xz * 0.9 + v_w.y * 0.6) - 0.5) * 0.55 + (air_noise(v_w.zx * 3.1 + v_w.y * 1.7) - 0.5) * 0.14;      // de près, des bancs ébréchés et non des planches
		float b = y / 1.25, fw = fwidth(b), q = air_hash(vec2(floor(b), 3.0)), rn = air_noise(vec2(floor(b) * 7.3, dot(v_w.xz, vec2(0.7)) / 3.5)), run = mix(smoothstep(0.42, 0.50, rn), smoothstep(0.42, 0.80, rn), g_beau), sh = 1.0 - v_sunlit * smoothstep(-0.05, 0.25, dot((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz, g_sun));
		c *= mix(1.0, 0.84 + 0.34 * q - 0.30 * run * (1.0 - smoothstep(0.05, 0.05 + max(0.04, fw), fract(b))), rk * (1.0 - smoothstep(0.35, 1.1, fw)));
		c *= mix(vec3(1.0), mix(vec3(1.42, 1.12, 0.80), vec3(1.16, 1.04, 0.92), g_beau), sh * rk);
		if (g_beau > 0.5) {      // Haute : grain de la pierre, fissures franches qui coupent les bancs, plaques de lichen, givre sur les bords
			vec3 nw = abs((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz); vec2 p = nw.x > nw.z ? v_w.zy : v_w.xy; if (nw.y > 0.75) p = v_w.xz; p += v_id * 17.0;
			float px = max(fwidth(p.x), fwidth(p.y)), pr = 1.0 - smoothstep(0.03, 0.14, px), mi = 1.0 - smoothstep(0.12, 0.55, px);
			c *= 1.0 + ((air_noise(p * 2.2) - 0.5) * 0.34 * mi + (air_noise(p * 11.0) - 0.5) * 0.20 * pr);
			// la grande face se casse en éclats : triangles inégaux, chacun penché à sa façon, à deux tailles ; la neige tient sur ceux qui regardent le ciel
			vec3 nm = (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz, ta = normalize(cross(vec3(0.13, 1.0, 0.07), nm)), tb = cross(nm, ta); vec2 ec = vec2(0.0); float te = 0.0;
			vec2 q0 = (p + (vec2(air_noise(p * 0.45), air_noise(p * 0.45 + 31.0)) - 0.5) * 0.45); float tr = fract(dot(nm, vec3(3.1, 1.7, 2.3))) * 6.28; q0 = vec2(q0.x * cos(tr) - q0.y * sin(tr), q0.x * sin(tr) + q0.y * cos(tr)) * vec2(1.0, 0.58);      // chaque face a son propre sens d'éclatement
			for (int k = 0; k < 2; k++) {
				float T = k == 0 ? 2.3 : 0.75, a = (k == 0 ? 0.62 : 0.34) * mix(0.85, 1.0, cliff) * (1.0 - smoothstep(T * 0.12, T * 0.5, px)); if (a <= 0.0) continue;
				vec2 u = q0 / T, i = floor(u + (u.x + u.y) * 0.3660254), v0 = i - (i.x + i.y) * 0.2113249, f = u - v0, id = i * 1.7 + (f.x > f.y ? 11.0 : 47.0) + v_id * 90.0; vec2 h = vec2(air_hash(id), air_hash(id + 23.0)) - 0.5; ec += h * a; te += h.x * a;
			}
			eclat = normalize(nm + ta * ec.x + tb * ec.y * 0.9); casse = rk; c *= 1.0 + 0.40 * te;
			c = mix(c, vec3(0.20, 0.17, 0.075), 0.30 * mi * smoothstep(0.62, 0.74, air_noise(p * 0.9 + 60.0)) * smoothstep(0.40, 0.60, air_noise(p * 6.0)));
			// la neige se pose en bancs couchés, sur les replis de la face, avec un bord franc ; réglée sur l'éclat seul, elle se découpait en confettis
			float banc = air_noise(p * vec2(0.42, 1.5) + 90.0) * 0.72 + air_noise(p * vec2(1.7, 5.5) + 11.0) * 0.28 + (eclat.y - nm.y) * 0.22 + (nm.y - 0.45) * 0.45, fb = 0.018 + fwidth(banc);
			vire = max(vire, 0.96 * mi * smoothstep(0.60 - fb, 0.60 + fb, banc) * smoothstep(0.16, 0.34, nm.y));
		}
		float ep = g_beau > 0.5 ? 0.42 * smoothstep(0.42, 0.72, rn) * (0.45 + 0.9 * air_noise(v_w.xz * 1.7 + v_w.y)) : 0.24;      // Haute : la neige s'amincit aux deux bouts de la vire
		vire = max(vire * cliff, cliff * step(0.72, q) * (g_beau > 0.5 ? step(0.42, rn) : run) * (1.0 - smoothstep(ep, ep + max(0.03, fw), fract(b))) * (1.0 - smoothstep(0.5, 1.2, fw)) * smoothstep(0.30, 0.42, (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).y));      // neige retenue sur les vires
	}
	float up = (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).y;
	float s = max(snow_on_top * smoothstep(0.60, 0.66, up), vire);
	if (cliff > 0.5) {
		// découpe à arêtes droites, mais jamais deux fois la même : grille tordue, et de grandes plaques où la neige tient ou ne tient pas (à pas régulier, on voyait un damier)
		vec2 g = v_w.xz + (vec2(air_noise(v_w.xz / 7.0), air_noise(v_w.zx / 7.0 + 31.0)) - 0.5) * 11.0;
		vec3 t = abs(fract(vec3(dot(g, vec2(0.17, 0.08)), dot(g, vec2(-0.09, 0.21)), dot(g, vec2(0.24, -0.19)))) - 0.5);
		float e = up - 0.60 + (t.x + t.y + t.z - 0.75) * 0.09 + (air_noise(v_w.xz / 13.0 + 7.0) - 0.5) * 0.24 + (air_noise(v_w.xz / 3.1) - 0.5) * 0.05, w = fwidth(e); s = max(s, smoothstep(-w, w, e));
	}      // pans les moins raides : la neige les mange, plus de triangle nu posé sur la pente
	if (casse > 0.0) NORMAL = normalize((VIEW_MATRIX * vec4(eclat, 0.0)).xyz);
	if (g_beau > 0.5 && max(s, white) > 0.4) {      // Haute : un manteau de neige soufflé, arrondi, au lieu d'un pan de papier blanc
		vec2 q = v_w.xz; float px = max(fwidth(q.x), fwidth(q.y)), pr = 1.0 - smoothstep(0.05, 0.4, px);
		vec2 e = vec2(0.12, 0.0); float h = air_noise(q * vec2(0.9, 0.55)) + 0.35 * air_noise(q * 2.6 + 9.0);
		vec2 d = vec2(air_noise((q + e.xy) * vec2(0.9, 0.55)) + 0.35 * air_noise((q + e.xy) * 2.6 + 9.0) - h, air_noise((q + e.yx) * vec2(0.9, 0.55)) + 0.35 * air_noise((q + e.yx) * 2.6 + 9.0) - h) / e.x;
		vec3 n = (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz; n = normalize(mix(n, vec3(0.0, 1.0, 0.0), 0.45) - vec3(d.x, 0.0, d.y) * 0.24 * pr); eclat = n;
		NORMAL = normalize(mix(NORMAL, (VIEW_MATRIX * vec4(n, 0.0)).xyz, max(s, white)));
	}
	ALBEDO = mix(c, vec3(0.83, 0.86, 0.91) * mix(mix(vec3(1.0), vec3(0.84, 0.89, 0.97), cliff), vec3(1.0), v_sunlit), s);      // à l'ombre, la neige des vires a le bleu de celle du sol
	if (g_beau > 0.5 && max(s, white) > 0.4) {      // même teinte que la neige du sol autour : le talus d'un rocher ne se voit plus comme une plaque rapportée
		vec3 cl = normalize(vec3(g_sun.x, 0.55, g_sun.z)); float a = clamp((dot(eclat, cl) - cl.y) * 1.6, -1.0, 1.0);
		vec3 sn = vec3(0.70, 0.765, 0.88) * mix(vec3(0.86, 0.90, 0.965), vec3(1.05), smoothstep(-0.35, 0.80, dot(eclat.xz, normalize(g_sun.xz)))) * (a < 0.0 ? mix(vec3(1.0), vec3(0.76, 0.84, 0.95), -a) : mix(vec3(1.0), vec3(1.06, 1.03, 1.0), a));
		ALBEDO = mix(ALBEDO, sn, smoothstep(0.4, 1.0, max(s, white)));
	}
	v_neige = max(s, white); ALBEDO *= mix(vec3(1.0), vec3(0.87, 0.875, 0.86), v_neige);
	ROUGHNESS = 0.9;
	SPECULAR = 0.0; FOG = v_air;
}
void light() {
	DIFFUSE_LIGHT += LIGHT_COLOR * mix(vec3(1.0), g_soleil, v_neige) * ATTENUATION * v_sunlit * max(dot(NORMAL, LIGHT), 0.0) / PI;
}
