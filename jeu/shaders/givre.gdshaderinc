// Poudre accrochée au skieur et à son matériel : une fine pellicule d'abord, puis des plaques au bord rongé, jamais de taches isolées. p : place fixée au tissu ou à la coque, en mètres ; s : quantité 0..1 ; px : taille du pixel (m).
// Rend la part couverte (x) et la part de plaque épaisse (y), pour le relief.
float gv_h(vec2 p) { vec3 q = fract(vec3(p.xyx) * vec3(0.1031, 0.1030, 0.0973)); q += dot(q, q.yzx + 33.33); return fract((q.x + q.y) * q.z); }
float gv_n(vec2 p) { vec2 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f); return mix(mix(gv_h(i), gv_h(i + vec2(1, 0)), f.x), mix(gv_h(i + vec2(0, 1)), gv_h(i + vec2(1, 1)), f.x), f.y); }
vec2 givre(vec2 p, float s, float px) {
	float gros = gv_n(p * vec2(26.0, 19.0)) * 0.55 + gv_n(p * 61.0 + 7.3) * 0.45;
	float grn = mix(0.5, gv_n(p * 170.0) * 0.5 + gv_n(p * 430.0) * 0.5, 1.0 - smoothstep(0.0012, 0.0045, px));      // grain poudreux, effacé de loin
	float q = gros * 0.66 + grn * 0.34, plaque = smoothstep(0.90 - s * 0.95, 1.10 - s * 0.95, q) * smoothstep(0.20, 0.48, s);      // trop peu de neige : la pellicule seule
	float voile = smoothstep(0.0, 0.85, s) * (0.10 + 0.62 * smoothstep(0.30, 0.78, q)) * (0.55 + 0.9 * grn);
	return vec2(clamp(max(plaque, voile), 0.0, 1.0), plaque);
}
