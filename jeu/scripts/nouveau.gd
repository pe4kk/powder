## Une version plus récente est-elle en ligne ? Demandé au démarrage puis tous les quarts d'heure : deux cents octets, lus sur un autre fil. Sans Internet, rien ne se passe.
## Seulement dans la version installée par Powder.exe (elle seule connaît son numéro) ; c'est lui qui met à jour, au lancement suivant.
class_name Nouveau
extends Node

const LISTE := "https://raw.githubusercontent.com/pe4kk/powder/telechargement/version.json"
const TOUS := 900.0
static var version := ""      # la plus récente, si elle dépasse la nôtre
signal trouve
var _r: HTTPRequest
var _t := 4.0
var _liste := LISTE
var _ici := ""

func _init(ici := "", liste := LISTE) -> void: _ici = ici if ici != "" else str(ProjectSettings.get_setting("application/config/version", "")); _liste = liste; process_mode = Node.PROCESS_MODE_ALWAYS
func _ready() -> void:
	if _ici == "" or (Relais.coupe and _liste == LISTE): set_process(false); return
	_r = HTTPRequest.new(); _r.timeout = 20.0; _r.use_threads = true; _r.accept_gzip = false; _r.body_size_limit = 262144; add_child(_r); _r.request_completed.connect(_recu)
func _process(dt: float) -> void:
	_t -= dt
	if _t <= 0.0: _t = TOUS; _r.request(_liste, PackedStringArray(["User-Agent: Powder", "Range: bytes=0-199"]))
func _recu(res: int, code: int, _h: PackedStringArray, b: PackedByteArray) -> void:
	if res != HTTPRequest.RESULT_SUCCESS or not code in [200, 206]: return
	var v := lit(b.slice(0, 200).get_string_from_ascii())
	if v != "" and apres(v, _ici) and v != version: version = v; trouve.emit()
static func lit(t: String) -> String:
	var e := RegEx.create_from_string("\"version\":\\s*\"([0-9]+(?:\\.[0-9]+){1,3})\"").search(t); return e.get_string(1) if e != null else ""
## a est-elle plus récente que b ? 0.10.0 vient après 0.9.0
static func apres(a: String, b: String) -> bool:
	var x := a.split("."); var y := b.split(".")
	for i in maxi(x.size(), y.size()): var d := (int(x[i]) if i < x.size() else 0) - (int(y[i]) if i < y.size() else 0); if d != 0: return d > 0
	return false
