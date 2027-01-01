## Skier à plusieurs. Un joueur invite : sa partie devient le point de rencontre et relaie les autres (étoile). Chacun garde sa propre montagne, identique
## partout ; on ne s'échange que la pose de son skieur, vingt fois par seconde, et quelques nouvelles (figure posée, tenue, horloge des remontées).
## Deux chemins. Par Internet (relais.gd) : code de six signes, marche avec n'importe quelle box. Direct, si le relais ne répond pas : code de huit signes,
## qui contient l'adresse Internet de celui qui invite et demande que sa box laisse entrer.
class_name Reseau
extends Node3D

signal annonce(texte: String)          # une ligne discrète en bas de l'écran
signal change                          # l'état ou la liste des joueurs a bougé (menu, plan)
const VERSION := 2                     # à augmenter dès que le format change : deux versions différentes ne se mélangent pas
const PORT := 24545
const MAX := 8
const CADENCE := 0.05                  # une pose toutes les 50 ms
const RETARD := 0.13                   # on montre les autres avec ce petit retard, pour toujours avoir deux poses entre lesquelles glisser
const RETARD_RELAIS := 0.2            # par le relais, les poses arrivent deux par deux
const LETTRES := "23456789ABCDEFGHJKLMNPQRSTUVWXYZ"      # ni 0, O, 1, I : 32 signes, 5 bits
enum {SALUT, ACCUEIL, FICHE, POSE, PARTI, NOUVELLE, HEURE, REFUS, SIEGE, TOP, TOC, CHRONO, PING}      # les cinq derniers sont ignorés sans mal par une version plus ancienne : inutile de changer VERSION

class Ami:
	var id := 0
	var nom := ""
	var fiche := [0, 0, 0, 1, 0]       # tenue, skis, masque, sac, casque
	var corps: SkierBody
	var badge: Label3D
	var poses: Array = []              # [heure de l'autre, pose], la plus récente à la fin
	var ecart := INF                   # notre horloge moins la sienne, au trajet le plus rapide
	var pos := Vector3.ZERO
	var cap := 0.0
	var vel := Vector3.ZERO
	var vu := -1.0                     # dernière pose reçue
	var siege := {}                    # assis sur un télésiège : {v : sa place chez nous (Station.voisin), t, fin : de quand à quand, à son heure}
	var tenu := 0.0                    # 0 : là où il dit être .. 1 : là où est son siège chez nous
	var _tv := 0.0
	var ping := Vector2.INF            # l'endroit qu'il a marqué sur le plan (x, z) ; INF : aucun
	var chrono := {}                   # son chrono : {title, time, info, hot, court (il tourne), recu (à notre heure)}

var etat := "seul"                     # seul, ouvre, invite, rejoint, ami
var nom := "Skieur"
var fiche := [0, 0, 0, 1, 0]
var code := ""                         # pour un ami chez lui ; vide si la box n'a pas ouvert le passage
var code_maison := ""                  # pour un ami sur le même wifi
var souci := ""
var amis := {}                         # id -> Ami
var moi := 1
var horloge: Callable                  # () -> heure des remontées
var regle: Callable                    # (heure) : suivre celle de l'hôte
var gare: Station                      # sièges, pour asseoir les amis
var _siege := []                       # le nôtre : [ligne, siège, place], vide debout
var _tops: Array = []                  # [aller-retour, heure des remontées moins la nôtre] : les plus courts trajets donnent l'heure la plus juste
var _top_t := 0.0
var police: Font
var _pair                              # ENetMultiplayerPeer (direct) ou Relais (Internet)
var _fil: Thread
var _upnp: UPNP
var _port := 0
var _port_box := 0                     # celui que la box laisse entrer
var _t := 0.0
var _envoi := 0.0
var _h := 0.0
var _attente := 0.0
var _hote_vu := 0.0                    # dernier signe de celui qui invite (il donne l'heure chaque seconde)
var _dernier := PackedByteArray()
var _sales := {}                       # id -> paquets illisibles
var _repos := {}                       # pose de repos des os

func actif() -> bool: return etat != "seul"
func relaye() -> bool: return _pair is Relais
func ensemble() -> bool: return not amis.is_empty()

# ---------------------------------------------------------------- codes d'invitation
static func coder(ip: String, port: int) -> String:
	var q := ip.split("."); if q.size() != 4 or not ip.is_valid_ip_address(): return ""
	var v := 0; for p in q: v = (v << 8) | int(p)
	v = (v << 4) | (clampi(port - PORT, 0, 15)); v = (v << 4) | _cle(v)
	var o := ""; for i in 8: o = LETTRES[v & 31] + o; v >>= 5
	return o.substr(0, 4) + "-" + o.substr(4)

static func decoder(c: String) -> Array:      # [adresse, port], ou []
	c = c.to_upper().replace("-", "").replace(" ", ""); if c.length() != 8: return []
	var v := 0
	for l in c:
		var k := LETTRES.find(l); if k < 0: return []
		v = (v << 5) | k
	if _cle(v >> 4) != (v & 15): return []
	v >>= 4; var port := PORT + (v & 15); v >>= 4
	return ["%d.%d.%d.%d" % [(v >> 24) & 255, (v >> 16) & 255, (v >> 8) & 255, v & 255], port]

static func _cle(v: int) -> int: return v % 13      # une faute de frappe se voit presque toujours

## adresse qui ne se joint pas de l'extérieur : réseau de la maison, ou box partagée par l'opérateur
static func _privee(ip: String) -> bool:
	var q := ip.split("."); if q.size() != 4: return true
	var a := int(q[0]); var b := int(q[1]); return a in [0, 10, 127] or a == 192 and b == 168 or a == 172 and b >= 16 and b < 32 or a == 100 and b >= 64 and b < 128 or a == 169 and b == 254

static func _maison() -> String:
	var o := ""
	for ip in IP.get_local_addresses():
		if ip.contains(":") or ip.begins_with("127.") or ip.begins_with("169.254."): continue
		if ip.begins_with("192.168."): return ip
		if o == "": o = ip
	return o

static func propre(n: String) -> String:
	var o := ""
	for c in n.strip_edges():
		if c.unicode_at(0) >= 32 and c.unicode_at(0) != 127 and o.length() < 16: o += c
	return o if o.strip_edges() != "" else "Skieur"

# ---------------------------------------------------------------- inviter, rejoindre, quitter
func inviter(sans_box := false) -> bool:
	if _fil != null: souci = "Encore un instant : la box répond à la demande d'avant."; change.emit(); return false
	quitter()
	if not sans_box and Relais.adresse() != "":
		_pair = Relais.new()
		if _pair.ouvrir() == OK: _brancher(); moi = 1; etat = "ouvre"; _attente = 8.0; change.emit(); return true
	return _inviter_direct(sans_box)

func _inviter_direct(sans_box := false) -> bool:
	_pair = ENetMultiplayerPeer.new()
	for i in 16:
		if _pair.create_server(PORT + i, MAX - 1) == OK: _port = PORT + i; break
	if _port == 0: _pair = null; etat = "seul"; souci = "Impossible d'ouvrir la partie sur ce PC."; change.emit(); return false
	_pair.host.compress(ENetConnection.COMPRESS_RANGE_CODER); _brancher(); moi = 1; code_maison = coder(_maison(), _port)
	etat = "invite" if sans_box else "ouvre"; change.emit()
	if not sans_box: _fil = Thread.new(); _fil.start(_ouvrir.bind(_port))
	return true

## demande à la box de laisser entrer les amis (UPnP) : quelques secondes, donc à part
func _ouvrir(port: int) -> void:
	var u := UPNP.new(); var c := ""; var pb := "Ta box n'ouvre pas le passage toute seule : ce code ne marche que sur le même wifi."
	if u.discover(2500) == UPNP.UPNP_RESULT_SUCCESS and u.get_gateway() != null and u.get_gateway().is_valid_gateway():
		var r := u.add_port_mapping(port, port, "Powder", "UDP", 0)
		if r != UPNP.UPNP_RESULT_SUCCESS: r = u.add_port_mapping(port, port, "Powder", "UDP", 7200)      # certaines box refusent une ouverture sans fin
		if r == UPNP.UPNP_RESULT_SUCCESS:
			var ip := u.query_external_address()
			if _privee(ip): pb = "Ton opérateur partage ton adresse Internet entre plusieurs clients : demande plutôt à un ami d'inviter."; u.delete_port_mapping(port, "UDP")
			else: c = coder(ip, port); pb = ""
	_ouvert.call_deferred(u, c, pb)

func _ouvert(u: UPNP, c: String, pb: String) -> void:
	if _fil != null and _fil.is_started(): _fil.wait_to_finish()
	_fil = null; _upnp = u if c != "" else null; _port_box = decoder(c)[1] if c != "" else 0
	if etat != "ouvre": _refermer(); return
	code = c; souci = pb; etat = "invite"; change.emit()

func _refermer() -> void:
	if _upnp != null: _upnp.delete_port_mapping(_port_box, "UDP"); _upnp = null

func rejoindre(c: String) -> bool:
	var l := c.to_upper().replace("-", "").replace(" ", "")
	if l.length() == 6 and Relais.adresse() != "" and Array(l.split("")).all(func(x): return LETTRES.contains(x)):
		quitter(); _pair = Relais.new()
		if _pair.rejoindre(l) != OK: _pair = null; souci = "Impossible de se connecter."; change.emit(); return false
		_brancher(); etat = "rejoint"; _attente = 12.0; change.emit(); return true
	var q := decoder(c)
	if q.is_empty(): souci = "Ce code n'est pas bon : vérifie chaque signe."; change.emit(); return false
	return rejoindre_adresse(q[0], q[1])

func rejoindre_adresse(ip: String, port: int) -> bool:
	quitter(); _pair = ENetMultiplayerPeer.new()
	if _pair.create_client(ip, port) != OK: _pair = null; souci = "Impossible de se connecter."; change.emit(); return false
	_pair.host.compress(ENetConnection.COMPRESS_RANGE_CODER); _brancher(); etat = "rejoint"; _attente = 12.0; change.emit(); return true

func _brancher() -> void:
	souci = ""; _pair.peer_disconnected.connect(_perdu); _dernier = PackedByteArray()

func quitter(pourquoi := "") -> void:
	var avant := etat
	if _pair != null:
		if _pair.get_connection_status() != MultiplayerPeer.CONNECTION_DISCONNECTED:
			if etat == "invite" or etat == "ouvre" or etat == "ami": _dire(_paquet(PARTI, moi), 0); _pair.poll()
			_pair.close()
		_pair = null
	for id in amis.keys(): _oublier(id)
	if _fil == null: _refermer()
	etat = "seul"; code = ""; code_maison = ""; souci = pourquoi; _port = 0; _sales.clear(); _tops.clear(); _top_t = 0.0; _siege = []
	if avant != "seul": change.emit()

func _exit_tree() -> void:
	quitter()
	if _fil != null and _fil.is_started(): _fil.wait_to_finish()

func _perdu(id: int) -> void:
	if etat == "ami" or etat == "rejoint":
		if id == 1: quitter.call_deferred("La partie est finie."); annonce.emit("La partie est finie")
	elif amis.has(id): _depart(id); _dire(_paquet(PARTI, id), 0, id)

# ---------------------------------------------------------------- paquets
func _paquet(type: int, id: int) -> PackedByteArray:
	var b := PackedByteArray(); b.resize(5); b[0] = type; b.encode_u32(1, id); return b

func _dire(b: PackedByteArray, a: int, sauf := 0, sur := true) -> void:
	if _pair == null or _pair.get_connection_status() != MultiplayerPeer.CONNECTION_CONNECTED: return
	_pair.transfer_mode = MultiplayerPeer.TRANSFER_MODE_RELIABLE if sur else MultiplayerPeer.TRANSFER_MODE_UNRELIABLE_ORDERED
	if a == 0 and _pair is Relais and (moi == 1 or not sur):          # le relais distribue lui-même : un seul envoi pour tous
		_pair.sauf = sauf; _pair.set_target_peer(0); _pair.put_packet(b)
	elif a == 0 and moi == 1:
		for id in amis:
			if id != sauf: _pair.set_target_peer(id); _pair.put_packet(b)
	else: _pair.set_target_peer(1 if a == 0 else a); _pair.put_packet(b)

func _carte(id: int, n: String, f: Array) -> PackedByteArray:
	var b := _paquet(FICHE, id); for v in f: b.append(clampi(int(v), 0, 255))
	b.append_array(n.to_utf8_buffer()); return b

func update(dt: float) -> void:
	_t += dt
	if _pair == null: return
	_pair.poll()
	if _pair == null: return
	var st: int = _pair.get_connection_status()
	if etat == "ouvre" and _pair is Relais:
		_attente -= dt
		if st == MultiplayerPeer.CONNECTION_CONNECTED: code = _pair.code.substr(0, 3) + "-" + _pair.code.substr(3); etat = "invite"; change.emit()
		elif st == MultiplayerPeer.CONNECTION_DISCONNECTED or _attente < 0.0: _pair.close(); _pair = null; _inviter_direct()      # le relais ne répond pas : on essaie par la box
		return
	if etat == "rejoint":
		_attente -= dt
		if st == MultiplayerPeer.CONNECTION_CONNECTED and _attente < 100.0:
			moi = _pair.get_unique_id(); var b := _paquet(SALUT, moi); b.append(VERSION); b.append_array(_carte(moi, nom, fiche).slice(5)); _dire(b, 1); _attente = 106.0
		if st == MultiplayerPeer.CONNECTION_DISCONNECTED or _attente < 0.0 or (_attente > 90.0 and _attente < 100.0):
			quitter("Pas de réponse. Le code est peut-être ancien, ou la partie fermée."); change.emit(); return
	elif st == MultiplayerPeer.CONNECTION_DISCONNECTED: quitter("La partie est finie."); return
	while _pair != null and _pair.get_available_packet_count() > 0:
		var de: int = _pair.get_packet_peer(); var b: PackedByteArray = _pair.get_packet()
		if de == 1: _hote_vu = _t
		if b.size() >= 5 and b.size() <= 2000: _lire(de, b)
	if _pair == null: return
	if etat == "ami" and relaye() and _t - _hote_vu > 20.0: quitter("La partie est coupée : celui qui invitait ne répond plus."); annonce.emit("La partie est coupée"); return      # son PC s'est éteint d'un coup
	if etat == "ami":
		_top_t -= dt
		if _top_t <= 0.0: _top_t = 0.4 if _tops.size() < 5 else 5.0; var b := _paquet(TOP, moi); b.resize(13); b.encode_double(5, _t); _dire(b, 1, 0, false)
	if moi == 1 and ensemble():
		_h -= dt
		if _h <= 0.0 and horloge.is_valid(): _h = 1.0; var b := _paquet(HEURE, 1); b.resize(13); b.encode_double(5, horloge.call()); _dire(b, 0, 0, false)

func _lire(de: int, b: PackedByteArray) -> void:
	var id := b.decode_u32(1); var hote := moi == 1
	if hote:
		id = de                                                       # un ami ne parle que pour lui-même
		if b[0] in [ACCUEIL, REFUS, HEURE] or (b[0] != SALUT and not amis.has(de)): return
	elif de != 1:
		if b[0] != POSE or not relaye(): return                       # par le relais, les poses arrivent droit de chacun
		id = de
	if etat == "rejoint" and not b[0] in [ACCUEIL, REFUS]: return
	match b[0]:
		SALUT:
			if not hote or b.size() < 7 or (b[5] == VERSION and b.size() < 11) or amis.has(de): return
			if b[5] != VERSION: _dire(_paquet(REFUS, VERSION), de); return
			var a := _nouveau(de, b.slice(6)); _dire(_paquet(ACCUEIL, de), de); _dire(_carte(1, nom, fiche), de)
			for k in amis:
				if k != de: _dire(_carte(k, amis[k].nom, amis[k].fiche), de)
			_dire(_carte(de, a.nom, a.fiche), 0, de); annonce.emit(a.nom + " arrive")
		ACCUEIL: etat = "ami"; _hote_vu = _t; change.emit(); annonce.emit("Tu as rejoint la partie")
		REFUS: quitter("Vous n'avez pas la même version du jeu : mettez-la à jour tous les deux."); change.emit()
		FICHE:
			if b.size() < 10 or (not hote and id == moi): return
			if amis.has(id): _habiller(amis[id], b.slice(5)); change.emit()
			elif not hote and amis.size() < MAX: var a := _nouveau(id, b.slice(5)); if etat == "ami" and id != 1: annonce.emit(a.nom + " arrive")
			if hote: _dire(_carte(id, amis[id].nom, amis[id].fiche), 0, id)
		POSE:
			if not amis.has(id): return
			var p := lire_pose(b, 5)
			if p.is_empty(): return
			_recevoir(amis[id], p)
			if hote and not relaye(): b.encode_u32(1, id); _dire(b, 0, id, false)
		PARTI:
			if hote: _depart(id); _dire(_paquet(PARTI, id), 0, id)
			elif id == 1: quitter("La partie est finie."); change.emit(); annonce.emit("La partie est finie")
			else: _depart(id)
		NOUVELLE:
			if not amis.has(id) or b.size() > 125: return
			annonce.emit("%s : %s" % [amis[id].nom, b.slice(5).get_string_from_utf8().left(60)])
			if hote: b.encode_u32(1, id); _dire(b, 0, id)
		HEURE:
			if not hote and b.size() == 13 and is_finite(b.decode_double(5)) and regle.is_valid() and _tops.is_empty(): regle.call(b.decode_double(5))      # approchée, le temps d'avoir mieux (ou si l'hôte a une version plus ancienne)
		TOP: if hote and b.size() == 13 and horloge.is_valid(): var c := _paquet(TOC, de); c.append_array(b.slice(5)); c.resize(21); c.encode_double(13, horloge.call()); _dire(c, de, 0, false)
		TOC:
			if hote or b.size() != 21: return
			var ar: float = _t - b.decode_double(5); var h := b.decode_double(13)
			if not (ar >= 0.0 and ar < 3.0) or not is_finite(h) or absf(h) > 1e9: return
			if not _tops.is_empty() and absf(h + ar * 0.5 - _t - _tops[-1][1]) > (ar + _tops[-1][0]) * 0.5 + 0.1: _tops.clear()      # son jeu s'est figé un moment : les anciennes mesures ne valent plus rien
			_tops.append([ar, h + ar * 0.5 - _t, _t]); if _tops.size() > 8: _tops.pop_front()
			var mieux: Array = _tops[-1]; for q in _tops: if q[0] - q[2] * 0.004 < mieux[0] - mieux[2] * 0.004: mieux = q      # à trajet égal, la plus récente
			if regle.is_valid(): regle.call(_t + mieux[1])
		SIEGE:
			if not amis.has(id) or b.size() != 13: return
			_assoit(amis[id], b.decode_float(5), b[9], b.decode_u16(10), b[12])
			if hote: b.encode_u32(1, id); _dire(b, 0, id)
		PING:
			if not amis.has(id) or b.size() != 14: return
			var p := Vector2(b.decode_float(6), b.decode_float(10))
			if b[5] == 0: amis[id].ping = Vector2.INF
			elif p.is_finite() and Annexe.rect().has_point(p): amis[id].ping = p
			else: return
			if hote: b.encode_u32(1, id); _dire(b, 0, id)
		CHRONO:
			if not amis.has(id) or b.size() < 12 or b.size() > 700 or 12 + b[11] > b.size(): return
			var temps := b.decode_float(7); var a: Ami = amis[id]
			if is_finite(temps):
				var avant := chrono_de(a); var c := {"title": b.slice(12, 12 + b[11]).get_string_from_utf8().left(60), "time": clampf(temps, -1.0, 36000.0), "info": b.slice(12 + b[11]).get_string_from_utf8().left(200), "hot": clampi(b[6], 0, 2) - 1, "court": b[5] == 1, "recu": _t}
				if c.court and avant.get("court", false) and avant.title == c.title and absf(avant.time - c.time) < 0.3: c.time = lerpf(avant.time, c.time, 0.25)      # les messages n'arrivent pas tous aussi vite : les chiffres ne sautent pas
				a.chrono = c if b[5] > 0 else {}
			if hote: b.encode_u32(1, id); _dire(b, 0, id)

## notre ping, à chaque image ; dit aux autres dès qu'il change, et de nouveau quand quelqu'un arrive
var _ping_dit = null
func ping(p: Vector2) -> void:
	if not ensemble(): _ping_dit = null; return
	if _ping_dit != null and _ping_dit == p: return
	_ping_dit = p; var b := _paquet(PING, moi); b.resize(14); b[5] = int(p != Vector2.INF); b.encode_float(6, p.x if b[5] else 0.0); b.encode_float(10, p.y if b[5] else 0.0); _dire(b, 0)

## notre chrono, à chaque image, tel que le panneau l'affiche ({} : rien) : dit aux autres dès qu'il change, puis deux fois par seconde ; entre deux, ils comptent eux-mêmes
var _ch := {}
var _ch_t := 0.0
var _ch_fige := 9.0                   # depuis quand le temps n'avance plus : pause, arrivée
func chrono(dt: float, c: Dictionary) -> void:
	if not ensemble(): _ch = {}; return
	_ch_t -= dt; var temps := float(c.get("time", -1.0)); var d := temps - float(_ch.get("time", -1.0)); _ch_fige = 0.0 if d != 0.0 else _ch_fige + dt
	var n := {"title": str(c.get("title", "")), "info": str(c.get("info", "")), "etat": 0 if c.is_empty() else 1 if temps >= 0.0 and _ch_fige < 0.25 else 2, "time": temps}
	var dire: bool = d < 0.0 or ["title", "info", "etat"].any(func(k): return n[k] != _ch.get(k, 0 if k == "etat" else "")); _ch = n
	if not dire and (n.etat == 0 or _ch_t > 0.0): return
	_ch_t = 0.5 if n.etat == 1 else 2.0
	var t: PackedByteArray = n.title.left(40).to_utf8_buffer(); var b := _paquet(CHRONO, moi); b.resize(12); b[5] = n.etat; b[6] = int(c.get("hot", 0)) + 1; b.encode_float(7, temps); b[11] = t.size(); b.append_array(t)
	b.append_array(n.info.replace("\nR : recommencer", "").replace("ton record", "son record").replace("tu as quitté la piste", "sortie de piste").left(150).to_utf8_buffer()); _dire(b, 0)

## celui d'un ami, maintenant ; vide s'il n'en a pas, ou s'il ne dit plus rien
func chrono_de(a: Ami) -> Dictionary:
	if a == null or a.chrono.is_empty() or _t - a.chrono.recu > 8.0: return {}
	var c := a.chrono.duplicate(); if c.court and c.time >= 0.0: c.time += minf(_t - c.recu, 1.5)
	return c

## notre siège, à chaque image ; dit aux autres dès qu'il change : [ligne, numéro du siège, numéro de la place], ou [] debout.
## Deux joueurs sur la même place au même instant : celui qui a le plus petit numéro la garde
func siege(s: Skier) -> void:
	gare.ensemble(ensemble()); if not ensemble(): return
	var n := s.assis
	if not n.is_empty() and gare.voisins.any(func(v): return v.id < moi and not v.part and v.c.i == n.i and is_same(v.c.l, n.l) and absf(v.x - n.x) < 0.3): s.pousse_toi(); n = s.assis
	var q := [] if n.is_empty() else [n.l.no, n.i, roundi(n.x / 0.52 + (n.l.places - 1) * 0.5)]
	if q == _siege: return
	_siege = q; var b := _paquet(SIEGE, moi); b.resize(13); b.encode_float(5, _t); b[9] = q[0] if q.size() == 3 else 255; b.encode_u16(10, q[1] if q.size() == 3 else 0); b[12] = q[2] if q.size() == 3 else 0; _dire(b, 0)

## un ami vient de s'asseoir (ligne no, siège i, place n) ou de se lever (no : 255). Sa place est prise tout de suite ; à l'image, il s'y assoit quand sa pose, un peu en retard, y arrive
func _assoit(a: Ami, t: float, no: int, i: int, n: int) -> void:
	if gare == null or not is_finite(t): return
	if no == 255:
		if not a.siege.is_empty(): a.siege.v.part = true; a.siege.fin = t
		return
	if no >= gare.lines.size(): return
	var l: Dictionary = gare.lines[no]
	if not l.has("places") or not Station.LIBRES.has(l.places) or i >= l.n or n >= l.places: return
	a.siege = {"v": gare.voisin(a.id, l, i, n), "t": t, "fin": INF}

func _leve(a: Ami) -> void:
	if not a.siege.is_empty(): gare.voisin_part(a.id); a.siege = {}

## une figure posée, une médaille : les autres le lisent
func nouvelle(t: String) -> void:
	if ensemble(): var b := _paquet(NOUVELLE, moi); b.append_array(t.left(60).to_utf8_buffer()); _dire(b, 0)

func se_presenter(n: String, f: Array) -> void:
	n = propre(n); if n == nom and f == fiche: return
	nom = n; fiche = f; if ensemble(): _dire(_carte(moi, nom, fiche), 0)

# ---------------------------------------------------------------- les autres skieurs
func _nouveau(id: int, f: PackedByteArray) -> Ami:
	var a := Ami.new(); a.id = id; a.corps = SkierBody.new(); add_child(a.corps); a.corps.position = Vector3(0, -4000, 0); amis[id] = a; _ping_dit = null; _siege = [-1]      # le nouveau venu doit savoir où l'on est assis
	a.badge = Label3D.new(); a.badge.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED; a.badge.billboard = BaseMaterial3D.BILLBOARD_ENABLED; a.badge.fixed_size = true; a.badge.pixel_size = 0.0011; a.badge.font_size = 34; a.badge.outline_size = 8; a.badge.modulate = Color(1, 1, 1, 0.92); a.badge.outline_modulate = Color(0.04, 0.08, 0.14, 0.75)
	if police != null: a.badge.font = police
	a.badge.visible = false; add_child(a.badge); _habiller(a, f); change.emit(); return a

func _habiller(a: Ami, f: PackedByteArray) -> void:
	a.nom = propre(f.slice(5).get_string_from_utf8()); a.badge.text = a.nom
	a.fiche = [clampi(f[0], 0, SkierBody.WEAR.size() - 1), clampi(f[1], 0, Skis.MAX), clampi(f[2], 0, SkierBody.LENS.size() - 1), clampi(f[3], 0, 1), clampi(f[4], 0, Casques.LISTE.size() - 1)]
	a.corps.wear(a.fiche[0]); Skis.poser(a.corps.skis, a.fiche[1]); a.corps.lens(a.fiche[2]); a.corps.set_bag(a.fiche[3] > 0); a.corps.casque(a.fiche[4])

func _depart(id: int) -> void:
	if amis.has(id): annonce.emit(amis[id].nom + " est parti"); _oublier(id); change.emit()

func _oublier(id: int) -> void:
	if amis.has(id): _leve(amis[id]); amis[id].corps.queue_free(); amis[id].badge.queue_free(); amis.erase(id)

func _recevoir(a: Ami, p: Dictionary) -> void:
	var e: float = _t - p.t
	if e < a.ecart or e - a.ecart > 3.0: a.ecart = e
	else: a.ecart += minf(0.0004, e - a.ecart)                      # les deux horloges glissent un peu l'une par rapport à l'autre
	if not a.poses.is_empty():
		if p.t <= a.poses[-1].t: return
		if p.pos.distance_to(a.poses[-1].pos) > 25.0 + 90.0 * (p.t - a.poses[-1].t): a.poses.clear()      # téléporté : on ne le fait pas traverser la vallée
	a.poses.append(p); a.vu = _t
	if a.poses.size() > 40: a.poses.pop_front()

## à chaque image, après le mouvement du joueur : place les autres
func montrer(cam: Vector3) -> void:
	for id in amis:
		var a: Ami = amis[id]; a.badge.visible = false      # avant sa première pose, il attend loin sous la montagne plutôt que caché : la carte graphique le connaît dès le départ
		if a.poses.is_empty(): continue
		var t := _t - a.ecart - (RETARD if not relaye() else RETARD_RELAIS)
		while a.poses.size() > 2 and a.poses[1].t <= t: a.poses.pop_front()
		var p: Dictionary = a.poses[0]; var q: Dictionary = a.poses[mini(1, a.poses.size() - 1)]
		var u := 1.0 if q.t <= p.t else clampf((t - p.t) / (q.t - p.t), 0.0, 1.0)
		var plus := clampf(t - q.t, 0.0, 0.25)                      # paquet en retard : il continue sur sa lancée, un quart de seconde
		var o: Vector3 = (p.pos as Vector3).cubic_interpolate(q.pos, p.pos - p.vel * (q.t - p.t), q.pos + q.vel * (q.t - p.t), u) + q.vel * plus
		var r: Quaternion = (p.rot as Quaternion).slerp(q.rot, u); a.vel = (p.vel as Vector3).lerp(q.vel, u)
		if not a.siege.is_empty():      # assis : collé à son siège tel qu'il est chez nous, le retard du réseau ne se voit plus
			var c: Dictionary = a.siege.v.c; var S := (c.T as Transform3D) * Transform3D(Basis(), Station.PIEDS + Vector3(a.siege.v.x, 0, 0)); var la: bool = t >= a.siege.t and t < a.siege.fin and S.origin.distance_to(o) < 9.0 and c.s < c.l.half
			a.tenu = move_toward(a.tenu, 1.0 if la else 0.0, clampf(_t - a._tv, 0.0, 0.1) / 0.45); var w := smoothstep(0.0, 1.0, a.tenu); o = o.lerp(S.origin, w); r = r.slerp(S.basis.get_rotation_quaternion(), w)
			if a.tenu <= 0.0 and t > a.siege.fin: _leve(a)
		a._tv = _t; a.pos = o; var f := Basis(r).z; a.cap = atan2(f.x, f.z)
		a.corps.global_transform = Transform3D(Basis(r), o); var d := cam.distance_to(o)
		a.badge.visible = d > 3.5 and d < 1500.0; a.badge.global_position = o + Vector3(0, 2.05 + d * 0.012, 0)
		a.corps.visible = d < 1200.0
		if d < 1200.0: poser(a.corps, p, q, u)

func _au_repos(sk: Skeleton3D) -> void:
	if _repos.is_empty(): _repos = {"r": range(sk.get_bone_count()).map(func(i): return sk.get_bone_rest(i).basis.get_rotation_quaternion()), "p": range(sk.get_bone_count()).map(func(i): return sk.get_bone_rest(i).origin)}

func poser(c: SkierBody, p: Dictionary, q: Dictionary, u: float) -> void:
	_au_repos(c.sk)
	for i in c.sk.get_bone_count():
		c.sk.set_bone_pose_rotation(i, ((p.os.get(i, _repos.r[i])) as Quaternion).slerp(q.os.get(i, _repos.r[i]), u))
		if p.dep.has(i) or q.dep.has(i) or c.sk.get_bone_pose_position(i) != _repos.p[i]: c.sk.set_bone_pose_position(i, (_repos.p[i] + p.dep.get(i, Vector3.ZERO)).lerp(_repos.p[i] + q.dep.get(i, Vector3.ZERO), u))
	var k := 0
	for n: Node3D in c.skis + c.cuffs + c.poles: n.transform = (p.mat[k] as Transform3D).interpolate_with(q.mat[k], u); k += 1

# ---------------------------------------------------------------- la pose, tenue dans 200 à 400 octets
static func _q(b: PackedByteArray, q: Quaternion) -> void:
	q = q.normalized(); if q.w < 0.0: q = -q
	var k := b.size(); b.resize(k + 6); b.encode_s16(k, roundi(q.x * 32767.0)); b.encode_s16(k + 2, roundi(q.y * 32767.0)); b.encode_s16(k + 4, roundi(q.z * 32767.0))
static func _dq(b: PackedByteArray, k: int) -> Quaternion:
	var v := Vector3(b.decode_s16(k), b.decode_s16(k + 2), b.decode_s16(k + 4)) / 32767.0
	return Quaternion(v.x, v.y, v.z, sqrt(maxf(0.0, 1.0 - v.length_squared()))).normalized()
static func _v(b: PackedByteArray, v: Vector3) -> void:
	var k := b.size(); b.resize(k + 6); b.encode_half(k, v.x); b.encode_half(k + 2, v.y); b.encode_half(k + 4, v.z)
static func _dv(b: PackedByteArray, k: int) -> Vector3: return Vector3(b.decode_half(k), b.decode_half(k + 2), b.decode_half(k + 4))

func ecrire_pose(b: PackedByteArray, c: SkierBody, vel: Vector3, bas := 0.0) -> void:
	_au_repos(c.sk); var n := c.sk.get_bone_count(); var g := c.global_transform; var k := b.size()
	b.resize(k + 16); b.encode_float(k, _t); b.encode_float(k + 4, g.origin.x); b.encode_float(k + 8, g.origin.y + bas); b.encode_float(k + 12, g.origin.z)
	_q(b, g.basis.get_rotation_quaternion()); _v(b, vel); b.append(n); var m := b.size(); b.resize(m + 2 * ((n + 7) / 8)); var h := (n + 7) / 8
	for i in n:
		var r := c.sk.get_bone_pose_rotation(i)
		if r.angle_to(_repos.r[i]) > 0.004: b[m + i / 8] |= 1 << (i % 8); _q(b, r)
	for i in n:
		var d: Vector3 = c.sk.get_bone_pose_position(i) - _repos.p[i]
		if d.length() > 0.0008: b[m + h + i / 8] |= 1 << (i % 8); _v(b, d)
	for e: Node3D in c.skis + c.cuffs + c.poles: _v(b, e.transform.origin); _q(b, e.transform.basis.get_rotation_quaternion())

## {} si le paquet n'est pas une pose entière et sensée : rien de ce qui vient du réseau n'est cru sur parole
static func lire_pose(b: PackedByteArray, k: int) -> Dictionary:
	if b.size() < k + 29: return {}
	var p := {"t": b.decode_float(k), "pos": Vector3(b.decode_float(k + 4), b.decode_float(k + 8), b.decode_float(k + 12)), "rot": _dq(b, k + 16), "vel": _dv(b, k + 22), "os": {}, "dep": {}, "mat": []}
	if not is_finite(p.t) or not p.pos.is_finite() or p.pos.length() > 20000.0 or not p.vel.is_finite() or p.vel.length() > 120.0: return {}
	var n := b[k + 28]; var h := (n + 7) / 8; var m := k + 29; k = m + 2 * h
	if n > 120 or b.size() < k: return {}
	for i in n:
		if b[m + i / 8] >> (i % 8) & 1:
			if b.size() < k + 6: return {}
			p.os[i] = _dq(b, k); k += 6
	for i in n:
		if b[m + h + i / 8] >> (i % 8) & 1:
			if b.size() < k + 6: return {}
			var d := _dv(b, k); k += 6
			if not d.is_finite() or d.length() > 5.0: return {}
			p.dep[i] = d
	if b.size() != k + 72: return {}
	for i in 6:
		var o := _dv(b, k)
		if not o.is_finite() or o.length() > 60.0: return {}
		p.mat.append(Transform3D(Basis(_dq(b, k + 6)), o)); k += 12
	return p

## bas : de combien le corps est couché dans le creux qu'il a fait ; ce creux n'existe que chez nous, on l'envoie donc posé sur la neige (sinon l'ami le voit enterré)
## « Je ne vois pas mon ami » : son corps est refait à neuf, et tout ce qui peut expliquer qu'on ne le voie pas est rendu en texte (rien de personnel : ni nom, ni adresse)
func refaire(cam: Camera3D) -> String:
	var t := ""
	for id in amis:
		var a: Ami = amis[id]; var c := a.corps; var os := c.sk.global_transform * c.sk.get_bone_global_pose(0).origin; var vus := 0; var calques := 0; var tri := 0
		for mi: MeshInstance3D in c.find_children("*", "MeshInstance3D", true, false): if mi.is_visible_in_tree(): vus += 1; calques |= mi.layers; tri += int(mi.mesh == null)
		t += "ami : à %.1f m, vu il y a %.2f s, %d poses, corps %s, à l'écran %s, %d pièces visibles (%d vides), calques %d, bassin à %s, taille %s, assis %s\n" % [cam.global_position.distance_to(a.pos), _t - a.vu, a.poses.size(), c.is_visible_in_tree(), cam.is_position_in_frustum(a.pos + Vector3(0, 1, 0)), vus, tri, calques, os - a.pos, c.global_basis.get_scale(), not a.siege.is_empty()]
		c.queue_free(); a.corps = SkierBody.new(); add_child(a.corps); a.corps.position = Vector3(0, -4000, 0); var f := a.fiche; a.corps.wear(f[0]); Skis.poser(a.corps.skis, f[1]); a.corps.lens(f[2]); a.corps.set_bag(f[3] > 0); a.corps.casque(f[4])
	return t + "relais %s, hôte %s, œil : calques %d, portée %.0f\n" % [relaye(), moi == 1, cam.cull_mask, cam.far]

## envoie sa propre pose ; immobile (menu, pause), quatre fois par seconde suffisent
func envoyer(dt: float, c: SkierBody, vel: Vector3, bas := 0.0) -> void:
	if not ensemble(): return
	_envoi -= dt; if _envoi > 0.0: return
	var b := _paquet(POSE, moi); ecrire_pose(b, c, vel, bas); var fixe := b.slice(9) == _dernier; _dernier = b.slice(9)
	_envoi = 0.25 if fixe else maxf(0.0, _envoi + CADENCE); _dire(b, 0, 0, false)
