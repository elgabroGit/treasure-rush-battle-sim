## Modalita' Storia, senza grafica: bustine, collezione, mazzo, scala delle sfide e salvataggio.
## Le schermate stanno in ui/story.gd, testi e mazzi degli avversari in data/story.json.
##
## Fasi: "intro" -> "packs" (bustine iniziali) -> "draft" (scegli 10 carte) -> "ladder" (la scala)
##       -> "reward" (bustina dopo una vittoria) -> "ladder" ... -> "end"
## Chi perde un duello passa a "over": la caccia ricomincia da capo, con bustine nuove.
extends RefCounted

const DB := preload("res://core/card_db.gd")

const DECK_SIZE := 25
const FIRST_PACKS := 5
const PACK_SIZE := 5
const DRAFT_PICKS := 10
const BANNED := ["30_RED"]            # Rodolfo non si trova nella Storia
const FIRST_TOKENS := 10              # poi uno in piu' a ogni sfida: 30 alla ventunesima

## Ogni bustina: tre Comuni, una Non Comune e una carta a sorpresa.
const SLOTS := ["Comune", "Comune", "Comune", "Non Comune", "?"]
const SURPRISE := {"Non Comune": 73, "Rara": 25, "Segreta": 2}   # su 100
const SECRET_FROM := 11               # sfide vinte prima di trovare le Bianche: cosi' escono solo per le ultime 10 sfide
const WEIGHT := 10                    # peso di una carta normale
const DOUBLE := 20                    # le "Comune (2)" esistono in doppia copia: escono il doppio delle altre Comuni
const STRONG := 6                     # le carte piu' forti nelle simulazioni escono un po' meno
const STRONG_CARDS := ["05_BLUE", "23_BLUE", "30_BLUE", "33_RED", "25_RED", "20_RED", "18_BLUE", "03_RED", "24_GREEN", "20_BLUE", "02_BLUE", "30_GREEN"]

static var file := "user://storia.json"   # la Storia di chi gioca senza account
static var who := ""                      # con l'account: di chi e' la copia tenuta su questo dispositivo
static var on_save := Callable()          # riceve ogni salvataggio, per mandarlo all'account (net/story_sync.gd)
static var _data := {}
static var _pools := {}

var phase := "intro"
var owned := {}               # id -> quante copie
var found: Array = []         # le stesse carte in ordine di ottenimento, le ultime in fondo
var deck: Array = []
var packs: Array = []         # bustine iniziali, oppure quella appena vinta
var fresh: Array = []         # carte appena trovate: segnate come nuove fino alla prossima vittoria
var opened := 0               # quante di "packs" sono gia' state aperte
var step := 0                 # sfide vinte: e' anche l'indice della prossima
var tries := 0                # quante cacce sono state cominciate
var best := 0                 # record: sfide vinte in una sola caccia
var duel := {}                # duello in corso: numero della partita e risposte date, per riprenderlo
var rng := RandomNumberGenerator.new()


func _init() -> void:
	rng.randomize()


static func data() -> Dictionary:
	if _data.is_empty():
		_data = JSON.parse_string(FileAccess.get_file_as_string("res://data/story.json"))
	return _data


static func stages() -> Array:
	return data().stages


# ---------------------------------------------------------------- bustine

## Rarita' come contano nelle bustine: le due "Comune" stanno insieme.
static func rarity(id: String) -> String:
	var r: String = DB.cards()[id].rarita
	return "Comune" if r.begins_with("Comune") else r


## Rarita' -> {id: peso}. Niente Carte Vuoto e niente carte escluse.
static func pool(r: String) -> Dictionary:
	if _pools.is_empty():
		for id in DB.cards():
			if DB.cards()[id].colore == "VOID" or id in BANNED:
				continue
			var k := rarity(id)
			if not _pools.has(k):
				_pools[k] = {}
			_pools[k][id] = STRONG if id in STRONG_CARDS else (DOUBLE if DB.cards()[id].rarita == "Comune (2)" else WEIGHT)
	return _pools[r]


## Una chiave a caso, con probabilita' proporzionale al suo peso.
func _draw(weights: Dictionary) -> String:
	var total := 0
	for k in weights:
		total += int(weights[k])
	var n := rng.randi_range(1, total)
	for k in weights:
		n -= int(weights[k])
		if n <= 0:
			return k
	return ""


## Cinque carte diverse. Non escono carte di cui si hanno gia' tutte le copie giocabili: sarebbero sprecate.
## "have" sono le carte gia' possedute, comprese quelle di altre bustine ancora chiuse.
func new_pack(have: Dictionary) -> Array:
	var out: Array = []
	for slot in SLOTS:
		var r: String = _draw(SURPRISE) if slot == "?" else slot
		if r == "Segreta" and step < SECRET_FROM:
			r = "Non Comune"
		var can := {}
		for k in [r, "Rara", "Non Comune", "Comune"]:   # se una rarita' e' finita si passa a un'altra
			for id in pool(k):
				if not id in out and have.get(id, 0) < DB.max_copies(id):
					can[id] = pool(k)[id]
			if not can.is_empty():
				break
		if can.is_empty():
			continue
		out.append(_draw(can))
	return out


func _count(list: Array, into: Dictionary) -> Dictionary:
	for id in list:
		into[id] = into.get(id, 0) + 1
	return into


# ---------------------------------------------------------------- inizio

## Butta la caccia di prima e torna alla presentazione. Restano il record e il conto delle cacce.
func restart() -> void:
	owned = {}
	found = []
	deck = []
	packs = []
	fresh = []
	opened = 0
	step = 0
	duel = {}
	phase = "intro"
	save()


## Mazzo di partenza e cinque bustine. Sono decise e salvate subito: chiudere il gioco non le cambia.
func begin() -> void:
	owned = {}
	deck = data().start.duplicate()
	_count(deck, owned)
	found = owned.keys()
	packs = []
	fresh = []
	opened = 0
	step = 0
	duel = {}
	tries += 1
	var have := owned.duplicate()
	for i in FIRST_PACKS:
		var p := new_pack(have)
		_count(p, have)
		packs.append(p)
	phase = "packs"
	save()


## Apre la prossima bustina: le carte entrano nella collezione.
func open_pack() -> Array:
	if opened >= packs.size():
		return []
	var p: Array = packs[opened]
	opened += 1
	_count(p, owned)
	_note(p)
	save()
	return p


## Segna le carte come le ultime ottenute, anche se era un'altra copia di una gia' trovata.
func _note(list: Array) -> void:
	for id in list:
		found.erase(id)
		found.append(id)


## Finite le bustine si passa alla scelta delle carte, o si torna alla scala.
func packs_done() -> void:
	if opened < packs.size():
		return
	if phase == "packs":
		phase = "draft"
	elif phase == "reward":
		phase = "ladder"
		fresh = draft_cards()
		packs = []
		opened = 0
	save()


## Tutte le carte delle bustine di adesso. All'inizio se ne scelgono DRAFT_PICKS.
func draft_cards() -> Array:
	var all: Array = []
	for p in packs:
		all.append_array(p)
	return all


func draft(picks: Array) -> bool:
	if phase != "draft" or picks.size() != DRAFT_PICKS:
		return false
	var now: Array = data().start + picks
	if problem(now) != "":
		return false
	deck = now
	fresh = draft_cards()
	packs = []
	opened = 0
	phase = "ladder"
	save()
	return true


# ---------------------------------------------------------------- mazzo

## Perche' questo mazzo non va bene, vuoto se e' in regola.
func problem(d: Array) -> String:
	if d.size() != DECK_SIZE:
		return "Il mazzo deve avere %d carte: ne ha %d." % [DECK_SIZE, d.size()]
	for id in d:
		if d.count(id) > owned.get(id, 0):
			return "Non hai abbastanza copie di %s." % DB.cards()[id].nome
	var many := DB.over_limit(d)
	return "" if many == "" else "Il mazzo ha più di %s." % many


func set_deck(d: Array) -> bool:
	if problem(d) != "" or not duel.is_empty():   # a duello in corso il mazzo non si tocca
		return false
	deck = d.duplicate()
	save()
	return true


## Copie possedute che non sono nel mazzo "d".
func spare(id: String, d: Array) -> int:
	return owned.get(id, 0) - d.count(id)


# ---------------------------------------------------------------- scala

static func tokens(n: int) -> int:
	return FIRST_TOKENS + n


## Regole della sfida n (da 0): piu' si sale, piu' Token, piu' passi per vincere, e il passo cresce piu' in fretta.
static func rules(n: int) -> Dictionary:
	var s: Dictionary = stages()[n]
	return {"tokens": tokens(n), "goal": int(s.goal), "escalate": int(s.grow)}


static func is_boss(n: int) -> bool:
	return stages()[n].get("boss", false)


## Sfida vinta: la bustina premio e' gia' decisa e salvata, anche se il gioco si chiude adesso.
func win() -> void:
	if phase != "ladder" or step >= stages().size():
		return
	step += 1
	best = maxi(best, step)
	fresh = []
	duel = {}
	if step >= stages().size():
		phase = "end"
	else:
		packs = [new_pack(owned)]
		opened = 0
		phase = "reward"
	save()


## Sconfitta: carte e sfide vinte si perdono, resta il record.
func lose() -> void:
	if phase != "ladder":
		return
	duel = {}
	phase = "over"
	save()


## Patta: la sfida si rigioca.
func draw() -> void:
	duel = {}
	save()


## Comincia il duello, o riprende quello lasciato a meta'. Il numero della partita resta quello:
## chiudere il gioco non serve a cambiare le carte pescate ne' a evitare una sconfitta.
func fight() -> Dictionary:
	if duel.is_empty():
		duel = {"seed": rng.randi_range(0, 999999), "moves": []}
	elif int(duel.get("game", 0)) != _game():   # carte o regole possono essere cambiate: si rigioca dall'inizio
		duel.moves = []
	duel.game = _game()
	save()
	return duel


static func _game() -> int:
	return int(JSON.parse_string(FileAccess.get_file_as_string("res://data/version.json")).code)


# ---------------------------------------------------------------- salvataggio

static func path() -> String:
	return file if who == "" else "%s_%s.json" % [file.trim_suffix(".json"), who.to_lower()]


static func saved() -> bool:
	return FileAccess.file_exists(path())


static func write(d: Dictionary) -> bool:
	var tmp := path() + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(JSON.stringify(d))
	f.close()
	return DirAccess.rename_absolute(tmp, path()) == OK


## Il contenuto di un salvataggio, vuoto se non c'e' o e' rovinato.
static func read(from: String) -> Dictionary:
	if not FileAccess.file_exists(from):
		return {}
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(from))
	return d if _valid(d) else {}


func save() -> void:
	var d := {"version": 1, "phase": phase, "owned": owned, "found": found, "deck": deck, "packs": packs, "fresh": fresh,
		"opened": opened, "step": step, "tries": tries, "best": best, "duel": duel}
	write(d)
	if on_save.is_valid():
		on_save.call(d)


## Riprende la storia salvata. Un file rovinato viene messo da parte e si ricomincia.
func restore() -> bool:
	if not saved():
		return false
	var d := read(path())
	if d.is_empty():
		DirAccess.rename_absolute(path(), path() + ".rovinato")
		return false
	phase = d.phase
	owned = {}
	for id in d.owned:
		owned[id] = int(d.owned[id])
	deck = d.deck
	packs = d.packs
	fresh = d.get("fresh", [])   # prima della 2.2 non c'era
	# Prima della 2.2.4 l'ordine non si salvava: carte iniziali, poi le altre, poi le ultime trovate.
	found = []
	var old: Array = data().start + owned.keys().filter(func(id): return not id in data().start) + fresh
	_note(old.filter(func(id): return owned.has(id)))
	_note(d.get("found", []).filter(func(id): return owned.has(id)))
	opened = int(d.opened)
	step = int(d.step)
	tries = maxi(1, int(d.get("tries", 1)))   # la versione 2.0 non li salvava
	best = maxi(step, int(d.get("best", 0)))
	var pending: Variant = d.get("duel", {})
	duel = pending if pending is Dictionary and phase == "ladder" and pending.get("seed") is float and pending.get("moves") is Array else {}
	return true


static func _valid(d: Variant) -> bool:
	if not d is Dictionary or not d.has_all(["phase", "owned", "deck", "packs", "opened", "step"]):
		return false
	if not d.phase in ["intro", "packs", "draft", "ladder", "reward", "over", "end"] or not d.owned is Dictionary or not d.deck is Array or not d.packs is Array:
		return false
	for n in ["opened", "step"]:
		if not d[n] is float or d[n] < 0:
			return false
	if d.step > stages().size() or (d.step == stages().size()) != (d.phase == "end"):
		return false
	if not d.get("fresh", []) is Array or not d.get("found", []) is Array:
		return false
	var lists: Array = [d.owned.keys(), d.deck, d.get("fresh", []), d.get("found", [])]
	for p in d.packs:
		if not p is Array:
			return false
		lists.append(p)
	for l in lists:
		for id in l:
			if not id is String or not DB.cards().has(id):
				return false
	return d.owned.values().all(func(n): return n is float and n > 0)


static func erase() -> void:
	if saved():
		DirAccess.remove_absolute(path())
