// Empreinte dans la poudreuse (neige_vive.gd) : une tranche du sillon, dessinée une seule fois derrière les chaussures dans l'image des creux (R : creux et B : bosse, en demi-mètres, G : neige remuée 0..1 ; jamais de valeur négative, le rendu simplifié les perd).
// UV.x : écart au milieu de la course (m), UV.y : 0 tranche d'avant, 1 tranche d'aujourd'hui. UV2 non utilisé : la place dans le monde vient des quatre coins.
shader_type canvas_item;
render_mode unshaded, blend_mix;
uniform vec4 coins_a = vec4(0.0);      // place dans le monde (x, z) des bouts gauche et droit de la tranche d'avant
uniform vec4 coins_b = vec4(0.0);
uniform vec4 skis_a = vec4(0.0);       // par ski : écart, demi-largeur balayée
uniform vec4 skis_b = vec4(0.0);
uniform vec4 neige_a = vec4(0.0);      // profondeur, bourrelet côté -, bourrelet côté +, part de neige rejetée au loin
uniform vec4 neige_b = vec4(0.0);
uniform float large = 1.6;
vec2 h22(vec2 p) { vec3 q = fract(vec3(p.xyx) * vec3(0.1031, 0.1030, 0.0973)); q += dot(q, q.yzx + 33.33); return fract((q.xx + q.yz) * q.zy); }
float gn(vec2 p) {      // bruit doux, -1..1 environ
	vec2 i = floor(p), f = fract(p), u = f * f * f * (f * (f * 6.0 - 15.0) + 10.0);
	return 1.6 * mix(mix(dot(h22(i) * 2.0 - 1.0, f), dot(h22(i + vec2(1, 0)) * 2.0 - 1.0, f - vec2(1, 0)), u.x), mix(dot(h22(i + vec2(0, 1)) * 2.0 - 1.0, f - vec2(0, 1)), dot(h22(i + vec2(1, 1)) * 2.0 - 1.0, f - vec2(1, 1)), u.x), u.y);
}
void fragment() {
	float v = UV.x, t = UV.y; vec2 p = mix(mix(coins_a.xy, coins_a.zw, v / (2.0 * large) + 0.5), mix(coins_b.xy, coins_b.zw, v / (2.0 * large) + 0.5), t);
	vec4 s = mix(skis_a, skis_b, t), k = mix(neige_a, neige_b, t); float n1 = gn(p * 2.3), n2 = gn(p * 6.1 + 7.0), n3 = gn(p * 15.0 + 3.0);
	// les bords s'éboulent par endroits : le contour n'est jamais une ligne
	float flou = 0.15 + 0.05 * n1, tr = 0.045 * n1 + 0.030 * n2 + 0.012 * n3;
	float a = 1.0 - smoothstep(s.y * 0.35, s.y + flou, abs(v - s.x) + tr), b = 1.0 - smoothstep(s.w * 0.35, s.w + flou, abs(v - s.z) - tr);
	float g0 = min(s.x - s.y, s.z - s.w), g1 = max(s.x + s.y, s.z + s.w), mi = 0.5 * (g0 + g1), demi = 0.5 * (g1 - g0);
	float entre = (1.0 - smoothstep(demi * 0.7, demi + 0.10, abs(v - mi) + tr)) * (1.0 - smoothstep(0.55, 1.0, demi)) * (mix(0.88, 0.62, smoothstep(0.22, 0.45, demi)) + 0.16 * n1 + 0.08 * n2);      // entre les deux skis, la neige s'affaisse presque autant
	float c = max(max(a, b), entre);
	// neige rejetée : bourrelet au bord du creux, en paquets inégaux, puis des miettes plus loin du côté où elle gicle
	float cote = v < mi ? k.y : k.z, d = abs(v - mi) - demi, paquets = clamp(0.62 + 0.55 * n1 + 0.35 * n2, 0.05, 1.5), x = (d - 0.14 - 0.5 * cote) / (0.10 + 0.55 * cote);
	float bour = cote * paquets * exp(-x * x * (x < 0.0 ? 1.6 : 0.8)) * (1.0 + 0.20 * n3);
	float jet = smoothstep(0.02, 0.14, cote - 0.05) * exp(-max(d - 0.2, 0.0) * 3.2) * smoothstep(0.0, 0.2, d), miettes = jet * smoothstep(0.15, 0.55, gn(p * 8.0 + 21.0) + 0.3 * n1);
	float h = -k.x * c * (1.0 + 0.10 * n2) + (bour + 0.035 * miettes) * (1.0 - c * 0.85);
	float remue = clamp(max(c, max(bour / 0.05, max(miettes, jet * 0.6))), 0.0, 1.0), poids = clamp(max(c * 3.0, max(bour / 0.012, jet)), 0.0, 1.0) * (1.0 - smoothstep(large * 0.8, large, abs(v)));
	COLOR = vec4(max(-h, 0.0) * 2.0, remue, max(h, 0.0) * 2.0, poids);
}
