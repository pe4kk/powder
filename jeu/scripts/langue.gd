## Langue du jeu. Les textes restent écrits en français dans le code (les figures, les réglages, les sauvegardes et le réseau s'y reconnaissent) ; ils sont traduits au moment d'être affichés.
## Label, Button et Label3D passent par ici tout seuls. Un texte dessiné à la main (draw_string) ou mesuré (get_string_size) doit passer par Langue.dit().
## Les traductions sont dans anglais.gd. Noms des pistes et des remontées : jamais traduits (contrôle : tests/anglais.gd).
class_name Langue
extends Translation

static var on := false                  # vrai : anglais ; faux : français, tel qu'écrit dans le code
static var manque := {}                 # textes affichés sans traduction (essais seulement)
static var note := false
static var _moi: Langue
static var _exact := {}
static var _modeles := []               # [morceaux du français, morceaux de l'anglais, pour chacun, garder tel quel ?, longueur]
static var _vus := {}
static var _verrou := Mutex.new()       # le plan prépare ses noms sur un autre cœur
static var _re := {}

## français, sauf si le joueur a choisi l'anglais (Réglages → Langue) ; les essais (godot -s tests/…) : --anglais
static func depart() -> bool:
	var l := Engine.get_main_loop(); var essai := l != null and l.get_script() != null
	return "--anglais" in OS.get_cmdline_user_args() or (not essai and GameMenu.nombre(GameMenu.lire(GameMenu.OPTS).get("langue")) == 1.0)

static func choisit(anglais: bool) -> void:
	if _moi == null: _moi = Langue.new(); _moi.locale = "en"; _prepare()
	if on == anglais: return
	on = anglais; TranslationServer.remove_translation(_moi)
	if on: TranslationServer.add_translation(_moi)
	TranslationServer.set_locale("en" if on else "fr")
	var l := Engine.get_main_loop() as SceneTree; if l != null and l.root != null: l.root.propagate_notification(MainLoop.NOTIFICATION_TRANSLATION_CHANGED)      # Godot ne prévient les textes déjà posés que si la langue du PC change

## en quittant : Godot libère ses traductions après les scripts, et planterait en appelant celle-ci
static func fin() -> void: on = false; TranslationServer.remove_translation(_moi); _moi = null; _exact.clear(); _modeles.clear(); _vus.clear()

func _get_message(src: StringName, _ctx: StringName) -> StringName: return dit(String(src))

static func _prepare() -> void:
	_re = {"mille": RegEx.create_from_string("(?<![\\d.,])\\d{1,3}( \\d{3})+(?!\\d)"), "virgule": RegEx.create_from_string("(\\d),(\\d)"), "heure": RegEx.create_from_string("\\b(\\d{1,2}) h (\\d\\d)\\b"), "pour": RegEx.create_from_string("(\\d) %"),
		"coupe": RegEx.create_from_string("\\n|\\s+·\\s+|\\s{3,}")}
	for d in Anglais.TEXTES:
		for k: String in d:
			var v: String = d[k].replace("{élan}", Anglais.ELAN)
			if not k.contains("{"): _exact[k] = v; continue
			var brut := RegEx.create_from_string("\\{n?\\}").search_all(k).map(func(x): return x.get_string() == "{n}"); var a := k.replace("{n}", "{}").split("{}"); _modeles.append([a, v, brut, k.length() - 2 * (a.size() - 1)])
	_modeles.sort_custom(func(a, b): return a[3] > b[3])

## le texte à afficher
static func dit(t: String) -> String:
	return _dit(t) if on else t
## place du texte le plus long des deux langues : ce qui est mesuré une seule fois reste juste quand on change de langue
static func large(f: Font, t: String, taille: int) -> float: return maxf(f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, taille).x, f.get_string_size(_dit(t), HORIZONTAL_ALIGNMENT_LEFT, -1, taille).x)
static func _dit(t: String) -> String:
	if t.length() < 2: return t
	_verrou.lock(); var r = _vus.get(t); _verrou.unlock()
	if r != null: return r
	r = _nombres(_tout(t))
	_verrou.lock()
	if _vus.size() > 3000: _vus.clear()
	_vus[t] = r; _verrou.unlock(); return r

## 12 500 → 12,500 ; 3,5 → 3.5 ; 15 h 30 → 15:30 ; 40 % → 40%
static func _nombres(t: String) -> String:
	if t.contains(","): t = _re.virgule.sub(t, "$1.$2", true)
	if t.contains(" "):
		for m: RegExMatch in _re.mille.search_all(t): t = t.replace(m.get_string(), m.get_string().replace(" ", ","))
		t = _re.heure.sub(t, "$1:$2", true); t = _re.pour.sub(t, "$1%", true)
	return t

## le texte entier s'il est connu, sinon morceau par morceau (lignes, « · », grands espaces)
static func _tout(t: String) -> String:
	if _exact.has(t): return _exact[t]
	var m: Array = _re.coupe.search_all(t); if m.is_empty(): return _bout(t)
	var o := ""; var i := 0
	for c: RegExMatch in m: o += _bout(t.substr(i, c.get_start() - i)) + c.get_string(); i = c.get_end()
	return o + _bout(t.substr(i))

static func _lettres(t: String) -> bool: return t.to_lower() != t.to_upper()

static func _bout(t: String) -> String:
	if t == "" or not _lettres(t): return t
	var r := _connu(t); if r != "": return r
	var bas := t[0] != t[0].to_upper(); if bas: r = _connu(t[0].to_upper() + t.substr(1)); if r != "": return r[0].to_lower() + r.substr(1)      # « or », « longues » : le même mot, sans majuscule
	if t.contains(", "): return ", ".join(PackedStringArray(Array(t.split(", ")).map(_bout)))
	if note: manque[t] = true
	return t

static func _connu(t: String) -> String:
	if _exact.has(t): return _exact[t]
	for m in _modeles:
		var p: PackedStringArray = m[0]; if not t.begins_with(p[0]) or not t.ends_with(p[-1]): continue
		var i := p[0].length(); var fin := t.length() - p[-1].length(); var pris := []
		for k in range(1, p.size()):
			var j := fin if k == p.size() - 1 else t.find(p[k], i + 1)
			if j <= i or j > fin: pris.clear(); break
			pris.append(t.substr(i, j - i)); i = j + p[k].length()
		if pris.size() != p.size() - 1 or range(pris.size()).any(func(k): return m[2][k] and pris[k].contains(", ")): continue      # un nom ne contient pas de virgule
		var o := ""; var a: PackedStringArray = String(m[1]).split("{}")
		for k in a.size(): o += a[k] + ("" if k >= pris.size() or k == a.size() - 1 else pris[k] if m[2][k] else _bout(pris[k]))
		return o
	return ""
