## Corps du skieur pendant une chute : 17 points reliés par des os rigides et des articulations limitées.
## Chaque point pèse, glisse, frotte et bute sur la vraie neige : rien ne la traverse, et l'élan du choc est conservé.
## Paires d'indices : pair = côté droit (-X), impair = côté gauche (+X), comme dans SkierBody.
class_name Ragdoll
extends RefCounted

enum { HIP, HIP_L, SHO, SHO_L, HEAD, ELB, ELB_L, WRI, WRI_L, KNE, KNE_L, ANK, ANK_L, TIP, TIP_L, TAIL, TAIL_L, COUNT }
# debout, un peu fléchi : +X gauche, +Y haut, +Z avant
const STAND: Array[Vector3] = [
	Vector3(-0.115, 0.95, -0.12), Vector3(0.115, 0.95, -0.12), Vector3(-0.206, 1.42, 0.04), Vector3(0.206, 1.42, 0.04), Vector3(0, 1.68, 0.12),
	Vector3(-0.38, 1.23, 0.02), Vector3(0.38, 1.23, 0.02), Vector3(-0.46, 1.12, 0.26), Vector3(0.46, 1.12, 0.26),
	Vector3(-0.15, 0.60, 0.20), Vector3(0.15, 0.60, 0.20), Vector3(-0.13, 0.173, -0.045), Vector3(0.13, 0.173, -0.045),
	Vector3(-0.13, 0.02, 0.88), Vector3(0.13, 0.02, 0.88), Vector3(-0.13, 0.02, -0.76), Vector3(0.13, 0.02, -0.76)]
const RAD: Array[float] = [0.15, 0.15, 0.13, 0.13, 0.15, 0.06, 0.06, 0.06, 0.06, 0.08, 0.08, 0.10, 0.10, 0.02, 0.02, 0.02, 0.02]
const CHAIR := [[[SHO, SHO_L], 0.15], [[HIP, HIP_L], 0.15], [[SHO, SHO_L, HIP, HIP_L], 0.17], [[HIP, KNE], 0.09], [[HIP_L, KNE_L], 0.09], [[KNE, ANK], 0.08], [[KNE_L, ANK_L], 0.08], [[SHO, ELB], 0.07], [[SHO_L, ELB_L], 0.07]]      # chair entre les articulations : [points, rayon]
const ACCROCHE := 0.6                      # frottement contre un tronc, un mur, une paroi
const INV: Array[float] = [0.35, 0.35, 0.4, 0.4, 0.9, 1.6, 1.6, 2.0, 2.0, 0.9, 0.9, 1.2, 1.2, 2.5, 2.5, 2.5, 2.5]      # 1 / masse
const BRAKE := [5.6, 7.6]                  # freinage du corps entier : neige damée, poudreuse
const BOOT := [0.20, -0.12]                # bout et talon de la chaussure, une fois le ski déchaussé

var p: Array[Vector3] = []
var q: Array[Vector3] = []                 # positions au pas précédent
var prev: Array[Vector3] = []              # pour l'affichage entre deux pas
var com := Vector3.ZERO
var vel := Vector3.ZERO
var t := 0.0
var calm := 0.0
var thud := 0.0                            # plus gros choc au sol depuis la dernière lecture
var released := false                      # au moins un ski est parti
var free := [[], []]                       # skis déchaussés, vide tant que le ski tient : [position, vitesse, cap, rotation du cap, penché]
var _tient := [9.0, 12.5]                   # effort (m/s) au-delà duquel chaque fixation lâche ; jamais les deux au même instant
var _alea := PackedFloat32Array()          # sa façon à lui de tomber, tirée une fois : deux chutes ne se ressemblent pas
var _tord := [0, 0]
var _mou := 0.75                          # part des corrections qui ne donne pas de vitesse : presque arrêté, davantage, sinon il tremblerait
var poudre := 0.0                          # 0 piste, 1 poudreuse
var hf: HeightField
var _mass := 0.0
var down := 0                              # points poses sur quelque chose
var _rest := 0                             # points poses sur un rocher
var _dur := false                          # porte sur autre chose que la neige pendant ce pas
var _so: Solids = null                     # surfaces dures autour, s'il y en a
var _links := []                           # [a, b, min, max]

func _link(a: int, b: int, lo := 1.0, hi := 1.0) -> void:
	var d := STAND[a].distance_to(STAND[b]); _links.append([a, b, d * lo, d * hi])

## plie : 0 debout, 1 ramassé (schuss, salto) ; le corps tombe depuis la pose qu'il avait
var renverse := false                      # tombé la tête en bas : l'image passe tout de suite à la chute, sans se redresser
func _init(h: HeightField, pos: Vector3, basis: Basis, v: Vector3, plie := 0.0) -> void:
	hf = h
	for i in COUNT:
		var o := STAND[i]; if i <= WRI_L: o += (Vector3(0, -0.24, -0.16) if i <= HIP_L else Vector3(0, -0.34, 0.12)) * plie
		elif i <= KNE_L: o += Vector3(0, -0.06, 0.09) * plie
		p.append(pos + basis * o); prev.append(p[i]); q.append(p[i] - v / 120.0)
	for e in [[HIP, HIP_L], [SHO, SHO_L], [HIP, SHO], [HIP_L, SHO_L], [HIP, SHO_L], [HIP_L, SHO], [HEAD, SHO], [HEAD, SHO_L]]: _link(e[0], e[1])
	_link(HEAD, HIP, 0.90, 1.04); _link(HEAD, HIP_L, 0.90, 1.04)
	for s in 2:
		_link(HIP + s, KNE + s); _link(KNE + s, ANK + s); _link(SHO + s, ELB + s); _link(ELB + s, WRI + s)
		_link(ANK + s, TIP + s); _link(ANK + s, TAIL + s); _link(TIP + s, TAIL + s)
		_links.append([HIP + s, ANK + s, 0.46, 0.915]); _links.append([SHO + s, WRI + s, 0.22, 0.53])
		_links.append([KNE + s, SHO + s, 0.46, 1.05]); _links.append([WRI + s, HIP + s, 0.24, 2.0]); _links.append([ELB + s, HEAD, 0.24, 2.0]); _links.append([WRI + s, HEAD, 0.24, 2.0])
		_links.append([KNE + s, HIP + 1 - s, 0.40, 2.0])
		_link(KNE + s, TIP + s, 0.90, 1.10); _link(KNE + s, TAIL + s, 0.92, 1.12)           # la chaussure bloque la cheville
	_links.append([KNE, KNE_L, 0.20, 0.75]); _links.append([ANK, ANK_L, 0.22, 0.95]); _links.append([TIP, TIP_L, 0.20, 1.7]); _links.append([TAIL, TAIL_L, 0.20, 1.7]); _links.append([WRI, WRI_L, 0.22, 2.0])
	com = pos + basis * Vector3(0, 0.95, 0); vel = v
	var r := RandomNumberGenerator.new(); r.seed = hash(Vector2i(roundi(pos.x * 50.0), roundi(pos.z * 50.0)))
	for i in 6: _alea.append(r.randf_range(-1.0, 1.0))
	if _alea[0] > 0.0: _tient = [12.5, 9.0]
	if v.length() > 3.0: for i in COUNT: q[i] -= (basis.y * (2.6 * _alea[2])).cross(p[i] - com) / 120.0      # il part toujours un peu en vrille, d'un côté ou de l'autre
	for w in INV: _mass += 1.0 / w

## élan ajouté au haut du corps (choc à hauteur d'épaules) ou aux pieds (skis arrêtés net)
func push(high: Vector3, low := Vector3.ZERO) -> void:
	for i in COUNT:
		var k := clampf((p[i] - com).y + 0.5, 0.0, 1.0)
		q[i] -= (high * k + low * (1.0 - k)) / 120.0

## tout le corps déplacé d'un coup, sans changer sa vitesse
func recule(d: Vector3) -> void:
	com += d
	for i in COUNT: p[i] += d; q[i] += d; prev[i] += d

## les fixations lâchent, une par une ou ensemble : le ski file de son côté
func release() -> void:
	for s in 2: _lache_ski(s)

func _lache_ski(s: int) -> void:
	if not free[s].is_empty(): return
	released = true
	var f := (p[TIP + s] - p[TAIL + s]).normalized(); var a := p[ANK + s]; var v := (a - q[ANK + s]) * 120.0
	free[s] = [a - Vector3(0, 0.15, 0), v * 0.9 + Vector3(0.6 * (s * 2 - 1), 0.8, 0.0), atan2(f.x, f.z), (s * 2 - 1) * minf(3.0, v.length() * 0.18), 0.5 * (s * 2 - 1)]
	# la chaussure garde sa forme : la même qu'à l'arrêt, jamais la torsion de l'instant où le ski est parti
	var u := a - p[TAIL + s]; u = (u - f * u.dot(f)).normalized(); var tib := STAND[KNE + s] - STAND[ANK + s]
	for e in [[TIP + s, BOOT[0]], [TAIL + s, BOOT[1]]]: p[e[0]] = a - u * 0.153 + f * e[1]; q[e[0]] = p[e[0]] - v / 120.0
	for l in _links:
		var x: int = l[0]; var y: int = l[1]
		if y != TIP + s and y != TAIL + s and x != TIP + s: continue
		var z: float = BOOT[0] if y == TIP + s else BOOT[1]
		if (x == TIP and y == TIP_L) or (x == TAIL and y == TAIL_L): l[2] = 0.12; l[3] = 1.7
		elif x == KNE + s: var d := Vector2(tib.z - z, tib.y + 0.153).length(); l[2] = d * 0.93; l[3] = d * 1.07
		elif x == ANK + s: l[2] = Vector2(z, 0.153).length(); l[3] = l[2]
		else: l[2] = BOOT[0] - BOOT[1]; l[3] = l[2]

## une spatule ou un talon qui se plante, ou un ski pris en travers, tord la jambe : la fixation est faite pour céder avant elle
func _fixations(n: Vector3, dt: float) -> void:
	for s in 2:
		if not free[s].is_empty(): continue
		var ax := (p[TIP + s] - p[TAIL + s]).normalized(); var effort := 0.0
		for i in [TIP + s, TAIL + s]:
			if (p[i].y - _floor(p[i])) * n.y > RAD[i] + 0.02: continue
			var v := (p[i] - q[i]) / dt; var vn := v.dot(n); var vt := v - n * vn; effort = maxf(effort, maxf(0.0, -vn) + 0.55 * (vt - ax * vt.dot(ax)).length())
		if effort > _tient[s] or _tord[s] > 16: _lache_ski(s)
		_tord[s] = maxi(0, _tord[s] - 1)

## les réflexes : il n'est jamais mou. D'abord les jambes résistent et les mains partent devant ; en l'air il se ramasse ; en glissade il s'étale et ramène peu à peu les pieds vers l'aval.
## Rien que des forces internes : elles changent sa forme, jamais son élan.
func _reflexes(dt: float, n: Vector3, mean: Vector3, sol: bool, poses: int) -> void:
	var v := mean.length() / dt; var ton := smoothstep(0.8, 4.0, v); if ton <= 0.0: return
	var debut := 1.0 - smoothstep(0.12, 0.45, t); var glisse := smoothstep(2.0, 6.0, float(poses)) * (1.0 - debut); var boule := (1.0 - glisse) * (1.0 - debut)
	for s in 2:
		var a: float = _alea[1 + s]; var b: float = _alea[3 + s]
		_vers(HIP + s, ANK + s, 0.84 * debut + (0.72 + 0.13 * a) * glisse + (0.62 + 0.08 * a) * boule, ton * (0.05 + 0.10 * debut))
		_vers(KNE + s, SHO + s, 0.88 * debut + (0.80 + 0.14 * b) * glisse + 0.62 * boule, ton * 0.04)
		_vers(SHO + s, WRI + s, 0.44 * debut + (0.42 + 0.08 * b) * glisse + 0.33 * boule, ton * 0.06)
		_vers(WRI + s, HEAD, 0.62 * debut + (0.52 + 0.16 * a) * glisse + 0.30 * boule, ton * 0.04)
	_vers(ANK, ANK_L, 0.30 * debut + (0.55 + 0.15 * _alea[5]) * glisse + 0.30 * boule, ton * 0.04); _vers(KNE, KNE_L, 0.24 * debut + 0.40 * glisse + 0.26 * boule, ton * 0.04)
	if glisse > 0.0 and sol and v > 2.5:            # il pivote sur la neige pour finir les pieds en bas, comme on l'apprend
		var bas := (p[ANK] + p[ANK_L] - p[SHO] - p[SHO_L]); bas -= n * bas.dot(n); var av := mean - n * mean.dot(n)
		if bas.length() > 0.2 and av.length() > 0.0001:
			var ang := bas.normalized().signed_angle_to(av.normalized(), n); var w := n * (clampf(ang, -1.2, 1.2) * lerpf(5.0, 12.0, _alea[0] * 0.5 + 0.5) * glisse * dt * dt)
			for i in COUNT: q[i] -= w.cross(p[i] - com)
		if _alea[5] > -0.25 and t < 1.6:      # deux fois sur trois, il roule sur le dos ou sur le côté au lieu de rester à plat ventre
			var tronc := (p[SHO] + p[SHO_L] - p[HIP] - p[HIP_L]).normalized(); var face := (p[HIP_L] - p[HIP]).cross(tronc).normalized(); var h := n - tronc * n.dot(tronc)
			if h.length() > 0.3:
				var a := face.signed_angle_to(h.normalized() , tronc); if absf(a) > 2.4: a = 2.4 * signf(_alea[1])      # à plat ventre, les deux côtés se valent
				var r := tronc * (clampf(a, -1.0, 1.0) * lerpf(20.0, 34.0, _alea[5]) * glisse * dt * dt)
				for i in COUNT: q[i] -= r.cross(p[i] - com)

func _vers(a: int, b: int, d: float, k: float) -> void:
	var e := p[b] - p[a]; var l := e.length(); if l < 0.001: return
	e *= clampf(l - d, -0.10, 0.10) * k / l / (INV[a] + INV[b]) * 0.10; p[a] += e * INV[a]; p[b] -= e * INV[b]

func step(dt: float, world: Skier = null) -> void:
	t += dt; _rest = 0; _dur = false
	_so = world.solids if world != null and world.solids != null and world.solids.near(com.x, com.z) else null
	for i in COUNT: prev[i] = p[i]
	var n := hf.normal(com.x, com.z, 1.2)
	var air := down == 0; var poses := down; down = 0; if world != null and world.mask != null: poudre = 1.0 - world.mask.piste(com.x, com.z)
	var mean := Vector3.ZERO; var wt := 0.0
	for i in COUNT: var m := 1.0 / INV[i]; mean += (p[i] - q[i]) * m; wt += m
	mean /= wt
	var calmer := 1.0 - exp(-dt * 2.2)                 # muscles : le corps résiste, il ne tournoie pas comme une toupie
	var pull := Vector3(0, -9.81 * dt * dt, 0) - (mean * (0.004 * mean.length()) if air else Vector3.ZERO)      # pesanteur, et l'air sur une longue chute dans le vide
	for i in COUNT:
		var d := (p[i] - q[i]).lerp(mean, calmer)
		var rel := d - mean; var l := rel.length()
		if l > 9.0 * dt: d = mean + rel * (9.0 * dt / l)
		q[i] = p[i]; p[i] += d + pull
	_reflexes(dt, n, mean, not air, poses); _fixations(n, dt); _mou = lerpf(0.90, 0.75, smoothstep(0.3, 1.2, vel.length()))
	for it in 7:
		for l in _links:
			var a: int = l[0]; var b: int = l[1]; var e := p[b] - p[a]; var d := e.length()
			var c := clampf(d, l[2], l[3])
			if d < 0.0001 or c == d: continue
			e *= (d - c) / d / (INV[a] + INV[b]); p[a] += e * INV[a]; p[b] -= e * INV[b]
		if it % 2 == 0: _joints()
		if it == 1 or it == 5: _epaisseurs()
		if it >= 4: _ground(n, dt, it == 6)
	for i in COUNT:
		if (p[i].y - _floor(p[i])) * n.y < RAD[i] + 0.03: down += 1
	if world != null: _solids(world, dt); down += _rest
	# frottement de la neige : le corps laboure et ralentit, un peu plus quand il va vite
	for i in COUNT:
		if (p[i].y - _floor(p[i])) * n.y < RAD[i] + 0.02:
			var v := p[i] - q[i]; var vt := v - n * v.dot(n); var l := vt.length()
			if l > 0.00001:
				var hard := maxf(0.0, -mean.dot(n) - 0.012) * 0.6
				q[i] += vt * minf(1.0, (lerpf(4.0 + 0.24 * l / dt, 5.0 + 0.4 * l / dt, poudre) * dt * dt + hard) / l)
	# le corps entier est freiné dès qu'il porte sur la neige (il s'y enfonce un peu), même si peu de points touchent
	var mt := mean - n * mean.dot(n); var ml := mt.length()
	if down > 1 and ml > 0.00001:
		var cut := mt * minf(1.0, minf(1.0, down / 5.0) * (lerpf(BRAKE[0], BRAKE[1], poudre) + lerpf(0.09, 0.18, poudre) * ml / dt + 6.0 * maxf(0.0, t - 0.9)) * dt * dt / ml)      # longue glissade sur une pente raide : il finit par s'agripper
		for i in COUNT: q[i] += cut
	var c2 := Vector3.ZERO; var v2 := Vector3.ZERO
	for i in COUNT: var m := 1.0 / INV[i]; c2 += p[i] * m; v2 += (p[i] - q[i]) * m
	var top := (mean + Vector3(0, -9.81 * dt * dt, 0)).length() + 0.02 * dt * dt; var v3 := v2 / wt      # seule la pesanteur accélère une chute : ni un mur, ni un toit, ni une articulation
	if v3.length() > top:
		var extra := v3 * (1.0 - top / v3.length()); v3 -= extra
		for i in COUNT: q[i] += extra
	if _dur:                                                          # contre un bord de toit ou de quai, l'élan ne se change pas en montée : à peine plus que la pente de ce qui le porte
		var h3 := Vector2(v3.x, v3.z); var u3 := h3.normalized() * 0.4; var o3 := c2 / wt; var a3 := _so.ground(o3.x - u3.x, o3.z - u3.y, o3.y + 0.45, false); var b3 := _so.ground(o3.x + u3.x, o3.z + u3.y, o3.y + 0.45, false)
		var most := maxf(mean.y, h3.length() * (clampf((b3[0] - a3[0]) / 0.8, 0.0, 0.3) if a3[1] > 0 and b3[1] > 0 else 0.0) + 1.5 * dt)
		if v3.y > most: var up := v3.y - most; v3.y = most; for i in COUNT: q[i].y += up
	com = c2 / wt; vel = v3 / dt
	calm = calm + dt if vel.length() < 1.3 and down > 2 else 0.0
	for f in free: if not f.is_empty(): _slide_ski(f, dt)

## genoux vers l'avant, coudes vers l'arrière
## articulations : ce qu'un vrai corps peut faire, pas plus. Les corrections sont rassemblées dans _d, puis rendues au corps entier : elles ne le poussent ni ne le font tourner.
var _d := PackedVector3Array()
func _joints() -> void:
	_d.resize(COUNT); _d.fill(Vector3.ZERO)
	var left := (p[HIP_L] - p[HIP]).normalized(); var up := p[SHO] + p[SHO_L] - p[HIP] - p[HIP_L]; var f := left.cross(up).normalized(); var droit := f.cross(left)
	for s in 2:
		var cote := 1.0 if s == 1 else -1.0; var hip := p[HIP + s]; var kne := p[KNE + s]; var ank := p[ANK + s]
		var av := left.cross(hip - ank); if av.length() < 0.05: av = f      # l'avant de cette jambe, où qu'elle soit levée
		av = av.normalized(); var kf := kne - (hip + ank) * 0.5
		var k := kf.dot(av)
		if k < 0.05: var c := av * (0.05 - k) * 0.5; _d[KNE + s] += c; _d[ANK + s] -= c * 0.7; _d[HIP + s] -= c * 0.25      # le genou ne plie que vers l'avant
		var cu := kne - hip; var phi := atan2(cu.dot(f), -cu.dot(droit)); if phi < -2.2: phi += TAU
		var h := clampf(phi - clampf(phi, -0.35, 2.1), -0.5, 0.5)
		if h != 0.0: var o := left * (h * 0.35); _d[KNE + s] += o.cross(cu); _d[ANK + s] += o.cross(ank - hip); _d[TIP + s] += o.cross(p[TIP + s] - hip); _d[TAIL + s] += o.cross(p[TAIL + s] - hip)      # hanche : 20° vers l'arrière, 120° vers l'avant
		var l := cu.dot(left) * cote; var lx := l - clampf(l, -0.16, 0.34)
		if lx != 0.0: _d[KNE + s] -= left * (cote * lx * 0.5); _d[ANK + s] -= left * (cote * lx * 0.3)      # ni grand écart, ni jambes croisées haut
		var ti := ank - kne; l = ti.dot(left); lx = l - clampf(l, -0.30, 0.30)
		if lx != 0.0: _d[ANK + s] -= left * lx * 0.35; _d[KNE + s] += left * lx * 0.25            # le tibia ne se couche pas de côté
		# la chaussure est rigide : pas de cheville tordue, et le pied regarde du côté du genou
		var pi := (p[TIP + s] - p[TAIL + s]).normalized(); var u := ank - p[TAIL + s]; u -= pi * u.dot(pi); var haut := u.length()
		if haut > 0.02:
			var w := pi.cross(u / haut); l = -ti.dot(w); lx = l - clampf(l, -0.10, 0.10)
			if absf(l) > 0.30 and free[s].is_empty(): _tord[s] += 1      # la jambe se tord sur le ski : la fixation va céder
			if lx != 0.0: _d[KNE + s] -= w * lx * 0.6; _d[ANK + s] += w * lx * 0.2; var r := w * (haut * lx * 1.3); _d[TIP + s] -= r; _d[TAIL + s] -= r
		var ax := ti.normalized(); var vers := kf + av * 0.06; vers -= ax * vers.dot(ax); var pied := pi - ax * pi.dot(ax)
		if vers.length() > 0.02 and pied.length() > 0.2:
			var a := vers.signed_angle_to(pied, ax); lx = clampf(a - clampf(a, -0.6, 0.6), -0.5, 0.5)
			if lx != 0.0:
				var t := ax * (-lx * 0.4); _d[TIP + s] += t.cross(p[TIP + s] - ank); _d[TAIL + s] += t.cross(p[TAIL + s] - ank); _d[KNE + s] += ax.cross(kf) * (lx * 0.4)
		var e := (p[ELB + s] - (p[SHO + s] + p[WRI + s]) * 0.5).dot(f)
		if e > -0.02: _d[ELB + s] -= f * (e + 0.02) * 0.5; _d[WRI + s] += f * (e + 0.02) * 0.4
		var b := (p[ELB + s] - p[SHO + s]).dot(f)
		if b < -0.15: _d[ELB + s] += f * (-0.15 - b) * 0.6; _d[WRI + s] += f * (-0.15 - b) * 0.4      # le coude ne passe pas dans le dos
	_rends()

## les corrections de _d, moins ce qu'elles donneraient d'élan et de rotation au corps entier ; une part est de la position pure, sans vitesse
func _rends() -> void:
	var net := Vector3.ZERO; var c := Vector3.ZERO; var mom := Vector3.ZERO; var ine := 0.0
	for i in COUNT: net += _d[i] / INV[i]; c += p[i] / INV[i]
	net /= _mass; c /= _mass
	for i in COUNT: var r := p[i] - c; mom += r.cross(_d[i] - net) / INV[i]; ine += r.length_squared() / INV[i] * 0.667
	var w := mom / maxf(ine, 0.01)
	for i in COUNT: var x := _d[i] - net - w.cross(p[i] - c); p[i] += x; q[i] += x * _mou

## le corps ne se traverse pas : bras, jambes, buste et tête ont une épaisseur. [points du premier membre, du second, épaisseur totale] ; quatre points : le milieu du buste
const BUSTE := [HIP, SHO, HIP_L, SHO_L]
const EPAIS := [
	[[ELB, WRI], BUSTE, 0.19], [[ELB_L, WRI_L], BUSTE, 0.19], [[KNE, ANK], BUSTE, 0.21], [[KNE_L, ANK_L], BUSTE, 0.21],
	[[ELB, WRI], [HIP, SHO], 0.155], [[ELB, WRI], [HIP_L, SHO_L], 0.155], [[ELB_L, WRI_L], [HIP, SHO], 0.155], [[ELB_L, WRI_L], [HIP_L, SHO_L], 0.155],
	[[KNE, ANK], [HIP, SHO], 0.17], [[KNE, ANK], [HIP_L, SHO_L], 0.17], [[KNE_L, ANK_L], [HIP, SHO], 0.17], [[KNE_L, ANK_L], [HIP_L, SHO_L], 0.17],
	[[KNE, ANK], [HIP_L, KNE_L], 0.15], [[KNE_L, ANK_L], [HIP, KNE], 0.15], [[KNE, ANK], [KNE_L, ANK_L], 0.13],
	[[ELB, WRI], [HIP, KNE], 0.13], [[ELB, WRI], [HIP_L, KNE_L], 0.13], [[ELB_L, WRI_L], [HIP, KNE], 0.13], [[ELB_L, WRI_L], [HIP_L, KNE_L], 0.13],
	[[ELB, WRI], [KNE, ANK], 0.11], [[ELB, WRI], [KNE_L, ANK_L], 0.11], [[ELB_L, WRI_L], [KNE, ANK], 0.11], [[ELB_L, WRI_L], [KNE_L, ANK_L], 0.11], [[ELB, WRI], [ELB_L, WRI_L], 0.10],
	[[ELB, WRI], [HEAD, HEAD], 0.18], [[ELB_L, WRI_L], [HEAD, HEAD], 0.18], [[KNE, ANK], [HEAD, HEAD], 0.20], [[KNE_L, ANK_L], [HEAD, HEAD], 0.20],
	[[TAIL, TIP], BUSTE, 0.18], [[TAIL_L, TIP_L], BUSTE, 0.18], [[TAIL, TIP], [HEAD, HEAD], 0.17], [[TAIL_L, TIP_L], [HEAD, HEAD], 0.17],      # le ski, ou la chaussure une fois le ski parti
	[[TAIL, TIP], [KNE_L, ANK_L], 0.10], [[TAIL_L, TIP_L], [KNE, ANK], 0.10], [[TAIL, TIP], [HIP_L, KNE_L], 0.12], [[TAIL_L, TIP_L], [HIP, KNE], 0.12]]
func _epaisseurs() -> void:
	for e in EPAIS:
		var a: int = e[0][0]; var b: int = e[0][1]; var o: Array = e[1]; var c: int = o[0]; var d: int = o[1]; var r: float = e[2]; var quatre := o.size() == 4
		var pa := p[a]; var pb := p[b]; if b == WRI or b == WRI_L: pb += (pb - pa) * 0.3      # la main prolonge l'avant-bras
		var pc := p[c]; var pd := p[d]; if quatre: pc = (pc + p[o[2]]) * 0.5; pd = (pd + p[o[3]]) * 0.5
		if (pa + pb - pc - pd).length() * 0.5 > r + 0.6: continue
		var x := Geometry3D.get_closest_points_between_segments(pa, pb, pc, pd); var n := x[1] - x[0]; var l := n.length()
		if l >= r or l < 0.0005: continue
		n /= l; var t := x[0].distance_to(p[a]) / maxf(0.001, pa.distance_to(p[b])); var u := x[1].distance_to(pc) / maxf(0.001, pc.distance_to(pd))
		var m := 0.5 if quatre else 1.0; var g := (r - l) / (INV[a] * (1.0 - t) * (1.0 - t) + INV[b] * t * t + (INV[c] * (1.0 - u) * (1.0 - u) + INV[d] * u * u) * m) * 0.7
		var w := [[a, -g * (1.0 - t)], [b, -g * t], [c, g * (1.0 - u) * m], [d, g * u * m]]
		if quatre: w.append([o[2], g * (1.0 - u) * m]); w.append([o[3], g * u * m])
		for y in w: var z: Vector3 = n * (y[1] * INV[y[0]]); p[y[0]] += z; q[y[0]] += z * _mou

## neige, paroi ou toit sous un point (les rochers sont traités en volume par _solids)
func _floor(v: Vector3) -> float:
	var g := hf.height(v.x, v.z)
	return g if _so == null else maxf(g, _so.ground(v.x, v.z, v.y + 0.45, false)[0])

func _ground(n: Vector3, dt: float, last: bool) -> void:
	for i in COUNT:
		var d := (p[i].y - _floor(p[i])) * n.y - RAD[i]
		if d < 0.0:
			if _so != null and p[i].y + RAD[i] > hf.height(p[i].x, p[i].z) + 0.5: _dur = true
			if last: thud = maxf(thud, -(p[i] - q[i]).dot(n) / dt if i < ELB else 0.0)
			var c := minf(-d, 0.12)                       # sous le bord d'un toit : on remonte peu à peu
			q[i] += n * maxf(0.0, c - maxf(0.0, -(p[i] - q[i]).dot(n)) - 0.015)      # remettre un point à la surface n'est pas de l'élan : sans ça, 60 cm de correction valent 250 km/h
			p[i] += n * c

## obstacles (tronc, rocher, mur) : le corps bute dessus, il ne rebondit pas comme un ressort
func _solids(world: Skier, dt: float) -> void:
	var arbres := []
	if world.forest != null: for i in world.forest.around(Vector2(com.x, com.z), 6.0): if Vector2(com.x - world.forest.xs[i], com.z - world.forest.zs[i]).length_squared() < 36.0: arbres.append(i)
	var wall: bool = _so != null or world.station != null and world.station.pylon(Vector2(com.x, com.z), 1.6).size() > 0      # chaque point bute sur le mur, sans attendre que le ventre soit dedans
	for i in TIP:
		if world.station != null: q[i] -= world.station.props.net_push(world, p[i], (p[i] - q[i]) / dt) * dt * dt
		var e := _bute(world, arbres, wall, p[i], RAD[i], i, dt)
		if e != Vector3.ZERO: _choc([i], e)
	for c in CHAIR:      # entre les articulations aussi il y a de la chair : sans cela un tronc passait entre les deux épaules
		var a := Vector3.ZERO
		for i in c[0]: a += p[i]
		var e := _bute(world, arbres, wall and _so == null, a / c[0].size(), c[1], -1)      # pas contre un bâtiment : deux parties du corps y étaient repoussées de deux côtés, il s'étirait
		if e != Vector3.ZERO: _choc(c[0], e)

## de combien un obstacle repousse une boule du corps ; i : articulation que le feuillage freine (-1 : aucune)
func _bute(world: Skier, arbres: Array, wall: bool, c: Vector3, rad: float, i: int, dt := 1.0 / 120.0) -> Vector3:
	var e := world.rocks.probe(c, rad) if world.rocks != null else Vector3.ZERO
	for a in arbres:      # le tronc arrête, le feuillage freine
		var t := world.forest.touche(a, c, false); if t.x <= 0.0: continue
		var o := Vector3(c.x - world.forest.xs[a], 0, c.z - world.forest.zs[a]); var l := o.length(); var r := t.x + rad
		if l < r and l > 0.001: e += o * ((r - l) / l)
		elif t.y > 0.0 and i >= 0: var v := p[i] - q[i]; q[i] += v * minf(0.3, t.y * (0.5 * dt + 0.17 * v.length()))
	if wall:
		var h := world.solids.wall(Vector2(c.x, c.z), rad, c.y - rad, c.y + rad)
		if h.size() > 0: e += Vector3(h[0].x - c.x, 0, h[0].y - c.z)
	return e

## choc sur un obstacle : la vitesse vers lui est perdue, et plus on le heurte fort, plus il accroche au passage
func _choc(qui: Array, e: Vector3) -> void:
	var m := e.length(); if m < 0.0001: return
	if e.y > 0.4 * m: _rest += 1
	var u := e / m; e = u * minf(m, 0.12)
	for i in qui:
		var v := p[i] - q[i]; var vn := minf(v.dot(u), 0.0); var vt := v - u * v.dot(u); var l := vt.length()
		p[i] += e; q[i] = p[i] - (v - u * vn * (1.1 if e.y > 0.4 * minf(m, 0.12) else 1.2) - vt * (minf(1.0, 0.03 + (0.3 if e.y > 0.4 * minf(m, 0.12) else ACCROCHE) * -vn / l) if l > 0.00001 else 0.0))
		if i < ELB: thud = maxf(thud, -vn * 120.0)

func _slide_ski(f: Array, dt: float) -> void:
	var v: Vector3 = f[1]; var x: Vector3 = f[0]; v.y -= 9.81 * dt; x += v * dt
	var g := hf.height(x.x, x.z)
	if x.y <= g:
		x.y = g; var n := hf.normal(x.x, x.z); v -= n * v.dot(n); var s := v.length(); v *= maxf(0.0, 1.0 - (4.5 + 0.5 * s) * dt / maxf(s, 0.01)); f[3] *= exp(-dt * 3.0); f[4] *= exp(-dt * 7.0)
	f[2] += f[3] * dt; f[0] = x; f[1] = v

## repère monde du ski s (0 droit, 1 gauche) : attaché à la chaussure
func ski(s: int, pts: Array[Vector3]) -> Transform3D:
	var f := (pts[TIP + s] - pts[TAIL + s]).normalized(); var u := pts[ANK + s] - pts[TAIL + s]; u = (u - f * u.dot(f)).normalized()
	var b := Basis(u.cross(f), u, f); return Transform3D(b, pts[ANK + s] - b * Vector3(0, 0.153, -0.045))

func free_ski(s: int) -> Transform3D:
	var x: Vector3 = free[s][0]; var n := hf.normal(x.x, x.z); var f := Vector3(sin(free[s][2]), 0, cos(free[s][2])); f = (f - n * f.dot(n)).normalized()
	return Transform3D(Basis(n.cross(f), n, f) * Basis(Vector3.BACK, free[s][4]), x + n * 0.015)

func points(u: float) -> Array[Vector3]:
	var o: Array[Vector3] = []
	for i in COUNT: o.append(prev[i].lerp(p[i], u))
	return o
