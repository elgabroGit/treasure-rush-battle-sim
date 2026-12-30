## Valori della Storia cambiati dal pannello amministratore. Quelli pubblicati per tutti arrivano dal servizio account
## e restano in memoria sul dispositivo, per quando manca la connessione. Quelli "solo qui" hanno la precedenza.
extends RefCounted

const Story := preload("res://core/story.gd")

static var folder := "user://"     # i test usano un'altra cartella
static var shared := {}            # pubblicati per tutti
static var here := {}              # solo su questo dispositivo
static var only_here := false


static func _file(name: String) -> String:
	return folder.path_join("regole_%s.json" % name)


static func _load(name: String) -> Variant:
	return JSON.parse_string(FileAccess.get_file_as_string(_file(name))) if FileAccess.file_exists(_file(name)) else null


static func _store(name: String, t: Dictionary) -> void:
	var f := FileAccess.open(_file(name), FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(t))


static func start(account: Node) -> void:
	shared = Story.clean(_load("pubblicate"))
	var mine: Variant = _load("locali")
	only_here = mine is Dictionary
	here = Story.clean(mine)
	apply()
	fetch(account)


## Chiede i valori pubblicati. Le prove automatiche non toccano il server vero.
static func fetch(account: Node) -> void:
	var trial: bool = account.get_tree().get_script() != null and not account.url.begins_with("http://127.0.0.1")
	if not account.on() or trial:
		return
	var r: Dictionary = await account.ask("tuning", {}, 8.0)
	if r.get("tuning") is Dictionary:
		var was := Story.tuning == current()
		publish(r.tuning)
		if was:   # il pannello amministratore, se aperto, sta usando i suoi
			apply()


static func publish(t: Dictionary) -> void:
	shared = Story.clean(t)
	_store("pubblicate", shared)


static func current() -> Dictionary:
	return here if only_here else shared


static func apply() -> void:
	Story.use(current())


static func keep_here(t: Dictionary) -> void:
	here = Story.clean(t)
	only_here = true
	_store("locali", here)


static func forget_here() -> void:
	only_here = false
	here = {}
	if FileAccess.file_exists(_file("locali")):
		DirAccess.remove_absolute(_file("locali"))
