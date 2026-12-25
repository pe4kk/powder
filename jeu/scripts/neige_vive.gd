## Neige vive : autour du skieur, la poudreuse se creuse pour de bon. Ses skis dessinent leur passage dans une image des creux (empreinte.gdshader) qui reste en place dans le monde ;
## un carré de sol à mailles fines, dans la même matière que le terrain (VIVE dans terrain.gdshader), prend sa place et suit ces creux. Devant les tibias, la neige se soulève et s'ouvre.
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
var _toile: Node2D
var _vide: RID
var _trait: RID
var _ronds: RID
var _mr: ShaderMaterial
var _mt: ShaderMaterial
var _mv: ShaderMaterial
var _c := Vector2i(1 << 20, 0)      # milieu du carré et de l'image
var _avant := {}                    # tranche précédente
var _maille := 0
var _repos := 0.0                   # secondes depuis la dernière neige profonde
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
	_trait = rs.canvas_item_create(); rs.canvas_item_set_parent(_trait, _toile.get_canvas_item()); rs.canvas_item_set_draw_index(_trait, 1)
	_mt = ShaderMaterial.new(); _mt.shader = load("res://shaders/empreinte.gdshader"); _mt.set_shader_parameter("large", LARGE); rs.canvas_item_set_material(_trait, _mt.get_rid())
	_ronds = rs.canvas_item_create(); rs.canvas_item_set_parent(_ronds, _toile.get_canvas_item()); rs.canvas_item_set_draw_index(_ronds, 2); _mr = ShaderMaterial.new(); _mr.shader = load("res://shaders/creux.gdshader"); rs.canvas_item_set_material(_ronds, _mr.get_rid())
	_mi = MeshInstance3D.new(); _mi.visible = false; add_child(_mi)

func _notification(w: int) -> void:
	if w == NOTIFICATION_PREDELETE: RenderingServer.free_rid(_vide); RenderingServer.free_rid(_trait); RenderingServer.free_rid(_ronds)

## finesse : mailles par mètre
func regle(par_metre: int, ombres: bool) -> void:
	_mi.material_override = _terrain.vive; _terrain.vive.set_shader_parameter("empreinte", vp.get_texture()); _terrain.vive.set_shader_parameter("fenetre", FEN)
	_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if ombres else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_terrain.vive.set_shader_parameter("maille", 1.0 / par_metre)
	if par_metre == _maille: return
	_maille = par_metre; var n := COTE * par_metre; var v := PackedVector3Array(); var nn := PackedVector3Array(); var ix := PackedInt32Array(); v.resize((n + 1) * (n + 1)); nn.resize(v.size()); nn.fill(Vector3.UP); ix.resize(n * n * 6); var q := 0
	for j in n + 1: for i in n + 1: v[j * (n + 1) + i] = Vector3(i / float(par_metre) - COTE * 0.5, 0, j / float(par_metre) - COTE * 0.5)
	for i0 in range(0, n, 8):
		for j in n:
			for i in range(i0, mini(i0 + 8, n)):
				var a := j * (n + 1) + i
				for k: int in [a, a + 1, a + n + 1, a + 1, a + n + 2, a + n + 1]: ix[q] = k; q += 1
	var arr := []; arr.resize(Mesh.ARRAY_MAX); arr[Mesh.ARRAY_VERTEX] = v; arr[Mesh.ARRAY_NORMAL] = nn; arr[Mesh.ARRAY_INDEX] = ix
	var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr); _mi.mesh = m

## plus de suite avec la tranche précédente (saut, téléportation)
func coupe() -> void: _avant = {}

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
	_repos = 0.0 if (pose or chute) and deep > 0.05 else _repos + dt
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
	var t := _terrain.vive; t.set_shader_parameter("marche_a", Vector4(o.x, o.y, d.x, d.y)); t.set_shader_parameter("lames", Vector4(lame[0], lame[2], lame[1], lame[3])); t.set_shader_parameter("plonge", Vector2(maxf(penche[0], penche[2]) if deep > 0.03 else 0.0, (penche[1] + penche[3]) * 0.5)); t.set_shader_parameter("etrave", Vector4(lame[0], lame[2], _force, appui * jet)); t.set_shader_parameter("ouvre", smoothstep(0.3, 2.0, v) if pose else 0.0)
	if not pose or deep < 0.03: _avant = {}; return
	var r := deep * (0.040 + 0.045 * appui) * smoothstep(0.5, 5.0, v); var gros := deep * 0.13 * appui * smoothstep(2.0, 9.0, v); r += deep * 0.09 * _choc
	var n := {"d": d, "o": o, "a": o - x * LARGE, "b": o + x * LARGE, "s": Vector4(l[0], m[0], l[1], m[1]), "n": Vector4(deep * (sink + 0.05 + 0.13 * _choc), r + gros * maxf(0.0, -jet), r + gros * maxf(0.0, jet), 0.0)}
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
	RenderingServer.canvas_item_clear(_vide); RenderingServer.canvas_item_clear(_trait); RenderingServer.canvas_item_clear(_ronds)
	if c == _c and _terrain.trou.z > 0.0: return
	var dx := c.x - _c.x; var dz := c.y - _c.y; var u := PX / FEN; var h := FEN * 0.5
	if absi(dx) > 11 or absi(dz) > 11: RenderingServer.canvas_item_add_rect(_vide, Rect2(0, 0, PX, PX), Color.WHITE); _avant = {}
	else:
		for e in [[dx, _c.x, true], [dz, _c.y, false]]:      # bande qui entre dans l'image : neige intacte
			if e[0] == 0: continue
			var a: float = (e[1] + h if e[0] > 0 else e[1] + e[0] - h); var lar: float = absf(e[0]) * u; var s := fposmod(a, FEN) * u
			for w: float in [0.0, -PX]: RenderingServer.canvas_item_add_rect(_vide, Rect2(s + w, 0, lar, PX) if e[2] else Rect2(0, s + w, PX, lar), Color.WHITE)
	_c = c; _peint(); _mi.position = Vector3(c.x, 0, c.y); var y := _core.height(c.x, c.y); _mi.custom_aabb = AABB(Vector3(-COTE * 0.5, y - 22.0, -COTE * 0.5), Vector3(COTE, 44.0, COTE))
	_terrain.trou = Vector4(c.x, c.y, COTE * 0.5 - 1.0, 0.0); _terrain.vive.set_shader_parameter("milieu", Vector2(c))
