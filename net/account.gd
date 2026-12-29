## Account del giocatore: parla con account/server.py. Vive nel menu principale.
## Qui non si salva mai la password, solo la chiave d'accesso ricevuta dal server.
extends Node

signal changed                 # entrato, uscito o profilo cambiato

static var file := "user://account.cfg"   # i test usano un altro file

var url := ""                  # vuoto: account non richiesti (prove con un server locale)
var token := ""
var me := {}


## Con "--server=" (prove) gli account si usano solo se c'e' anche "--account=".
static func server_url() -> String:
	var local := false
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--account="):
			return a.trim_prefix("--account=")
		local = local or a.begins_with("--server=")
	var cfg: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/server.json"))
	return str(cfg.get("account", "")) if cfg is Dictionary and not local else ""


func _ready() -> void:
	url = server_url()
	var cfg := ConfigFile.new()
	if url != "" and cfg.load(file) == OK:
		token = str(cfg.get_value("account", "chiave", ""))


func on() -> bool:
	return url != ""


func inside() -> bool:
	return token != ""


## Manda una richiesta. La risposta contiene "error", con il testo da mostrare, se qualcosa non va.
func ask(what: String, data := {}) -> Dictionary:
	var http := HTTPRequest.new()
	http.timeout = 20.0
	add_child(http)
	var body: Dictionary = data.duplicate()
	if token != "":
		body.token = token
	var out := {"error": "Il server degli account non risponde. Riprova tra poco."}
	if http.request("%s/%s" % [url, what], ["Content-Type: application/json"], HTTPClient.METHOD_POST, JSON.stringify(body)) == OK:
		var r: Array = await http.request_completed
		var got: Variant = JSON.parse_string(r[3].get_string_from_utf8()) if r[0] == HTTPRequest.RESULT_SUCCESS else null
		if got is Dictionary and (r[1] == 200 or got.has("error")):
			out = got
			if r[1] == 401:
				_keep("")
	http.queue_free()
	if out.get("token") is String:
		_keep(out.token)
	if out.get("me") is Dictionary:
		me = out.me
		changed.emit()
	return out


func leave() -> void:
	await ask("logout")
	_keep("")


func _keep(key: String) -> void:
	token = key
	if key == "":
		me = {}
	var cfg := ConfigFile.new()
	cfg.set_value("account", "chiave", key)
	cfg.save(file)
	changed.emit()
