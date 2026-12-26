// Corps et tissus des autres skieurs et des gens de la station (tools/make_foule.py). Quatre versions : foule (il glisse, trois poses selon « lean »), passants (MOUV : mouvements lus dans une image,
// tools/make_passants.py), et les mêmes en FONDU, posées seulement le temps d'apparaître ou de disparaître (trame de points, ombre comprise).
#include "res://shaders/air.gdshaderinc"
global uniform vec3 g_mood;
#define TISSU
varying float v_lustre;      // force du reflet : presque rien sur le tissu
#include "res://shaders/ombre.gdshaderinc"
uniform float miroir = 1.0;      // -1 : snowboardeur goofy, le reflet du regular (crowd.gd retourne aussi ses faces)
uniform bool tissu = true;      // coutures, zips et panneaux : seulement de près
uniform sampler2D relief_veste : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D matiere_veste : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D relief_pantalon : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D matiere_pantalon : filter_linear_mipmap_anisotropic, repeat_enable;
#ifdef MOUV
uniform sampler2D mouv : filter_linear, repeat_disable;      // trois points par os, une ligne par instant
uniform float heure = 0.0; uniform vec3 cou = vec3(0.0, 1.5, 0.2); uniform int nos = 4;
instance uniform vec4 clip_a = vec4(0.0, 1.0, 1.0, 0.0);      // première ligne, nombre d'images, durée d'un tour (0 : la phase est donnée ; négative : à l'envers), phase
instance uniform vec4 clip_b = vec4(0.0, 1.0, 1.0, 0.0);
instance uniform vec4 geste = vec4(0.0);     // part de clip_b, tête tournée (rad), tête baissée
#else
instance uniform float lean = 0.0;           // -1 à gauche, 1 à droite
#endif
#ifdef FONDU
instance uniform float fondu = 1.0;          // 0 : disparu, 1 : entier
float trame(vec2 p) { return fract(52.9829189 * fract(dot(floor(p), vec2(0.06711056, 0.00583715)))); }
#endif
instance uniform vec4 jacket : source_color = vec4(0.4, 0.09, 0.03, 1.0);       // a : 1 = sac à dos
instance uniform vec4 pants : source_color = vec4(0.05, 0.05, 0.06, 1.0);       // a : 1 = natte
instance uniform vec4 trim : source_color = vec4(0.8, 0.8, 0.8, 1.0);
instance uniform vec4 helmet : source_color = vec4(0.8, 0.8, 0.8, 1.0);     // a : 0 = bonnet à la place du casque (snowboardeurs)
varying vec3 v_col; varying vec4 v_air; varying flat int v_s; varying vec3 v_pos; varying float v_y;
vec3 oct(vec2 e) { vec3 n = vec3(e, 1.0 - abs(e.x) - abs(e.y)); float t = max(-n.z, 0.0); n.xy += vec2(n.x >= 0.0 ? -t : t, n.y >= 0.0 ? -t : t); return normalize(n); }
#ifdef MOUV
float ligne(vec4 c) { float u = c.z == 0.0 ? c.w : fract(heure / c.z + c.w); return (c.x + u * c.y + 0.5) / float(textureSize(mouv, 0).y); }
void os(vec4 c, vec4 b, vec4 w, out vec4 x, out vec4 y, out vec4 z) {
	float v = ligne(c), px = 1.0 / float(textureSize(mouv, 0).x); x = vec4(0.0); y = x; z = x;
	for (int i = 0; i < nos; i++) if (w[i] > 0.0) { float u = (b[i] * 3.0 + 0.5) * px; x += textureLod(mouv, vec2(u, v), 0.0) * w[i]; y += textureLod(mouv, vec2(u + px, v), 0.0) * w[i]; z += textureLod(mouv, vec2(u + 2.0 * px, v), 0.0) * w[i]; }
}
#endif
void vertex() {
	int s = int(CUSTOM3.a * 255.0 + 0.5); bool cache = (s >= 64 && helmet.a > 0.5) || (s >= 32 && s < 64 && helmet.a < 0.5); s &= 31; vec3 c = pow(CUSTOM3.rgb, vec3(2.2));
#ifdef MOUV
	vec4 b = floor(CUSTOM0 * 255.0 + 0.5), w = CUSTOM1; if (nos < 4) { w.zw = vec2(0.0); w.xy /= w.x + w.y; }
	vec4 x, y, z; os(clip_a, b, w, x, y, z);
	if (geste.x > 0.0) { vec4 x2, y2, z2; os(clip_b, b, w, x2, y2, z2); x = mix(x, x2, geste.x); y = mix(y, y2, geste.x); z = mix(z, z2, geste.x); }
	vec4 p = vec4(VERTEX, 1.0); vec3 n0 = NORMAL; VERTEX = vec3(dot(x, p), dot(y, p), dot(z, p)); NORMAL = vec3(dot(x.xyz, n0), dot(y.xyz, n0), dot(z.xyz, n0)); NORMAL /= max(length(NORMAL), 0.001);
	float t = dot(w, step(abs(b - 5.0), vec4(0.1))) + 0.5 * dot(w, step(abs(b - 4.0), vec4(0.1)));      // la tête, et le cou pour moitié
	if (t > 0.0 && geste.y != 0.0) {
		vec4 q = vec4(cou, 1.0); vec3 o = vec3(dot(x, q), dot(y, q), dot(z, q)); float a = geste.y * t * miroir; mat2 m = mat2(vec2(cos(a), -sin(a)), vec2(sin(a), cos(a)));
		VERTEX.xz = m * (VERTEX.xz - o.xz) + o.xz; NORMAL.xz = m * NORMAL.xz;
	}
#else
	float le = lean * miroir, l = max(le, 0.0), r = max(-le, 0.0);
	VERTEX += CUSTOM0.xyz * l + CUSTOM1.xyz * r;
	NORMAL = normalize(NORMAL * max(1.0 - l - r, 0.0) + oct(CUSTOM2.xy) * l + oct(CUSTOM2.zw) * r);
#endif
	VERTEX.x *= miroir; NORMAL.x *= miroir;
	bool sac = jacket.a > 0.5;
	if (cache || ((s == 7 || s == 10) && !sac) || (s == 9 && sac) || (s == 8 && pants.a < 0.5)) VERTEX = vec3(0.0, 1.1, 0.1);
	v_col = c; v_s = s; v_y = VERTEX.y; v_pos = (MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	if (!IN_SHADOW_PASS) { vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; v_air = air_objet(w, CAMERA_POSITION_WORLD); v_sunlit = au_soleil(MODEL_MATRIX[3].xyz); }
}
void fragment() {
#ifdef FONDU
	if (fondu < 1.0 && trame(FRAGCOORD.xy) >= fondu) discard;
#endif
	int s = v_s; vec3 c; float rough = 0.88, spec = 0.07, ao = 1.0, metal = 0.0; vec3 n = NORMAL; bool toile = s == 1 || s == 3 || s == 7 || s == 9 || s == 10 || s == 12;
	if (toile) {
		c = s == 3 ? pants.rgb : s == 7 ? mix(pants.rgb, trim.rgb, 0.35) : jacket.rgb; ao = mix(0.35, 1.0, smoothstep(0.05, 0.75, v_col.r));
		if (s == 7) { int k = int(v_col.g * 3.0 + 0.5); c *= k == 0 ? 1.0 : k == 1 ? 0.45 : k == 2 ? 0.3 : 0.5; }
		if (tissu && (s == 1 || s == 3)) {
			vec3 k = s == 1 ? texture(matiere_veste, UV).rgb : texture(matiere_pantalon, UV).rgb; vec2 q = (s == 1 ? texture(relief_veste, UV).xy : texture(relief_pantalon, UV).xy) * 2.0 - 1.0;
			c = mix(c, s == 1 ? mix(c * 0.55, trim.rgb, 0.25) : c * 1.35, k.b); c = mix(c, trim.rgb, clamp((k.r - 0.45) * 1.6, 0.0, 0.7)); rough = clamp(k.g * 0.5 + 0.45, 0.0, 1.0);
			vec3 px = dFdx(v_pos), py = dFdy(v_pos); vec2 ux = dFdx(UV), uy = dFdy(UV); vec3 a = cross(py, n), b = cross(n, px); vec3 t = a * ux.x + b * uy.x, u = a * ux.y + b * uy.y; float m = inversesqrt(max(max(dot(t, t), dot(u, u)), 1e-12));
			n = normalize(n * sqrt(max(1.0 - dot(q, q), 0.05)) + (t * q.x - u * q.y) * m * (dot(cross(px, py), n) < 0.0 ? -1.0 : 1.0));
		}
		if (s == 3 && tissu) { float g = fract(sin(dot(floor(UV * vec2(170.0, 240.0)), vec2(12.99, 78.23))) * 43758.5); c = mix(c, vec3(0.86, 0.90, 0.96), step(0.93, g * (1.0 - smoothstep(0.12, 0.42, v_y)))); }      // poudre au bas des jambes
	} else {
		c = v_col; spec = 0.08; if (s == 5) { c *= helmet.rgb; rough = 0.38; spec = 0.5; } else if (s == 2) { c *= trim.rgb; rough = 0.45; spec = 0.45; } else if (s == 6) { c = trim.rgb * 0.8; rough = 0.3; spec = 0.5; }
		else if (s == 13) { c *= helmet.rgb; rough = 0.95; } else if (s == 8) c *= vec3(0.20, 0.105, 0.05); else if (s == 11) { c = mix(vec3(1.0, 0.45, 0.10), vec3(0.25, 0.65, 0.95), step(0.5, fract(jacket.r * 37.0))); rough = 0.10; metal = 0.95; }
	}
	v_lustre = spec * 2.0;
	ALBEDO = c * (toile && !FRONT_FACING ? 0.4 : 1.0); NORMAL = n; ROUGHNESS = rough; SPECULAR = spec; METALLIC = metal; AO = ao; AO_LIGHT_AFFECT = 0.5; FOG = v_air;
	RIM = toile ? 0.10 : 0.0; RIM_TINT = 0.5;
}
