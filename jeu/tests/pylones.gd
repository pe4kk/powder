extends SceneTree
# Avec un écran (sans lui, Godot oublie où sont les objets répétés) : . tests/env.sh; ecran -s tests/pylones.gd
# pylones.gd : ce qu'on touche est-il ce qu'on voit ? Tous les pylônes, leurs matelas, les vieux pylônes en treillis, les arceaux et panneaux du snowpark.
# Un skieur (rayon 35 cm) s'approche de seize côtés, à toutes les hauteurs jusqu'à 8 m au-dessus : on compare l'endroit où il bute avec les triangles dessinés.
# La tête des pylônes (bras et galets, tout en haut) n'arrête pas : comptée à part, voulu, les câbles passent dedans.
const R := 0.35; const TOL := 0.30; const FROLE := 0.12      # à 12 cm près, on frôle ou on touche : ni l'un ni l'autre n'est un défaut
var m; var st: Station; var bad := {}; var pire := {}; var n := {}; var vus := {}

## points semés sur les triangles d'un modèle
func _seme(mesh: Mesh, t: Transform3D, garde := Callable()) -> PackedVector3Array:
	var out := PackedVector3Array(); var f := mesh.get_faces()
	for i in f.size() / 3:
		var a := t * f[i * 3]; var b := t * f[i * 3 + 1]; var c := t * f[i * 3 + 2]
		if garde.is_valid() and not (garde.call(a) or garde.call(b) or garde.call(c)): continue
		var k := clampi(ceili(maxf(a.distance_to(b), maxf(b.distance_to(c), c.distance_to(a))) / 0.12), 1, 200)
		for u in k + 1: for v in k + 1 - u: out.append(a + (b - a) * u / k + (c - a) * v / k)
	return out

func _juge(sorte: String, q: Vector2, sol: float, haut: float, pts: PackedVector3Array) -> void:
	n[sorte] = n.get(sorte, 0) + 1; var pied := sol
	while pied < haut + 8.0:
		var bande := PackedVector2Array()
		var sur := PackedByteArray()      # franchement dans la tranche, ou juste au bord
		for p in pts: if p.y >= pied + 0.3 - FROLE and p.y <= pied + 1.7 + FROLE: bande.append(Vector2(p.x, p.z) - q); sur.append(1 if p.y >= pied + 0.3 + FROLE and p.y <= pied + 1.7 - FROLE else 0)
		for k in 16:
			var d := Vector2.from_angle(k * TAU / 16.0); var vu := 0.0; var vu0 := 0.0; var touche := 0.0; var x := 3.0
			for i in bande.size():
				var p := bande[i]
				var c := absf(p.cross(d)); if c < R + FROLE: vu = maxf(vu, p.dot(d) + sqrt(pow(R + FROLE, 2.0) - c * c))
				if sur[i] and c < R - FROLE: vu0 = maxf(vu0, p.dot(d) + sqrt(pow(R - FROLE, 2.0) - c * c))
			while x > 0.02:
				var w: Array = st.solids.wall(q + d * x, R, pied + 0.3, pied + 1.7)
				if not w.is_empty() and w[2] in ["Pylône !", "Arche !", "Panneau !"]: touche = x; break
				if not w.is_empty(): touche = -1.0; break      # un bâtiment, une cabane juste à côté : pas notre affaire
				x -= 0.05
			if touche < 0.0 or vu > 2.7: continue
			var e := touche - vu if touche > vu else 0.0 if touche >= vu0 else touche - vu0; if absf(e) < TOL or e > 0.0 and _voisin(q, q + d * touche): continue
			var nom := "%s : %s" % [sorte, "mur invisible" if e > 0.0 else "traversé"]; if bande.is_empty(): nom += ", au-dessus"
			var cle := [nom, q]; if not vus.has(cle): vus[cle] = true; bad[nom] = bad.get(nom, 0) + 1
			if absf(e) > pire.get(nom, [0.0])[0]: pire[nom] = [absf(e), "à %.0f,%.0f, %.1f m du sol" % [q.x, q.y, pied - sol]]
		pied += 1.0

func _initialize() -> void:
	m = load("res://main.tscn").instantiate(); root.add_child(m); await process_frame; m.set_process(false); m.set_physics_process(false); st = m.station
	var mats := []; var mm := st.find_children("*", "MultiMeshInstance3D", true, false)
	for mi: MultiMeshInstance3D in mm:
		if mi.multimesh.mesh == st.kit["Matelas"]: for i in mi.multimesh.instance_count: mats.append(Transform3D(Basis(), mi.position) * mi.multimesh.get_instance_transform(i))
	for mi: MultiMeshInstance3D in mm:
		if mi.multimesh.mesh != st.kit["Fut"]: continue
		for i in mi.multimesh.instance_count:
			var t: Transform3D = Transform3D(Basis(), mi.position) * mi.multimesh.get_instance_transform(i); var q := Vector2(t.origin.x, t.origin.z); var pts := _seme(st.kit["Fut"], t); var mat := false
			for a: Transform3D in mats: if Vector2(a.origin.x, a.origin.z).distance_to(q) < 0.05: pts.append_array(_seme(st.kit["Matelas"], a)); mat = true
			_juge("pylône à matelas" if mat else "pylône", q, t.origin.y + 1.0, t.origin.y + t.basis.y.length(), pts)
	for mi: MultiMeshInstance3D in m.monde.find_children("*", "MultiMeshInstance3D", true, false):
		if mi.multimesh.mesh.resource_name.contains("VieuxPylone") or absf(mi.multimesh.mesh.get_aabb().size.y - 9.519) < 0.01:
			for i in mi.multimesh.instance_count:
				var t: Transform3D = Transform3D(Basis(), mi.position) * mi.multimesh.get_instance_transform(i); _juge("vieux pylône", Vector2(t.origin.x, t.origin.z), t.origin.y, t.origin.y + 9.0, _seme(mi.multimesh.mesh, t))
	var parc: Parc = m.parc; var decor: Mesh = (parc.get_node("Decor") as MeshInstance3D).mesh if parc.has_node("Decor") else null
	var lieux := []; var f := parc.yaw_at(58.0); var w := Vector2(-cos(f), sin(f))
	for k in 3: for sd in [-1.0, 1.0]: var o := parc.at(54.0 + k * 4.0); lieux.append(["arceau", Vector2(o.x, o.z) + w * sd * 7.6, o.y, o.y + 6.2])
	for v in [15.4, 4.4, -14.6]: var o := parc.at(104.0, v); lieux.append(["panneau du parc", Vector2(o.x, o.z), o.y, o.y + 2.35])
	for l in lieux: var c: Vector2 = l[1]; _juge(l[0], c, l[2], l[3], _seme(decor, Transform3D(), func(p: Vector3): return Vector2(p.x, p.z).distance_to(c) < 5.0))
	print("PYLÔNES regardés : ", n); var tot := 0
	for k in bad: tot += bad[k]; print("  %s : %d, au pire %.2f m (%s)" % [k, bad[k], pire[k][0], pire[k][1]])
	print("PYLÔNES : %d défauts" % tot); quit()

## deux remontées côte à côte (Arc 1600) : on a buté sur le pylône d'à côté
func _voisin(q: Vector2, p: Vector2) -> bool:
	for c in st.pylons: for a: Vector2 in st.pylons[c]: if a.distance_to(q) > 0.05 and a.distance_to(p) < 1.3: return true
	return false
