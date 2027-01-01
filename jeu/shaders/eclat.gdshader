shader_type canvas_item;
// nom d'une grosse figure : ses lettres vont d'une couleur à l'autre, et un reflet les traverse une fois. Légendaire : une aurore boréale y ondule, et le reflet repasse.
// Obsidienne : verre noir taillé en éclats, arêtes claires et reflets violets ; un liseré pâle la garde lisible la nuit
uniform vec4 fin : source_color = vec4(1.0);
uniform float large = 800.0;
uniform float t = 9.0;      // secondes depuis la réception
uniform float aurore = 0.0;
uniform float obsidienne = 0.0;
float h1(float n) { return fract(sin(n * 91.7) * 4375.5); }
varying float x;
varying float y;
void vertex() { x = VERTEX.x / large; y = VERTEX.y / 100.0; }
void fragment() {
	if (obsidienne > 0.5) {
		float px = x * large; float py = y * 100.0; float dedans = smoothstep(0.55, 0.75, COLOR.r);
		// deux familles de cassures obliques : chaque éclat a sa clarté, et s'allume quand la lumière passe
		float a = (px + py * 0.55) / 46.0 + 0.35 * sin(py * 0.045 + px * 0.011); float b = (px * 0.62 - py) / 58.0 + 0.3 * sin(px * 0.021);
		float ec = h1(floor(a) + 17.0 * floor(b)); float pente = fract(a) * 0.6 + (1.0 - fract(b)) * 0.4;
		float passe = 0.5 + 0.5 * sin(ec * 6.28 + t * 1.3 - x * 4.0);
		vec3 c = mix(vec3(0.012, 0.010, 0.022), vec3(0.15, 0.125, 0.23), ec * pente);
		c += mix(vec3(0.34, 0.16, 0.62), vec3(0.12, 0.34, 0.52), h1(floor(a) * 3.0 + floor(b) + 5.0)) * pente * pente * pow(passe, 2.0) * 1.35;
		float k = a - floor(a); c += vec3(0.50, 0.44, 0.68) * smoothstep(0.045, 0.0, k) * (0.25 + 0.65 * passe);      // fil de la cassure
		// biseau : la lumière vient d'en haut à gauche
		float al = texture(TEXTURE, UV).a; float bis = clamp(al - texture(TEXTURE, UV - vec2(1.3, 1.6) * TEXTURE_PIXEL_SIZE).a, 0.0, 1.0); c += vec3(0.72, 0.68, 0.90) * bis * 0.9;
		float q = x + y * 0.06; float e1 = (q - (t - 0.35) * 1.25) / 0.05; float e2 = (q - (t - 2.8)) / 0.07; float r = exp(-e1 * e1) + 0.7 * exp(-e2 * e2); c = mix(c, vec3(0.93, 0.90, 1.0), clamp(r, 0.0, 1.0) * 0.9);
		COLOR.rgb = mix(vec3(0.86, 0.83, 1.0), c, dedans);
	} else {
	float lettre = smoothstep(0.55, 0.75, COLOR.r);      // le halo, sombre, ne change pas
	if (aurore > 0.5) lettre = smoothstep(0.55, 0.75, COLOR.g);
	vec3 c = mix(COLOR.rgb, fin.rgb, clamp(x, 0.0, 1.0));
	if (aurore > 0.5) {
		float o = 0.5 + 0.5 * sin(x * 5.0 + y * 1.1 - t * 1.5 + 0.7 * sin(x * 9.0 + t * 0.9));
		float r2 = 0.5 + 0.5 * sin(x * 3.1 - y * 0.7 + t * 0.8 + 1.7);
		c = mix(mix(vec3(0.36, 0.98, 0.80), vec3(0.45, 0.80, 1.0), smoothstep(0.0, 0.55, o)), vec3(0.86, 0.60, 1.0), smoothstep(0.5, 1.0, o));
		c = mix(c, vec3(1.0, 0.62, 0.86), 0.55 * smoothstep(0.7, 1.0, r2));
		c = mix(c, vec3(1.0), 0.14);
	}
	float r = exp(-((x - (t - 0.25) * 1.5) / 0.09) * ((x - (t - 0.25) * 1.5) / 0.09));
	if (aurore > 0.5) r = max(r, 0.8 * exp(-((x - (t - 2.3) * 1.2) / 0.11) * ((x - (t - 2.3) * 1.2) / 0.11)));
	COLOR.rgb = mix(COLOR.rgb, mix(c, vec3(1.0), r), lettre);
	}
}
