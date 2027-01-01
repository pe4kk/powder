## temps de chargement, étape par étape : tests/banc.sh charge
extends SceneTree
func _initialize() -> void:
	Relais.coupe = true; var t0 := Time.get_ticks_msec(); var m = load("res://main.tscn").instantiate(); root.add_child(m); print("CHARGE scripts %d ms" % (Time.get_ticks_msec() - t0))
	await process_frame; print("CHARGE total %d ms (jusqu'à la première image ; le deuxième lancement relit les calculs gardés dans user://)" % (Time.get_ticks_msec() - t0)); quit()      # la scène ne se construit qu'à cette attente
