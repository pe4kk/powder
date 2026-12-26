extends SceneTree
# pack_heures.gd : range les ombres de tools/bake_heures.py (/tmp/heures) dans data/ombres_matin.bin et data/ombres_jour.bin, dans le format exact des images déjà en mémoire (Mood.ombres les y verse).
#   godot --headless --path . -s tools/pack_heures.gd
func _initialize() -> void:
	for j in ["matin", "jour"]:
		var o := []
		for n: String in Mood.OMBRES:
			var i := Image.load_from_file("/tmp/heures/%s_%s.png" % [n.get_file().get_basename(), j]); i.convert(Image.FORMAT_RGB8)
			var g := (load(n) as Texture2D).get_image()
			if n.ends_with(".jpg"): i.compress_from_channels(Image.COMPRESS_S3TC, Image.USED_CHANNELS_RGB); o.append(i.get_data().compress(FileAccess.COMPRESSION_ZSTD))
			else: o.append(i.save_webp_to_buffer(false))
			if i.get_format() != g.get_format() or i.get_size() != g.get_size(): print("FORMAT DIFFÉRENT ", n, i.get_format(), g.get_format()); quit(1); return
		var f := FileAccess.open("res://data/ombres_%s.bin" % j, FileAccess.WRITE)
		for b in o: f.store_32(b.size()); f.store_buffer(b)
		f.close(); print(j, " ", o.map(func(b): return b.size() / 1000), " ko")
	quit()
