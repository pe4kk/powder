// Branches poussées par le skieur (Forest.passe) : elles s'écartent de son passage, le suivent un peu, puis reviennent en se balançant.
// Devant lui, rien ne bouge avant le contact (la distance y compte 2,3 fois).
// pas_a : chemin dans le feuillage (place, âge en s), du plus récent au plus vieux ; pas_b : sens de la marche, w = 1 si le point se rattache au précédent.
uniform vec4 pas_a[24];
uniform vec4 pas_b[24];
uniform int pas_n = 0;
uniform vec4 pas_zone;      // milieu (x, z), rayon, hauteur la plus haute où l'on est passé
vec3 branches(mat4 M, vec3 v) {
	if (pas_n == 0) return v;
	vec3 o = M[3].xyz; if (distance(o.xz, pas_zone.xy) > pas_zone.z + 9.0) return v;
	vec3 p = (M * vec4(v, 1.0)).xyz; if (p.y > pas_zone.w + 3.2 || distance(p.xz, pas_zone.xy) > pas_zone.z + 1.6) return v;
	vec2 q = p.xz - o.xz; float l = length(q), souple = smoothstep(0.3, 1.7, l); if (souple <= 0.0) return v;
	float best = 1e6, age = 0.0; vec3 e = vec3(0.0), sens = vec3(0.0);
	for (int i = 0; i < pas_n; i++) {      // point du chemin le plus proche ; un vieux passage pèse un peu moins qu'un récent
		vec3 a = pas_a[i].xyz, b = i > 0 && pas_b[i].w > 0.5 ? pas_a[i - 1].xyz : a, ab = b - a; float k = clamp(dot(p - a, ab) / max(dot(ab, ab), 1e-4), 0.0, 1.0), t = mix(pas_a[i].w, i > 0 ? pas_a[i - 1].w : 0.0, b == a ? 0.0 : k);
		vec3 d = p - mix(a, b, k); if (i == 0) d += pas_b[0].xyz * max(dot(d, pas_b[0].xyz), 0.0) * 1.3;
		d.y = d.y - clamp(d.y, 0.0, 1.7); float s = dot(d, d) + t * 0.25; if (s < best) { best = s; age = t; e = d; sens = pas_b[i].xyz; }
	}
	float d = length(e), force = 1.0 - smoothstep(0.25, 1.5, d); if (force <= 0.0) return v;
	float h = fract(dot(floor(vec2(atan(q.y, q.x) * 3.0, p.y * 1.6)), vec2(0.618, 0.387)) + o.x * 0.37), t = max(age - 0.05, 0.0);      // chaque branche a son rythme
	float ressort = exp(-t * 1.7) * cos(t * mix(6.5, 10.0, h) * (1.4 - 0.4 * souple)) * (1.0 - smoothstep(2.2, 2.7, age));
	vec3 n = e / max(d, 0.05); vec3 pousse = (sens * 0.85 + n * 0.75 * smoothstep(0.0, 0.35, d) - vec3(0.0, 0.22, 0.0)) * force * souple * ressort;
	vec3 r = vec3(q.x, 0.0, q.y), w = r + pousse; w *= l / max(length(w), 0.01);      // la branche pivote sur le tronc : elle ne s'étire pas
	mat3 b3 = mat3(M); return v + ((w - r) * b3) / vec3(dot(b3[0], b3[0]), dot(b3[1], b3[1]), dot(b3[2], b3[2]));
}
