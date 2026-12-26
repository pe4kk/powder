extends SceneTree
# cout_roches.gd -- --qualite=3 : temps de calcul par image (carte simulée : tout est du processeur) et triangles face aux rochers et aux parois, avec puis sans (_nues) le relief des parois. À lancer AVEC écran, en alternant ancienne et nouvelle version, minimum gardé :
# . tests/env.sh; ecran -s $T/cout_roches.gd -- --qualite=3   (Très légère : --qualite=0 et le rendu mobile)
const V := {"pitons": [745.0, 380.6, -1.51], "paroi": [1345.0, 800.0, -2.6], "falaise": [560.0, 420.0, 2.6], "loin": [850.0, 300.0, -1.2], "piste": [-397.0, 440.0, 3.14]}
func _u() -> float: var w := FileAccess.open("/proc/self/stat", FileAccess.READ).get_line().get_slice(") ", 1).split(" "); return (float(w[11]) + float(w[12])) * 10.0
func _initialize() -> void:
	Relais.coupe = true; var m = load("res://main.tscn").instantiate(); root.add_child(m); for i in 3: await process_frame
	m.menu.close(); m.monde.save = false; m.set_process(false); m.set_physics_process(false); m.rocks.finish(); m.solids.finish(); m.station.finish(); DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED); m.aisance.mesure(true)
	var q := int(m.args.get("qualite", 0)); var n := 14 if q == 0 else 3
	for tour in (4 if q == 0 else 3):
		for k in V:
			var x: float = V[k][0]; var z: float = V[k][1]; var c: float = V[k][2]; var P := Vector3(x, m.core.height(x, z) + 3.0, z); m.camera.fov = 65.0; m.camera.look_at_from_position(P, P + Vector3(sin(c), -0.12, cos(c)) * 10.0)
			for w in 40: m.terrain.update(P); m.forest.see_through(P, P + Vector3(0, 0, 0.5)); m.rocks.suit(P)
			for sans in ([false, true] if q > 0 and m.rocks.get("parois") != null else [false]):
				if q > 0 and m.rocks.get("parois") != null: var pa = m.rocks.parois; pa.visible = not sans; m.rocks.mats[8].set_shader_parameter("nu", 0.0 if sans else pa.portee[2])
				for i in 3: await process_frame
				var t := _u(); for i in n: await process_frame
				print("COUT q%d %s %.1f tri %d" % [q, k + ("_nues" if sans else ""), (_u() - t) / n, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME) / 1000])
	quit()
