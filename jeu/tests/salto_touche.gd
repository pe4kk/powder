extends SceneTree
# la touche du salto est-elle entendue ? Vraies touches (Input), vraie lecture de main.gd, sur tous les tremplins : tests/banc.sh salto_touche
# chaque ligne : une façon d'appuyer sur S, sur les sauts d'au moins une seconde : le salto part-il, et se finit-il ?
#   debut : secondes par rapport au décollage ; duree : temps d'appui ; schuss : Z tenu jusqu'à tant de secondes après l'appui sur S (-1 : pas de Z)
const CAS := [
	["référence : appui en l'air, tenu", 0.10, 0.45, -1.0],
	["appui 0,05 s avant le décollage", -0.05, 0.55, -1.0],
	["appui 0,15 s avant le décollage", -0.15, 0.65, -1.0],
	["appui 0,25 s avant le décollage", -0.25, 0.75, -1.0],
	["Z pas encore lâché, 0,10 s", 0.10, 0.45, 0.10],
	["Z pas encore lâché, 0,25 s", 0.10, 0.45, 0.25],
	["Z gardé tout le saut", 0.10, 0.45, 9.0],
	["appui de 0,05 s", 0.10, 0.05, -1.0],
	["appui de 0,10 s", 0.10, 0.10, -1.0],
	["appui de 0,15 s", 0.10, 0.15, -1.0],
	["appui de 0,20 s", 0.10, 0.20, -1.0],
	["appui de 0,30 s", 0.10, 0.30, -1.0],
	["Z seul, tenu depuis longtemps (ne doit pas partir)", 9.0, 0.0, 0.0],
	["freinage tenu depuis 1 s (ne doit pas partir)", -1.0, 9.0, -1.0],
]
func _touche(a: String, on: bool) -> void:
	if on != Input.is_action_pressed(a): 
		if on: Input.action_press(a)
		else: Input.action_release(a)
func _initialize() -> void:
	var m = load("res://main.tscn").instantiate(); root.add_child(m); await process_frame
	m.set_process(false); m.menu.close(); var s: Skier = m.skier
	for v in [50.0, 75.0]:
		var bons := {}
		for c in CAS:
			var n := 0; var partis := 0; var finis := 0; var chutes := 0
			for ik in m._kicks.size():
				var k: Dictionary = m._kicks[ik]; var f := Vector3(sin(k.yaw), 0, cos(k.yaw))
				if bons.has(ik) and bons[ik].is_empty(): continue
				# un premier passage sans figure donne l'instant du décollage et la hauteur du saut
				var passages := [false, true] if not bons.has(ik) else [true]
				for vrai in passages:
					for x in ["tuck", "brake", "jump", "left", "right"]: Input.action_release(x)
					s.place(k.x - f.x * 18.0, k.z - f.z * 18.0, k.yaw); s.vel = f * v / 3.6; s.events.clear(); s.jump_info = {}
					var parti := false; var fini := false; var chute := false; var t0 := -1.0; var vol := false; var t := 0.0; var haut := 0.0
					for i in 300:
						await process_frame
						var j: float = -9.0 if not vrai else t - bons[ik][0]
						if vol: j = s.air_time
						_touche("jump", not vol and Vector2(s.pos.x - k.x, s.pos.z - k.z).dot(Vector2(f.x, f.z)) < 0.2)
						_touche("brake", vrai and j >= c[1] and j < c[1] + c[2])
						_touche("tuck", vrai and c[3] >= 0.0 and j > -0.5 and j < c[1] + c[3])
						var fl: float = m._salto_axis() if m.has_method("_salto_axis") else Input.get_action_strength("tuck") - Input.get_action_strength("brake")
						for q in 2:
							s.step(1.0 / 120.0, {"steer": 0.0, "tuck": Input.get_action_strength("tuck"), "brake": Input.get_action_strength("brake"), "push": 0.0, "jump": Input.is_action_pressed("jump"), "grab2": false, "flip": fl}); t += 1.0 / 120.0
							if not s.grounded and not vol: vol = true; t0 = t; haut = s.eta
							if s.flip_way != 0: parti = true
							if s.events.has("crash"): chute = true
							if s.events.has("jumped") and vol: fini = s.jump_info.trick.flips > 0; vol = false; t = 99.0
							s.events.clear()
						if chute or t > 90.0: break
					if not vrai: bons[ik] = [t0] if t0 > 0.0 and haut > 1.0 else []
					else: n += 1; partis += int(parti); finis += int(fini); chutes += int(chute)
					if not vrai and bons[ik].is_empty(): break
			print("SALTO %d km/h  %-48s partis %d/%d  finis %d  chutes %d" % [v, c[0], partis, n, finis, chutes])
	quit()
