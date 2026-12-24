// Tenue de ski : tissu technique noir. Le tombé vient d'une simulation (tools/make_tenue.py) ; coutures, zips et poches sont dans « relief »,
// « matiere » donne teinte (R), rugosité (G) et panneaux renforcés (B). COLOR = ombre des creux.
// part : 0 veste, 1 pantalon, 2 gants, 3 capuche, 4 tour de cou (maille), 5 sac à dos (COLOR.g : toile, sangle, plastique, mousse).
shader_type spatial;
render_mode cull_disabled;
uniform int part = 0;
uniform vec3 main_color : source_color = vec3(0.1);
uniform vec3 accent : source_color = vec3(0.07);
uniform sampler2D relief : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D matiere : filter_linear_mipmap_anisotropic, repeat_enable;
uniform float neige = 0.0;      // poudre accrochée, 0..1
uniform float vent = 0.0;       // vitesse, 0..1 : le tissu bat
global uniform float g_beau;     // 1 en qualité Haute
global uniform vec4 g_haze;
varying vec3 rp;
varying vec3 wn;

float h31(vec3 p) { p = fract(p * vec3(0.1031, 0.1030, 0.0973)); p += dot(p, p.yxz + 33.33); return fract((p.x + p.y) * p.z); }
float vn3(vec3 p) { vec3 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(h31(i), h31(i + vec3(1, 0, 0)), f.x), mix(h31(i + vec3(0, 1, 0)), h31(i + vec3(1, 1, 0)), f.x), f.y), mix(mix(h31(i + vec3(0, 0, 1)), h31(i + vec3(1, 0, 1)), f.x), mix(h31(i + vec3(0, 1, 1)), h31(i + vec3(1, 1, 1)), f.x), f.y), f.z); }

float h21(vec2 p) { vec3 q = fract(vec3(p.xyx) * vec3(0.1031, 0.1030, 0.0973)); q += dot(q, q.yzx + 33.33); return fract((q.x + q.y) * q.z); }
float vn2(vec2 p) { vec2 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f); return mix(mix(h21(i), h21(i + vec2(1, 0)), f.x), mix(h21(i + vec2(0, 1)), h21(i + vec2(1, 1)), f.x), f.y); }

void vertex() {
	rp = VERTEX;
	wn = (MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz;
	if (vent > 0.0 && part != 2 && part < 4) {
		float w = part == 3 ? 0.9 : COLOR.r * 0.6;
		float q = sin(TIME * 31.0 + UV.y * 46.0 + UV.x * 21.0) + 0.6 * sin(TIME * 47.0 - UV.y * 71.0 + UV.x * 38.0);
		VERTEX += NORMAL * q * 0.0022 * w * vent;
	}
}

void fragment() {
	vec3 n = vec3(0.5, 0.5, 1.0); vec3 k = vec3(0.35355, 0.62, 0.0);
	if (part < 2) { n = texture(relief, UV).xyz; k = texture(matiere, UV).rgb; }
	float tint = k.r * k.r * 8.0;
	vec3 c = mix(main_color, accent, k.b) * tint;
	float rough = clamp(k.g * 0.55 + 0.42 + 0.06 * k.b, 0.0, 1.0);
	// trame du tissu : fine toile croisée, armature anti-déchirure sur les panneaux ; s'efface avec la distance
	vec2 m = part == 1 ? UV * vec2(0.70, 1.0) : part == 0 ? (UV.y > 0.5 ? UV * vec2(1.26, 1.92) : UV * vec2(0.50, 1.32)) : part == 5 ? UV : part == 3 ? vec2(rp.x, rp.y + rp.z) : vec2(rp.x + rp.z, rp.y);
	int sm = part == 5 ? int(COLOR.g * 3.0 + 0.5) : 0; if (part == 5) { k.b = sm == 0 ? 1.0 : 0.0; c = main_color * (sm == 0 ? 1.0 : sm == 1 ? 0.62 : sm == 2 ? 0.45 : 0.75); rough = sm == 2 ? 0.34 : sm == 0 ? 0.66 : 0.88; }
	float px = max(fwidth(m.x), fwidth(m.y));
	float near = 1.0 - smoothstep(0.0003, 0.0011, px);
	vec2 t = m * 6283.0 / 1.6; float weave = sin(t.x + t.y) * 0.5 + 0.5; vec2 rip = smoothstep(0.86, 1.0, abs(cos(m * 3.14159 / 0.0065)));
	c *= mix(1.0, 0.82 + 0.30 * weave + 0.18 * max(rip.x, rip.y) * k.b, near);
	n.xy += (vec2(cos(t.x + t.y)) * 0.035 + (rip - 0.12) * 0.03 * k.b) * near;
	if (part == 4) { vec2 q = vec2(atan(rp.x, rp.z) * 0.09, rp.y) / 0.0042; float rib = abs(sin(q.x * 3.14159)); c *= 0.70 + 0.45 * rib * (0.75 + 0.25 * sin(q.y * 6.2832 + 3.14159 * floor(q.x))); rough = 0.95; n.x += cos(q.x * 6.2832) * 0.10; }
	if (part == 2) { float g = vn3(rp * 420.0); c *= 0.80 + 0.4 * g; rough = 0.50 + 0.22 * g; }
	if (part == 5 && sm == 1) c *= 0.85 + 0.3 * step(0.5, fract(UV.y * 330.0));
	float ao = mix(0.35, 1.0, smoothstep(0.05, 0.75, COLOR.r));
	// poudre accrochée au tissu : motif posé sur les UV (m, en mètres), jamais sur rp, qui suit la pose et ferait glisser les grains
	float bas = part == 1 ? 1.0 - smoothstep(0.06, 0.60, 1.06 - UV.y * 0.98) : 0.0;
	float s = part == 4 ? 0.0 : neige * (bas * 0.95 + 0.30 * smoothstep(0.25, 0.95, wn.y) + 0.10 * (1.0 - ao));      // d'abord le bas des jambes, puis épaules, cuisses et plis
	float sn = 0.0;
	if (s > 0.01) {
		vec2 g = part == 2 || part == 3 ? UV * 0.5 : m;
		float gros = vn2(g * vec2(24.0, 17.0)) * 0.55 + vn2(g * 58.0 + 7.3) * 0.45;                               // plaques de quelques centimètres
		float fin = mix(0.5, vn2(g * 150.0) * 0.55 + vn2(g * 370.0) * 0.45, 1.0 - smoothstep(0.0016, 0.0050, px));      // bord poudreux, effacé de loin
		float q = gros * 0.62 + fin * 0.38;
		float plaque = smoothstep(0.88 - s * 0.95, 1.14 - s * 0.95, q);
		float voile = smoothstep(0.10, 0.90, s) * (0.05 + 0.50 * smoothstep(0.35, 0.80, q));                                      // fine pellicule entre les plaques
		sn = max(plaque, voile);
		n.xy = mix(n.xy, vec2(0.5) + (vec2(vn2(g * 71.0 + vec2(8.3, 7.3)), vn2(g * 71.0 + vec2(7.3, 8.3))) - vec2(vn2(g * 71.0 + 7.3))) * 0.35, plaque * 0.8);      // la plaque efface la trame et prend du relief
	}
	c = mix(c, vec3(0.86, 0.90, 0.96), sn); rough = mix(rough, 0.92, sn);
	ALBEDO = c * (FRONT_FACING ? 1.0 : 0.4);
	AO = ao; AO_LIGHT_AFFECT = 0.55;
	ROUGHNESS = rough; SPECULAR = 0.26;
	NORMAL_MAP = n; NORMAL_MAP_DEPTH = part < 2 ? 1.0 + 0.45 * g_beau : 0.6;
	// Haute : la neige renvoie la lumière par dessous et le ciel par dessus ; à contre-jour, plis et coutures restent lisibles au lieu d'une tache d'encre
	if (g_beau > 0.5) { vec3 no = normalize(wn); EMISSION = (c * 0.85 + 0.012) * mix(vec3(0.55, 0.52, 0.50), g_haze.rgb, 0.5 + 0.5 * no.y) * (0.35 + 0.65 * no.y * no.y) * ao * (0.45 + 1.1 * k.r) * (1.0 - sn); }
	RIM = 0.42 * (1.0 - sn); RIM_TINT = 0.3;      // liseré de lumière du ciel : le noir se détache toujours
}
