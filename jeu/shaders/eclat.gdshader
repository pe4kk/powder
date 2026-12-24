shader_type canvas_item;
// nom d'une grosse figure : ses lettres vont d'une couleur à l'autre, et un reflet les traverse une fois
uniform vec4 fin : source_color = vec4(1.0);
uniform float large = 800.0;
uniform float t = 9.0;      // secondes depuis la réception
varying float x;
void vertex() { x = VERTEX.x / large; }
void fragment() {
	float lettre = smoothstep(0.55, 0.75, COLOR.r);      // le halo, sombre, ne change pas
	vec3 c = mix(COLOR.rgb, fin.rgb, clamp(x, 0.0, 1.0));
	float r = exp(-pow((x - (t - 0.25) * 1.5) / 0.09, 2.0));
	COLOR.rgb = mix(COLOR.rgb, mix(c, vec3(1.0), r), lettre);
}
