// Coupe en travers du sillon laissé dans la poudreuse : la même pour l'image des creux (empreinte.gdshader, rappel.gdshader) et pour la trace vue de loin (sillage.gdshader).
vec2 pf_h(vec2 p) { vec3 q = fract(vec3(p.xyx) * vec3(0.1031, 0.1030, 0.0973)); q += dot(q, q.yzx + 33.33); return fract((q.xx + q.yz) * q.zy); }
float pf_b(vec2 p) {      // bruit doux, -1..1 environ
	vec2 i = floor(p), j = floor(i + 1.5), f = fract(p), u = f * f * f * (f * (f * 6.0 - 15.0) + 10.0);
	return 1.6 * mix(mix(dot(pf_h(i) * 2.0 - 1.0, f), dot(pf_h(vec2(j.x, i.y)) * 2.0 - 1.0, f - vec2(1, 0)), u.x), mix(dot(pf_h(vec2(i.x, j.y)) * 2.0 - 1.0, f - vec2(0, 1)), dot(pf_h(j) * 2.0 - 1.0, f - vec2(1, 1)), u.x), u.y);
}
// v : écart au milieu de la course (m) ; s : par ski, écart et demi-largeur balayée ; k : profondeur, bourrelet côté -, bourrelet côté + ; n : trois bruits, du plus large au plus fin ; mie : bruit des miettes.
// Rend x hauteur (m), y neige remuée 0..1, z part de ce point qui appartient au sillon
vec3 pf_coupe(float v, vec4 s, vec3 k, vec3 n, float mie) {
	// les bords s'éboulent par endroits : le contour n'est jamais une ligne
	float flou = 0.15 + 0.05 * n.x, tr = 0.045 * n.x + 0.030 * n.y + 0.012 * n.z;
	float a = 1.0 - smoothstep(s.y * 0.35, s.y + flou, abs(v - s.x) + tr), b = 1.0 - smoothstep(s.w * 0.35, s.w + flou, abs(v - s.z) - tr);
	float g0 = min(s.x - s.y, s.z - s.w), g1 = max(s.x + s.y, s.z + s.w), mi = 0.5 * (g0 + g1), demi = 0.5 * (g1 - g0);
	float entre = (1.0 - smoothstep(demi * 0.7, demi + 0.10, abs(v - mi) + tr)) * (1.0 - smoothstep(0.55, 1.0, demi)) * (mix(0.88, 0.62, smoothstep(0.22, 0.45, demi)) + 0.16 * n.x + 0.08 * n.y);      // entre les deux skis, la neige s'affaisse presque autant
	float c = max(max(a, b), entre);
	// neige rejetée : bourrelet au bord du creux, en paquets inégaux, puis des miettes plus loin du côté où elle gicle
	float cote = v < mi ? k.y : k.z, d = abs(v - mi) - demi, paquets = clamp(0.62 + 0.55 * n.x + 0.35 * n.y, 0.05, 1.5), x = (d - 0.14 - 0.5 * cote) / (0.10 + 0.55 * cote);
	float bour = cote * paquets * exp(-x * x * (x < 0.0 ? 1.6 : 0.8)) * (1.0 + 0.20 * n.z);
	float jet = smoothstep(0.02, 0.14, cote - 0.05) * exp(-max(d - 0.2, 0.0) * 3.2) * smoothstep(0.0, 0.2, d), miettes = jet * smoothstep(0.20, 0.36, mie + 0.3 * n.x) * (0.75 + 0.5 * n.z);      // des mottes aux bords francs, pas des vagues
	return vec3(-k.x * c * (1.0 + 0.10 * n.y) + (bour + 0.045 * miettes) * (1.0 - c * 0.85), clamp(max(c, max(bour / 0.05, max(miettes, jet * 0.6))), 0.0, 1.0), clamp(max(c * 3.0, max(bour / 0.012, jet)), 0.0, 1.0));
}
