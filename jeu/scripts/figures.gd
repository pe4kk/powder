## Collection de figures (ce qu'il reste à réussir, le meilleur score, le nombre de fois) et points gardés d'une partie à l'autre, qui font monter de rang.
## Rien n'arrête la descente : une ligne en bas annonce les nouveautés.
class_name Figures
extends Node

const SAVE := "user://figures.json"
const LEVELS := ["Facile", "Moyen", "Difficile"]
const FAMILIES := ["Rotations", "Saltos", "Grabs", "En arrière", "Rails et box", "Montagne", "Toits et câbles"]
# rang, points à réunir, ce qu'il débloque (Monde.WEAR et SkierBody.LENS, à la même place). Rythme mesuré : un snowpark sans faute rapporte 8 000 à 10 000 points, une balade avec quelques figures 500 à 1 000 par minute
const RANKS := [["Débutant", 0, ""], ["Flocon", 2000, "tenue « Ardoise »"], ["Étoile de bronze", 12000, "masque « Cuivre »"], ["Étoile d'argent", 40000, "tenue « Bordeaux »"], ["Étoile d'or", 100000, "masque « Émeraude »"],
	["Chamois", 220000, "tenue « Chamois »"], ["Freerider", 450000, "tenue « Crépuscule »"], ["Pisteur", 850000, "tenue « Pisteur »"], ["Guide", 1500000, "masque « Opale »"], ["Légende des Arcs", 2500000, "tenue « Légende »"]]
# clef, famille, difficulté, nom, comment faire
const LIST := [
	["180", 0, 0, "180", "un demi-tour en l'air"], ["360", 0, 0, "360", "un tour complet"], ["360net", 0, 1, "360 posé net", "un tour, reçu bien dans l'axe"],
	["540", 0, 1, "540", "un tour et demi"], ["720", 0, 1, "720", "deux tours : il faut de la hauteur"], ["900", 0, 2, "900", "deux tours et demi, ou plus"],
	["front", 1, 0, "Frontflip", "↑ en l'air : salto avant"], ["back", 1, 0, "Backflip", "↓ en l'air : salto arrière"], ["salto180", 1, 1, "Salto 180", "un salto et un demi-tour"],
	["cork", 1, 1, "Cork 360", "salto et rotation en même temps"], ["cork720", 1, 2, "Cork 720", "un salto et deux tours"], ["dback", 1, 2, "Double backflip", "garder ↓ sur un très grand saut"], ["dfront", 1, 2, "Double frontflip", "garder ↑ sur un très grand saut"],
	["safety", 2, 0, "Safety", "Espace tenu en l'air"], ["mute", 2, 0, "Mute", "deuxième appui sur Espace, ou en tournant"], ["tail", 2, 1, "Tail", "troisième appui, ou deuxième en tournant"], ["truck", 2, 2, "Truck Driver", "quatrième appui dans le même saut"],
	["deuxgrabs", 2, 1, "Deux grabs", "deux grabs différents en un seul saut"], ["360grab", 2, 1, "360 + grab", "attraper le ski pendant le tour"], ["saltograb", 2, 1, "Salto + grab", "attraper le ski la tête en bas"], ["720grab", 2, 2, "720 + grab", "deux tours et un grab"],
	["sw", 3, 0, "Décollage en arrière", "sauter en skiant en arrière : au moins 5 m"], ["sw180", 3, 0, "Switch 180", "parti en arrière, reçu en avant"], ["sw360", 3, 1, "Switch 360", "parti et reçu en arrière"], ["sw540", 3, 2, "Switch 540", "un tour et demi, parti en arrière"], ["swsalto", 3, 2, "Switch salto", "un salto, parti en arrière"],
	["box", 4, 0, "50-50 sur box", "tout droit jusqu'au bout"], ["slidebox", 4, 0, "Slide sur box", "← ou → : skis en travers"], ["sliderail", 4, 0, "Slide sur rail", "sur la barre fine"], ["swap", 4, 1, "Swap", "changer de côté sur le rail"], ["swap2", 4, 2, "Double swap", "changer deux fois de côté"], ["in180", 4, 1, "180 in", "arriver sur le rail en tournant"], ["in270", 4, 2, "270 in", "trois quarts de tour, puis le rail"],
	["20m", 5, 0, "Saut de 20 m", "de la vitesse et une belle bosse"], ["35m", 5, 1, "Saut de 35 m", "schuss avant la lèvre"], ["50m", 5, 2, "Saut de 50 m", "là où la montagne plonge"], ["libre", 5, 1, "Figure en hors-piste", "sur un saut naturel, loin des pistes"],
	["sapins3", 5, 0, "3 sapins frôlés", "à la suite, sans tomber"], ["sapins8", 5, 2, "8 sapins frôlés", "à la suite, sans tomber"], ["bosses8", 5, 0, "8 virages dans les bosses", "tourner en rythme, sans s'arrêter"], ["bosses25", 5, 2, "25 virages dans les bosses", "une longue série en cadence"], ["cinq", 5, 2, "Cinq figures", "cinq figures différentes dans la même descente"],
	["Toit", 6, 0, "Toit", "se poser sur une maison, puis revenir sur la neige"], ["Toit à toit", 6, 2, "Toit à toit", "d'une maison à l'autre sans toucher la neige"], ["Gare", 6, 1, "Gare", "sur le toit d'une remontée"],
	["Câble", 6, 1, "Câble", "glisser sur le câble d'une remontée"], ["Siège", 6, 2, "Siège", "se poser sur un siège qui descend"], ["Télésiège", 6, 1, "Télésiège", "s'asseoir sur un siège qui monte"], ["Cabine", 6, 2, "Cabine", "se poser sur une cabine qui descend"]]
var done := {}                          # clef -> [nombre de fois, meilleur score]
var points := 0
var save := true
var _timer: Timer

func _init() -> void:
	if FileAccess.file_exists(SAVE):
		var j = JSON.parse_string(FileAccess.get_file_as_string(SAVE))
		if j is Dictionary:
			points = int(j.get("points", 0)); var f = j.get("figures", {})
			if f is Dictionary:
				for e in LIST: if f.get(e[0]) is Array and f[e[0]].size() == 2: done[e[0]] = [int(f[e[0]][0]), int(f[e[0]][1])]
	_timer = Timer.new(); _timer.one_shot = true; _timer.wait_time = 6.0; _timer.timeout.connect(flush); add_child(_timer)

func count(fam := -1) -> Vector2i:      # (réussies, en tout)
	var o := Vector2i.ZERO
	for e in LIST: if fam < 0 or e[1] == fam: o += Vector2i(1 if done.has(e[0]) else 0, 1)
	return o

## ce que débloque un rang ; rien pour une tenue tant qu'elles sont toutes libres
static func prize(i: int) -> String: return "" if Monde.FREE_WEAR and String(RANKS[i][2]).begins_with("tenue") else RANKS[i][2]

func rank() -> int:
	var i := RANKS.size() - 1
	while points < int(RANKS[i][1]): i -= 1
	return i

## ajoute des points ; rend le nouveau rang s'il vient d'être atteint, sinon -1
func gain(n: int) -> int:
	if n <= 0: return -1
	var before := rank(); points += n; _later(); return rank() if rank() > before else -1

## un saut vient de se poser ; pts = points gagnés, free = loin des pistes, kinds = figures différentes de la descente. Rend les noms des nouvelles
func jump(j: Dictionary, pts: int, free: bool, kinds: int) -> PackedStringArray:
	var k: Dictionary = j.get("trick", {}); var nm := str(k.get("name", "")); var deg := int(k.get("deg", 0)); var fl := int(k.get("flips", 0)); var back: bool = k.get("back", nm.contains("Backflip")); var sw: bool = k.get("switch", false); var d := float(j.get("d", 0.0))
	var g: Array = k.get("grabs", Skier.GRABS.filter(func(x): return nm.contains(x))); var got := []
	if fl == 0:
		if deg in [180, 360, 540, 720]: got.append(str(deg))
		elif deg >= 900: got.append("900")
		if deg == 360 and j.get("clean", false): got.append("360net")
	else:
		if fl == 1 and deg < 360: got.append("back" if back else "front")
		if fl == 1 and deg == 180: got.append("salto180")
		if deg >= 720: got.append("cork720")
		elif deg >= 360: got.append("cork")
		if fl >= 2 and (k.has("back") or deg < 360): got.append("dback" if back else "dfront")
	for e in [["Safety", "safety"], ["Mute", "mute"], ["Tail", "tail"], ["Truck Driver", "truck"]]: if g.has(e[0]): got.append(e[1])
	if g.size() >= 2: got.append("deuxgrabs")
	if not g.is_empty():
		if fl > 0: got.append("saltograb")
		elif deg >= 360: got.append("720grab" if deg >= 720 else "360grab")
	if sw and d >= 5.0:
		got.append("sw")
		if fl > 0: got.append("swsalto")
		elif deg in [180, 360, 540]: got.append("sw%d" % deg)
	for m in [20, 35, 50]: if d >= m: got.append("%dm" % m)
	if free and pts > 0: got.append("libre")
	if kinds >= 5: got.append("cinq")
	return _add(got, pts)

func rail(r: Dictionary, pts: int) -> PackedStringArray:
	var nm := str(r.get("name", "")); var got := []; var box := nm.contains("box")
	if nm.contains("50-50") and box: got.append("box")
	if nm.contains("Slide"): got.append("slidebox" if box else "sliderail")
	if nm.contains("swaps"): got.append("swap2")
	elif nm.contains("swap"): got.append("swap")
	if nm.contains(" in,"): got.append("in270" if int(nm.get_slice(" in,", 0)) >= 270 else "in180")
	if nm in ["Toit", "Toit à toit", "Gare", "Câble", "Siège", "Télésiège", "Cabine"]: got.append(nm)      # noms donnés par skier.gd (_leave, _sur_toit)
	if nm == "Toit à toit": got.append("Toit")
	return _add(got, pts)

func brushed(n: int, pts: int) -> PackedStringArray: return _add((["sapins3"] if n >= 3 else []) + (["sapins8"] if n >= 8 else []), pts)

func moguls(n: int, pts: int) -> PackedStringArray: return _add((["bosses8"] if n >= 8 else []) + (["bosses25"] if n >= 25 else []), pts)

func _add(got: Array, pts: int) -> PackedStringArray:
	var fresh := PackedStringArray()
	for e in LIST:
		if not e[0] in got: continue
		if not done.has(e[0]): fresh.append(e[3]); done[e[0]] = [0, 0]
		done[e[0]] = [done[e[0]][0] + 1, maxi(done[e[0]][1], pts)]
	if not got.is_empty(): _later()
	return fresh

## écrit au plus une fois toutes les six secondes, et en quittant
func _later() -> void:
	if save and is_inside_tree() and _timer.is_stopped(): _timer.start()
func flush() -> void:
	_timer.stop()
	if not save: return
	var f := FileAccess.open(SAVE + ".tmp", FileAccess.WRITE)
	if f: f.store_string(JSON.stringify({"points": points, "figures": done})); f.close(); DirAccess.rename_absolute(SAVE + ".tmp", SAVE)
func _exit_tree() -> void:
	if not _timer.is_stopped(): flush()

static func spaced(n: int) -> String:      # 12 500
	var t := str(n); var o := ""
	for i in t.length(): o += (" " if i > 0 and (t.length() - i) % 3 == 0 else "") + t[i]
	return o
