## Le chemin par Internet : deux joueurs qui se connectent chacun vers le relais (dossier relais/), et non l'un vers l'autre. Aucune box à régler.
## Se manie comme la connexion directe d'ENet dont Reseau se sert par ailleurs, avec en plus l'envoi à tous d'un seul coup.
class_name Relais
extends RefCounted

signal peer_disconnected(id: int)
const ADRESSE := "wss://powder-relais.powder-ski.workers.dev"      # le relais en service ; vide : pas de relais, connexion directe seulement
static var coupe := false              # essais automatiques : ne pas aller sur Internet
const LOT := 0.09                      # les poses partent groupées, une dizaine de messages par seconde : le relais gratuit en compte 100 000 par jour
const LOURD := 12000                   # octets en attente : la connexion ne suit pas, mieux vaut sauter des poses que prendre du retard

var transfer_mode := MultiplayerPeer.TRANSFER_MODE_RELIABLE
var sauf := 0                          # « à tous, sauf »
var code := ""                         # donné par le relais
var _ws := WebSocketPeer.new()
var _moi := 0
var _cible := 1
var _recus: Array = []                 # [de qui, paquet]
var _lot := PackedByteArray()          # poses en attente, pour tous
var _lot_t := 0
var _fini := false

static func adresse() -> String:
	for a in OS.get_cmdline_user_args(): if a.begins_with("--relais="): return a.substr(9)
	return "" if coupe else ADRESSE

func ouvrir() -> int: return _aller("/ouvrir")
func rejoindre(c: String) -> int: return _aller("/salle/" + c)
func _aller(ou: String) -> int:
	_ws.inbound_buffer_size = 1 << 18; _ws.outbound_buffer_size = 1 << 17; _ws.heartbeat_interval = 15.0
	return _ws.connect_to_url(adresse() + ou)

func poll() -> void:
	if _fini: return
	_ws.poll()
	while _ws.get_available_packet_count() > 0:
		var b := _ws.get_packet(); if b.size() < 3: continue
		if b[0] == 0:
			if b[1] == 1: _moi = b[2]; code = b.slice(3).get_string_from_ascii(); _ws.set_no_delay(true)
			elif b[1] == 2: peer_disconnected.emit(b[2])
			continue
		var k := 1
		while k + 2 <= b.size():
			var n := b.decode_u16(k); k += 2
			if n == 0 or k + n > b.size(): break
			_recus.append([b[0], b.slice(k, k + n)]); k += n
	if not _lot.is_empty() and Time.get_ticks_msec() - _lot_t >= LOT * 1000.0: _vider()
	if _ws.get_ready_state() >= WebSocketPeer.STATE_CLOSING:          # dès l'annonce de la fin : la fermeture elle-même peut traîner
		_fini = true
		if _moi > 1: peer_disconnected.emit(1)

func get_connection_status() -> int:
	if _fini: return MultiplayerPeer.CONNECTION_DISCONNECTED
	return MultiplayerPeer.CONNECTION_CONNECTED if _moi > 0 else MultiplayerPeer.CONNECTION_CONNECTING
func get_unique_id() -> int: return _moi
func set_target_peer(id: int) -> void: _cible = id
func get_available_packet_count() -> int: return _recus.size()
func get_packet_peer() -> int: return _recus[0][0]
func get_packet() -> PackedByteArray: return _recus.pop_front()[1]

func put_packet(b: PackedByteArray) -> void:
	var c := PackedByteArray([0, 0]); c.encode_u16(0, b.size()); c.append_array(b)
	if transfer_mode != MultiplayerPeer.TRANSFER_MODE_RELIABLE and _cible == 0 and sauf == 0:
		if _ws.get_current_outbound_buffered_amount() > LOURD: return
		if _lot.is_empty(): _lot_t = Time.get_ticks_msec()
		_lot.append_array(c)
		if _lot.size() > 3000: _vider()
		return
	_vider(); _ws.send(PackedByteArray([_cible, sauf if _cible == 0 else 0]) + c)

func _vider() -> void:
	if not _lot.is_empty(): _ws.send(PackedByteArray([0, 0]) + _lot); _lot.clear()

func close() -> void:
	if not _fini: _vider(); _ws.close(); _ws.poll(); _fini = true
	_moi = 0
