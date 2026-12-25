// Liseré à contre-jour : le duvet du tissu et le bord de la coque attrapent le soleil placé derrière. Sans lui, un skieur en noir n'est qu'une découpe.
global uniform vec3 g_sun;
uniform vec3 lueur = vec3(0.0);      // soleil reçu par le skieur, ombre des montagnes et des arbres comprise (main.gd, _shade)
vec3 lisere(vec3 n, vec3 v, vec3 soleil) { float b = max(-dot(v, soleil), 0.0), f = 1.0 - clamp(dot(n, v), 0.0, 1.0); f *= f; f *= f; return lueur * b * b * f * clamp(dot(n, soleil) * 1.3 + 0.35, 0.0, 1.0); }
