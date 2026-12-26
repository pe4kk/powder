extends SceneTree
# shaders.gd : compile chaque shader du village sans image et sans charger le jeu (quelques secondes). Usage : tests/banc.sh shaders
func _initialize() -> void:
	for f in ["decor", "fumee", "objet", "building", "balcon", "relief", "gare"]:
		print("== ", f); var m := ShaderMaterial.new(); m.shader = load("res://shaders/%s.gdshader" % f); print(m.shader.get_shader_uniform_list().size())
	quit()
