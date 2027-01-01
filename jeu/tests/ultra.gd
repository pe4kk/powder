extends SceneTree
# ultra.gd : passer de Haute à Ultra et revenir, à chaque lumière : Haute doit se retrouver exactement, et répéter Ultra ne doit rien accumuler
var m; var mal := 0
func dit(ok: bool, t: String) -> void:
	if not ok: mal += 1
	print("ULTRA %s  %s" % ["ok    " if ok else "DÉFAUT", t])
func photo() -> Dictionary:
	var e: Environment = m.env; var o := {}; var n: ShaderMaterial = m.cloud.draw_pass_1.surface_get_material(0)
	for k in ["ambient_light_energy", "ambient_light_color", "adjustment_contrast", "adjustment_saturation", "ssao_enabled"]: o[k] = e.get(k)
	for k in ["light_energy", "light_angular_distance", "shadow_blur", "directional_shadow_max_distance", "directional_shadow_split_1", "directional_shadow_pancake_size"]: o[k] = m.sun.get(k)
	for k in ["zenith", "middle", "nues", "pur"]: o[k] = m.sky_mat.get_shader_parameter(k)
	for q in [["ultra", 0.0], ["penombre", 0.0], ["ombre_claire", Vector3.ONE]]: for t in [m.terrain.material, m.terrain.vive]: var v = t.get_shader_parameter(q[0]); o[q[0] + str(t == m.terrain.vive)] = v if v != null else q[1]
	o.pierre = str([m.rocks.scans, m.rocks.relais().map(func(g): return [g.multimesh.mesh.get_rid().get_id(), g.material_override.get_rid().get_id()])])      # modèles, matières et collisions des rochers
	var ro = m.rocks.mats[Rocks.M_PRES].get_shader_parameter("ombre_claire"); o.rochers = ro if ro != null else Vector3.ONE
	var tb = m.tracks.material.get_shader_parameter("bleu"); o.bleu = tb if tb != null else 1.0; var b = n.get_shader_parameter("blanc"); o.blanc = b if b != null else 0.0; o.amount = m.cloud.amount; o.belles = m.forest._belles.is_empty(); o.expo = snappedf(e.tonemap_exposure, 0.0001); o.panache = m._panache; return o
func ecart(a: Dictionary, b: Dictionary) -> Array: return a.keys().filter(func(k): return not (is_equal_approx(a[k], b[k]) if a[k] is float else a[k] == b[k])).map(func(k): return "%s : %s puis %s" % [k, a[k], b[k]])
func regle(q: int) -> void:
	m.menu.opts.quality = q; m._apply_options(); for i in 4: await process_frame
func _initialize() -> void:
	Relais.coupe = true; m = load("res://main.tscn").instantiate(); root.add_child(m); await process_frame; m.menu.opts.jour = 0; m.rocks.finish()
	print("rendu : ", RenderingServer.get_current_rendering_method())
	for l in Mood.ORDRE:
		m.menu.opts.mood = l; await regle(2); var h := photo(); await regle(3); var u := photo(); dit(u.ultrafalse == 1.0 and not u.belles and m.rocks.scans and not h.pierre.begins_with("[true"), "%s : Ultra allumée, rochers scannés compris" % Mood.NAMES[l]); dit(m.aisance.nom.begins_with("Ultra"), "le test de fluidité dit « %s »" % m.aisance.nom)
		m._apply_options(); for i in 4: await process_frame
		var u2 := photo(); for k in ["expo", "rochers", "ombre_clairefalse", "ombre_clairetrue"]: u.erase(k)      # l'œil s'habitue peu à peu
		dit(ecart(u, u2).is_empty(), "%s : Ultra deux fois %s" % [Mood.NAMES[l], ecart(u, u2)])
		await regle(2); var h2 := photo(); for k in ["expo", "rochers", "ombre_clairefalse", "ombre_clairetrue"]: if (h2[k] - h[k]).length() < 0.03 if h[k] is Vector3 else absf(h2[k] / h[k] - 1.0) < 0.05: h2[k] = h[k]      # en Haute aussi, l'œil s'habitue : proche suffit
		dit(m.aisance.nom.begins_with("Haute"), "puis « %s »" % m.aisance.nom); dit(ecart(h, h2).is_empty(), "%s : retour en Haute %s" % [Mood.NAMES[l], ecart(h, h2)])
	# de Haute à Ultra et retour : ombres et fond de la forêt changent aussi
	m.menu.opts.mood = 0; await regle(2); var f: Forest = m.forest
	if f.vrai and not f._belles.is_empty(): var a0: Array = f._arbres.duplicate(); await regle(3); dit(f._arbres[20] != a0[20] and f._arbres[0] != a0[0], "Ultra prend tous ses arbres"); await regle(2); dit(f._arbres == a0 or f._arbres[20] == a0[20] and f._arbres[0] == a0[0], "Haute reprend ses ombres légères")
	else: print("ULTRA        arbres : à vérifier avec un écran (rendu complet)")
	print("ULTRA bilan : %d défauts" % mal); quit()
