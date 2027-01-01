class_name PiloteBosses extends RefCounted
# pilote_bosses.gd : un bon skieur au clavier dans les bosses. Il regarde un peu plus d'une seconde devant lui et choisit gauche, droite ou rien pour passer entre les bosses (il contourne, il ne traverse pas).
# Le même sert à mesurer (bosses_ligne) et à filmer (vues, mode « bosses »).
var s: Skier; var hf: HeightField; var cap := 0.0; var org := Vector2.ZERO      # cap général de la descente et point de départ : il reste dans une bande de quelques mètres
var st := 0.0; var choix := 0.0; var age := 0.0; var vmax := 7.5; var bande := 5.0
func _init(sk: Skier, h: HeightField) -> void: s = sk; hf = h
func part(c: float) -> void: cap = c; org = Vector2(s.pos.x, s.pos.z); st = 0.0; choix = 0.0; age = 9.0
func _note(a: float, T: float, w: float) -> float:
	var p := Vector2(s.pos.x, s.pos.z); var v := maxf(3.5, s.speed()); var y := atan2(s.vel.x, s.vel.z) if s.speed() > 1.0 else s.yaw; var c := 0.0; var f := Vector2(sin(cap), cos(cap)); var g := Vector2(f.y, -f.x); var k := st; var y0 := wrapf(y - cap, -PI, PI)
	for i in 14:
		var t := i * 0.1; var q := a if t < T else -a; k = move_toward(k, q, 0.6); y -= k * w * 0.1; y = cap + clampf(wrapf(y - cap, -PI, PI), -1.15, 1.15); p += Vector2(sin(y), cos(y)) * v * 0.1
		var b := hf.bump(p.x, p.y); c += b * (1.3 - 0.04 * i); c += 0.02 * pow(absf((p - org).dot(g)) / bande, 4.0)
	c -= 0.10 * (p - Vector2(s.pos.x, s.pos.z)).dot(f) / v * 7.0 * 0.5
	return c + 0.25 * float(a != choix) * float(age < 0.35) + 0.12 * float(a == 0.0) + 0.3 * maxf(0.0, absf(y0) - 1.0) * float(signf(y0) == -a)
## touches voulues à cet instant : [gauche -1 .. droite 1, frein]
func touches(dt: float) -> Array:
	age += dt
	if age > 0.12 or choix == 0.0:
		var w := maxf(1.2, 2.9 - 0.09 * s.speed()); var m := 1e9; var mieux := 0.0
		for a in [-1.0, 1.0, 0.0]:
			for T in ([0.3, 0.55, 0.8, 1.1] if a != 0.0 else [2.0]):
				var n := _note(a, T, w); if n < m: m = n; mieux = a
		if mieux != choix: choix = mieux; age = 0.0
	return [choix, clampf((s.speed() - vmax) / 2.0, 0.0, 1.0)]
