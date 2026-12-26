## Ce qui rend le skieur vivant : le poids et le retard du corps. La physique donne ses accélérations, et le buste, les bras, les jambes et la tête
## y répondent chacun à leur vitesse, par de petits ressorts ; rien ici ne change la glisse. SkierBody.pose() lit ces valeurs ; à zéro (outils, autres skieurs), la pose reste celle d'avant.
class_name Vivant
extends RefCounted

var k := 0.0                                                   # 1 : la couche est active
var buste := Vector2.ZERO                                      # bascule du buste : avant (x), vers la gauche (y), en radians
var mains: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]       # retard des mains (repère du skieur, m)
var jambes := 0.0                                              # flexion en plus : creux, compressions
var pied := [0.0, 0.0]                                         # hauteur de chaque ski au-dessus du plan des skis
var avance := [0.0, 0.0]                                       # chaque pied glisse un peu devant ou derrière l'autre
var charge := 0.0                                              # virage tenu : il s'enfonce peu à peu dans la courbe
var regard := 0.0                                              # tête tournée vers là où il va
var hoche := 0.0
var garde := [0.0, 0.0]                                        # avant-bras levé devant le visage, dans les branches
var ecarte := 0.0                                              # buste détourné du tronc (+ vers la gauche)
var roule := 0.0                                               # déséquilibre : le buste part d'un côté, les bras rattrapent de l'autre
var tord := 0.0                                                # buste tordu par un choc de côté : l'épaule touchée reste en arrière
var vol := 0.0                                                  # en l'air, sans figure : bras ouverts qui cherchent l'équilibre
var souffle := 0.0                                             # respiration, à l'arrêt surtout
var expire := 0.0                                              # il souffle : 0..1, pour la buée (buee.gd)
var effort := 0.0                                              # essoufflement : monte avec la vitesse et les virages, retombe en une douzaine de secondes
var _ps := 0.0
var hanche := 0.0                                              # appui qui passe d'une jambe à l'autre

var _v0 := Vector3.INF; var _vb := Vector2.ZERO; var _vm: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]; var _vj := 0.0; var _vt := 0.0; var _t := 0.0; var _d := 0.0; var _cap := 0.0; var _haut := false; var _gl := 0.0

func remet() -> void:
	buste = Vector2.ZERO; jambes = 0.0; charge = 0.0; garde = [0.0, 0.0]; ecarte = 0.0; roule = 0.0; vol = 0.0; tord = 0.0; _vt = 0.0; pied = [0.0, 0.0]; _v0 = Vector3.INF; _vb = Vector2.ZERO; _vj = 0.0; _haut = false
	for s in 2: mains[s] = Vector3.ZERO; _vm[s] = Vector3.ZERO

## bruit doux et sans fin, entre -1 et 1
static func onde(t: float, n: float) -> float: return (sin(t + n) + 0.6 * sin(t * 1.73 + n * 2.3) + 0.35 * sin(t * 3.1 + n * 4.1)) / 1.95

func frame(dt: float, s: Skier, T: Transform3D, lean: float, forest: Forest, core: HeightField) -> void:
	if dt >= 0.99 or s.doll != null or not s.assis.is_empty(): remet(); k = 0.0 if s.doll != null or not s.assis.is_empty() else 1.0; return
	k = move_toward(k, 1.0, dt * 3.0); dt = minf(dt, 0.05); _t += dt; var v := s.speed(); _d += v * dt; var sol: bool = s.grounded and not s.riding; var inv := T.basis.inverse()
	# ---- inertie : à chaque changement de vitesse, le haut du corps continue un peu tout droit
	var dv := inv * (s.vel - _v0) if _v0 != Vector3.INF else Vector3.ZERO; _v0 = s.vel
	if s.riding: dv *= 0.4
	if not s.grounded: dv.y = 0.0                             # en l'air, rien ne le pousse vers le haut ni vers le bas
	dv = Vector3(clampf(dv.x, -4.0, 4.0), clampf(dv.y, -2.0, 9.0), clampf(dv.z, -5.0, 5.0))
	_vb += Vector2(-dv.z * 0.30 + dv.y * 0.10, -dv.x * 0.10)
	_vj += dv.y * (0.9 if _haut and sol else 0.5); _haut = sol
	for i in 2: _vm[i] += Vector3(-dv.x * 0.30, -dv.y * 0.34, -dv.z * 0.42)
	# ---- choc de côté (tronc frôlé, mur, autre skieur) : l'épaule touchée est retenue, le buste tourne autour et le bras part en arrière, l'autre s'ouvre pour l'équilibre
	if s.heurt != Vector3.ZERO:
		var h := inv * s.heurt; s.heurt = Vector3.ZERO; var f := clampf(Vector2(h.x, h.z).length() / 3.8, 0.0, 1.0); var c := 0 if h.x > 0.0 else 1; var sg := signf(h.x); var lat := clampf(absf(h.x) / 2.0, 0.0, 1.0)
		_vt -= sg * f * lat * 9.0; _vb += Vector2(1.6 * f * (1.0 - lat), 4.0 * sg * f * lat); _vj += 1.6 * f
		_vm[c] += Vector3(sg * 1.2, 0.8, -3.4) * f; _vm[1 - c] += Vector3(sg * 1.6, 2.0, 0.4) * f
	# ---- la neige n'est jamais lisse : tremblement des jambes, plus fort en dérapage
	var gr := smoothstep(5.0, 25.0, v) * (0.35 + 0.9 * s.skid + 0.25 * absf(s.lean)) * float(sol)
	_vj += onde(_d * 2.6, 0.0) * gr * 9.0 * dt; _vb.x += onde(_d * 1.7, 3.0) * gr * 2.2 * dt; _vb.y += onde(_d * 1.3, 5.0) * gr * 2.6 * dt
	for i in 2: _vm[i] += Vector3(onde(_d * 1.1, 7.0 + i * 9.0), onde(_d * 1.9, 2.0 + i * 5.0), onde(_d * 0.9, 4.0 + i * 3.0)) * gr * 1.3 * dt
	# ---- en l'air : il ramène les jambes sous lui, puis les tend vers la neige qui arrive
	var libre := float(not s.grounded and not s.riding) * (1.0 - clampf(absf(s.spin_v) / 3.0 + absf(s.flip) * 2.0 + s.grab, 0.0, 1.0)); vol = lerpf(vol, libre, 1.0 - exp(-dt * 7.0))
	var but := (0.26 * smoothstep(0.30, 0.65, s.eta) - 0.24 * (1.0 - smoothstep(0.08, 0.35, s.eta))) * vol * (1.0 - s.tuck)      # en schuss il est déjà replié
	for i in 2: _vm[i] += Vector3(onde(_t * 5.1, i * 13.0) * 1.6, onde(_t * 4.3, 3.0 + i * 7.0) * 2.4, onde(_t * 3.7, 8.0 + i * 5.0) * 1.4) * vol * dt
	for n in 3:
		var h := dt / 3.0
		_vb += (-buste * 60.0 - _vb * 7.5) * h; buste += _vb * h; _vt += (-tord * 70.0 - _vt * 8.0) * h; tord += _vt * h
		_vj += ((but - jambes) * 130.0 - _vj * 13.0) * h; jambes += _vj * h
		for i in 2: _vm[i] += (-mains[i] * 78.0 - _vm[i] * 7.8) * h; mains[i] += _vm[i] * h
	tord = clampf(tord, -0.75, 0.75); buste = buste.clamp(Vector2(-0.22, -0.30), Vector2(0.42, 0.30)); jambes = clampf(jambes, -0.22, 0.5)
	for i in 2: mains[i] = mains[i].limit_length(0.20)
	# ---- virage : il s'enfonce dans la courbe et regarde déjà la suite
	charge = lerpf(charge, clampf(absf(lean) * 1.5, 0.0, 1.0) * float(sol), 1.0 - exp(-dt * 1.3))
	var c := atan2(s.vel.x, s.vel.z); var om := wrapf(c - _cap, -PI, PI) / dt if v > 2.0 else 0.0; _cap = c
	var voir := clampf(clampf(om, -2.0, 2.0) * 0.26, -0.5, 0.5) * float(sol)
	if v < 1.5: voir = 0.55 * signf(sin(_t * 0.45)) * smoothstep(0.25, 0.7, absf(sin(_t * 0.45)))      # à l'arrêt, il regarde autour de lui
	regard = lerpf(regard, voir + 0.05 * onde(_t * 0.9, 1.0), 1.0 - exp(-dt * (4.5 if v > 1.5 else 3.0))); hoche = 0.05 * onde(_t * 0.7, 6.0) + 0.10 * charge
	var ef := clampf(smoothstep(6.0, 24.0, v) * (0.55 + 0.6 * absf(s.lean)) * float(s.assis.is_empty()), 0.0, 1.0); effort = lerpf(effort, ef, 1.0 - exp(-dt / (6.0 if ef > effort else 12.0)))
	_ps += dt * (1.9 + 1.3 * effort); souffle = sin(_ps) * (1.0 - 0.75 * smoothstep(0.0, 8.0, v)) * (1.0 + 0.5 * effort); expire = smoothstep(0.15, 0.85, -cos(_ps)); hanche = 0.022 * onde(_t * 0.6, 2.0) * (1.0 - smoothstep(1.0, 6.0, v))
	# ---- chaque ski suit sa propre neige
	for i in 2:
		var h := 0.0
		if sol and v > 0.5:
			var q := T * Vector3(-0.13 if i == 0 else 0.13, 0.0, 0.1); h = clampf(core.height(q.x, q.z) - (T.origin.y + (q.y - T.origin.y)), -0.10, 0.10) + onde(_d * 2.1, i * 11.0) * 0.006 * gr
		pied[i] = lerpf(pied[i], h, 1.0 - exp(-dt * 28.0)); avance[i] = (0.030 * onde(_d * 0.13 + _t * 0.35, i * 17.0) + 0.02 * onde(_d * 0.5, i * 8.0) * gr + 0.05 * vol * onde(_t * 2.6, i * 5.0)) * smoothstep(0.5, 4.0, v)
	# ---- branches : il les voit venir et lève l'avant-bras de ce côté
	var g := [0.0, 0.0]; var loin := 0.0
	if forest != null and s.crash_t <= 0.0 and v > 2.5:
		for i in forest.around(Vector2(s.pos.x, s.pos.z), 9.0):
			var o := Vector3(forest.xs[i] - s.pos.x, 0.0, forest.zs[i] - s.pos.z); var b := inv * o
			if b.z < -1.2 or o.length() > 8.5: continue
			var f := maxf(s.feuilles if o.length() < 4.0 else 0.0, maxf(forest.touche(i, s.pos + s.vel * 0.16).y, forest.touche(i, s.pos + s.vel * 0.30).y)); if f <= 0.02: continue
			var w := smoothstep(0.02, 0.16, f); var gauche := b.x > 0.0; g[1 if gauche else 0] = maxf(g[1 if gauche else 0], w); g[0 if gauche else 1] = maxf(g[0 if gauche else 1], w * smoothstep(0.18, 0.45, f) * 0.85); loin += -signf(b.x) * w
	for i in 2: garde[i] = move_toward(garde[i], g[i], dt * (6.5 if g[i] > garde[i] else 2.4))
	ecarte = lerpf(ecarte, clampf(loin, -1.0, 1.0), 1.0 - exp(-dt * 7.0))
	# ---- déséquilibre : un côté part, puis l'autre ; jamais deux fois pareil
	roule = lerpf(roule, onde(_t * 5.2, 9.0) * clampf(s.wobble, 0.0, 1.0) * float(sol or s.riding), 1.0 - exp(-dt * 12.0))
