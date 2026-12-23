shader_type canvas_item;
// petite carte : tout ce qui dépasse du disque est coupé net
uniform vec2 centre;
uniform float rayon = 120.0;
varying vec2 lieu;
void vertex() { lieu = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy; }
void fragment() { COLOR.a *= 1.0 - smoothstep(rayon - 1.0, rayon, length(lieu - centre)); }
