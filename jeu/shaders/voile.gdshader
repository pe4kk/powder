shader_type canvas_item;
// Fond des menus. plein = 1 : la montagne floutée et assombrie (amis, pseudo, test). Sinon : un voile à gauche, derrière le texte, et la montagne nette à droite ;
// de : largeur bien sombre, vers : là où il finit (en points de l'écran de 1080 lignes, comme le texte) ; haut : le même voile, plus léger, derrière les onglets
uniform sampler2D ecran : hint_screen_texture, repeat_disable, filter_linear_mipmap;
uniform float plein = 0.0;
uniform float de = 460.0;
uniform float vers = 845.0;
uniform float haut = 0.0;
uniform vec3 encre : source_color = vec3(0.110, 0.153, 0.278);
varying vec2 ici;
void vertex() { ici = VERTEX; }
void fragment() {
	if (plein > 0.5) {
		vec3 s = vec3(0.0);
		for (int i = 0; i < 12; i++) { float a = float(i) * 2.39996; s += textureLod(ecran, SCREEN_UV + vec2(cos(a), sin(a) * 1.78) * 0.0036 * sqrt(float(i) + 0.5), 3.0).rgb; }
		COLOR = vec4(mix(s / 12.0, encre, 0.64), 1.0);
	} else {
		float g = mix(0.84, 0.91, haut) * (1.0 - smoothstep(de, vers, ici.x));
		float h = 0.76 * haut * (1.0 - smoothstep(130.0, 270.0, ici.y));
		COLOR = vec4(encre, 1.0 - (1.0 - g) * (1.0 - h));
	}
}
