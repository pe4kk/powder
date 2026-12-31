// Arbres réalistes (qualité Haute) : matière et lumière communes aux arbres proches (arbre.gdshader) et aux images des arbres lointains (arbre_loin.gdshader).
global uniform vec3 g_soleil;      // voir cristal.gdshaderinc
uniform float plaques = 1.0;      // Ultra : 0, la neige est dans les paquets, plus sur les cartes ; aiguilles gris-vert et givre, comme sur les photos des Arcs
const float A_FUITE = 0.45;        // soleil qui traverse les bouts de branches quand l'arbre est dans sa propre ombre
const vec3 A_NEIGE = vec3(0.80, 0.83, 0.87);
const vec2 VENTE = vec2(-0.86, -0.50);      // d'où vient le vent (VENT dans rocks.gd) : un peu plus de neige de ce côté des arbres
// épaisseur de neige (arbres_neige.webp) à partir de laquelle elle se voit. sn : charge de la branche ; t : tirage de l'arbre ; cote : du tronc vers la branche
float arbre_tirage(float t) {
#ifdef CUISSON
	return 0.005;
#else
	return (fract(t * 7.13) - 0.5) * 0.23 + 0.005;
#endif
}
float arbre_seuil(float sn, float t, vec2 cote) {
#ifdef CUISSON
	cote = vec2(0.0);
#endif
	return 0.78 - 0.62 * sn - arbre_tirage(t) - 0.09 * dot(cote, VENTE);
}
// neige posée : au cœur de l'arbre, elle ne voit plus guère le ciel ; sans cet écart, on dirait du papier découpé
vec3 arbre_neige(float occ) { return A_NEIGE * mix(vec3(0.46, 0.55, 0.68), vec3(1.0), occ); }
// aiguilles : vert d'épicéa, une nuance par branche (h) et par arbre (t : tirage ; v : clarté)
vec3 arbre_vert(vec3 c, float h, float t, float v) { float l = dot(c, vec3(0.30, 0.59, 0.11)); return mix(c, l * mix(vec3(0.92, 1.04, 0.78) * 1.35, vec3(0.74, 1.10, 0.62), plaques), mix(0.82, 0.60, plaques)) * mix(0.72, 1.15, h) * mix(vec3(0.92, 1.0, 1.02), vec3(1.05, 1.0, 0.86), t) * (0.7 + 0.3 * v) * 1.25; }
// o : part de soleil reçue (carte d'ombre) ; bout : 1 au bout des branches, 0 au cœur. À contre-jour, l'arbre se fait de l'ombre à lui-même : sans la part qui traverse les bouts, il n'est qu'une tache noire.
vec3 arbre_lumiere(vec3 n, vec3 l, vec3 vue, float neige, float o, float bout) {
	float d = dot(n, l), b = max(dot(-vue, l), 0.0); b *= b;
	float r = 1.0 - abs(dot(n, vue)); b *= b * bout * (0.30 + 0.70 * r * r) * mix(A_FUITE, 1.0, o);      // le bord de l'arbre s'allume plus que son milieu
	return mix(vec3(1.0), g_soleil, neige) * (o * mix(clamp(d * 0.8 + 0.2, 0.0, 1.0), max(d, 0.0), neige) / PI) + mix(vec3(1.30, 1.32, 0.72), vec3(0.62, 0.60, 0.55), neige) * b;
}
// passage de l'arbre en volume à son image, étalé sur 6 m et décalé d'un arbre à l'autre
float arbre_relais(float d, float r, float t) { r += (fract(t * 5.3) - 0.5) * 24.0; return smoothstep(r - 3.0, r + 3.0, d); }
float arbre_grain(vec2 p) { return 0.02 + 0.96 * fract(52.9829189 * fract(dot(p, vec2(0.06711056, 0.00583715)))); }
