// Ombres douces posées sur la neige : sous chaque ski, et sous le panache de poudreuse. Calculées ici, dans la matière du sol, d'après ce que Terrain._ombres lui donne à chaque image.
// Ne pas revenir aux « Decal » de Godot : sur la puce graphique intégrée d'un portable, ils noircissaient par moments tout le sol qui les recevait (vidéo du 2026-12-28).
uniform int co_nb = 0;                  // skis à montrer
uniform vec4 co_ski[24];                // trois par ski : milieu, son axe en travers, son axe en long
uniform vec4 co_panache[3];             // de même ; force dans le premier w
vec3 co_place(vec3 p, vec3 o, vec3 x, vec3 z) { p -= o; return vec3(dot(p, x), dot(p, cross(z, x)), dot(p, z)); }
vec3 co_ombres(vec3 p, vec3 alb) {
	for (int i = 0; i < co_nb; i++) {
		vec3 q = co_place(p, co_ski[i * 3].xyz, co_ski[i * 3 + 1].xyz, co_ski[i * 3 + 2].xyz); vec3 a = abs(q); if (a.x > 0.14 || a.y > 0.149 || a.z > 0.95) continue;
		float f = max(1.0 - length(vec2(max(a.x - 0.05, 0.0) / 0.09, max(a.z - 0.82, 0.0) / 0.13)), 0.0);
		alb = mix(alb, vec3(0.214, 0.274, 0.367), 0.62 * f * sqrt(f) * (q.y > 0.0 ? 1.0 : sqrt(1.0 - a.y / 0.15)));
	}
	if (co_panache[0].w > 0.0) {
		vec3 q = co_place(p, co_panache[0].xyz, co_panache[1].xyz, co_panache[2].xyz), a = abs(q);
		if (a.x < 1.2 && a.y < 1.49 && a.z < 2.75) {
			float z = q.z / 5.5 + 0.5, l = 0.45 + 0.5 * z + 0.5 * (vnoise(vec2(q.x * 1.1 + 40.0, q.z * 1.6 + 40.0)) - 0.5);
			alb = mix(alb, vec3(0.233, 0.367, 0.604), co_panache[0].w * (1.0 - smoothstep(0.0, 1.0, a.x / 1.2 / max(l, 0.1))) * smoothstep(0.0, 0.18, z) * (1.0 - smoothstep(0.45, 1.0, z)) * (1.0 - smoothstep(1.1, 1.49, a.y)));
		}
	}
	return alb;
}
