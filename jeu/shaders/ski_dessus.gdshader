// Skis de couleur : le dessin d'origine (courbes de niveau, chevrons, nom) sert de pochoir, chaque modèle y met ses teintes et son motif.
// Deux surfaces : le dessus (dessus = 1, dessin fixé aux UV) et le reste du ski (fixations, semelle, peints par sommet).
shader_type spatial;
uniform sampler2D dessin : source_color, filter_linear_mipmap_anisotropic;
uniform float dessus = 1.0;
uniform vec3 fond : source_color = vec3(0.11);
uniform vec3 fin : source_color = vec3(0.11);          // teinte à l'autre bout du ski
uniform vec3 motif : source_color = vec3(0.24);
uniform vec3 nom : source_color = vec3(0.6);
uniform vec3 semelle : source_color = vec3(0.15);
uniform int genre = 0;                                // 0 uni, 1 bandes en biais, 2 éclats, 3 spatule et talon peints
void fragment() {
	if (dessus > 0.5) {
		float l = texture(dessin, UV).r; float k = UV.y, u = abs(UV.x - 0.5);
		vec3 ecrit = nom, c = mix(fond, fin, smoothstep(0.15, 0.85, k));
		float m = smoothstep(0.018, 0.045, l) * (1.0 - smoothstep(0.10, 0.20, l));
		if (genre == 1) { float b = fract(k * 9.0 + UV.x * 0.9); float w = fwidth(k * 9.0) + 0.01; c = mix(c, motif, (smoothstep(0.62 - w, 0.62 + w, b) - smoothstep(0.92 - w, 0.92 + w, b)) * smoothstep(0.45, 0.6, k)); }
		else if (genre == 2) { vec2 q = vec2(UV.x * 1.2, k * 14.0); float t = floor(q.y + q.x * 1.3) * 7.3 + floor(q.y - q.x * 1.7) * 3.1; float h = fract(sin(t) * 437.5); c = mix(c, motif, step(0.62, h) * 0.85 + step(0.3, h) * 0.12); }
		else if (genre == 3) { float w = fwidth(k) + 0.002, e = u * 0.10; float z = smoothstep(0.80 - e - w, 0.80 - e + w, k) + 1.0 - smoothstep(0.14 + e - w, 0.14 + e + w, k); z = clamp(z, 0.0, 1.0); ecrit = mix(nom, c, z); c = mix(c, motif, z); }
		c = mix(c, mix(c, motif, genre == 0 ? 0.9 : 0.35), m);
		ALBEDO = mix(c, ecrit, smoothstep(0.10, 0.26, l)); ROUGHNESS = 0.24; SPECULAR = 0.5; CLEARCOAT = 0.7; CLEARCOAT_ROUGHNESS = 0.08;
	} else {
		float s = 1.0 - smoothstep(0.002, 0.005, distance(COLOR.rgb, vec3(0.02, 0.02, 0.024)));
		ALBEDO = mix(COLOR.rgb, semelle, s); ROUGHNESS = 0.4;
	}
}
