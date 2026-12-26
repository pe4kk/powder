shader_type canvas_item;
// petite carte : un morceau de la feuille peinte par MapView, coupé net en rond, avec son anneau sombre
uniform vec2 centre;
uniform float rayon = 120.0;
varying vec2 lieu;
void vertex() { lieu = VERTEX; }
void fragment() {
	float d = length(lieu - centre); vec3 c = mix(texture(TEXTURE, UV).rgb, vec3(0.045, 0.085, 0.14), smoothstep(rayon - 7.5, rayon - 6.5, d) * 0.92);
	COLOR = vec4(c, 1.0 - smoothstep(rayon - 1.0, rayon, d));
}
