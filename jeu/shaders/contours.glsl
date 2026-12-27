#[compute]
#version 450
// Contours a la taille de l'ecran (contours.gd). La petite image est peinte avec quatre echantillons par point : une seule couleur calculee, mais quatre places de contour,
// une par quart de point. Chaque point de l'ecran reprend celle de son quart (places normalisees par Vulkan : 0 en haut a gauche, 1 en haut a droite, 2 en bas a gauche, 3 en bas a droite).
// L'etalonnage du moteur (filmique, contraste, saturation) est refait ici, d'un seul coup.
layout(local_size_x = 8, local_size_y = 8) in;
layout(set = 0, binding = 0) uniform sampler2DMS src;
layout(rgba8, set = 0, binding = 1) uniform restrict writeonly image2D dst;
layout(set = 0, binding = 2) uniform sampler2D teinte;      // Environment.adjustment_color_correction
layout(push_constant, std430) uniform P { vec2 taille; vec2 petite; float expo; float blanc; float contraste; float sat; } p;
vec3 lit(ivec2 q, int s) { return sqrt(texelFetch(src, clamp(q, ivec2(0), ivec2(p.petite) - 1), s).rgb); }      // racine : dans la lumiere brute, la neige au soleil mangerait les contours sombres
vec3 filmique(vec3 x) { const float A = 0.88, B = 0.60, CB = 0.06, DE = 0.002, DF = 0.06, EF = 0.01 / 0.30; return (x * (A * x + CB) + DE) / (x * (A * x + B) + DF) - EF; }
void main() {
	ivec2 o = ivec2(gl_GlobalInvocationID.xy); if (o.x >= int(p.taille.x) || o.y >= int(p.taille.y)) return;
	vec2 u = (vec2(o) + 0.5) * p.petite / p.taille; ivec2 i = ivec2(u); vec2 f = u - vec2(i);
	int s = (f.y >= 0.5 ? 2 : 0) + (f.x >= 0.5 ? 1 : 0); bool dr = (s & 1) == 1, ba = s > 1; int h = s ^ 1, v = s ^ 2;
	// les quatre voisines sur l'ecran : a gauche et a droite l'echantillon h, en haut et en bas l'echantillon v, dans ce point ou dans le suivant
	vec3 c = lit(i, s), g = lit(i - ivec2(dr ? 0 : 1, 0), h), d = lit(i + ivec2(dr ? 1 : 0, 0), h), a = lit(i - ivec2(0, ba ? 0 : 1), v), b = lit(i + ivec2(0, ba ? 1 : 0), v);
	// un contour couche est lisse dans sa longueur, un contour debout aussi : jamais en travers, donc ni peigne ni flou
	const vec3 L = vec3(0.3, 0.6, 0.1); float eh = abs(dot(g - d, L)), ev = abs(dot(a - b, L)), k = (ev + 0.002) / (eh + ev + 0.004);
	c = c * 0.5 + mix(a + b, g + d, smoothstep(0.25, 0.75, k)) * 0.25; c *= c;
	c = max(filmique(c * p.expo) * p.blanc, vec3(0.0));
	c = mix(1.055 * pow(c, vec3(1.0 / 2.4)) - 0.055, 12.92 * c, lessThan(c, vec3(0.0031308)));
	c = mix(vec3(0.5), c, p.contraste); c = mix(vec3(dot(c, vec3(0.33333))), c, p.sat);
	c = clamp(c, 0.0, 1.0); c = vec3(texture(teinte, vec2(c.r, 0.0)).r, texture(teinte, vec2(c.g, 0.0)).g, texture(teinte, vec2(c.b, 0.0)).b);
	imageStore(dst, o, vec4(c, 1.0));
}
