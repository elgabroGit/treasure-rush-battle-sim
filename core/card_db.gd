## Catalogo delle carte e dei mazzi.
extends RefCounted

const MAX_COPIES := 3      # copie della stessa carta in un mazzo
const MAX_WHITE := 1       # Bianche e Nere sono molto forti: una copia ciascuna
const VOID_ID := "01_VOID"

static var user_file := "user://mazzi.json"
static var on_decks := Callable()   # chiamata quando il giocatore cambia i suoi mazzi: net/deck_sync.gd
static var shared := false          # i mazzi sono anche nell'account, quindi sugli altri dispositivi
static var _cards: Dictionary = {}


static func cards() -> Dictionary:
	if _cards.is_empty():
		_cards = _read("res://data/cards.json")
	return _cards


static func builtin_decks() -> Dictionary:
	return _read("res://data/decks.json")


## Mazzi del giocatore. Quelli di base non si toccano: un mazzo salvato con lo stesso nome
## (possibile nelle prime versioni) riappare accanto all'originale.
static func user_decks() -> Dictionary:
	if not FileAccess.file_exists(user_file):
		return {}
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(user_file))
	if not parsed is Dictionary:
		# File rovinato: lo mette da parte, cosi' il prossimo salvataggio non lo cancella.
		DirAccess.rename_absolute(user_file, user_file + ".rovinato")
		return {}
	var base := builtin_decks()
	var out := {}
	for n in parsed:
		if parsed[n] is Array:
			var name := clean_deck_name(n)
			if base.has(name):
				name = free_name(name + " (mio)", base.keys() + out.keys() + parsed.keys())
			out[name] = parsed[n].filter(func(id): return id is String and cards().has(id) and cards()[id].colore != "VOID")
	return out


## I mazzi del giocatore e poi quelli di base.
static func all_decks() -> Dictionary:
	var d := user_decks()
	d.merge(builtin_decks())
	return d


static func save_user_decks(decks: Dictionary, tell := true) -> bool:
	var tmp := user_file + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null or not f.store_string(JSON.stringify(decks, " ")):
		return false
	f.close()
	if DirAccess.rename_absolute(tmp, user_file) != OK:
		return false
	if tell and on_decks.is_valid():
		on_decks.call()
	return true


static func clean_deck_name(n: String) -> String:
	var out := ""
	for ch in n:
		if ch.unicode_at(0) >= 32 and not ch in "[]":
			out += ch
	return out.strip_edges().left(40).strip_edges()


static func free_name(wanted: String, taken: Array) -> String:
	var n := wanted
	var k := 2
	while n in taken:
		n = "%s %d" % [wanted, k]
		k += 1
	return n


## C'e' almeno una carta di questo colore?
static func has_colour(colour: String) -> bool:
	return cards().values().any(func(c): return c.colore == colour)


static func max_copies(id: String) -> int:
	return MAX_WHITE if cards()[id].colore in ["WHITE", "BLACK"] else MAX_COPIES


## "3 copie di Squello", "1 copia di Zerakiel".
static func limit_text(id: String) -> String:
	var n := max_copies(id)
	return "%d %s di %s" % [n, "copia" if n == 1 else "copie", cards()[id].nome]


## Limite superato dalla prima carta in eccesso (vedi limit_text), vuoto se il mazzo e' in regola.
static func over_limit(deck: Array) -> String:
	for id in deck:
		if deck.count(id) > max_copies(id):
			return limit_text(id)
	return ""


# ---------------------------------------------------------------- codice da condividere

## "TR1.<nome>.<carte>.<controllo>": solo lettere, cifre e punti, cosi' le chat non lo rovinano.
## Ogni carta occupa 4 caratteri: 14B2 = due copie della Blu numero 14.
static func deck_to_code(name: String, deck: Array) -> String:
	var ids := {}
	for id in deck:
		ids[id] = ids.get(id, 0) + 1
	var keys := ids.keys()
	keys.sort()
	var body := ""
	for id in keys:
		body += "%s%s%d" % [id.left(2), "K" if id.ends_with("BLACK") else id[3], ids[id]]
	var text := "TR1.%s.%s" % [name.to_utf8_buffer().hex_encode().to_upper(), body]
	return text + "." + text.md5_text().left(6).to_upper()


## {name, deck} oppure {error}. Accetta anche un messaggio intero che contiene il codice.
static func code_to_deck(text: String) -> Dictionary:
	var flat := ""
	for ch in text.left(5000).to_upper():
		if ch.unicode_at(0) > 32 and ch.unicode_at(0) != 0xA0:
			flat += ch
	var re := RegEx.create_from_string("(TR1\\.((?:[0-9A-F]{2})*)\\.((?:[0-9]{2}[BRGWPK][1-9])+))\\.([0-9A-F]{6})")
	var m := re.search(flat)
	if m == null:
		return {"error": "Qui non c'e' un codice mazzo valido: deve iniziare con TR1."}
	if m.get_string(1).md5_text().left(6).to_upper() != m.get_string(4):
		return {"error": "Il codice e' incompleto o rovinato: fattelo rimandare."}
	var colours := {"B": "BLUE", "R": "RED", "G": "GREEN", "W": "WHITE", "P": "PURPLE", "K": "BLACK"}   # K: la B e' gia' del Blu
	var body := m.get_string(3)
	var deck: Array = []
	for i in range(0, body.length(), 4):
		var id := "%s_%s" % [body.substr(i, 2), colours[body[i + 2]]]
		if not cards().has(id):
			return {"error": "Il mazzo contiene una carta che non hai: serve l'ultima versione del gioco."}
		for k in int(body[i + 3]):
			deck.append(id)
	if over_limit(deck) != "":
		return {"error": "Il mazzo ha piu' di %s." % over_limit(deck)}
	var name := clean_deck_name(m.get_string(2).hex_decode().get_string_from_utf8())
	return {"name": name if name != "" else "Mazzo importato", "deck": deck}


static func _read(path: String) -> Dictionary:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if parsed is Dictionary:
		return parsed
	push_error("File non valido: " + path)
	return {}
