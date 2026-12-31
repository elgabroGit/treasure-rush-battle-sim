## Tiene i mazzi del giocatore uguali su tutti i suoi dispositivi, passando dall'account. Vive nel menu principale.
## Senza account non fa nulla: i mazzi restano sul dispositivo.
##
## Accanto ai mazzi si conserva "base", la copia dell'ultima volta in cui qui e nell'account erano uguali.
## Confrontandola con le due parti si capisce chi ha cambiato cosa: un mazzo che c'era e ora manca e' stato
## eliminato, uno che non c'era e' nuovo. Se lo stesso mazzo e' cambiato da entrambe le parti si tengono tutti e due.
extends Node

signal changed                 # dall'account sono arrivati mazzi nuovi, cambiati o eliminati

const DB := preload("res://core/card_db.gd")
const PAUSE_S := 15.0          # tra due controlli fatti da soli

var acc                        # net/account.gd
var running := false
var again := false             # e' cambiato qualcosa durante un controllo: se ne fa un altro
var last := -INF


func _init(account: Node) -> void:
	acc = account


func _ready() -> void:
	DB.on_decks = func(): run()
	acc.changed.connect(func(): run.call_deferred())
	run.call_deferred()


func _notification(what: int) -> void:
	if what in [NOTIFICATION_APPLICATION_FOCUS_IN, NOTIFICATION_APPLICATION_RESUMED] and is_node_ready():
		check()


## Un'occhiata ogni tanto: tornando al menu o al gioco.
func check() -> void:
	if Time.get_ticks_msec() / 1000.0 - last > PAUSE_S:
		run()


## Mette d'accordo dispositivo e account. Risponde con l'errore da mostrare, vuoto se e' andata bene.
func run() -> String:
	DB.shared = acc.on() and acc.inside()
	if not DB.shared:
		return ""
	if running:
		again = true
		while running:
			await get_tree().process_frame
		return ""
	running = true
	var err := ""
	again = true
	while again and err == "":
		again = false
		err = await _once()
	running = false
	again = false
	last = Time.get_ticks_msec() / 1000.0
	return err


func _once() -> String:
	if acc.known == "":
		var hello: Dictionary = await acc.ask("me")
		if acc.known == "":
			return hello.get("error", "Entra nel tuo account.")
	var who: String = acc.known
	var r: Dictionary = await acc.ask("decks")
	if acc.known != who:           # nel frattempo e' uscito
		return "Entra nel tuo account."
	if not r.get("decks") is Dictionary:
		return r.get("error", "Risposta non valida dal server degli account.")
	# Da qui alla scrittura non ci sono attese: i mazzi letti sono quelli di adesso
	var state := _own(who)
	var mine := DB.user_decks()
	var base: Dictionary = state.base if FileAccess.file_exists(DB.user_file) else {}   # file perso: non e' un'eliminazione
	var there := {}
	var strange := {}              # con carte che questa versione non ha: restano nell'account come sono
	for n in r.decks:
		var known: bool = r.decks[n] is Array and r.decks[n].all(func(id): return DB.cards().has(id))
		(there if known else strange)[n] = r.decks[n]
	var all := merge(base, mine, there, strange.keys())
	if not same(all, mine):
		if not DB.save_user_decks(all, false):
			return "Non riesco a salvare i mazzi."
		changed.emit()
	if not same(all, there):
		var up := all.duplicate()
		up.merge(strange)
		var sent: Dictionary = await acc.ask("save_decks", {"decks": up})
		if sent.has("error"):
			return sent.error
	if acc.known == who:
		acc.me.decks = all.size() + strange.size()
		_keep(who, all)
	return ""


## Le tre versioni diventano una. "taken" sono nomi gia' occupati nell'account.
static func merge(base: Dictionary, mine: Dictionary, there: Dictionary, taken := []) -> Dictionary:
	var names := mine.keys()
	for n in there:
		if not n in names:
			names.append(n)
	var out := {}
	var twins := {}
	for n in names:
		var a: Variant = mine.get(n)
		var b: Variant = there.get(n)
		var old: Variant = base.get(n)
		if a == b or b == old:     # cambiato solo qui, o da nessuna parte
			if a != null:
				out[n] = a
		elif a == old or a == null:  # cambiato solo di la'; una modifica vince su un'eliminazione
			if b != null:
				out[n] = b
		elif b == null:
			out[n] = a
		else:
			out[n] = b
			twins[n] = a
	for n in out.keys():
		if n in taken:
			twins[n] = out[n]
			out.erase(n)
	for n in twins:
		out[DB.free_name(n, names + out.keys() + taken)] = twins[n]
	return out


static func same(a: Dictionary, b: Dictionary) -> bool:
	return a.size() == b.size() and a.keys().all(func(n): return b.get(n) == a[n])


# ---------------------------------------------------------------- cose da ricordare sul dispositivo

static func _file() -> String:
	return DB.user_file.get_basename() + "_account.json"


## I mazzi sul dispositivo sono di chi ha fatto l'ultimo accesso. Se entra un altro, quelli di prima si mettono
## da parte e tornano quando rientra il loro proprietario.
static func _own(who: String) -> Dictionary:
	var state := {"who": "", "base": {}}
	if FileAccess.file_exists(_file()):
		var got: Variant = JSON.parse_string(FileAccess.get_file_as_string(_file()))
		if got is Dictionary and got.get("who") is String and got.get("base") is Dictionary:
			state = got
	if state.who == "" or state.who.to_lower() == who.to_lower():
		return state
	var before := _aside(state.who)
	if FileAccess.file_exists(DB.user_file):
		DirAccess.rename_absolute(DB.user_file, before)
	if FileAccess.file_exists(_aside(who)):
		DirAccess.rename_absolute(_aside(who), DB.user_file)
	_keep(who, {})
	return {"who": who, "base": {}}


static func _aside(who: String) -> String:
	return "%s_%s.json" % [DB.user_file.get_basename(), who.to_lower().uri_encode()]


static func _keep(who: String, base: Dictionary) -> void:
	var f := FileAccess.open(_file(), FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify({"who": who, "base": base}))


## Account eliminato: i mazzi restano qui, e non sono piu' di nessuno.
static func forget() -> void:
	DirAccess.remove_absolute(_file())
