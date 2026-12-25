// Arbres réalistes (qualité Haute) : matière et lumière communes aux arbres proches (arbre.gdshader) et aux images des arbres lointains (arbre_loin.gdshader).
global uniform vec3 g_soleil;      // voir cristal.gdshaderinc
const vec3 A_NEIGE = vec3(0.80, 0.83, 0.87);
// aiguilles : vert d'épicéa, une nuance par branche (h) et par arbre (t : tirage ; v : clarté)
vec3 arbre_vert(vec3 c, float h, float t, float v) { float l = dot(c, vec3(0.30, 0.59, 0.11)); return mix(c, l * vec3(0.74, 1.10, 0.62), 0.60) * mix(0.72, 1.15, h) * mix(vec3(0.92, 1.0, 1.02), vec3(1.05, 1.0, 0.86), t) * (0.7 + 0.3 * v) * 1.25; }
vec3 arbre_lumiere(vec3 n, vec3 l, vec3 vue, float neige) {
	float d = dot(n, l), b = max(dot(-vue, l), 0.0); b *= b;
	return mix(vec3(1.0), g_soleil, neige) * mix(clamp(d * 0.8 + 0.2, 0.0, 1.0), max(d, 0.0), neige) / PI + vec3(0.95, 1.0, 0.45) * (b * b * 0.16 * (1.0 - neige));      // aiguilles éclairées par derrière
}
// passage de l'arbre en volume à son image, étalé sur 6 m et décalé d'un arbre à l'autre
float arbre_relais(float d, float r, float t) { r += (fract(t * 5.3) - 0.5) * 24.0; return smoothstep(r - 3.0, r + 3.0, d); }
float arbre_grain(vec2 p) { return 0.02 + 0.96 * fract(52.9829189 * fract(dot(p, vec2(0.06711056, 0.00583715)))); }
