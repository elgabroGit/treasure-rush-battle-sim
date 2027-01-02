## Tiene la Storia nell'account: la prende quando si apre, manda ogni salvataggio, avvisa se un altro dispositivo
## ha preso il posto. Vive nel menu principale. Senza account non fa nulla: la Storia resta sul dispositivo.
##
## Sul dispositivo c'e' sempre una copia, che serve quando manca la connessione. Di quella copia si ricordano:
## "rev", il numero del salvataggio dell'account da cui viene, e "dirty", se ha cose non ancora mandate.
extends Node

signal lost(label)             # la Storia e' stata aperta altrove: qui bisogna fermarsi

const Story := preload("res://core/story.gd")
const Settings := preload("res://ui/settings.gd")
const WAIT_S := 8.0            # oltre, si propone di giocare senza connessione
const BEAT_S := 40.0           # ogni quanto si dice "sono ancora qui" (il server aspetta 2 minuti)

static var file := "user://storia_account.cfg"   # i test usano un altro file

var acc                        # net/account.gd
var lease := ""                # permesso di scrivere ricevuto dal server, vuoto se non c'e'
var offline := false           # il giocatore ha scelto di continuare senza connessione
var waiting: Variant = null    # ultimo salvataggio ancora da mandare
var sending := false


func _init(account: Node) -> void:
	acc = account
	var t := Timer.new()
	t.wait_time = BEAT_S
	t.autostart = true
	t.timeout.connect(beat)
	add_child(t)


func on() -> bool:
	return acc.on() and acc.inside()


func active() -> bool:
	return lease != ""


## Senza account.
func guest() -> void:
	Story.who = ""
	Story.on_save = Callable()


## Apre la Storia dell'account e lascia sul dispositivo il salvataggio giusto. Risponde con uno di questi:
## {} tutto a posto, {"login"} bisogna rientrare, {"offline", "copy"} server irraggiungibile, {"busy"} aperta altrove,
## {"guest"} l'account non ha una Storia ma il dispositivo si', {"conflict"} due salvataggi diversi: [account, qui].
func open(take := false) -> Dictionary:
	lease = ""
	waiting = null
	var hello := {}
	if acc.me.is_empty():
		hello = await acc.ask("me", {}, WAIT_S)
	if not acc.inside():
		return {"login": true}
	if acc.known == "":
		return {"offline": hello.get("error", ""), "copy": false}
	Story.who = acc.known
	Story.on_save = push
	if hello.has("error"):
		return {"offline": hello.error, "copy": Story.saved()}
	var r: Dictionary = await acc.ask("story_open", {"device": _device(), "label": _label(), "take": take}, WAIT_S)
	if not acc.inside():
		return {"login": true}
	if r.has("error"):
		return {"offline": r.error, "copy": Story.saved()}
	if r.has("busy"):
		return {"busy": r.label}
	lease = r.lease
	offline = false
	var here := Story.read(Story.path())
	var there: Variant = r.data
	if not there is Dictionary or not Story._valid(there):
		if there is Dictionary:   # l'ha scritta una versione piu' nuova del gioco: non la si tocca
			close()
			return {"newer": true}
		if not here.is_empty():
			push(here)
		elif not Story.read(Story.file).is_empty():
			return {"guest": Story.read(Story.file)}
		return {}
	if _recall("dirty", false) and not here.is_empty() and JSON.stringify(here) != JSON.stringify(there):
		if r.mine or int(r.rev) == int(_recall("rev", 0)):   # nel frattempo nessun altro ha giocato
			push(here)
			return {}
		return {"conflict": [there, here], "rev": int(r.rev)}
	if int(r.rev) != int(_recall("rev", 0)) and there.phase == "intro" and int(there.get("tries", 1)) == 0 and int(there.get("best", 0)) == 0:
		Settings.save("storia", "segreta", false)   # azzerata dal pannello: anche la prova della Segreta ricomincia da chiusa
	keep(there, int(r.rev))
	return {}


## Vale il salvataggio dell'account.
func keep(there: Dictionary, rev: int) -> void:
	Story.write(there)
	_note(rev, false)


## La Storia fatta senza account passa all'account, e non resta anche fuori.
func adopt(mine: Dictionary) -> void:
	if Story.write(mine):
		DirAccess.remove_absolute(Story.file)
		push(mine)


## Un salvataggio nuovo: si manda subito, o appena torna la connessione. Conta solo l'ultimo.
func push(d: Dictionary) -> void:
	waiting = d
	if not _recall("dirty", false):
		_note(int(_recall("rev", 0)), true)
	_send()


func _send() -> void:
	if sending:
		return
	sending = true
	while waiting != null and lease != "":
		var d: Dictionary = waiting
		var mine := lease
		waiting = null
		var r: Dictionary = await acc.ask("story_save", {"lease": mine, "data": d})
		if mine != lease:         # nel frattempo e' stata riaperta: ci ha gia' pensato open()
			continue
		if r.has("lost"):
			_lose(r)
		elif r.has("error"):      # si riprova al prossimo battito
			if waiting == null:
				waiting = d
			break
		else:
			_note(int(r.rev), waiting != null)
	sending = false


func beat() -> void:
	if lease == "":
		return
	if waiting != null:
		_send()
		return
	var mine := lease
	var r: Dictionary = await acc.ask("story_ping", {"lease": mine})
	if mine == lease and r.has("lost"):
		_lose(r)


func _lose(r: Dictionary) -> void:
	lease = ""
	waiting = null
	Story.on_save = Callable()
	if r.get("forced", false):    # di la' hanno letto l'avviso: vale quello che si fa di la'
		_note(int(_recall("rev", 0)), false)
	lost.emit(r.get("label", ""))


## Si esce dalla Storia: si manda quello che manca e si lascia libero il posto.
func close() -> void:
	offline = false
	var mine := lease
	if mine == "":
		return
	while sending:
		await get_tree().process_frame
	if waiting != null and mine == lease:
		await _send()
	if mine == lease:
		lease = ""
	await acc.ask("story_close", {"lease": mine})


# ---------------------------------------------------------------- cose da ricordare sul dispositivo

static func _recall(key: String, other: Variant) -> Variant:
	var cfg := ConfigFile.new()
	cfg.load(file)
	return cfg.get_value(Story.who.to_lower(), key, other)


static func _note(rev: int, dirty: bool) -> void:
	var cfg := ConfigFile.new()
	cfg.load(file)
	cfg.set_value(Story.who.to_lower(), "rev", rev)
	cfg.set_value(Story.who.to_lower(), "dirty", dirty)
	cfg.save(file)


## Un numero a caso, sempre lo stesso su questo dispositivo: non dice nulla di chi gioca.
static func _device() -> String:
	var cfg := ConfigFile.new()
	cfg.load(file)
	var id := str(cfg.get_value("dispositivo", "numero", ""))
	if id == "":
		id = Crypto.new().generate_random_bytes(12).hex_encode()
		cfg.set_value("dispositivo", "numero", id)
		cfg.save(file)
	return id


static func _label() -> String:
	if OS.has_feature("web"):
		return "un browser"
	return {"Windows": "un PC Windows", "Android": "un telefono Android"}.get(OS.get_name(), "un altro dispositivo")
