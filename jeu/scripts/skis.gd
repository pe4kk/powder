## Skis de couleurs : modèles au choix (menu Réglages, « Skis »), posés sur les deux skis du joueur. Dessin : shaders/ski_dessus.gdshader.
class_name Skis
## nom, fond, autre bout, motif, nom écrit, semelle, genre (0 uni, 1 bandes, 2 éclats, 3 bouts peints)
const LISTE := [["Noir"],
	["Blanc", Color("e9edf2"), Color("cfd8e3"), Color("9fb0c4"), Color("1d2530"), Color("1d2530"), 0],
	["Rouge", Color("c3182a"), Color("7d0d1e"), Color("f0f2f4"), Color("f7f7f5"), Color("f0f2f4"), 3],
	["Océan", Color("0f4fa8"), Color("12b3c9"), Color("bfeaf2"), Color("f4fbff"), Color("f08a24"), 0],
	["Soleil", Color("f6b21a"), Color("ee6b1c"), Color("22262e"), Color("fff6e0"), Color("22262e"), 1],
	["Menthe", Color("25323a"), Color("25323a"), Color("4fe0b0"), Color("ffffff"), Color("4fe0b0"), 2],
	["Fuchsia", Color("e0217c"), Color("6a1fb0"), Color("ffd0e6"), Color("fff4fa"), Color("29124a"), 0],
	["Forêt", Color("1f5a3c"), Color("123827"), Color("e8c069"), Color("f3e6c4"), Color("e8c069"), 1],
	["Glace", Color("d7ecf6"), Color("7fc0e6"), Color("2e6fb5"), Color("173a63"), Color("2e6fb5"), 2],
	["Fluo", Color("d6f21c"), Color("d6f21c"), Color("16191f"), Color("16191f"), Color("ff3d6e"), 3]]
static func poser(skis: Array, i: int) -> void:
	var d := ShaderMaterial.new(); var r := ShaderMaterial.new(); var l: Array = LISTE[clampi(i, 0, LISTE.size() - 1)]
	for m: ShaderMaterial in [d, r]:
		m.shader = load("res://shaders/ski_dessus.gdshader"); m.set_shader_parameter("dessus", 1.0 if m == d else 0.0)
		if l.size() > 1:
			for k in 5: m.set_shader_parameter(["fond", "fin", "motif", "nom", "semelle"][k], l[k + 1])
			m.set_shader_parameter("genre", l[6])
	for s: Node3D in skis:
		var mi := s.get_child(0) as MeshInstance3D
		for f in mi.mesh.get_surface_count():
			var o := mi.mesh.surface_get_material(f); var nm := o.resource_name if o else ""
			if nm == "ski_dessus": d.set_shader_parameter("dessin", (o as BaseMaterial3D).albedo_texture)
			mi.set_surface_override_material(f, (mi.get_meta("mat%d" % f) if mi.has_meta("mat%d" % f) else null) if l.size() == 1 else d if nm == "ski_dessus" else r if nm == "mat_v" else null)
