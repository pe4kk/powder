// Ciel peint : dégradé, disque et halo du soleil, cumulus en volume, cirrus et moutons d'altitude. Les nuages sont calculés à l'avance (tools/make_ciel.py) : trois lectures d'image, aucun bruit ici.
shader_type sky;
#include "res://shaders/air.gdshaderinc"
global uniform float g_beau;          // 1 en qualité Haute
uniform vec3 zenith; uniform vec3 middle; uniform vec3 streak; uniform float high = 0.0; uniform vec3 sol = vec3(0.45, 0.50, 0.58);      // altitude : 0 dans la vallée, 1 au sommet
uniform sampler2D cumulus : filter_linear, repeat_enable; uniform sampler2D voile : filter_linear, repeat_enable; uniform sampler2D rang : filter_linear, repeat_enable;
uniform vec4 nues = vec4(0.3, 0.4, 0.0, 0.0);      // part des cumulus montrés, force des cirrus, des moutons, heure de leur lumière (0 grand bleu, 1 crépuscule) : Mood.M
uniform vec3 clair = vec3(2.0); uniform vec3 sombre = vec3(0.6);      // sur les nuages : lumière du soleil, lumière du ciel et de la neige
uniform bool voiles = true;      // Très légère : cumulus seulement
uniform float derive = 0.0;      // dérive du vent, en tours
void sky() {
	vec3 d = EYEDIR; float h = max(d.y, 0.0);
	vec3 low = air_color(d, 40000.0);
	vec3 c = mix(low, middle, smoothstep(0.0, 0.20, h)); c = mix(c, zenith * mix(vec3(1.0), vec3(0.52, 0.60, 0.74), high), smoothstep(0.12, mix(0.75, 0.60, high), h));
	float s = max(dot(d, g_sun), 0.0);
	if (AT_CUBEMAP_PASS) low = sol;      // lumière d'ambiance : ni nuages (inutiles si flous) ni disque (déjà compté par le soleil) ; sous l'horizon, la neige éclairée, pas la brume
	else {
	// ce qu'on voit seulement (la lumière du décor n'en dépend pas) : un voile clair au ras de l'horizon, un bleu plus profond en montant
	float bas = exp(-h * 15.0); c = mix(c, low, bas * 0.45) * mix(vec3(1.0), vec3(0.80, 0.87, 0.94), smoothstep(0.10, 0.70, h));
	if (g_beau > 0.5) c += g_glow * (pow(s, 24.0) * 0.14 + pow(s, 220.0) * 0.45 + pow(s, 1800.0) * 1.9);      // Haute : soleil plus petit, qui se fond dans son éclat
	else c += g_glow * (pow(s, 40.0) * 0.35 + pow(s, 400.0) * 0.8);
	c = g_beau > 0.5 ? mix(c, vec3(5.0, 4.9, 4.6) * g_glow, smoothstep(0.99962, 0.99992, s)) : mix(c, vec3(6.0, 5.4, 4.4) * g_glow, smoothstep(0.99955, 0.9997, s));
	if (h > 0.0 && h < 0.79) {      // lod 0 : sinon une ligne se voit au raccord du tour
		vec2 q = vec2(atan(d.x, d.z) / TAU + derive, 1.0 - h / 0.80);
		vec3 dore = mix(clair, g_glow * 2.6, s * s * s * 0.6);      // vers le soleil, les voiles s'allument
		if (voiles) { vec4 v = textureLod(voile, q, 0.0); c = mix(c, mix(streak, dore, 0.75), v.r * nues.y); c = mix(c, mix(sombre, dore, 0.45 + 0.35 * v.a), v.a * nues.z); }
		if (h < 0.395) {      // l'image des cumulus s'arrête là
			q.y = 1.0 - h / 0.40; vec4 n = textureLod(cumulus, q, 0.0); if (n.a > 0.0) {
			n *= smoothstep(-0.012, 0.012, nues.x - textureLod(rang, q, 0.0).r);      // un nuage naît ou se dissout en entier, jamais coupé
			vec3 nuage = clair * 2.0 * mix(n.r, n.g, nues.w) + sombre * n.b; c = c * (1.0 - n.a) + mix(nuage, low * n.a, bas * bas * 0.85); } }      // au loin, l'air les voile
	} }
	COLOR = mix(c, low, step(d.y, 0.0));
}
