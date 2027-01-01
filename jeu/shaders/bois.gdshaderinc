// Arbres des bois serrés : en vrai, le bas du tronc y est nu et le feuillage ne commence qu'à plusieurs mètres. Part nue (0 à 0,5 de la hauteur) rangée dans INSTANCE_CUSTOM.a par Forest._layout :
// |a| = nuance de vert + 2 x rang (0 à 15). Mêmes calculs dans Forest.touche : on traverse ce qu'on voit vide, on tape ce qu'on voit plein.
float bois_nu(float a) { return floor(abs(a) * 0.5) / 30.0; }
float bois_vert(float a) { return mod(abs(a), 2.0); }
vec3 bois_monte(vec3 v, float b) { return vec3(v.xz * (1.0 - 0.55 * b), b + v.y * (1.0 - b)).xzy; }
// sapins à facettes : le fût s'allonge, le feuillage monte ; le bourrelet du pied reste
vec3 bois_facette(vec3 v, float b, bool tronc) { return b <= 0.0 || v.y < 0.075 && !tronc ? v : tronc ? vec3(v.x, v.y * (1.0 + 2.4 * b), v.z) : bois_monte(v, b); }
