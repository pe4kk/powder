// Ciel peint : dégradé, disque et halo du soleil, cumulus en volume, cirrus et moutons d'altitude. Les nuages sont calculés à l'avance (tools/make_ciel.py) : trois lectures d'image, aucun bruit ici.
shader_type sky;
#include "res://shaders/air.gdshaderinc"
global uniform float g_beau;          // 1 en qualité Haute
uniform vec3 zenith; uniform vec3 middle; uniform vec3 streak; uniform float high = 0.0; uniform vec3 sol = vec3(0.45, 0.50, 0.58);      // altitude : 0 dans la vallée, 1 au sommet
uniform sampler2D cumulus : filter_linear, repeat_enable; uniform sampler2D voile : filter_linear, repeat_enable; uniform sampler2D rang : filter_linear, repeat_enable;
uniform vec4 nues = vec4(0.3, 0.4, 0.0, 0.0);      // part des cumulus montrés, force des cirrus, des moutons, heure de leur lumière (0 grand bleu, 1 crépuscule) : Mood.M
uniform vec3 clair = vec3(2.0); uniform vec3 sombre = vec3(0.6);      // sur les nuages : lumière du soleil, lumière du ciel et de la neige
uniform bool voiles = true;      // Très légère : cumulus seulement
uniform float pur = 0.0;         // Ultra : air sec d'altitude, le bleu descend jusque près de l'horizon, sans bande blanche
uniform float derive = 0.0;      // dérive du vent, en tours
uniform float tour = 0.0;        // matin, midi : le ciel de nuages tourne avec le soleil, leur lumière est calculée pour lui (tools/make_ciel.py)
uniform float nuit = 0.0;        // étoiles et lune
// une étoile au plus par case ; peu de brillantes, beaucoup de faibles
vec3 etoiles(vec3 d) {
	vec3 a = abs(d); vec3 q = a.x > a.y && a.x > a.z ? vec3(d.yz / a.x, sign(d.x)) : a.y > a.z ? vec3(d.xz / a.y, 3.0 * sign(d.y)) : vec3(d.xy / a.z, 5.0 * sign(d.z)); vec3 c = vec3(0.0);
	for (int i = 0; i < 2; i++) {
		float n = i == 0 ? 26.0 : 74.0; vec2 g = q.xy * n, k = floor(g); float s = q.z * 17.0 + float(i) * 41.0; vec2 o = vec2(air_hash(k + s), air_hash(k + s + 7.3)) * 0.8 + 0.1; float m = air_hash(k + s + 13.7), r = length(g - k - o) / n;
		float f = i == 0 ? pow(m, 5.0) * 2.4 : m * m * 0.40; c += f * smoothstep(i == 0 ? 0.0011 + 0.0005 * m : 0.0010, 0.0002, r) * mix(vec3(1.0, 0.86, 0.72), vec3(0.76, 0.87, 1.0), air_hash(k + s + 3.1)); }
	return c;
}
void sky() {
	vec3 d = EYEDIR; float h = max(d.y, 0.0);
	vec3 low = air_color(d, 40000.0);
	vec3 c = mix(low, middle, mix(smoothstep(0.0, 0.20, h), 1.0 - exp(-h * 13.0), pur)); c = mix(c, zenith * mix(vec3(1.0), vec3(0.52, 0.60, 0.74), high), smoothstep(0.12, mix(0.75, 0.60, high), h));
	float s = max(dot(d, g_sun), 0.0);
	if (AT_CUBEMAP_PASS) low = sol;      // lumière d'ambiance : ni nuages (inutiles si flous) ni disque (déjà compté par le soleil) ; sous l'horizon, la neige éclairée, pas la brume
	else {
	// ce qu'on voit seulement (la lumière du décor n'en dépend pas) : un voile clair au ras de l'horizon, un bleu plus profond en montant
	float bas = exp(-h * 15.0); c = mix(c, low, bas * mix(0.45, 0.12, pur)) * mix(vec3(1.0), vec3(0.80, 0.87, 0.94), smoothstep(0.10, 0.70, h));
	if (g_beau > 0.5) c += g_glow * (pow(s, 24.0) * 0.14 + pow(s, 220.0) * 0.45 + pow(s, 1800.0) * 1.9);      // Haute : soleil plus petit, qui se fond dans son éclat
	else c += g_glow * (pow(s, 40.0) * 0.30 + pow(s, 400.0) * 0.45);
	if (nuit > 0.0) {      // pleine lune : un disque pâle et ses taches, un halo fin ; les étoiles s'éteignent autour d'elle et près de l'horizon
		c += etoiles(d) * nuit * smoothstep(0.02, 0.30, h) * (1.0 - smoothstep(0.90, 0.997, s) * 0.9); vec3 u = normalize(cross(vec3(0.0, 1.0, 0.0), g_sun)), v = cross(g_sun, u); vec2 l = vec2(dot(d, u), dot(d, v)) / 0.0115;
		float b = smoothstep(0.25, 0.75, air_noise(l * 1.7 + 4.0) * 0.65 + air_noise(l * 4.1) * 0.35); c = mix(c, vec3(1.9, 2.0, 2.15) * (0.62 + 0.38 * b), smoothstep(1.0, 0.90, length(l)) * step(0.0, dot(d, g_sun))); } else
	c = g_beau > 0.5 ? mix(c, vec3(5.0, 4.9, 4.6) * g_glow, smoothstep(0.99962, 0.99992, s)) : mix(c, mix(g_glow, vec3(1.0), 0.75) * 2.0, pow(s, 2600.0));      // rendu simplifié : rien ne dépasse 2, un disque franc y devenait une pastille grise et plate ; l'éclat monte donc sans bord jusqu'à ce plafond
	if (h > 0.0 && h < 0.79) {      // lod 0 : sinon une ligne se voit au raccord du tour
		vec2 q = vec2(atan(d.x, d.z) / TAU + derive + tour, 1.0 - h / 0.80);
		vec3 dore = mix(clair, g_glow * 2.6, s * s * s * 0.6);      // vers le soleil, les voiles s'allument
		if (voiles) { vec4 v = textureLod(voile, q, 0.0); c = mix(c, mix(streak, dore, 0.75), v.r * nues.y); c = mix(c, mix(sombre, dore, 0.45 + 0.35 * v.a), v.a * nues.z); }
		if (h < 0.395) {      // l'image des cumulus s'arrête là
			q.y = 1.0 - h / 0.40; vec4 n = textureLod(cumulus, q, 0.0); if (n.a > 0.0) {
			n *= smoothstep(-0.012, 0.012, nues.x - textureLod(rang, q, 0.0).r);      // un nuage naît ou se dissout en entier, jamais coupé
			vec3 nuage = clair * 2.0 * mix(n.r, n.g, nues.w) + sombre * n.b; c = c * (1.0 - n.a) + mix(nuage, low * n.a, bas * bas * 0.85); } }      // au loin, l'air les voile
	} }
	COLOR = mix(c, low, step(d.y, 0.0));
}
