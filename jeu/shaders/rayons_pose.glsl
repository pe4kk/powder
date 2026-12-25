#[compute]
#version 450
// Pose les rayons sur l'image : explications dans scripts/rayons.gd (pas d'accents ici : l'import de Godot s'en plaint).
layout(local_size_x = 8, local_size_y = 8) in;
layout(set = 0, binding = 0) uniform sampler2D rayons;
layout(set = 0, binding = 1) uniform sampler2D profondeur;
layout(rgba16f, set = 0, binding = 2) uniform restrict image2D image;
layout(push_constant, std430) uniform P { vec3 couleur; float portee; float pres; float ciel; float vide1; float vide2; } p;
void main() {
	ivec2 i = ivec2(gl_GlobalInvocationID.xy), t = imageSize(image); if (any(greaterThanEqual(i, t))) return;
	float r = textureLod(rayons, (vec2(i) + 0.5) / vec2(t), 0.0).r; if (r < 0.0005) return;
	float z = texelFetch(profondeur, i, 0).r, d = p.pres / max(z, 1e-9);
	float k = z < 1e-7 ? p.ciel : (1.0 - exp(-max(d - 20.0, 0.0) / p.portee)) * (1.0 - 0.6 * smoothstep(100.0, 400.0, d));
	vec4 c = imageLoad(image, i); float l = dot(c.rgb, vec3(0.30, 0.59, 0.11));
	imageStore(image, i, vec4(c.rgb + p.couleur * (r * k / (1.0 + 0.8 * l * l)), c.a));
}
