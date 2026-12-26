## Casques et bonnets au choix (Réglages → « Casque »). Formes : models/casques.glb (tools/make_casques.py), dessin : shaders/casque.gdshader. Le premier est le casque noir d'origine, porté par human.glb.
class_name Casques

## nom, forme, coque, autre couleur du motif, pièce rapportée, sangle, motif (0 uni, 1 deux tons, 2 bandes de course, 3 facettes, 4 vague, 5 courbes de niveau, 6 rayures), mat 1 ou brillant 0
const LISTE := [["Noir"],
	["Visière noire", "Visiere", Color("16171b"), Color("16171b"), Color("3a3d45"), Color("1d1f25"), 0, 1.0],
	["Visière neige", "Visiere", Color("e6e9ed"), Color("b9c2cc"), Color("22252b"), Color("1d1f25"), 5, 0.0],
	["Visière cobalt", "Visiere", Color("2350a4"), Color("0c1c42"), Color("e4e8ee"), Color("1d1f25"), 3, 0.0],
	["Arête ardoise", "Arete", Color("39424d"), Color("39424d"), Color("17191d"), Color("20242a"), 0, 1.0],
	["Arête safran", "Arete", Color("d98a1a"), Color("d98a1a"), Color("1c1d21"), Color("1c1d21"), 0, 1.0],
	["Arête glacier", "Arete", Color("dfe7ec"), Color("8fb6c9"), Color("2c6f8e"), Color("2c6f8e"), 3, 1.0],
	["Freestyle sauge", "Rond", Color("7f9280"), Color("7f9280"), Color("2a2d2b"), Color("33382f"), 0, 1.0],
	["Freestyle terre", "Rond", Color("e2d6c0"), Color("a4482c"), Color("a4482c"), Color("5a2a1d"), 1, 1.0],
	["Freestyle nuit", "Rond", Color("191b22"), Color("8a93a6"), Color("191b22"), Color("8a93a6"), 5, 1.0],
	["Course rouge", "Course", Color("b3121f"), Color("f1f2f3"), Color("1a1b1f"), Color("1a1b1f"), 2, 0.0],
	["Course marine", "Course", Color("14264a"), Color("e9edf1"), Color("b3121f"), Color("101a30"), 4, 0.0],
	["Bonnet anthracite", "Bonnet", Color("2b2d33"), Color("2b2d33"), Color("2b2d33"), Color("15161a"), 0, 1.0],
	["Bonnet rayé", "Bonnet", Color("cfc3ab"), Color("9c4a30"), Color("cfc3ab"), Color("2a2320"), 6, 1.0, Color("9c4a30")],
	["Bonnet sapin", "Bonnet", Color("1f4a38"), Color("1f4a38"), Color("1f4a38"), Color("16201b"), 0, 1.0, Color("e3dccb")]]      # avec pompon : sa couleur à la fin
## le même casque noir, en détail, pour la Moyenne et la Haute (casque_origine.glb)
const ORIGINE := ["Noir", "Origine", Color("1c1d21"), Color("1c1d21"), Color("17181c"), Color("292b31"), 0, 1.0]
static var _formes := {}

static var _dessins := {}
static func _dessin(fin: bool) -> Shader:
	if not _dessins.has(fin): var o: Shader = load("res://shaders/casque.gdshader"); var l := Shader.new(); l.code = o.code.replace("shader_type spatial;", "shader_type spatial;\n#define LEGER"); _dessins[fin] = o if fin else l
	return _dessins[fin]
static func forme(nm: String) -> Mesh:
	if _formes.is_empty():
		var g: Node3D = load("res://models/casques.glb").instantiate()
		for mi in g.find_children("*", "MeshInstance3D", true, false): _formes[String(mi.name).get_slice("_", 0)] = mi.mesh
		g.free()
	if nm == "Origine" and not _formes.has(nm):
		var g: Node3D = load("res://models/casque_origine.glb").instantiate(); _formes[nm] = (g.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D).mesh; g.free()
	return _formes[nm]

## les pièces du casque i, prêtes à accrocher à la tête ; verre : la matière du masque choisi
static func pieces(i: int, verre: Material, fin := false) -> Array:
	var l: Array = LISTE[clampi(i, 0, LISTE.size() - 1)]; var out := []
	if l.size() == 1: if fin: l = ORIGINE
	if l.size() == 1: return out
	for nm in [l[1]] + (["Pompon"] if l.size() > 8 else []):
		var mi := MeshInstance3D.new(); mi.name = "Casque" + nm; mi.mesh = forme(nm); var m := ShaderMaterial.new(); m.shader = _dessin(fin)
		for k in 4: m.set_shader_parameter(["coque", "second", "piece", "sangle"][k], l[2 + k] if nm != "Pompon" else l[8])
		m.set_shader_parameter("motif", l[6] if nm != "Pompon" else 0); m.set_shader_parameter("mat_", l[7]); mi.set_surface_override_material(0, m)
		if mi.mesh.get_surface_count() > 1: mi.set_surface_override_material(1, verre)
		out.append(mi)
	return out
