#[compute]
#version 450
// Rayons de soleil, les quatre temps en petit : explications dans scripts/rayons.gd (pas d'accents ici : l'import de Godot s'en plaint).
layout(local_size_x = 8, local_size_y = 8) in;
layout(set = 0, binding = 0) uniform sampler2D src;
layout(set = 0, binding = 1) uniform sampler2D avant;
layout(rg16f, set = 0, binding = 2) uniform restrict writeonly image2D sortie;
layout(push_constant, std430) uniform P { vec2 soleil; vec2 glisse; float aspect; float temps; float garde; float vide; } p;
const float RO = 0.965;
vec2 lit(vec2 uv) { return textureLod(src, clamp(uv, vec2(0.002), vec2(0.998)), 0.0).rg; }
float passe(vec2 uv) { vec2 c = lit(uv); return c.r / (c.g + 0.002); }
void main() {
	ivec2 i = ivec2(gl_GlobalInvocationID.xy), t = imageSize(sortie); if (any(greaterThanEqual(i, t))) return;
	vec2 uv = (vec2(i) + 0.5) / vec2(t), a = vec2(p.aspect, 1.0), d = (uv - p.soleil) * a, o = vec2(0.0);
	if (p.temps < 0.5) {
		vec2 e = 1.0 / vec2(textureSize(src, 0)); o.g = exp(-dot(d, d) * 7.0);
		for (int k = 0; k < 4; k++) o.r += step(textureLod(src, uv + e * (vec2(k & 1, k >> 1) * 2.0 - 1.0), 0.0).r, 1e-7);
		o.r *= 0.25 * o.g;
	} else if (p.temps < 2.5) {
		int n = p.temps < 1.5 ? 10 : 8; float q = p.temps < 1.5 ? RO : pow(RO, 10.0), f = 1.0, s = 0.0;
		for (int k = 0; k < n; k++) { o += f * lit(p.soleil + (uv - p.soleil) * f); s += f; f *= q; }
		o /= s;
	} else {
		float c = passe(uv) * 0.5, cote[2] = float[2](0.0, 0.0);
		for (int k = 0; k < 6; k++) {
			float w = (k < 3 ? 1.0 : -1.0) * (0.05 + 0.115 * float(k % 3)), s = sin(w), q = cos(w), v = passe(p.soleil + vec2(d.x * q - d.y * s, d.x * s + d.y * q) / a);
			cote[k / 3] += v / 3.0; if (k % 3 == 0) c += v * 0.25;
		}
		o.r = max(c - mix((cote[0] + cote[1]) * 0.5, max(cote[0], cote[1]), 0.76), 0.0) * exp(-1.3 * length(d)); o.r = mix(o.r / (1.0 + 25.0 * o.r), textureLod(avant, uv + p.glisse, 0.0).r, p.garde);
	}
	imageStore(sortie, i, vec4(o, 0.0, 0.0));
}
