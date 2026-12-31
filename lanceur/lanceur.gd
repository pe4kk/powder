## Powder.exe : regarde s'il y a une version plus récente, ne télécharge que ce qui a changé, puis démarre le jeu.
## Une version = version.json (la liste des morceaux du jeu, dans l'ordre) et des paquets où ces morceaux sont rangés, compressés. Un morceau déjà présent dans le jeu installé est recopié, jamais retéléchargé.
## Le nouveau jeu est fabriqué à côté de l'ancien et vérifié en entier avant d'être adopté : une coupure ne casse rien, la suite reprend où elle en était.
## Essais : -- --base=http://127.0.0.1:8000 (d'où viennent les fichiers) ; --essai (ne démarre pas le jeu, dit ce qui a été fait)
extends Control

const BASE := "https://raw.githubusercontent.com/pe4kk/powder/telechargement"
const LOT := 6 << 20          # octets demandés d'un coup, au plus
const TROU := 32 << 10        # deux morceaux voisins séparés de moins que ça se demandent ensemble
const FILES := 4              # téléchargements en même temps
const JEU := "Godot/app_userdata/Les Arcs Ski"      # dossier des réglages du jeu (custom_user_dir_name de jeu/project.godot)

var args := {}
var base := BASE
var dossier := ""
var ici := {}                 # version installée : son version.json, plus « fichier »
var _dit: Label
var _petit: Label
var _part := -1.0             # avancement, de 0 à 1 ; -1 : pas de barre
var _vu := 0.0
var _bouton: Button
var _recu := 0
var recopie := 0              # octets repris de l'ancienne version (essais)
var telecharge := 0

func _ready() -> void:
	for a in OS.get_cmdline_user_args(): var p := a.trim_prefix("--").split("=", true, 1); args[p[0]] = p[1] if p.size() > 1 else ""
	base = args.get("base", BASE); dossier = _place(); DirAccess.make_dir_recursive_absolute(dossier)
	_decor(); await get_tree().process_frame
	await _va()

## à côté des autres programmes de l'utilisateur, sur ce PC seulement : le jeu est trop gros pour un profil qui voyage
func _place() -> String:
	var l := OS.get_environment("LOCALAPPDATA").replace("\\", "/"); return l.path_join("Powder") if OS.get_name() == "Windows" and l != "" else OS.get_user_data_dir()

func _va() -> void:
	_bouton.hide(); _part = -1.0; _menage(); ici = _lit(dossier.path_join("installe.json"))
	if ici.is_empty() or not FileAccess.file_exists(dossier.path_join(ici.fichier)): ici = {}
	_ecrit("Recherche d'une nouvelle version…" if not ici.is_empty() else "Préparation…")
	var r := await _demande(base + "/version.json", [], 5.0 if not ici.is_empty() else 20.0); var neuf = JSON.parse_string(r.get_string_from_utf8()) if not r.is_empty() else null
	if not neuf is Dictionary or not neuf.has("morceaux") or int(neuf.get("forme", 0)) != 1:
		if not ici.is_empty(): _ecrit("Pas de connexion : version déjà installée"); await _joue(); return
		_rate("Impossible de joindre Internet.", "Il faut une connexion la première fois."); return
	await _lanceur(neuf)
	if ici.get("sha") != neuf.sha:
		if not await _installe(neuf):
			if ici.is_empty(): _rate("Le téléchargement s'est interrompu.", "Il reprendra où il en était."); return
			_ecrit("Mise à jour impossible : version déjà installée"); await _pause(1.2)
	await _joue()

# ------------------------------------------------------------------ installer une version
func _installe(v: Dictionary) -> bool:
	var nom := "jeu-%s.pck" % str(v.sha).left(12); var but := dossier.path_join(nom); var taille := int(v.taille)
	var libre := DirAccess.open(dossier).get_space_left()
	if libre > 0 and libre < taille + (64 << 20) and not FileAccess.file_exists(but): _ecrit("Il manque de la place sur le disque : %d Mo" % (taille / 1000000 + 64)); await _pause(4.0); return false
	_ecrit("Mise à jour…" if not ici.is_empty() else "Installation de Powder…"); _part = 0.0
	var reprise := FileAccess.file_exists(but); var f := FileAccess.open(but, FileAccess.READ_WRITE if reprise else FileAccess.WRITE_READ)
	if f == null: return false
	if f.get_length() != taille: f.resize(taille); reprise = reprise and f.get_length() == taille
	# ce qu'on a déjà : les morceaux de la version installée
	var vieux := {}; var av: FileAccess = null
	if not ici.is_empty():
		av = FileAccess.open(dossier.path_join(ici.fichier), FileAccess.READ); var o := 0
		for m in ici.morceaux: vieux[m[1]] = o; o += int(m[0])
	var manque := []; var at := 0; var t := Time.get_ticks_msec(); var deja := []
	for m in v.morceaux:
		var n := int(m[0]); var h: String = m[1]
		if reprise: f.seek(at); deja = [_marque(f.get_buffer(n)) == h]
		else: deja = [false]
		if not deja[0]:
			var ok := false
			if h == "0": var z := PackedByteArray(); z.resize(n); f.seek(at); f.store_buffer(z); ok = true
			elif av != null and vieux.has(h): av.seek(vieux[h]); var b := av.get_buffer(n); if b.size() == n and _marque(b) == h: f.seek(at); f.store_buffer(b); ok = true; recopie += n
			if not ok: manque.append([int(m[2]), int(m[3]), int(m[4]), at, n, h])
		at += n
		if Time.get_ticks_msec() - t > 24: await get_tree().process_frame; t = Time.get_ticks_msec()
	if at != taille: return false
	# le reste : par lots de voisins, plusieurs à la fois
	manque.sort_custom(func(a, b): return a[0] < b[0] or (a[0] == b[0] and a[1] < b[1])); var lots := []
	for m in manque:
		var l = lots[-1] if not lots.is_empty() else null
		if l != null and l[0] == m[0] and m[1] - l[2] < TROU and m[1] + m[2] - l[1] <= LOT: l[2] = m[1] + m[2]; l[3].append(m)
		else: lots.append([m[0], m[1], m[1] + m[2], [m]])
	var total := 0; for l in lots: total += l[2] - l[1]
	_recu = 0; var bilan := {"fini": 0, "mal": false}
	var travail := func() -> void:
		while not lots.is_empty() and not bilan.mal:
			var l: Array = lots.pop_front(); var bon := false
			for essai in 4:
				var b := await _demande("%s/%s" % [base, v.paquets[l[0]]], [l[1], l[2]], 90.0)
				if b.size() == l[2] - l[1] and _range(f, l, b): bon = true; break
				await _pause(1.0 + essai * 2.0)
			if not bon: bilan.mal = true; break
			_recu += l[2] - l[1]; telecharge += l[2] - l[1]; _part = float(_recu) / total; _petit.text = "%s sur %s" % [_mo(_recu), _mo(total)]
		bilan.fini += 1
	for i in FILES: travail.call()
	while bilan.fini < FILES: await get_tree().process_frame
	f.close(); if av != null: av.close()
	if bilan.mal: return false
	_ecrit("Vérification…"); _part = 1.0; await get_tree().process_frame
	if FileAccess.get_sha256(but) != v.sha: DirAccess.remove_absolute(but); return false
	var d := v.duplicate(); d["fichier"] = nom; var g := FileAccess.open(dossier.path_join("installe.neuf"), FileAccess.WRITE); if g == null: return false
	g.store_string(JSON.stringify(d)); g.close(); DirAccess.remove_absolute(dossier.path_join("installe.json"))
	if DirAccess.rename_absolute(dossier.path_join("installe.neuf"), dossier.path_join("installe.json")) != OK: return false
	ici = d; _menage(); return true

func _range(f: FileAccess, l: Array, b: PackedByteArray) -> bool:
	for m in l[3]:
		var c := b.slice(m[1] - l[1], m[1] - l[1] + m[2]); if m[2] != m[4]: c = c.decompress(m[4], FileAccess.COMPRESSION_DEFLATE)
		if c.size() != m[4] or _marque(c) != m[5]: return false
		f.seek(m[3]); f.store_buffer(c)
	return true

static func _marque(b: PackedByteArray) -> String:
	if b.is_empty(): return ""
	var h := HashingContext.new(); h.start(HashingContext.HASH_SHA256); h.update(b); return h.finish().hex_encode().left(32)

## les anciennes versions du jeu, sauf celle qui est installée et celle qu'un arrêt a laissée en chemin (moins d'une semaine)
func _menage() -> void:
	var i := _lit(dossier.path_join("installe.json")); if i.is_empty(): return
	for n in DirAccess.get_files_at(dossier):
		if n.begins_with("jeu-") and n != i.fichier and (ici.get("sha") == i.sha or Time.get_unix_time_from_system() - FileAccess.get_modified_time(dossier.path_join(n)) > 604800): DirAccess.remove_absolute(dossier.path_join(n))
	for vieil in [OS.get_executable_path() + ".ancien", OS.get_executable_path().get_basename() + ".pck.ancien"]: if FileAccess.file_exists(vieil): DirAccess.remove_absolute(vieil)

# ------------------------------------------------------------------ le lanceur lui-même, quand il change (rare)
## Deux formes : Powder.exe seul (logo compris), ou en deux fichiers, le programme officiel de Godot intact et Powder.pck à côté, pour les PC où le « Contrôle intelligent des applications » de Windows refuse un programme inconnu. En deux fichiers, seul Powder.pck change.
func _lanceur(v: Dictionary) -> void:
	var pck := OS.get_executable_path().get_basename() + ".pck"; var deux := FileAccess.file_exists(pck); var l: Dictionary = v.get("lanceur_pck" if deux else "lanceur", {}); if OS.get_name() != "Windows" and not args.has("exe") or l.is_empty() or OS.has_feature("editor"): return
	var moi := pck if deux else OS.get_executable_path(); if FileAccess.get_sha256(moi) == l.sha or _lit(dossier.path_join("lanceur.json")).get("sha") == l.sha: return      # déjà essayé : jamais deux fois
	_ecrit("Mise à jour du lanceur…"); var tout := PackedByteArray(); var n := int(l.taille); _part = 0.0
	while tout.size() < n:
		var b := await _demande("%s/%s" % [base, l.fichier], [tout.size(), mini(n, tout.size() + LOT)], 90.0); if b.is_empty(): _part = -1.0; return
		tout.append_array(b); _part = float(tout.size()) / n; _petit.text = "%s sur %s" % [_mo(tout.size()), _mo(n)]
	var h := HashingContext.new(); h.start(HashingContext.HASH_SHA256); h.update(tout); if h.finish().hex_encode() != l.sha: return
	var g := FileAccess.open(dossier.path_join("lanceur.json"), FileAccess.WRITE); if g != null: g.store_string(JSON.stringify({"sha": l.sha})); g.close()
	var f := FileAccess.open(moi + ".neuf", FileAccess.WRITE); if f == null: _part = -1.0; return      # dossier protégé : on garde l'ancien, qui marche encore
	f.store_buffer(tout); f.close()
	if OS.get_name() != "Windows": FileAccess.set_unix_permissions(moi + ".neuf", 493)      # 0755
	if DirAccess.rename_absolute(moi, moi + ".ancien") != OK: DirAccess.remove_absolute(moi + ".neuf"); _part = -1.0; return      # Windows laisse renommer un programme ouvert, pas l'effacer
	if DirAccess.rename_absolute(moi + ".neuf", moi) != OK: DirAccess.rename_absolute(moi + ".ancien", moi)
	_part = -1.0; _petit.text = ""

# ------------------------------------------------------------------ jouer
## rendu complet, ou simplifié pour une puce sans vraie carte graphique, sauf si le joueur y a choisi la qualité Haute
func rendu() -> String:
	var o := _lit(OS.get_data_dir().path_join(JEU).path_join("options.json")); var puce := RenderingServer.get_video_adapter_type()
	return "mobile" if puce in [RenderingDevice.DEVICE_TYPE_INTEGRATED_GPU, RenderingDevice.DEVICE_TYPE_CPU] and int(o.get("quality", 0)) < 2 else "forward_plus"
func _joue() -> void:
	_part = -1.0; _petit.text = ""; _ecrit("Bon ski !"); var a := ["--main-pack", dossier.path_join(ici.fichier), "--rendering-method", rendu()]
	if args.has("essai"): print("LANCEUR version %s, repris %d, téléchargé %d, commande %s" % [ici.version, recopie, telecharge, a]); get_tree().quit(); return
	if OS.create_process(OS.get_executable_path(), a) < 0: _rate("Le jeu ne démarre pas.", "Réessaie, ou envoie-moi une photo de cet écran."); return
	await _pause(2.5); get_tree().quit()

# ------------------------------------------------------------------ outils
func _demande(url: String, bout: Array, delai: float) -> PackedByteArray:
	var r := HTTPRequest.new(); r.timeout = delai; r.use_threads = true; r.download_chunk_size = 262144; add_child(r); var tete := PackedStringArray(["User-Agent: Powder"])
	if not bout.is_empty(): tete.append("Range: bytes=%d-%d" % [bout[0], bout[1] - 1])
	else: tete.append("Cache-Control: no-cache")
	if r.request(url, tete) != OK: r.queue_free(); return PackedByteArray()
	var x: Array = await r.request_completed; r.queue_free()
	if x[0] != HTTPRequest.RESULT_SUCCESS or not x[1] in [200, 206]: return PackedByteArray()
	var b: PackedByteArray = x[3]; return b.slice(bout[0], bout[1]) if x[1] == 200 and not bout.is_empty() else b      # serveur qui envoie tout le fichier
func _lit(p: String) -> Dictionary:
	if not FileAccess.file_exists(p): return {}
	var d = JSON.parse_string(FileAccess.get_file_as_string(p)); return d if d is Dictionary else {}
func _pause(s: float) -> void: await get_tree().create_timer(s).timeout
static func _mo(n: int) -> String: return ("%.1f Mo" % (n / 1e6)).replace(".", ",") if n < 10000000 else "%d Mo" % (n / 1000000)

# ------------------------------------------------------------------ image
func _ecrit(t: String) -> void: _dit.text = t; _petit.text = ""
func _rate(t: String, p: String) -> void:
	_part = -1.0; _dit.text = t; _petit.text = p; _bouton.show(); _bouton.grab_focus()
	if args.has("essai"): print("LANCEUR raté : ", t); get_tree().quit(1)
func _texte(t: String, y: float, corps: int, police: String, c: Color) -> Label:
	var l := Label.new(); l.text = t; l.position = Vector2(296, y); l.add_theme_font_override("font", load("res://%s.ttf" % police)); l.add_theme_font_size_override("font_size", corps); l.add_theme_color_override("font_color", c); add_child(l); return l
func _decor() -> void:
	var i := TextureRect.new(); i.texture = load("res://logo.png"); i.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; i.position = Vector2(36, 34); i.size = Vector2(232, 232); i.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS; add_child(i)
	_texte("Powder", 48, 78, "Overpass-Black", Color.WHITE); _dit = _texte("", 158, 24, "Overpass-Bold", Color(0.86, 0.92, 1.0)); _petit = _texte("", 212, 19, "Overpass-Bold", Color(0.66, 0.78, 0.92))
	_bouton = Button.new(); _bouton.text = "Réessayer"; _bouton.position = Vector2(540, 236); _bouton.size = Vector2(150, 42); _bouton.add_theme_font_override("font", load("res://Overpass-Bold.ttf")); _bouton.hide(); add_child(_bouton); _bouton.pressed.connect(func(): _va())
	var x := Button.new(); x.text = "×"; x.flat = true; x.position = Vector2(676, 4); x.size = Vector2(40, 40); x.add_theme_font_size_override("font_size", 28); x.focus_mode = Control.FOCUS_NONE; add_child(x); x.pressed.connect(func(): get_tree().quit())
func _process(dt: float) -> void: _vu = lerpf(_vu, maxf(_part, 0.0), 1.0 - exp(-8.0 * dt)); queue_redraw()
func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.0706, 0.1569, 0.2902))
	if _part >= 0.0: draw_rect(Rect2(296, 198, 384, 6), Color(1, 1, 1, 0.16)); draw_rect(Rect2(296, 198, 384 * _vu, 6), Color(0.66, 0.78, 0.92))
