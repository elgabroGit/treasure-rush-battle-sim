## Account del giocatore: parla con account/server.py. Vive nel menu principale.
## Qui non si salva mai la password, solo la chiave d'accesso ricevuta dal server.
extends Node

const SITE := "https://treasurerushgame.elgabroweb.it/"   # termini e privacy

signal changed                 # entrato, uscito o profilo cambiato
signal won(keys)               # premi nuovi, da annunciare
signal returned                # finito di impersonare un giocatore

## I test usano un altro file. Quelli che se ne dimenticano ("--script") non trovano comunque l'accesso vero:
## i mazzi di prova finirebbero nell'account.
static var file := "user://account.cfg" if not "--script" in OS.get_cmdline_args() else "user://account_prova.cfg"

var url := ""                  # vuoto: account non richiesti (prove con un server locale)
var token := ""
var me := {}
var known := ""                 # nome utente dell'ultimo accesso, per riconoscersi anche senza connessione

var own := {}                   # mentre l'amministratore impersona un giocatore: il suo accesso vero, {token, known}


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
		known = str(cfg.get_value("account", "nome", ""))


func on() -> bool:
	return url != ""


func inside() -> bool:
	return token != ""


func acting() -> bool:
	return not own.is_empty()


## Impersona un giocatore (account/people.py, admin_act). Questa chiave non si salva mai: riaprendo il gioco si torna se stessi.
func act(key: String, them: Dictionary) -> void:
	own = {"token": token, "known": known}
	token = key
	me = them
	known = them.username
	changed.emit()


## Manda una richiesta. La risposta contiene "error", con il testo da mostrare, se qualcosa non va.
## Salva il profilo. Sta qui perche' deve finire anche se la pagina si chiude. Una richiesta alla volta: vale l'ultima.
signal profile_kept(r)
var keeping := {}          # cio' che si sta salvando
var keep_next := {}
var kept_times := 0       # quante volte e' stato salvato

func keep_profile(v: Dictionary) -> void:
	keep_next = v
	if not keeping.is_empty():
		return
	var whose := token
	while not keep_next.is_empty() and token == whose:
		keeping = keep_next
		keep_next = {}
		var r: Dictionary = await ask("update", keeping)
		if keep_next.is_empty() or token != whose:
			keeping = {}
		profile_kept.emit(r)
	keeping = {}
	keep_next = {}


func ask(what: String, data := {}, patience := 20.0) -> Dictionary:
	var http := HTTPRequest.new()
	http.timeout = patience
	add_child(http)
	var key := token
	var before := kept_times
	var body: Dictionary = data.duplicate()
	if token != "":
		body.token = token
	var out := {"error": "Il server degli account non risponde. Riprova tra poco."}
	if http.request("%s/%s" % [url, what], ["Content-Type: application/json"], HTTPClient.METHOD_POST, JSON.stringify(body)) == OK:
		var r: Array = await http.request_completed
		var got: Variant = JSON.parse_string(r[3].get_string_from_utf8()) if r[0] == HTTPRequest.RESULT_SUCCESS else null
		if got is Dictionary and (r[1] == 200 or got.has("error")):
			out = got
			if r[1] == 401 and key == token:
				_keep("")
	http.queue_free()
	if key != token:               # nel frattempo e' cambiato il giocatore: la risposta parla di un altro
		return out
	if out.get("token") is String:
		_keep(out.token)
	if out.get("me") is Dictionary:
		if what == "update":
			kept_times += 1
		elif before != kept_times:   # partita prima dell'ultimo salvataggio: puo' avere il profilo vecchio
			for k in ["name", "place", "favorite", "bio", "shown"]:
				if me.has(k):
					out.me[k] = me[k]
		me = out.me
		if known != me.username:
			known = me.username
			_store()
		changed.emit()
	if out.get("news") is Array and not acting():   # gli annunci restano per lui
		won.emit(out.news)
	return out


## Nelle prove automatiche non si manda niente al server vero.
func trial() -> bool:
	return get_tree().get_script() != null and not url.begins_with("http://127.0.0.1")


## Racconta una partita contro il computer, per lo storico dell'amministratore. Senza connessione non succede niente.
func played(mode: String, foe: String, winner: int, turns: int, secs: int) -> void:
	if on() and not trial() and not acting():
		ask("played", {"mode": mode, "foe": foe, "winner": winner, "turns": turns, "secs": secs}, 8.0)


## Accesso con Google (account/gauth.py): la chiave resta nel gioco, nell'indirizzo va solo la sua impronta.
static func google_key() -> String:
	return Crypto.new().generate_random_bytes(32).hex_encode()


func google_page(key: String) -> String:
	return "%s/google_go?k=%s" % [url, key.sha256_text()]


## Il codice che deve comparire uguale nella pagina: stesso conto di "pin" in account/gauth.py.
static func google_pin(key: String) -> String:
	return "%04d" % (key.sha256_text().left(12).hex_to_int() % 10000)


func leave() -> void:
	await ask("logout")
	_keep("")


func _keep(key: String) -> void:
	if acting() and key == "":     # uscito, o accesso a termine scaduto
		token = own.token
		known = own.known
		me = {}
		own = {}
		returned.emit()
		changed.emit()
		return
	token = key
	me = {}
	known = ""
	_store()
	changed.emit()


func _store() -> void:
	if acting():
		return
	var cfg := ConfigFile.new()
	cfg.set_value("account", "chiave", token)
	cfg.set_value("account", "nome", known)
	cfg.save(file)
