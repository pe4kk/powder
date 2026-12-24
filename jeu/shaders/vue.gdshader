shader_type canvas_item;
render_mode unshaded, blend_disabled;
// niveaux légers : la montagne, peinte en petit, agrandie sous l'interface (opaque : rien à mélanger)
void fragment() { COLOR = vec4(textureLod(TEXTURE, UV, 0.0).rgb, 1.0); }
