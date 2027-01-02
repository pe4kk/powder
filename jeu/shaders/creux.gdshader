// Creux rond dans la poudreuse (neige_vive.gd) : corps tombé, pointe de bâton. UV : -1..1 ; COLOR : profondeur, bourrelet (m), hasard, force.
shader_type canvas_item;
render_mode unshaded, blend_mix;
varying vec4 v_c;
vec2 h22(vec2 p) { vec3 q = fract(vec3(p.xyx) * vec3(0.1031, 0.1030, 0.0973)); q += dot(q, q.yzx + 33.33); return fract((q.xx + q.yz) * q.zy); }
float gn(vec2 p) {
	vec2 i = floor(p), j = floor(i + 1.5), f = fract(p), u = f * f * f * (f * (f * 6.0 - 15.0) + 10.0);
	return 1.6 * mix(mix(dot(h22(i) * 2.0 - 1.0, f), dot(h22(vec2(j.x, i.y)) * 2.0 - 1.0, f - vec2(1, 0)), u.x), mix(dot(h22(vec2(i.x, j.y)) * 2.0 - 1.0, f - vec2(0, 1)), dot(h22(j) * 2.0 - 1.0, f - vec2(1, 1)), u.x), u.y);
}
void vertex() { v_c = COLOR; }
void fragment() {
	float n = gn(UV * 2.1 + v_c.b * 40.0), r = length(UV) + 0.10 * n + 0.05 * gn(UV * 5.0 + v_c.b * 17.0), c = 1.0 - smoothstep(0.30, 0.66, r), b = smoothstep(0.50, 0.70, r) * (1.0 - smoothstep(0.70, 1.0, r)) * clamp(0.7 + 0.8 * n, 0.0, 1.5);
	// la profondeur va jusqu'à la hauteur voulue et n'y ajoute rien : traîné, le creux s'allonge sans s'approfondir
	float h = -v_c.r * c + v_c.g * b; COLOR = vec4(max(-h, 0.0) * 2.0, clamp(c + b * 1.2, 0.0, 1.0), max(h, 0.0) * 2.0, clamp(c * 2.0 + b * 0.8, 0.0, 1.0) * v_c.a);
}
