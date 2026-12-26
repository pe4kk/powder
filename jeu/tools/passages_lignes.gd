extends SceneTree
# passages_lignes.gd sortie.json : le tracé de chaque piste, tel que le jeu le réunit (chrono.gd), pour tools/make_passages.py. Hors-piste et itinéraires laissés de côté.
#   godot --headless --path . -s tools/passages_lignes.gd -- /tmp/lignes.json
func _initialize() -> void:
	var m = load("res://main.tscn").instantiate(); root.add_child(m); await process_frame; var o := []
	for l in m.chrono.lines: if l.diff != "freeride" and not l.has("glade") and not l.has("free"): o.append({"n": l.name, "p": Array(l.p).map(func(q): return [snappedf(q.x, 0.1), snappedf(q.y, 0.1)])})
	FileAccess.open(OS.get_cmdline_user_args()[0], FileAccess.WRITE).store_string(JSON.stringify(o)); print(o.size(), " pistes"); quit()
