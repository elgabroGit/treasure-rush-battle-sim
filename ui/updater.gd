## Aggiornamenti: guarda su GitHub se c'e' una versione nuova, la scarica e la installa.
##
## Ogni pubblicazione (deploy/pubblica-gioco.sh) contiene versione.json: numero, novita', file e impronte.
## Windows: scarica lo zip, ne controlla l'impronta e avvia l'exe nuovo con "--installa=<exe vecchio>".
##   Un programma aperto non si puo' sostituire: e' quello nuovo che aspetta la chiusura del vecchio,
##   ne prende il posto e riparte. Se qualcosa va storto il vecchio resta com'era.
## Android: apre il file nel browser; a installarlo pensa il telefono, che ne controlla la firma.
extends Node

signal changed

static var folder := "user://aggiornamento"   # i test ne usano un'altra
const EXE := "TreasureRush/TreasureRush.exe"

## Vuoto: GitHub. Per le prove: "-- --aggiornamenti=http://127.0.0.1:8799", oppure "no" per non cercare.
static var source := ""

var state := ""                # "", found, loading, ready, error
var found := {}                # versione.json ripulito
var problem := ""
var http := HTTPRequest.new()
var launch := func(path: String, args: Array) -> bool: return OS.create_process(path, args) > 0
var target := OS.get_executable_path()
var system := "windows" if OS.has_feature("windows") else ("android" if OS.has_feature("android") else "")


static func current() -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string("res://data/version.json"))


static func _arg(name: String) -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with(name + "="):
			return a.trim_prefix(name + "=")
	return ""


func _ready() -> void:
	http.use_threads = true
	http.max_redirects = 8
	add_child(http)
	if source == "":
		source = _arg("--aggiornamenti")


func _latest(name: String) -> String:
	return "%s/%s" % [source, name] if source != "" else "https://github.com/%s/releases/latest/download/%s" % [current().repo, name]


func page() -> String:
	return "https://github.com/%s/releases/latest" % current().repo


## Cerca una versione nuova. Senza rete non dice nulla: si gioca lo stesso.
func check() -> void:
	if source == "no" or system == "" or state != "":
		return
	_clear()
	http.timeout = 15.0
	http.download_file = ""
	http.body_size_limit = 100000
	if http.request(_latest("versione.json")) != OK:
		return
	var r: Array = await http.request_completed
	if r[0] != HTTPRequest.RESULT_SUCCESS or r[1] != 200:
		return
	found = clean(JSON.parse_string(r[3].get_string_from_utf8()), system)
	if not found.is_empty() and found.code > int(current().code):
		_go("found")


## Accetta solo un file scritto come ce lo aspettiamo, altrimenti dizionario vuoto.
static func clean(raw: Variant, sys: String) -> Dictionary:
	if not raw is Dictionary or not raw.get(sys) is Dictionary or not raw.get("code") is float:
		return {}
	var f: Dictionary = raw[sys]
	var file: String = str(f.get("file", ""))
	var sha: String = str(f.get("sha256", "")).to_lower()
	if not file.is_valid_filename() or file.begins_with(".") or sha.length() != 64 or not sha.is_valid_hex_number():
		return {}
	return {"code": int(raw.code), "name": str(raw.get("name", "")).left(12), "notes": str(raw.get("notes", "")).left(200),
		"file": file, "sha256": sha}


## Il pulsante del menu: scarica, oppure installa se e' gia' tutto pronto.
func act() -> void:
	if state == "ready":
		install()
	elif state == "error":
		OS.shell_open(page())
	elif state == "found" and system == "android":
		OS.shell_open(_latest(found.file))
	elif state == "found" and OS.has_feature("editor") and target == OS.get_executable_path():
		OS.shell_open(page())  # dall'editor non c'e' un gioco da sostituire
	elif state == "found":
		await download()


func download() -> void:
	# Prima di scaricare: si potra' scrivere nella cartella del gioco?
	var probe := target.get_base_dir() + "/prova.tmp"
	var w := FileAccess.open(probe, FileAccess.WRITE)
	if w == null:
		return _fail("Windows non permette di scrivere nella cartella del gioco.")
	w.close()
	DirAccess.remove_absolute(probe)
	DirAccess.make_dir_recursive_absolute(folder)
	var zip := folder + "/nuovo.zip"
	http.timeout = 0.0
	http.download_file = zip
	http.body_size_limit = -1
	_go("loading")
	if http.request(_latest(found.file)) != OK:
		return _fail("Non riesco a collegarmi.")
	var r: Array = await http.request_completed
	http.download_file = ""
	if r[0] != HTTPRequest.RESULT_SUCCESS or r[1] != 200:
		return _fail("Lo scaricamento si è interrotto.")
	if FileAccess.get_sha256(zip) != found.sha256:
		_clear()
		return _fail("Il file scaricato è rovinato.")
	var z := ZIPReader.new()
	if z.open(zip) != OK or not z.file_exists(EXE):
		_clear()
		return _fail("Il file scaricato non contiene il gioco.")
	var out := FileAccess.open(folder + "/TreasureRush.exe", FileAccess.WRITE)
	var written: bool = out != null and out.store_buffer(z.read_file(EXE))
	if out != null:
		out.close()
	z.close()
	DirAccess.remove_absolute(zip)
	if not written:
		return _fail("Non c'è abbastanza spazio sul disco.")
	_go("ready")


## Da 0 a 1 mentre scarica.
func progress() -> float:
	return clampf(float(http.get_downloaded_bytes()) / http.get_body_size(), 0.0, 1.0) if http.get_body_size() > 0 else 0.0


func install() -> void:
	if launch.call(ProjectSettings.globalize_path(folder + "/TreasureRush.exe"), ["--", "--installa=" + target]):
		get_tree().quit()
	else:
		_fail("Windows ha bloccato la nuova versione.")


func _go(to: String) -> void:
	state = to
	changed.emit()


func _fail(why: String) -> void:
	problem = why
	_go("error")


## Butta gli avanzi dell'aggiornamento precedente.
func _clear() -> void:
	for f in DirAccess.get_files_at(folder):
		DirAccess.remove_absolute(folder + "/" + f)
	DirAccess.remove_absolute(folder)


# ---------------------------------------------------------------- dentro la versione nuova

## Il gioco e' stato avviato dalla versione vecchia per prenderne il posto?
static func installing() -> String:
	return _arg("--installa")


## Mette "from" al posto di "to", aspettando che il vecchio gioco si chiuda. Vero se riesce.
## Prima copia accanto, poi scambia: se manca la corrente a meta' copia, il vecchio e' ancora intero.
static func replace(from: String, to: String, tree: SceneTree, tries := 60) -> bool:
	if to.get_extension().to_lower() != "exe" or not FileAccess.file_exists(to):
		return false
	var fresh := to + ".nuovo"
	if DirAccess.copy_absolute(from, fresh) != OK or FileAccess.get_sha256(fresh) != FileAccess.get_sha256(from):
		DirAccess.remove_absolute(fresh)
		return false
	for i in tries:
		if DirAccess.rename_absolute(fresh, to) == OK:
			return true
		await tree.create_timer(0.5).timeout
	DirAccess.remove_absolute(fresh)
	return false
