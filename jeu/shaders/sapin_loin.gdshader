// Sapins de loin (trois derniers niveaux de détail) : les quatre espèces d'un carré en un seul appel de dessin.
// Les sommets des quatre modèles sont dans une petite table (Forest._fuse) ; l'espèce est codée par les signes de INSTANCE_CUSTOM.r et .a.
// L'arbre s'élargit peu à peu avec la distance (large) : la surface sombre reste la même quand les pointes deviennent plus fines qu'un pixel.
// Les sapins d'appoint (Forest._fill) n'existent que de loin : ils poussent entre « départ » et « départ + 260 m », donc toujours hors de portée du skieur.
// Aucun discard : l'ombre portée se passe de shader de pixel.
shader_type spatial;
#include "res://shaders/carte.gdshaderinc"
#include "res://shaders/air.gdshaderinc"
#include "res://shaders/bois.gdshaderinc"
global uniform vec3 g_mood;
global uniform float g_beau;          // 1 en qualité Haute
uniform sampler2D sun_core : filter_linear, repeat_disable;
uniform sampler2D table : filter_nearest, repeat_disable;      // ligne 2 k : position ; 2 k + 1 : normale (alpha : couleur, 3 x 8 bits)
global uniform vec3 g_eye;
uniform vec4 w_near = vec4(1.0);          // par espèce : largeur à la relève du niveau « tuile », pour qu'on ne la voie pas
uniform float large = 0.0;                // élargissement au plus loin
uniform float r_tile = 200.0;             // portée du niveau « tuile »
uniform vec4 blanc = vec4(0.0);           // par espèce : part de facettes enneigées en plus à la relève (Forest.BLANC), pour que l'arbre ne passe pas d'un coup du sombre au blanc ; de plus en plus rares ensuite, facette par facette
global uniform vec3 g_soleil;             // voir cristal.gdshaderinc
varying flat vec4 v_air;
varying flat float v_sunlit;
varying vec3 v_tint;
void vertex() {
	int sp = (INSTANCE_CUSTOM.r < 0.0 ? 1 : 0) + (INSTANCE_CUSTOM.a < 0.0 ? 2 : 0);
	vec4 q0 = texelFetch(table, ivec2(VERTEX_ID, sp * 2), 0), q1 = texelFetch(table, ivec2(VERTEX_ID, sp * 2 + 1), 0);
	vec3 o = MODEL_MATRIX[3].xyz; float d = distance(o.xz, g_eye.xz), r = abs(INSTANCE_CUSTOM.r), add = floor(r * 0.5);      // add : 0 pour un vrai sapin, sinon le rang du départ
	float grow = add < 0.5 ? 1.0 : (IN_SHADOW_PASS ? 0.0 : smoothstep(0.0, 260.0, d - 280.0 - add * 25.0));
	float wide = mix(w_near[sp], 1.0, smoothstep(r_tile, r_tile + 260.0, d)) * (1.0 + large * smoothstep(250.0, 1900.0, d));
	VERTEX = bois_facette(q0.xyz * vec3(wide, 1.0, wide), bois_nu(INSTANCE_CUSTOM.a), VERTEX_ID < 9 && q0.y < 0.35 && length(q0.xz) < 0.05) * grow; NORMAL = q1.xyz;
	int c = int(q0.w + 0.5); COLOR = vec4(float(c & 255), float((c >> 8) & 255), float((c >> 16) & 255), 255.0) / 255.0;
	if (!IN_SHADOW_PASS && add < 0.5 && VERTEX_ID > 8 && fract(float(VERTEX_ID / 3) * 0.6180 + dot(o.xz, vec2(0.731, 0.417))) < blanc[sp] * (1.0 - smoothstep(r_tile + 70.0, r_tile + 260.0, d))) COLOR.rgb = vec3(0.76, 0.80, 0.865);
	if (g_cloud_low.a < 0.0 && VERTEX_ID > 8 && fract(float(VERTEX_ID / 3) * 0.7549 + dot(o.xz, vec2(0.317, 0.531))) < 0.36 * air_frais() && COLOR.g > COLOR.r) COLOR.rgb = vec3(0.76, 0.80, 0.865);      // il vient de neiger
	float v = r - add * 2.0; v_tint = vec3(v, v * bois_vert(INSTANCE_CUSTOM.a), v * 0.98);
	if (VERTEX.y < 0.075) { vec2 off = (MODEL_MATRIX * vec4(VERTEX.x, 0.0, VERTEX.z, 0.0)).xz; VERTEX.y += dot(INSTANCE_CUSTOM.gb, off) / length(MODEL_MATRIX[1].xyz) * (1.0 - smoothstep(0.055, 0.075, VERTEX.y)); }      // seul le pied suit la pente
	if (!IN_SHADOW_PASS) {
	v_air = air_objet(o, CAMERA_POSITION_WORLD); v_sunlit = smoothstep(0.31, 0.85, dot(textureLod(sun_core, core_uv(o.xz), 0.0).rgb, g_mood)); } }
void fragment() {
	vec3 c = COLOR.rgb; float white = step(0.5, min(c.r, min(c.g, c.b)));
	ALBEDO = c * mix(v_tint, vec3(1.0), white);
	if (g_beau > 0.5 && white < 0.5) { c = ALBEDO; float l = dot(c, vec3(0.30, 0.59, 0.11)); ALBEDO = c.g > c.r ? mix(c, l * vec3(0.72, 1.08, 0.50), 0.62) * 0.92 : mix(c, l * vec3(1.12, 0.98, 0.84), 0.55); }      // comme sapin.gdshader
	ROUGHNESS = 0.9;
	SPECULAR = 0.0; FOG = v_air;
}
void light() {
	DIFFUSE_LIGHT += LIGHT_COLOR * mix(vec3(1.0), g_soleil, step(0.45, min(ALBEDO.r, ALBEDO.g))) * ATTENUATION * v_sunlit * max(dot(NORMAL, LIGHT), 0.0) / PI;
}
