## Neige vive : autour du skieur, la poudreuse se creuse pour de bon. Ses skis dessinent leur passage dans une image des creux (empreinte.gdshader) qui reste en place dans le monde ;
## un carré de sol à mailles fines, dans la même matière que le terrain (VIVE dans terrain.gdshader), prend sa place et suit ces creux. Devant les tibias, la neige se soulève et s'ouvre.
## L'image n'est qu'une fenêtre : tout ce qui est creusé est aussi noté (sillons : wake.gd, corps tombés : _notes) et redessiné quand la fenêtre y revient.
class_name NeigeVive
extends Node3D

const COTE := 16                   # côté du carré de neige fine (m, entier : il remplace des mailles d'un mètre)
const FEN := 25.6                  # côté du morceau de monde gardé dans l'image (m) ; elle se répète : avancer n'efface que ce qui entre
const PX := 1024
const LARGE := 1.6                 # demi-largeur d'une tranche (m)
var vp: SubViewport
var actif := false
var _terrain: Terrain
var _core: HeightField
var _mi: MeshInstance3D
var _mo: MeshInstance3D      # son double, pour l'ombre, quand le sol est peint à part (Terrain.apart)
var _toile: Node2D
var _vide: RID
var _trait: RID
var _ronds: RID
var _rappel: RID                     # anciens sillons, puis anciens corps, qui rentrent dans l'image
var _anciens: RID
var _corps: RID                      # membres imprimés pendant cette image
var _mrap: ShaderMaterial
var _manc: ShaderMaterial
var _mcorps: ShaderMaterial
var sillage: Wake                    # mémoire des sillons
var _mr: ShaderMaterial
var _mt: ShaderMaterial
var _mv: ShaderMaterial
var _c := Vector2i(1 << 20, 0)      # milieu du carré et de l'image
var _avant := {}                    # tranche précédente
var _maille := 0
var _repos := 99.0                  # secondes depuis la dernière neige profonde
var _sens := Vector2(0, 1)
var _dos := Vector2.ZERO
var _choc := 0.0                    # réception : le sillon commence par un grand creux
var _force := 0.0

func _init(t: Terrain, core: HeightField) -> void:
	_terrain = t; _core = core
	vp = SubViewport.new(); vp.size = Vector2i(PX, PX); vp.use_hdr_2d = true; vp.transparent_bg = true; vp.disable_3d = true; vp.render_target_clear_mode = SubViewport.CLEAR_MODE_ONCE; vp.render_target_update_mode = SubViewport.UPDATE_ONCE; add_child(vp)
	_toile = Node2D.new(); vp.add_child(_toile); var rs := RenderingServer
	_vide = rs.canvas_item_create(); rs.canvas_item_set_parent(_vide, _toile.get_canvas_item()); rs.canvas_item_set_draw_index(_vide, 0)
	var sv := Shader.new(); sv.code = "shader_type canvas_item; render_mode unshaded, blend_disabled; void fragment() { COLOR = vec4(0.0); }"; _mv = ShaderMaterial.new(); _mv.shader = sv; rs.canvas_item_set_material(_vide, _mv.get_rid())
	_trait = rs.canvas_item_create(); rs.canvas_item_set_parent(_trait, _toile.get_canvas_item()); rs.canvas_item_set_draw_index(_trait, 3)
	_mt = ShaderMaterial.new(); _mt.shader = load("res://shaders/empreinte.gdshader"); _mt.set_shader_parameter("large", LARGE); rs.canvas_item_set_material(_trait, _mt.get_rid())
	_ronds = rs.canvas_item_create(); rs.canvas_item_set_parent(_ronds, _toile.get_canvas_item()); rs.canvas_item_set_draw_index(_ronds, 5); _mr = ShaderMaterial.new(); _mr.shader = load("res://shaders/creux.gdshader"); rs.canvas_item_set_material(_ronds, _mr.get_rid())
	for e in [["_rappel", 1, "rappel", "_mrap"], ["_anciens", 2, "corps", "_manc"], ["_corps", 4, "corps", "_mcorps"]]:
		var it := rs.canvas_item_create(); set(e[0], it); rs.canvas_item_set_parent(it, _toile.get_canvas_item()); rs.canvas_item_set_draw_index(it, e[1]); rs.canvas_item_set_custom_rect(it, true, Rect2(0, 0, PX, PX))
		var mt := ShaderMaterial.new(); mt.shader = load("res://shaders/%s.gdshader" % e[2]); mt.set_shader_parameter("px_m", PX / FEN); set(e[3], mt); rs.canvas_item_set_material(it, mt.get_rid())
	_vif = _planche(VIF)
	_mi = MeshInstance3D.new(); _mi.visible = false; add_child(_mi); _mo = MeshInstance3D.new(); _mi.add_child(_mo)

func _notification(w: int) -> void:
	if w == NOTIFICATION_PREDELETE: for r: RID in [_vide, _trait, _ronds, _rappel, _anciens, _corps]: RenderingServer.free_rid(r)

## finesse : mailles par mètre
func regle(par_metre: int, ombres: bool) -> void:
	_mi.material_override = _terrain.vive; _terrain.dit_vive("empreinte", vp.get_texture()); _terrain.dit_vive("fenetre", FEN)
	var ap: bool = _terrain.vive_o != null; _mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if ombres and not ap else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_mo.material_override = _terrain.vive_o; _mo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY; _mo.visible = ap and ombres
	_terrain.dit_vive("maille", 1.0 / par_metre)
	if par_metre == _maille: return
	_maille = par_metre; var l := PackedFloat32Array()      # lignes de la grille, les mêmes dans les deux sens
	if par_metre > 6: for i in COTE * par_metre + 1: l.append(i / float(par_metre) - COTE * 0.5)
	else:      # Très légère : fine seulement au milieu, où passent les skis ; deux fois plus large au bord, où la trace s'en va : presque moitié moins de triangles
		for i in 65: var x := i / 6.0 - 32 / 6.0; if absf(x) < 5.01: l.append(x)
		for i in range(1, 7): l.append(5.0 + i / 3.0); l.insert(0, -5.0 - i / 3.0)
		l.append(COTE * 0.5); l.insert(0, -COTE * 0.5)
	var n := l.size() - 1; var v := PackedVector3Array(); var nn := PackedVector3Array(); var ix := PackedInt32Array(); v.resize((n + 1) * (n + 1)); nn.resize(v.size()); nn.fill(Vector3.UP); ix.resize(n * n * 6); var q := 0
	for j in n + 1: for i in n + 1: v[j * (n + 1) + i] = Vector3(l[i], 0, l[j])
	for i0 in range(0, n, 8):
		for j in n:
			for i in range(i0, mini(i0 + 8, n)):
				var a := j * (n + 1) + i
				for k: int in [a, a + 1, a + n + 1, a + 1, a + n + 2, a + n + 1]: ix[q] = k; q += 1
	var arr := []; arr.resize(Mesh.ARRAY_MAX); arr[Mesh.ARRAY_VERTEX] = v; arr[Mesh.ARRAY_NORMAL] = nn; arr[Mesh.ARRAY_INDEX] = ix
	var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr); _mi.mesh = m; _mo.mesh = m

## plus de suite avec la tranche précédente (saut, téléportation)
func coupe() -> void: _avant = {}; _membres = {}; _flanc = Vector2.INF

## réception d'un saut, f : 0..1
func choc(f: float) -> void: _choc = maxf(_choc, f)

## creux rond en p (x, z), après suit() ; prof et bourrelet en mètres, force : 1 d'un coup, moins si on le répète à chaque image
func creuse(p: Vector2, rayon: float, prof: float, rejet: float, force := 1.0) -> void:
	if not actif or (p - Vector2(_c)).length() > 10.0: return
	var q := _uv(p, (p / FEN).floor() * FEN); var r := rayon / FEN * PX; var col := Color(prof, rejet, fposmod(p.x * 0.37 + p.y * 0.61, 1.0) * 0.1, force); var cs := PackedColorArray([col, col, col, col])
	for i in [-PX, 0, PX]:
		for j in [-PX, 0, PX]:
			var w := q + Vector2(i, j)
			if Rect2(0, 0, PX, PX).intersects(Rect2(w - Vector2(r, r), Vector2(r, r) * 2.0)): RenderingServer.canvas_item_add_triangle_array(_ronds, PackedInt32Array([0, 1, 2, 0, 2, 3]), PackedVector2Array([w + Vector2(-r, -r), w + Vector2(r, -r), w + Vector2(r, r), w + Vector2(-r, r)]), cs, PackedVector2Array([Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]))
	_peint()

## à chaque image. p : milieu des skis ; vel ; skis : leurs deux transformations ; deep, sink : neige profonde, enfoncement ; appui 0..1 ; jet : côté où part la neige ; pose : skis dans la neige
func suit(p: Vector3, vel: Vector3, skis: Array, deep: float, sink: float, appui: float, jet: float, pose: bool, dt: float, chute := false) -> void:
	_tour += 1; if _tour % 8 == 0: _pres = _connu(Vector2(p.x, p.z), 11.0)      # un ancien sillon à côté : la neige s'y recreuse
	_repos = 0.0 if ((pose or chute) and deep > 0.05) or chute or _pres else _repos + dt
	var on := _repos < 12.0 or (actif and _repos < 60.0 and vel.length() < 4.0)
	if on != actif:
		actif = on; _mi.visible = on
		if not on: _terrain.trou = Vector4.ZERO; _avant = {}
	if not on: return
	var d := Vector2(vel.x, vel.z); var v := d.length(); if v > 0.3: _sens = d / v
	d = _sens; _dos = _dos.lerp(d * 3.6 * smoothstep(0.5, 4.0, v), minf(1.0, dt * 2.0)); _centre(Vector2i(floori(p.x - _dos.x + 0.5), floori(p.z - _dos.y + 0.5)))      # surtout derrière lui : c'est là que se voit la trace
	var o := Vector2(p.x, p.z); var x := Vector2(d.y, -d.x)
	_choc *= exp(-dt * 5.0) if pose else 1.0; _force = lerpf(_force, deep * smoothstep(0.8, 7.0, v) * (0.75 + 0.5 * appui) if pose else 0.0, minf(1.0, dt * 10.0)); var l := []; var m := []; var lame := []; var penche := []
	for s: Transform3D in skis:
		var a := Vector2(s.origin.x, s.origin.z) - o; var sens := signf(s.basis.z.x * d.x + s.basis.z.z * d.y); var b := s * Vector3(0, 0, -0.70 * (sens if sens != 0.0 else 1.0)); var e0 := a.dot(x); var e1 := (Vector2(b.x, b.z) - o).dot(x)
		var av := (s.basis.z * (sens if sens != 0.0 else 1.0)).normalized(); var h0 := _core.height(s.origin.x, s.origin.z); var bout := s.origin + av * 0.8; lame.append(e0); lame.append((e0 - e1) / 0.70); penche.append(h0 - s.origin.y); penche.append((h0 - s.origin.y - _core.height(bout.x, bout.z) + bout.y) / 0.8)
		l.append((e0 + e1) * 0.5); m.append(minf(absf(e1 - e0) * 0.5, 0.42) + 0.065 + 0.10 * _choc)
	var t := _terrain; t.dit_vive("marche_a", Vector4(o.x, o.y, d.x, d.y)); t.dit_vive("lames", Vector4(lame[0], lame[2], lame[1], lame[3])); t.dit_vive("plonge", Vector2(maxf(penche[0], penche[2]) if deep > 0.03 else 0.0, (penche[1] + penche[3]) * 0.5)); t.dit_vive("etrave", Vector4(lame[0], lame[2], _force, appui * jet)); t.dit_vive("ouvre", smoothstep(0.3, 2.0, v) if pose else 0.0)
	if not pose or deep < 0.03:
		_avant = {}; if not chute and sillage: sillage.cut()
		return
	var r := deep * (0.040 + 0.045 * appui) * smoothstep(0.5, 5.0, v); var gros := deep * 0.13 * appui * smoothstep(2.0, 9.0, v); r += deep * 0.09 * _choc
	var n := {"d": d, "o": o, "a": o - x * LARGE, "b": o + x * LARGE, "s": Vector4(l[0], m[0], l[1], m[1]), "n": Vector4(deep * (sink + 0.05 + 0.13 * _choc), r + gros * maxf(0.0, -jet), r + gros * maxf(0.0, jet), 0.0)}
	if sillage: sillage.trace(n)
	if _avant.is_empty() or o.distance_to(_avant.o) > 4.0: _avant = n; return
	if o.distance_to(_avant.o) < 0.04: return
	_tranche(_avant, n); _avant = n

func _uv(q: Vector2, base: Vector2) -> Vector2: return (q - base) / FEN * PX

func _tranche(a: Dictionary, b: Dictionary) -> void:
	var rs := RenderingServer; _mt.set_shader_parameter("coins_a", Vector4(a.a.x, a.a.y, a.b.x, a.b.y)); _mt.set_shader_parameter("coins_b", Vector4(b.a.x, b.a.y, b.b.x, b.b.y))
	_mt.set_shader_parameter("skis_a", a.s); _mt.set_shader_parameter("skis_b", b.s); _mt.set_shader_parameter("neige_a", a.n); _mt.set_shader_parameter("neige_b", b.n)
	rs.canvas_item_clear(_trait); var base: Vector2 = (b.o / FEN).floor() * FEN; var q := [_uv(a.a, base), _uv(a.b, base), _uv(b.b, base), _uv(b.a, base)]; var box := Rect2(q[0], Vector2.ZERO).expand(q[1]).expand(q[2]).expand(q[3]); var blanc := PackedColorArray([Color.WHITE, Color.WHITE, Color.WHITE, Color.WHITE])
	for i in [-PX, 0, PX]:      # l'image se répète : à cheval sur un bord, la tranche est dessinée des deux côtés
		for j in [-PX, 0, PX]:
			if not Rect2(0, 0, PX, PX).intersects(Rect2(box.position + Vector2(i, j), box.size)): continue
			var w := Vector2(i, j); rs.canvas_item_add_triangle_array(_trait, PackedInt32Array([0, 1, 2, 0, 2, 3]), PackedVector2Array([q[0] + w, q[1] + w, q[2] + w, q[3] + w]), blanc, PackedVector2Array([Vector2(-LARGE, 0), Vector2(LARGE, 0), Vector2(LARGE, 1), Vector2(-LARGE, 1)]))
	_peint()

func _peint() -> void: vp.render_target_update_mode = SubViewport.UPDATE_ONCE

func _centre(c: Vector2i) -> void:
	for r: RID in [_vide, _trait, _ronds, _rappel, _anciens, _corps]: RenderingServer.canvas_item_clear(r)
	if c == _c and _terrain.trou.z > 0.0: return
	var tout := _terrain.trou.z <= 0.0
	var dx := c.x - _c.x; var dz := c.y - _c.y; var u := PX / FEN; var h := FEN * 0.5
	if tout or absi(dx) > 11 or absi(dz) > 11: tout = true; RenderingServer.canvas_item_add_rect(_vide, Rect2(0, 0, PX, PX), Color.WHITE); _avant = {}
	else:
		for e in [[dx, _c.x, true], [dz, _c.y, false]]:      # bande qui entre dans l'image : neige intacte
			if e[0] == 0: continue
			var a: float = (e[1] + h if e[0] > 0 else e[1] + e[0] - h); var lar: float = absf(e[0]) * u; var s := fposmod(a, FEN) * u
			for w: float in [0.0, -PX]: RenderingServer.canvas_item_add_rect(_vide, Rect2(s + w, 0, lar, PX) if e[2] else Rect2(0, s + w, PX, lar), Color.WHITE)
	_rappelle(Vector2(c), Vector2(_c), tout)
	_c = c; _peint(); _mi.position = Vector3(c.x, 0, c.y); Aisance.saute(_mi); var y := _core.height(c.x, c.y); _mi.custom_aabb = AABB(Vector3(-COTE * 0.5, y - 22.0, -COTE * 0.5), Vector3(COTE, 44.0, COTE)); _mo.custom_aabb = _mi.custom_aabb
	_terrain.trou = Vector4(c.x, c.y, COTE * 0.5 - 1.0, 0.0); _terrain.dit_vive("milieu", Vector2(c))

# --------------------------------------------------------------- corps tombé
const VIF := 192                     # empreintes de membres par image, au plus
const NOTES := 512                   # par morceau de mémoire
const GARDE := 32                    # morceaux gardés : une dizaine de chutes
const FOND := 0.36                   # la poudreuse se tasse jusque-là (m)
# membres : deux points de Ragdoll, rayons (habits compris), tassement par passage
const MEMBRES := [[Ragdoll.SHO, Ragdoll.SHO_L, 0.15, 0.15, 0.17], [Ragdoll.HIP, Ragdoll.HIP_L, 0.16, 0.16, 0.20], [Ragdoll.SHO, Ragdoll.HIP, 0.13, 0.14, 0.15], [Ragdoll.SHO_L, Ragdoll.HIP_L, 0.13, 0.14, 0.15], [Ragdoll.HEAD, Ragdoll.HEAD, 0.13, 0.13, 0.18],
	[Ragdoll.HIP, Ragdoll.KNE, 0.12, 0.08, 0.15], [Ragdoll.HIP_L, Ragdoll.KNE_L, 0.12, 0.08, 0.15], [Ragdoll.KNE, Ragdoll.ANK, 0.08, 0.09, 0.14], [Ragdoll.KNE_L, Ragdoll.ANK_L, 0.08, 0.09, 0.14],
	[Ragdoll.SHO, Ragdoll.ELB, 0.07, 0.055, 0.10], [Ragdoll.SHO_L, Ragdoll.ELB_L, 0.07, 0.055, 0.10], [Ragdoll.ELB, Ragdoll.WRI, 0.055, 0.06, 0.10], [Ragdoll.ELB_L, Ragdoll.WRI_L, 0.055, 0.06, 0.10],
	[Ragdoll.TAIL, Ragdoll.TIP, 0.055, 0.06, 0.12], [Ragdoll.TAIL_L, Ragdoll.TIP_L, 0.055, 0.06, 0.12]]
var _vif: ArrayMesh
var _notes: Array = []               # [maillage, boîte au sol] ; le dernier se remplit
var _nn := NOTES
var _membres := {}                   # membre -> [a, b, touchait la neige, hauteur, appui de chaque bout]
var _flanc := Vector2.INF            # bords gauche et droit du sillon du corps, lissés
var _gise := false                   # la forme finale est imprimée
var _libres := [false, false]        # skis déchaussés
var _tour := 0
var _pres := false
var creuse_t := 0.0                  # total tassé par le corps depuis le début de la chute (contrôles automatiques)

func _planche(n: int) -> ArrayMesh:
	var arr := []; arr.resize(Mesh.ARRAY_MAX); var v := PackedVector3Array(); var u := PackedVector2Array(); var c := PackedFloat32Array(); var ix := PackedInt32Array(); v.resize(n * 4); u.resize(n * 4); c.resize(n * 16)
	for i in n: var a := i * 4; ix.append_array(PackedInt32Array([a, a + 1, a + 2, a, a + 2, a + 3]))
	arr[Mesh.ARRAY_VERTEX] = v; arr[Mesh.ARRAY_TEX_UV] = u; arr[Mesh.ARRAY_CUSTOM0] = c; arr[Mesh.ARRAY_CUSTOM1] = c; arr[Mesh.ARRAY_INDEX] = ix; var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr, [], {}, Wake.FORMAT); return m

## y a-t-il un sillon ou un corps noté à moins de d mètres ?
func _connu(p: Vector2, d: float) -> bool:
	var r := Rect2(p - Vector2(d, d), Vector2(d, d) * 2.0)
	for e in _notes: if r.intersects(e[1]): return true
	return sillage != null and not sillage.autour(p, d).is_empty()

## la fenêtre a bougé (ou s'ouvre) : ce qui avait été creusé dans la partie qui entre y est redessiné
func _rappelle(neuf: Vector2, vieux: Vector2, tout: bool) -> void:
	var h := FEN * 0.5
	for m: ShaderMaterial in [_mrap, _manc]: m.set_shader_parameter("neuf", Vector3(neuf.x, neuf.y, h)); m.set_shader_parameter("vieux", Vector3(vieux.x, vieux.y, 0.0 if tout else h))
	if sillage: for m in sillage.autour(neuf, h): _etale(_rappel, m, neuf)
	var r := Rect2(neuf - Vector2(h, h), Vector2(h, h) * 2.0)
	for e in _notes: if r.intersects(e[1]): _etale(_anciens, e[0], neuf)

## l'image se répète tous les FEN mètres : un maillage du monde y est posé sur chaque case que la fenêtre touche
func _etale(item: RID, m: ArrayMesh, c: Vector2) -> void:
	var a := ((c - Vector2(FEN, FEN) * 0.5) / FEN).floor(); var b := ((c + Vector2(FEN, FEN) * 0.499) / FEN).floor()
	for i in range(int(a.x), int(b.x) + 1): for j in range(int(a.y), int(b.y) + 1): RenderingServer.canvas_item_add_mesh(item, m.get_rid(), Transform2D(0.0, Vector2(-i * PX, -j * PX)))

## à chaque image d'une chute, après suit(). l : points de Ragdoll ; libres : skis déchaussés ; prof : 1 en pleine poudreuse, 0 sur piste (une simple marque) ; vel : vitesse du corps
func tombe(l: Array[Vector3], libres: Array, prof: float, vel: Vector3, dt: float) -> void:
	if not actif: return
	if _membres.is_empty(): _gise = false; creuse_t = 0.0; sillage.cut()
	for s in 2:
		if libres[s].is_empty() == _libres[s]: _membres.erase(13 + s)
		_libres[s] = not libres[s].is_empty()
	var v := PackedVector3Array(); var u := PackedFloat32Array(); var fond := int(lerpf(0.03, FOND, prof) * 1000.0); var sp := vel.length(); var fini := sp < 0.7 and not _gise and _membres.size() > 0; if fini: _gise = true
	elif sp > 2.0: _gise = false
	var tous := MEMBRES.duplicate(); var ps := l.duplicate()
	for s in 2:      # un ski déchaussé marque là où il glisse, de son côté
		if not _libres[s]: continue
		var f: Array = libres[s]; var c := Vector3(sin(f[2]), 0, cos(f[2])); var saut := maxf(0.0, f[0].y - _core.height(f[0].x, f[0].z)); tous[13 + s] = [ps.size(), ps.size() + 1, 0.05, 0.06, 0.04]
		for q: Vector3 in [f[0] - c * 0.75, f[0] + c * 0.9]: ps.append(Vector3(q.x, _core.height(q.x, q.z) + saut + 0.02, q.z))
	var x := Vector2(_sens.y, -_sens.x); var o := Vector2.ZERO; var g0 := INF; var g1 := -INF; var pose := 0
	o = Vector2((l[Ragdoll.HIP].x + l[Ragdoll.SHO_L].x) * 0.5, (l[Ragdoll.HIP].z + l[Ragdoll.SHO_L].z) * 0.5)
	for k in tous.size():
		var e: Array = tous[k]; var pa: Vector3 = ps[e[0]]; var pb: Vector3 = ps[e[1]]; var a := Vector2(pa.x, pa.z); var b := Vector2(pb.x, pb.z)
		var haut := pa.y - _core.height(a.x, a.y); var ca: float = _touche(pa, e[0]); var cb: float = _touche(pb, e[1]); var av: Array = _membres.get(k, []); var neuf: bool = av.is_empty()
		if maxf(ca, cb) < 0.12: _membres[k] = [a, b, false, haut, ca, cb]; continue
		if k < 9: for q in [[a, e[2], ca], [b, e[3], cb]]: if q[2] > 0.3: var w: float = (q[0] - o).dot(x); g0 = minf(g0, w - q[1]); g1 = maxf(g1, w + q[1]); pose += 1
		var dp: float = maxf(a.distance_to(av[0]), b.distance_to(av[1])) if not neuf else 0.0; var choc := 0.0
		if neuf or not av[2]: choc = smoothstep(0.5, 6.0, (av[3] - haut) / dt if not neuf else sp * 0.4)      # le membre arrive sur la neige : plus il tombe vite, plus il s'y enfonce
		elif dp < 0.06 and not fini: continue
		var pas: float = 0.03 + 0.75 * minf(e[2], e[3]); var n := clampi(ceili(dp / pas), 1, 9) if not neuf and av[2] else 1; var va: Vector2 = (a + b - av[0] - av[1]) * 0.5 if not neuf else Vector2.ZERO; var sens := va.normalized() * smoothstep(0.01, 0.05, va.length())
		var tasse: float = clampf(e[4] * (dp / n / 0.13 if n > 1 else 1.0) * (1.0 if not fini else 1.8) + 0.45 * choc, 0.0, 0.85); var ca0: float = av[4] if n > 1 else ca; var cb0: float = av[5] if n > 1 else cb; var jet: float = (0.10 if fini else 0.35 + 0.65 * smoothstep(1.0, 9.0, sp)) * (e[2] + e[3]) * 0.075 * (dp / n / 0.13 if n > 1 else 1.0) * lerpf(0.12, 1.0, prof) * (1.0 + 2.5 * choc)
		for i in n:
			var t := (i + 1.0) / n; var ta := lerpf(ca0, ca, t); var tb := lerpf(cb0, cb, t); var qa: Vector2 = av[0].lerp(a, t) if n > 1 else a; var qb: Vector2 = av[1].lerp(b, t) if n > 1 else b; var ra: float = e[2] * (0.65 + 0.35 * ta) * (1.0 + 0.25 * choc); var rb: float = e[3] * (0.65 + 0.35 * tb) * (1.0 + 0.25 * choc)
			var ax := (qb - qa).normalized() if qa.distance_to(qb) > 0.01 else Vector2(1, 0); var ay := Vector2(-ax.y, ax.x); var m := maxf(ra, rb) + 0.40; var w: float = fond + minf(tasse * maxf(ta, tb), 0.98); creuse_t += tasse * fond * 0.001
			for c: Vector2 in [qa - (ax + ay) * m, qb + (ax - ay) * m, qb + (ax + ay) * m, qa - (ax - ay) * m]:
				v.append(Vector3(c.x, c.y, 0)); u.append_array(PackedFloat32Array([ra, rb, qa.x, qa.y, qb.x, qb.y, sens.x, sens.y, jet * maxf(ta, tb), w]))
		_membres[k] = [a, b, true, haut, ca, cb]
	if v.size() > 0: _imprime(v, u)
	# de plus loin, le corps laisse un sillon continu
	if pose < 3 or prof < 0.1: _flanc = Vector2.INF; sillage.cut(); return
	var f := Vector2(clampf(g0, -1.3, 1.3), clampf(g1, -1.3, 1.3)); _flanc = f if _flanc == Vector2.INF else _flanc.lerp(f, 0.35); var la := maxf(_flanc.y - _flanc.x, 0.3); var r := prof * (0.03 + 0.09 * smoothstep(1.0, 9.0, sp))
	sillage.trace({"o": o, "d": _sens, "s": Vector4(_flanc.x + la * 0.27, la * 0.24, _flanc.y - la * 0.27, la * 0.24), "n": Vector4(prof * 0.25, r, r, 0.0)}, true)

## 1 : le point appuie sur la neige, 0 : il est au-dessus
func _touche(q: Vector3, i: int) -> float: return smoothstep(0.24, 0.05, q.y - (Ragdoll.RAD[i] if i < Ragdoll.COUNT else 0.02) - _core.height(q.x, q.z))

## dessine ces membres dans l'image et les note
func _imprime(v: PackedVector3Array, u: PackedFloat32Array) -> void:
	var n := mini(v.size() / 4, VIF); v.resize(n * 4); u.resize(n * 40); var i := 0
	while i < n:
		if _nn >= NOTES:
			_nn = 0; if _notes.size() >= GARDE: var e: Array = _notes.pop_front(); var z := PackedByteArray(); z.resize(NOTES * 48); (e[0] as ArrayMesh).surface_update_vertex_region(0, 0, z); _notes.append([e[0], Rect2()])
			else: _notes.append([_planche(NOTES), Rect2()])
		var k := mini(n - i, NOTES - _nn); var d: Array = _notes[-1]; var pv := v.slice(i * 4, (i + k) * 4); if _nn == 0: d[1] = Rect2(pv[0].x, pv[0].y, 0.01, 0.01)
		for q in pv: d[1] = (d[1] as Rect2).expand(Vector2(q.x, q.y))
		(d[0] as ArrayMesh).surface_update_vertex_region(0, _nn * 48, pv.to_byte_array()); (d[0] as ArrayMesh).surface_update_attribute_region(0, _nn * 160, u.slice(i * 40, (i + k) * 40).to_byte_array()); _nn += k; i += k
	v.resize(VIF * 4); _vif.surface_update_vertex_region(0, 0, v.to_byte_array()); _vif.surface_update_attribute_region(0, 0, u.to_byte_array()); _etale(_corps, _vif, Vector2(_c)); _peint()
