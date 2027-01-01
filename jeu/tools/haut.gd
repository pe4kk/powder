extends SceneTree
# haut.gd SORTIE : tout le relief du domaine (Peisey compris) en une seule grille de 5120 x 5120 points à 2 m, pour les outils Python. godot --headless --path . -s tools/haut.gd -- /tmp/haut.f32
func _initialize() -> void:
	Annexe.prepare(); var c := HeightField.new("res://data/core_low_%d.f32", Annexe.N, Annexe.DEMI, Annexe.AT); var f := FileAccess.open(OS.get_cmdline_user_args()[0], FileAccess.WRITE); f.store_buffer(c.data.to_byte_array()); print("HAUT ", c.data.size()); quit()
