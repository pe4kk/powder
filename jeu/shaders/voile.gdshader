shader_type canvas_item;
// Fond des menus : la montagne floutée et assombrie (plein = 1), ou une ombre douce dans le coin bas gauche, sous la liste (plein = 0)
uniform sampler2D ecran : hint_screen_texture, repeat_disable, filter_linear_mipmap;
uniform float plein = 0.0;
uniform vec3 encre : source_color = vec3(0.110, 0.153, 0.278);
void fragment() {
	if (plein > 1.5) COLOR = vec4(encre, 0.80 * smoothstep(0.62, 0.36, UV.x));      // choix de l'image : ombre à gauche, montagne nette à droite
	else if (plein > 0.5) {
		vec3 s = vec3(0.0);
		for (int i = 0; i < 12; i++) { float a = float(i) * 2.39996; s += textureLod(ecran, SCREEN_UV + vec2(cos(a), sin(a) * 1.78) * 0.0036 * sqrt(float(i) + 0.5), 3.0).rgb; }
		COLOR = vec4(mix(s / 12.0, encre, 0.64), 1.0);
	} else {
		float d = length((UV - vec2(0.0, 0.86)) / vec2(0.66, 0.86));
		COLOR = vec4(encre, 0.80 * smoothstep(1.0, 0.12, d));
	}
}
