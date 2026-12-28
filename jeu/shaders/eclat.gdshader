shader_type canvas_item;
// nom d'une grosse figure : ses lettres vont d'une couleur à l'autre, et un reflet les traverse une fois. Légendaire : une aurore boréale y ondule, et le reflet repasse
uniform vec4 fin : source_color = vec4(1.0);
uniform float large = 800.0;
uniform float t = 9.0;      // secondes depuis la réception
uniform float aurore = 0.0;
varying float x;
varying float y;
void vertex() { x = VERTEX.x / large; y = VERTEX.y / 100.0; }
void fragment() {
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
