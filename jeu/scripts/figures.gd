## Collection de figures, exploits à part (ce qu'il reste à réussir, le meilleur score, le nombre de fois) et points gardés d'une partie à l'autre, qui font monter de rang.
## Rien n'arrête la descente : une ligne en bas annonce les nouveautés.
class_name Figures
extends Node

const SAVE := "user://figures.json"
const LEVELS := ["Facile", "Moyen", "Difficile", "Expert", "Extrême", "Légendaire"]
const FAMILIES := ["Rotations", "Saltos", "Corks", "Grabs", "En arrière", "Rails et box", "Misty et Rodeo", "Rewind et Late"]
const EXPLOIT_FAMILIES := ["Grands sauts", "Montagne", "Snowpark", "Toits", "Remontées", "Enchaînements"]
# rang, points à réunir, ce qu'il débloque (Monde.WEAR, à la même place). Rythme mesuré : un snowpark sans faute rapporte 8 000 à 10 000 points, une balade avec quelques figures 500 à 1 000 par minute
const RANKS := [["Débutant", 0, ""], ["Flocon", 2000, "tenue « Ardoise »"], ["Étoile de bronze", 12000, ""], ["Étoile d'argent", 40000, "tenue « Bordeaux »"], ["Étoile d'or", 100000, ""],
	["Chamois", 220000, "tenue « Chamois »"], ["Freerider", 450000, "tenue « Crépuscule »"], ["Pisteur", 850000, "tenue « Pisteur »"], ["Guide", 1500000, ""], ["Légende des Arcs", 2500000, "tenue « Légende »"],
	["Légende de Tarentaise", 4000000, ""], ["Légende de Savoie", 6500000, ""], ["Légende des Alpes", 10000000, ""], ["Aiguille Rouge", 15000000, ""], ["Mont Pourri", 22000000, ""], ["Grande Casse", 32000000, ""],
	["Mont Blanc", 45000000, ""], ["Everest", 60000000, ""], ["Yéti", 80000000, ""], ["Mythe des neiges", 100000000, ""]]      # ajouter seulement à la fin : les tenues retiennent le numéro du rang
# clef, famille, difficulté, nom, comment faire. Chaque figure en l'air a été posée par un robot : tests/figures_dures.gd (cinq saltos et plus : figures_geantes.gd)
const LIST := [
	["180", 0, 0, "180", "un demi-tour en l'air"], ["360", 0, 0, "360", "un tour complet"], ["360net", 0, 1, "360 posé net", "un tour, reçu bien dans l'axe"],
	["540", 0, 1, "540", "un tour et demi"], ["720", 0, 1, "720", "deux tours : il faut de la hauteur"], ["900", 0, 2, "900", "deux tours et demi"], ["1080", 0, 2, "1080", "trois tours"],
	["1260", 0, 3, "1260", "trois tours et demi : tenir un grab fait tourner plus vite"], ["1440", 0, 3, "1440", "quatre tours, ramassé sur le grab"], ["1620", 0, 3, "1620", "quatre tours et demi"], ["1800", 0, 4, "1800", "cinq tours : une très haute barre"],
	["1980", 0, 4, "1980", "cinq tours et demi"], ["2160", 0, 4, "2160", "six tours : la plus grande falaise du domaine"], ["2340", 0, 4, "2340", "six tours et demi"], ["2520", 0, 4, "2520", "sept tours"], ["2700", 0, 4, "2700", "sept tours et demi"], ["2880", 0, 5, "2880", "huit tours : arriver avec tout son Flow"],
	["front", 1, 0, "Frontflip", "↑ en l'air : salto avant"], ["back", 1, 0, "Backflip", "↓ en l'air : salto arrière"], ["salto180", 1, 1, "Salto 180", "un salto et un demi-tour"],
	["dback", 1, 2, "Double backflip", "garder ↓ sur un très grand saut, et lâcher avant la fin du tour"], ["dfront", 1, 2, "Double frontflip", "garder ↑ sur un très grand saut, et lâcher avant la fin du tour"],
	["tback", 1, 3, "Triple backflip", "garder ↓, et un grab dès le deuxième salto"], ["tfront", 1, 3, "Triple frontflip", "garder ↑, et un grab dès le deuxième salto"], ["qback", 1, 4, "Quad backflip", "quatre saltos arrière"], ["qfront", 1, 4, "Quad frontflip", "quatre saltos avant"], ["cinqback", 1, 4, "Quintuple backflip", "cinq saltos arrière"],
	["cork", 2, 1, "Cork 360", "salto et rotation en même temps"], ["cork540", 2, 1, "Cork 540", "un salto et un tour et demi"], ["cork720", 2, 2, "Cork 720", "un salto et deux tours"], ["cork900", 2, 2, "Cork 900", "un salto et deux tours et demi"], ["cork1080", 2, 3, "Cork 1080", "un salto et trois tours"],
	["dcork720", 2, 2, "Double Cork 720", "deux saltos et deux tours"], ["dcork900", 2, 3, "Double Cork 900", "deux saltos et deux tours et demi"], ["dcork1080", 2, 3, "Double Cork 1080", "deux saltos et trois tours"], ["dcork1260", 2, 3, "Double Cork 1260", "deux saltos et trois tours et demi"], ["dcork1440", 2, 4, "Double Cork 1440", "deux saltos et quatre tours"],
	["tcork1080", 2, 4, "Triple Cork 1080", "trois saltos et trois tours"], ["tcork1440", 2, 4, "Triple Cork 1440", "trois saltos et quatre tours"], ["tcork1620", 2, 4, "Triple Cork 1620", "trois saltos et quatre tours et demi"], ["qcork1440", 2, 5, "Quad Cork 1440", "quatre saltos et quatre tours"], ["qcork1800", 2, 5, "Quad Cork 1800", "quatre saltos et cinq tours"],
	["x5cork", 2, 5, "Quintuple Cork", "cinq saltos et au moins un tour"], ["x6cork", 2, 5, "Sextuple Cork", "six saltos et au moins un tour : la plus grande falaise du domaine"], ["x7cork", 2, 5, "Septuple Cork", "sept saltos et au moins un tour : arriver avec beaucoup de Flow"], ["x8cork", 2, 5, "Octuple Cork", "huit saltos et au moins un tour : Flow énorme et immense falaise"],
	["safety", 3, 0, "Safety", "Espace tenu en l'air"], ["mute", 3, 0, "Mute", "deuxième appui sur Espace, ou en tournant"], ["tail", 3, 1, "Tail", "troisième appui, ou deuxième en tournant"], ["truck", 3, 2, "Truck Driver", "quatrième appui dans le même saut"], ["japan", 3, 0, "Japan", "V tenu en l'air"], ["nose", 3, 1, "Nose", "deuxième appui sur V"], ["blunt", 3, 2, "Blunt", "troisième appui sur V"], ["octo", 3, 3, "Octograb", "quatrième appui sur V dans le même saut"],
	["deuxgrabs", 3, 1, "Deux grabs", "deux grabs différents en un seul saut"], ["troisgrabs", 3, 2, "Trois grabs", "trois grabs différents en un seul saut"], ["cinqgrabs", 3, 4, "Cinq grabs", "cinq grabs différents en un seul saut : Espace et V"], ["360grab", 3, 1, "360 + grab", "attraper le ski pendant le tour"], ["saltograb", 3, 1, "Salto + grab", "attraper le ski la tête en bas"], ["720grab", 3, 2, "720 + grab", "deux tours et un grab"],
	["1080deux", 3, 3, "1080 + deux grabs", "trois tours et deux grabs différents"], ["1440deux", 3, 4, "1440 + deux grabs", "quatre tours et deux grabs différents"], ["dcorkdeux", 3, 3, "Double Cork + deux grabs", "deux saltos, au moins deux tours, deux grabs"], ["tcorkgrab", 3, 4, "Triple Cork + grab", "trois saltos, au moins trois tours, un grab"],
	["sw", 4, 0, "Décollage en arrière", "sauter en skiant en arrière : au moins 5 m"], ["sw180", 4, 0, "Switch 180", "parti en arrière, reçu en avant"], ["sw360", 4, 1, "Switch 360", "parti et reçu en arrière"], ["sw540", 4, 2, "Switch 540", "un tour et demi, parti en arrière"], ["swsalto", 4, 2, "Switch salto", "un salto, parti en arrière"],
	["sw720", 4, 2, "Switch 720", "deux tours, parti et reçu en arrière"], ["sw900", 4, 3, "Switch 900", "deux tours et demi, parti en arrière"], ["sw1260", 4, 3, "Switch 1260", "trois tours et demi, parti en arrière"], ["sw1620", 4, 4, "Switch 1620", "quatre tours et demi, parti en arrière"],
	["swcork720", 4, 3, "Switch Cork 720", "un salto et deux tours, parti en arrière"], ["swdcork1080", 4, 4, "Switch Double Cork 1080", "deux saltos et trois tours, parti en arrière"], ["swtcork1440", 4, 5, "Switch Triple Cork 1440", "trois saltos et quatre tours, parti en arrière"],
	["box", 5, 0, "50-50 sur box", "tout droit jusqu'au bout"], ["slidebox", 5, 0, "Slide sur box", "← ou → : skis en travers"], ["sliderail", 5, 0, "Slide sur rail", "sur la barre fine"], ["swap", 5, 1, "Swap", "changer de côté sur le rail"], ["swap2", 5, 2, "Double swap", "changer deux fois de côté"], ["swap3", 5, 3, "Triple swap", "changer trois fois de côté"], ["swrail", 5, 1, "Rail en arrière", "monter sur un rail ou un box en arrière"],
	["in180", 5, 1, "180 in", "arriver sur le rail en tournant"], ["in270", 5, 2, "270 in", "trois quarts de tour, puis le rail"], ["in450", 5, 3, "450 in", "un tour et quart, puis le rail"], 
	["out270", 5, 2, "270 out", "sauter du rail skis en travers, trois quarts de tour"], ["out450", 5, 3, "450 out", "sauter du rail skis en travers, un tour et quart"], ["saltout", 5, 3, "Salto out", "un salto en sautant d'un rail ou d'un box"],
	["misty360", 6, 1, "Misty 360", "salto avant (↑) et un tour en même temps"], ["misty540", 6, 1, "Misty 540", "salto avant et un tour et demi"], ["misty720", 6, 2, "Misty 720", "salto avant et deux tours"], ["misty900", 6, 2, "Misty 900", "salto avant et deux tours et demi"], ["misty1080", 6, 3, "Misty 1080", "salto avant et trois tours"],
	["dmisty720", 6, 3, "Double Misty 720", "deux saltos avant et deux tours"], ["dmisty1080", 6, 3, "Double Misty 1080", "deux saltos avant et trois tours"], ["tmisty1080", 6, 4, "Triple Misty 1080", "trois saltos avant et trois tours"], ["tmisty1440", 6, 4, "Triple Misty 1440", "trois saltos avant et quatre tours"],
	["rodeo360", 6, 1, "Rodeo 360", "salto arrière d'abord, la vrille une fois la tête en bas"], ["rodeo540", 6, 2, "Rodeo 540", "salto arrière d'abord, puis un tour et demi"], ["rodeo720", 6, 3, "Rodeo 720", "salto arrière d'abord, puis deux tours"], ["drodeo720", 6, 3, "Double Rodeo 720", "deux saltos, la vrille lancée la tête en bas"], ["drodeo1080", 6, 4, "Double Rodeo 1080", "deux saltos et trois tours, la vrille lancée la tête en bas"],
	["rewind360", 7, 1, "Rewind 360", "un demi-tour d'un côté, puis un demi-tour de l'autre"], ["rewind540", 7, 2, "Rewind 540", "tourner d'un côté, repartir de l'autre : un tour et demi en tout"], ["rewind720", 7, 2, "Rewind 720", "un tour d'un côté, un tour de l'autre"], ["rewind1080", 7, 3, "Rewind 1080", "trois tours en tout, en changeant de sens"], ["rewind1440", 7, 4, "Rewind 1440", "quatre tours en tout, en changeant de sens"], ["rewindsalto", 7, 3, "Rewind en salto", "changer de sens de vrille pendant un salto"],
	["late360", 7, 1, "Late 360", "ne rien faire pendant la moitié du saut, puis un tour"], ["late720", 7, 3, "Late 720", "ne rien faire pendant la moitié du saut, puis deux tours"], ["lateback", 7, 2, "Late Backflip", "attendre la moitié du saut, puis ↓"], ["latefront", 7, 2, "Late Frontflip", "attendre la moitié du saut, puis ↑"], ["latecork", 7, 3, "Late en vrille", "attendre la moitié du saut, puis salto et vrille ensemble"], ["latedouble", 7, 4, "Late double", "attendre la moitié du saut, puis deux saltos"]]
# ce qui n'est pas une figure : compté à part, page « Exploits » du carnet ; la règle est écrite en entier
const EXPLOITS := [
	["20m", 0, 0, "Saut de 20 m", "un vol d'au moins 20 m, reçu debout"], ["35m", 0, 1, "Saut de 35 m", "un vol d'au moins 35 m, reçu debout"], ["50m", 0, 2, "Saut de 50 m", "un vol d'au moins 50 m, reçu debout"], ["70m", 0, 3, "Saut de 70 m", "un vol d'au moins 70 m, reçu debout"],
	["air2", 0, 1, "Deux secondes en l'air", "rester 2 s en l'air, reçu debout"], ["air3", 0, 2, "Trois secondes en l'air", "rester 3 s en l'air, reçu debout"], ["air4", 0, 4, "Quatre secondes en l'air", "rester 4 s en l'air, reçu debout"],
	["libre", 1, 1, "Figure en hors-piste", "une figure posée hors des pistes, sur un vol d'au moins 10 m"], ["cinq", 1, 2, "Cinq figures", "cinq figures différentes dans la même descente"], ["kl140", 1, 1, "140 km/h au radar", "Kilomètre Lancé : bien groupé, du haut du mur jusqu'aux lignes rouges"], ["kl170", 1, 3, "170 km/h au radar", "Kilomètre Lancé : y arriver avec le Flow de plusieurs figures"],
	["sapins3", 1, 0, "3 sapins frôlés", "3 troncs à moins de 1,5 m, à plus de 30 km/h, 3 s au plus entre deux"], ["sapins8", 1, 2, "8 sapins frôlés", "8 troncs à la suite, même règle"], ["bosses8", 1, 0, "8 virages dans les bosses", "8 virages de suite, 2 s au plus entre deux, sans tomber"], ["bosses25", 1, 2, "25 virages dans les bosses", "25 virages de suite, même règle"],
	["Rouleaux", 2, 0, "Les Rouleaux", "ligne bleue : décoller d'un rouleau et voler 8 m"], ["Baleine", 2, 1, "La Baleine", "ligne bleue : une figure en décollant de son dos"], ["Hip", 2, 1, "Le Hip", "ligne rouge : une figure en décollant de sa lèvre"], ["Dôme", 2, 0, "Le Dôme", "ligne rouge : glisser au moins 10 m sur la box bombée"], ["Step-up", 2, 1, "Le Step-up", "ligne noire : une figure en décollant de sa lèvre"], ["Spine", 2, 2, "La Spine", "ligne noire : une figure en décollant de sa lèvre"],
	["parc3000", 2, 1, "3 000 points au snowpark", "3 000 points en un seul passage, de l'entrée à la sortie"], ["parc8000", 2, 3, "8 000 points au snowpark", "8 000 points en un seul passage"],
	["Toit", 3, 0, "Toit", "glisser 2,5 m sur le toit d'une maison, puis revenir sur la neige"], ["Toit à toit", 3, 2, "Toit à toit", "deux toits ou plus d'affilée, sans toucher la neige"], ["Gare", 3, 1, "Gare", "glisser 2,5 m sur le toit d'une remontée, puis revenir sur la neige"],
	["Câble", 4, 1, "Câble", "glisser au moins 2,5 m sur le câble d'une remontée"], ["Siège", 4, 2, "Siège", "se poser sur un siège qui descend, et y rester 2,5 m"], ["Télésiège", 4, 1, "Télésiège", "monter au moins 60 m assis sur un siège"], ["Cabine", 4, 2, "Cabine", "se poser sur une cabine qui descend, et y rester 2,5 m"],
	["chaine3", 5, 1, "Trois à la suite", "trois figures dont le Flow dure encore"], ["chaine5", 5, 2, "Cinq à la suite", "cinq figures dont le Flow dure encore"], ["chaine8", 5, 4, "Huit à la suite", "huit figures dont le Flow dure encore"], ["plein", 5, 3, "Flow plein", "remplir la jauge : + 30 %"], ["dix", 5, 3, "Dix figures", "dix figures différentes dans la même descente"]]
var done := {}                          # clef -> [nombre de fois, meilleur score]
var points := 0
var save := true
var _timer: Timer

func _init() -> void:
	var j := GameMenu.lire(SAVE); points = maxi(0, int(GameMenu.nombre(j.get("points")))); var f = j.get("figures", {})
	if f is Dictionary:
		for k in f: if f[k] is Array and f[k].size() == 2: done[str(k)] = [int(GameMenu.nombre(f[k][0], 1.0)), int(GameMenu.nombre(f[k][1]))]      # tout est relu, même une clef inconnue ici
	_timer = Timer.new(); _timer.one_shot = true; _timer.wait_time = 6.0; _timer.timeout.connect(flush); add_child(_timer)

## les figures sans fin : au bout de chacune de ces suites, le carnet ouvre la suivante, toujours une de plus. suite -> [famille, dernier rang écrit dans LIST, sa clef] ; le rang compte les saltos, ou les demi-tours
const SUITES := {"tour": [0, 16, "2880"], "front": [1, 4, "qfront"], "back": [1, 5, "cinqback"], "cork": [2, 8, "x8cork"]}
static func _clef(s: String, n: int) -> String: return str(n * 180) if s == "tour" else "x%d%s" % [n, s]
## la ligne du carnet d'une figure au-delà de LIST (« x9cork », « 3060 ») ; vide si la clef n'en est pas une
static func au_dela(k: String) -> Array:
	var n := k.to_int(); var s := "tour" if k.is_valid_int() else k.trim_prefix("x%d" % n)
	if s == "tour": n /= 180
	if not SUITES.has(s) or n <= SUITES[s][1] or k != _clef(s, n): return []
	if s == "tour": return [k, 0, 5, k, "%d tours%s" % [n / 2, " et demi" if n % 2 == 1 else ""]]
	return [k, SUITES[s][0], 5, Skier.fois(n) + {"cork": "Cork", "back": "backflip", "front": "frontflip"}[s], "%d saltos %s" % [n, {"cork": "et au moins un tour", "back": "arrière", "front": "avant"}[s]]]
## LIST, plus ce qui a été réussi au-delà, plus la prochaine à tenter
func liste() -> Array:
	var o := LIST.duplicate()
	for s in SUITES:
		var haut: int = SUITES[s][1] if done.has(SUITES[s][2]) else 0; var faits := []
		for k: String in done:
			var n := k.to_int() / (180 if s == "tour" else 1)
			if k == _clef(s, n) and not au_dela(k).is_empty(): faits.append(n)
		faits.sort()
		if not faits.is_empty(): haut = faits[-1]
		if haut > 0: faits.append(haut + 1)
		for n in faits: o.append(au_dela(_clef(s, n)))
	return o

func count(fam := -1, list := []) -> Vector2i:      # (réussies, en tout) ; list : EXPLOITS, ou rien pour les figures
	if list.is_empty(): list = liste()
	var o := Vector2i.ZERO
	for e in list: if fam < 0 or e[1] == fam: o += Vector2i(1 if done.has(e[0]) else 0, 1)
	return o

func total() -> int: return count().x + count(-1, EXPLOITS).x      # figures et exploits : ce qui débloque des masques
static func exploit(k: String) -> bool: return EXPLOITS.any(func(e): return e[0] == k)
## combien une figure se fête, selon sa difficulté : 0 (180, 360), 1 (Backflip, 720), 2 (Cork 720, 1080, Double Backflip), 3 (Double Cork 720, 1440, Triple Backflip), 4 (Triple Cork 1080 et au-delà, 2160), 5 : légendaire (Quad Cork 1800, 2880 avec un grab, Triple Cork 1440 en arrière avec un grab), 6 : obsidienne, dès sept saltos dans le même saut (Septuple Cork et au-delà), ou ce qui vaut autant (Sextuple Cork 2160 en arrière avec un grab)
const PALIERS := [400, 1200, 2400, 4000, 6400, 11800]
const OBSIDIENNE := 7      # saltos
const TEINTES := [Color(1, 1, 1), Color(1.0, 0.94, 0.66), Color(1.0, 0.80, 0.30), Color(1.0, 0.60, 0.22), Color(1.0, 0.42, 0.56), Color(0.50, 0.96, 0.92), Color(0.05, 0.04, 0.08)]      # du blanc au rose du soir sur les sommets, puis une aurore boréale pour les légendaires, et l'obsidienne au-dessus (dessinées par eclat.gdshader)
static func niveau(pts: int, saltos := 0) -> int: return PALIERS.size() if saltos >= OBSIDIENNE else PALIERS.filter(func(p): return pts >= p).size()
## nombre de saltos dit par le nom
static func saltos(t: String) -> int:
	var fl := 1 if ["flip", "Cork", "Misty", "Rodeo", "Salto"].any(func(x): return t.contains(x)) else 0
	if fl > 0:
		for i in range(2, Skier.FOIS.size()): if t.contains(Skier.FOIS[i]): fl = i
		for mot in t.split(" "): if mot.ends_with("x") and mot.trim_suffix("x").is_valid_int(): fl = int(mot)
	return fl

## la même chose d'après le seul nom (figure d'un ami, dont on ne reçoit que le nom) : même calcul que Skier.trick, sans les grabs
static func niveau_nom(t: String) -> int:
	var deg := 0; for mot in t.split(" "): if mot.is_valid_int(): deg = maxi(deg, int(mot))
	var fl := saltos(t)
	var pts := float(maxi(0, 1000 * fl - 400) + deg + maxi(0, deg - 360) / 2 + maxi(0, deg - 900))
	return niveau(roundi(pts * (1.1 if t.contains("Rodeo") else 1.0) * (1.35 if t.contains("Rewind") else 1.0) * (1.3 if t.contains("Late") else 1.0) * (1.2 if t.contains("Switch") else 1.0)), fl)

static func nom(k: String) -> String:
	for e in LIST + EXPLOITS: if e[0] == k: return e[3]
	var a := au_dela(k); return a[3] if not a.is_empty() else k

## ce que débloque un rang ; rien pour une tenue tant qu'elles sont toutes libres
static func prize(i: int) -> String: return "" if Monde.FREE_WEAR and String(RANKS[i][2]).begins_with("tenue") else RANKS[i][2]

## ce que donne une figure posée pour la première fois : des skis, une tenue, ou rien
static func cadeau(k: String) -> String:
	var o := PackedStringArray(); var n := k.to_int() if k.begins_with("x") and k.ends_with("cork") else 0; var i := Skis.FIGURES.find(k); i = i + Skis.LIBRES if i >= 0 else Skis.LISTE.size() + n - 8 if n >= 8 and Skis.LISTE.size() + n - 8 <= Skis.MAX else -1
	for w in Monde.WEAR: if w.size() > 3 and w[3] == k: o.append("Tenue « %s » gagnée" % w[0])
	if i >= 0: o.append("Skis « %s » gagnés" % Skis.nom(i))
	return "\n".join(o)

func rank() -> int:
	var i := RANKS.size() - 1
	while points < int(RANKS[i][1]): i -= 1
	return i

## ajoute des points ; rend le nouveau rang s'il vient d'être atteint, sinon -1
func gain(n: int) -> int:
	if n <= 0: return -1
	var before := rank(); points += n; _later(); return rank() if rank() > before else -1

## la rotation de la liste la plus proche en dessous : « cork » + 1300 -> « cork1260 »
func _palier(pre: String, deg: int) -> Array:
	var d := deg
	while d >= 360:
		for e in LIST: if e[0] == pre + str(d) or (pre == "cork" and d == 360 and e[0] == "cork"): return [e[0]]
		d -= 180
	return []

## passage au radar du Kilomètre Lancé, en km/h
func vitesse(v: float) -> PackedStringArray: return _add((["kl140"] if v >= 140.0 else []) + (["kl170"] if v >= 170.0 else []), roundi(v))

## un saut vient de se poser ; pts = points gagnés, free = loin des pistes, kinds = figures différentes de la descente ; j.lieu : module du snowpark quitté. Rend les clefs des nouvelles
func jump(j: Dictionary, pts: int, free: bool, kinds: int) -> PackedStringArray:
	var k: Dictionary = j.get("trick", {}); var nm := str(k.get("name", "")); var deg := int(k.get("deg", 0)); var saltos := int(k.get("flips", 0)); var fl := mini(4, saltos); var back: bool = k.get("back", nm.contains("Backflip")); var sw: bool = k.get("switch", false); var d := float(j.get("d", 0.0)); var t := float(j.get("t", 0.0))
	var g: Array = k.get("grabs", Skier.GRABS.filter(func(x): return nm.contains(x))); var got := []; var out := deg % 180 == 90
	var genre := str(k.get("genre", "")); var rew: bool = k.get("rewind", false); var late: bool = k.get("late", false); var simple := not rew and not late      # Rewind et Late ont leurs propres lignes
	if out: got.append("out450" if deg >= 450 else "out270")
	elif simple and fl == 0:
		if deg == 180: got.append("180")
		else: got += _palier("", deg)
		if not au_dela(str(deg)).is_empty(): got.append(str(deg))
		if deg == 360 and j.get("clean", false): got.append("360net")
	elif simple and deg < 360:
		got.append((["back", "dback", "tback", "qback"] if back else ["front", "dfront", "tfront", "qfront"])[fl - 1])
		if saltos >= 5 and back: got.append("cinqback")
		if saltos >= 5 and not au_dela(_clef("back" if back else "front", saltos)).is_empty(): got.append(_clef("back" if back else "front", saltos))
		if fl == 1 and deg == 180: got.append("salto180")
	elif simple: got += _palier(["", "d", "t", "q"][fl - 1] + {"Misty": "misty", "Rodeo": "rodeo"}.get(genre, "cork"), deg)
	if simple and saltos >= 5 and deg >= 360 and genre in ["", "Cork"]: got.append(_clef("cork", saltos))
	if rew: got += _palier("rewind", deg)
	if rew and fl > 0: got.append("rewindsalto")
	if late and fl == 0: got += _palier("late", deg)
	if late and fl > 0:
		if deg >= 360: got.append("latecork")
		elif fl == 1: got.append("lateback" if back else "latefront")
		if fl >= 2: got.append("latedouble")
	if k.get("rail", false) and fl > 0: got.append("saltout")
	for e in [["Safety", "safety"], ["Mute", "mute"], ["Tail", "tail"], ["Truck Driver", "truck"], ["Japan", "japan"], ["Nose", "nose"], ["Blunt", "blunt"], ["Octograb", "octo"]]: if g.has(e[0]): got.append(e[1])
	if g.size() >= 2: got.append("deuxgrabs")
	if g.size() >= 3: got.append("troisgrabs")
	if g.size() >= 5: got.append("cinqgrabs")
	if not g.is_empty() and not out:
		if fl > 0: got.append("saltograb")
		elif deg >= 360: got.append("720grab" if deg >= 720 else "360grab")
		if fl == 0 and g.size() >= 2 and deg >= 1080: got.append("1440deux" if deg >= 1440 else "1080deux")
		if fl == 2 and g.size() >= 2 and deg >= 720: got.append("dcorkdeux")
		if fl >= 3 and deg >= 1080: got.append("tcorkgrab")
	if sw and d >= 5.0:
		got.append("sw")
		if fl > 0: got.append("swsalto"); got += _palier(["swcork", "swdcork", "swtcork", "swtcork"][fl - 1], deg)
		elif deg == 180: got.append("sw180")
		elif not out: got += _palier("sw", deg)
	for m in [20, 35, 50, 70]: if d >= m: got.append("%dm" % m)
	for s in [2, 3, 4]: if t >= s: got.append("air%d" % s)
	if free and pts > 0 and d >= 10.0: got.append("libre")
	if kinds >= 5: got.append("cinq")
	if kinds >= 10: got.append("dix")
	for n in [3, 5, 8]: if int(j.get("chaine", 0)) >= n: got.append("chaine%d" % n)
	if j.get("plein", false): got.append("plein")
	var l := str(j.get("lieu", "")); if l in ["Baleine", "Hip", "Step-up", "Spine"] and pts > 0 or l == "Rouleaux" and d >= 8.0: got.append(l)
	return _add(got, pts)

func rail(r: Dictionary, pts: int) -> PackedStringArray:
	var nm := str(r.get("name", "")); var got := []; var box := nm.contains("box")
	if nm.contains("50-50") and box: got.append("box")
	if nm.contains("Slide"): got.append("slidebox" if box else "sliderail")
	if nm.contains("swap"):
		var n := maxi(1, int(nm.get_slice("+", 1))); got.append("swap" if n == 1 else "swap2" if n == 2 else "swap3")
	if nm.begins_with("Switch"): got.append("swrail")
	if nm.contains(" in,"): var q := int(nm.get_slice(" in,", 0)); got.append("in450" if q >= 450 else "in270" if q >= 270 else "in180")
	if str(r.get("lieu", "")) == "Dôme" and r.get("len", 0.0) >= 10.0: got.append("Dôme")
	if nm in ["Toit", "Toit à toit", "Gare", "Câble", "Siège", "Télésiège", "Cabine"]: got.append(nm)      # noms donnés par skier.gd (_leave, _sur_toit)
	if nm == "Toit à toit": got.append("Toit")
	return _add(got, pts)

func brushed(n: int, pts: int) -> PackedStringArray: return _add((["sapins3"] if n >= 3 else []) + (["sapins8"] if n >= 8 else []), pts)

func moguls(n: int, pts: int) -> PackedStringArray: return _add((["bosses8"] if n >= 8 else []) + (["bosses25"] if n >= 25 else []), pts)

func passage(pts: int) -> PackedStringArray: return _add((["parc3000"] if pts >= 3000 else []) + (["parc8000"] if pts >= 8000 else []), pts)

func _add(got: Array, pts: int) -> PackedStringArray:
	var fresh := PackedStringArray()
	for e in LIST + EXPLOITS + got.map(au_dela).filter(func(x): return not x.is_empty()):
		if not e[0] in got: continue
		if not done.has(e[0]): fresh.append(e[0]); done[e[0]] = [0, 0]
		done[e[0]] = [done[e[0]][0] + 1, maxi(done[e[0]][1], pts)]
	if not got.is_empty(): _later()
	return fresh

## écrit au plus une fois toutes les six secondes, et en quittant
func _later() -> void:
	if save and is_inside_tree() and _timer.is_stopped(): _timer.start()
func flush() -> void:
	_timer.stop()
	if not save: return
	GameMenu.ecrire(SAVE, {"points": points, "figures": done})
func _exit_tree() -> void:
	if not _timer.is_stopped(): flush()

static func spaced(n: int) -> String:      # 12 500
	var t := str(n); var o := ""
	for i in t.length(): o += (" " if i > 0 and (t.length() - i) % 3 == 0 else "") + t[i]
	return o
