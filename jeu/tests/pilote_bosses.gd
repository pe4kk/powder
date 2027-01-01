class_name PiloteBosses extends RefCounted
# pilote_bosses.gd : un bon skieur au clavier dans les bosses. Il regarde un peu plus d'une seconde devant lui et choisit gauche, droite ou rien pour passer entre les bosses (il contourne, il ne traverse pas).
# Le même sert à mesurer (bosses_ligne) et à filmer (vues, mode « bosses »).
var s: Skier; var hf: HeightField; var cap := 0.0; var org := Vector2.ZERO      # cap général de la descente et point de départ : il reste dans une bande de quelques mètres
var st := 0.0; var choix := 0.0; var age := 0.0; var vmax := 7.5; var bande := 5.0
func _init(sk: Skier, h: HeightField) -> void: s = sk; hf = h
func part(c: float) -> void: cap = c; org = Vector2(s.pos.x, s.pos.z); st = 0.0; choix = 0.0; age = 9.0
## ce que coûte un changement de côté dans T secondes : la neige haute traversée, et l'écart à sa bande
func _note(T: float, w: float) -> float:
	var p := Vector2(s.pos.x, s.pos.z); var v := maxf(3.5, s.speed()); var y := wrapf((atan2(s.vel.x, s.vel.z) if s.speed() > 1.0 else s.yaw) - cap, -PI, PI); var c := 0.0; var g := Vector2(cos(cap), -sin(cap)); var k := st
	for i in 13:
		k = move_toward(k, choix if i * 0.1 < T else -choix, 0.6); y = clampf(y - k * w * 0.1, -0.85, 0.85); p += Vector2(sin(y + cap), cos(y + cap)) * v * 0.1
		c += hf.bump(p.x, p.y) * (1.3 - 0.04 * i) + 0.10 * pow(absf((p - org).dot(g)) / bande, 2.0)
	return c
## touches voulues à cet instant : [gauche -1 .. droite 1, frein]. Un virage après l'autre, comme en vrai ; il choisit seulement le moment de changer de côté
func touches(dt: float) -> Array:
	age += dt; var e := wrapf(s.yaw - cap, -PI, PI)
	if choix == 0.0: choix = 1.0
	if age > 0.55 and age < 1.15:
		var w := maxf(1.0, 2.4 - 0.08 * s.speed()); var m := 1e9; var mieux := 0.0
		for T in [0.0, 0.1, 0.2, 0.3, 0.4, 0.5]:
			var n := _note(T, w) + 0.25 * absf(age + T - 0.85); if n < m: m = n; mieux = T
		if mieux == 0.0: choix = -choix; age = 0.0
	elif age >= 1.15: choix = -choix; age = 0.0
	if e * -choix > 0.85 and age > 0.35: choix = -choix; age = 0.0      # assez en travers
	return [choix, clampf((s.speed() - vmax) / 2.0, 0.0, 1.0)]
