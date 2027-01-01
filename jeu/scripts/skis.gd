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
	["Fluo", Color("d6f21c"), Color("d6f21c"), Color("16191f"), Color("16191f"), Color("ff3d6e"), 3],
	["Cuivre", Color("8a4a26"), Color("3a1c10"), Color("e9a878"), Color("ffe6d2"), Color("e9a878"), 1],
	["Tornade", Color("dfe6ee"), Color("5b7fa6"), Color("1b2b44"), Color("1b2b44"), Color("e8483a"), 1],
	["Aurore", Color("0d6f6a"), Color("3a1a78"), Color("7df5c4"), Color("eafff6"), Color("7df5c4"), 2],
	["Éclipse", Color("0b0b0e"), Color("0b0b0e"), Color("f4a024"), Color("ffd27a"), Color("f4a024"), 3],
	["Obsidienne", Color("08060d"), Color("170d2b"), Color("6a45e8"), Color("c9b8ff"), Color("6a45e8"), 1]]
## Gagnés par les énormes figures (demandé le 2027-01-01 : de meilleures récompenses). Les dix premiers sont libres ; les suivants demandent la figure de même rang ici.
## Au-delà, jamais de fin : chaque salto de plus dans un cork (huit, neuf, dix…) donne une Obsidienne d'une autre couleur.
const LIBRES := 10
const FIGURES := ["dcork1440", "2880", "qcork1440", "x6cork", "x7cork"]
const MAX := 255      # ce que le réseau accepte
static func clef(i: int) -> String: return "" if i < LIBRES else FIGURES[i - LIBRES] if i < LISTE.size() else "x%dcork" % (i - LISTE.size() + 8)
static func modele(i: int) -> Array:
	if i < LISTE.size(): return LISTE[maxi(i, 0)]
	var n := i - LISTE.size(); var h := fmod(0.46 + n * 0.381966, 1.0); var c := Color.from_hsv(h, 0.75, 0.95)
	return ["Obsidienne %d" % (n + 8), Color("08060d"), Color.from_hsv(h, 0.7, 0.20), c, c.lerp(Color.WHITE, 0.65), c, 1]
static func nom(i: int) -> String: return modele(i)[0]
## rangs des skis qu'on a
static func miens(f: Figures) -> Array:
	var o := range(LIBRES); if f == null: return o
	for i in range(LIBRES, LISTE.size()): if f.done.has(clef(i)): o.append(i)
	var plus := []; for k: String in f.done: if k.begins_with("x") and k.ends_with("cork") and k.to_int() >= 8: plus.append(mini(MAX, LISTE.size() + k.to_int() - 8))
	plus.sort(); return o + plus
static func porte(i: int, f: Figures) -> int: return i if miens(f).has(i) else 0
static func poser(skis: Array, i: int) -> void:
	var d := ShaderMaterial.new(); var r := ShaderMaterial.new(); var l := modele(i)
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
