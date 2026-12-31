// Ultra : roche en feuillets (schiste). Trois épaisseurs de bancs, cassés en blocs plus ou moins en retrait : chaque retrait fait une petite marche où la neige se pose, chaque avancée une ombre dessous.
// Tout est calculé sur la place du point dans le monde : les bancs se suivent d'un rocher à l'autre, sans couture. Affichage seulement.
const vec3 FE_PENTE = vec3(0.245, 0.946, -0.212);      // perpendiculaire aux bancs : ils plongent tous du même côté, de 19 degrés
float pow2_fe(float x) { return x * x; }
float fe_h(vec3 p) { p = fract(p * vec3(0.1031, 0.1030, 0.0973)); p += dot(p, p.yxz + 33.33); return fract((p.x + p.y) * p.z); }
// un étage : k banc, f place dans le banc ; rend marche (x), ombre (y), clarté du bloc (z), joint (w)
vec4 fe_etage(vec3 q, float u, float ep, float graine, float net) {
	float x = u / ep; x += 0.30 * sin(x * 2.3 + graine) + 0.05 * sin(x * 7.1); float k = floor(x), f = x - k;
	vec2 l = (q.xz + 1.1 * ep * (vec2(sin(q.y * 1.9 / ep + q.x * 0.7 / ep), sin(q.y * 1.4 / ep + q.z * 0.8 / ep)))) / (ep * 9.0) * mat2(vec2(0.819, 0.574), vec2(-0.574, 0.819));      // cassures de travers, jamais d'aplomb : sinon on voit un mur de briques
	float dec = fe_h(vec3(k, graine, 3.0)), dec2 = fe_h(vec3(k + 1.0, graine, 3.0)); vec2 c0 = l * mix(0.45, 1.8, dec * dec) + dec * 7.3, i0 = floor(c0);
	float ici = mix(dec, fe_h(vec3(i0, k + graine * 17.0)), 0.55), dessus = mix(dec2, fe_h(vec3(floor(l * mix(0.45, 1.8, dec2 * dec2) + dec2 * 7.3), k + 1.0 + graine * 17.0)), 0.55);
	float a = max(ici - dessus, 0.0), b = max(dessus - ici, 0.0), w = net + 0.05;
	float marche = smoothstep(1.0 - 0.50 * a - w, 1.0 - 0.50 * a + w, f) * smoothstep(0.08, 0.20, a), ombre = b * smoothstep(1.0 - 0.75 * b - w, 1.0, f) + 0.40 * smoothstep(0.10 + w, 0.0, f);
	vec2 g = abs(fract(c0) - 0.5); float joint = smoothstep(0.5 - 0.012 - net * 0.25, 0.5, max(g.x, g.y)) * step(0.62, fe_h(vec3(i0, k + 5.0)));
	return vec4(marche, ombre, ici, joint);
}
// n : pente de la face ; px : largeur d'un point de l'écran, en mètres. Rend la pente à ajouter, la clarté (t.x), la neige des marches (t.y), le creux (t.z) et la teinte.
vec3 fe_roche(vec3 q, vec3 n, float px, out vec3 t, out vec3 teinte) {
	float g1 = air_noise(q.xz * 0.09 + q.y * 0.03), g2 = air_noise(q.xz * 0.55 + q.y * 0.40), g3 = air_noise(vec2(q.x + q.z, q.y - q.x) * 2.6);
	float u = dot(q, FE_PENTE) + (g1 - 0.5) * 2.6 + (g2 - 0.5) * 0.30 + (g3 - 0.5) * 0.045, vu = px * sqrt(max(1.0 - pow2_fe(dot(n, FE_PENTE)), 0.02));
	vec3 d = vec3(0.0); t = vec3(1.0, 0.0, 1.0); teinte = vec3(1.0);
	for (int i = 0; i < 4; i++) {
		float ep = i == 0 ? 1.15 : i == 1 ? 0.33 : i == 2 ? 0.085 : 0.024, fo = (i == 0 ? 1.0 : i == 1 ? 0.9 : 0.75) * (1.0 - smoothstep(0.10, 0.34, vu / ep)); if (fo <= 0.0) continue;
		vec4 e = fe_etage(q, u, ep, float(i) * 3.0 + 1.0, clamp(vu / ep, 0.0, 0.5));
		float plat = 1.0 - smoothstep(0.82, 0.97, n.y);      // sur un dessus, les bancs sont vus par la tranche : ni marche ni ombre
		d += fo * (vec3(0.0, 1.8, 0.0) * e.x * plat - vec3(0.0, 1.2, 0.0) * e.y * plat + (vec3(fract(e.z * 7.0), fract(e.z * 13.0), fract(e.z * 29.0)) - 0.5) * (i == 0 ? 0.45 : 0.32));
		t.x *= mix(1.0, 0.55 + 0.9 * e.z, fo * (i == 0 ? 0.7 : i == 1 ? 0.95 : 0.9)); t.y = max(t.y, fo * (1.0 - smoothstep(0.05, 0.16, vu / ep)) * e.x * plat * (i == 0 ? 1.0 : i == 1 ? 0.95 : i == 2 ? 0.75 : 0.35)); t.z *= 1.0 - fo * clamp(e.y * 0.85 * plat + e.w * 0.45, 0.0, 0.9);
		if (i == 0) teinte = mix(vec3(1.0), e.z < 0.22 ? vec3(1.26, 1.04, 0.84) : e.z < 0.50 ? vec3(0.95, 1.02, 0.92) : e.z < 0.72 ? vec3(1.10, 1.03, 0.94) : vec3(0.98, 1.0, 1.03), fo);
	}
	float tache = smoothstep(0.60, 0.78, air_noise(vec2(q.x - q.z, q.y * 1.3) * 0.9)) * smoothstep(0.35, 0.65, g3); teinte = mix(teinte, vec3(1.75, 1.02, 0.55), 0.30 * tache);      // coulées de rouille
	return d;
}
// Avancée ou retrait des grands bancs, en mètres : les modèles proches (Rocks._finement) ont assez de mailles pour les montrer pour de vrai, contour compris. Très petit : les skis touchent la roche qu'on voit.
float fe_avance(vec3 q) {
	float g1 = air_noise(q.xz * 0.09 + q.y * 0.03), g2 = air_noise(q.xz * 0.55 + q.y * 0.40), u = dot(q, FE_PENTE) + (g1 - 0.5) * 2.6 + (g2 - 0.5) * 0.30;
	return (fe_etage(q, u, 1.15, 1.0, 0.0).z - 0.72) * 0.34 + (fe_etage(q, u, 0.33, 4.0, 0.0).z - 0.6) * 0.09;
}
