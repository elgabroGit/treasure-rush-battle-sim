## Modalita' Storia, senza grafica: bustine, collezione, mazzo, scala delle sfide e salvataggio.
## Le schermate stanno in ui/story.gd, testi e mazzi degli avversari in data/story.json.
##
## Fasi: "intro" -> "packs" (bustine iniziali) -> "draft" (scegli 10 carte) -> "ladder" (la scala)
##       -> "reward" (bustina dopo una vittoria) -> "ladder" ... -> "end"
## Chi perde un duello passa a "over": la caccia ricomincia da capo, con bustine nuove.
##
## Storia Segreta ("dark"): chi ha appena vinto la Storia, nella caccia dopo e prima della scelta delle carte, puo' entrare in un'altra scala.
## Le sue sfide stanno in fondo allo stesso elenco di stages(), dopo le 21 normali: vedi here().
##
## Campagne (CAMPAIGNS): ognuna ha la sua partita, con carte, mazzo e sfide vinte. Quella che si sta giocando sta nelle
## variabili qui sotto, le altre aspettano in "parked". La prima Storia Segreta si gioca dentro "forte"; dopo averla
## vinta si puo' rigiocare quando si vuole come campagna "segreta".
extends RefCounted

const Prizes := preload("res://core/prizes.gd")
const Moods := preload("res://core/moods.gd")
const DB := preload("res://core/card_db.gd")

const CAMPAIGNS := {"forte": "Scalata del Forte", "segreta": "Discesa sotto il Forte"}   # nell'ordine della schermata

const DECK_SIZE := 25
const FIRST_PACKS := 5
const PACK_SIZE := 5
const DRAFT_PICKS := 10
const BANNED: Array = []              # carte che non si trovano nella Storia
const FIRST_TOKENS := 10              # poi uno in piu' a ogni sfida: 30 alla ventunesima

## Valori normali. Il pannello amministratore (ui/admin.gd) puo' cambiarli: vedi "tuning" piu' sotto.
## Ogni bustina: tre Comuni, una Non Comune e una carta a sorpresa.
const SURPRISE := {"Comune": 0, "Non Comune": 73, "Rara": 25, "Segreta": 2}   # su 100
const SECRET_FROM := 11               # sfide vinte prima di trovare le Segrete (Bianche e Nere): cosi' escono solo per le ultime 10 sfide
const WEIGHT := 10                    # peso di una carta normale
const DOUBLE := 20                    # le "Comune (2)" esistono in doppia copia: escono il doppio delle altre Comuni
const DARK_PURPLE := 200              # nella Storia Segreta le Viola escono il doppio, e le Segrete sono solo Nere
const STRONG := 60                    # le carte piu' forti nelle simulazioni escono un po' meno: 60%
const STRONG_CARDS := ["05_BLUE", "23_BLUE", "30_BLUE", "33_RED", "25_RED", "20_RED", "18_BLUE", "03_RED", "24_GREEN", "20_BLUE", "02_BLUE", "30_GREEN", "30_RED"]

static var file := "user://storia.json"   # la Storia di chi gioca senza account
static var who := ""                      # con l'account: di chi e' la copia tenuta su questo dispositivo
static var on_save := Callable()          # riceve ogni salvataggio, per mandarlo all'account (net/story_sync.gd)
static var _data := {}
static var dark_open := false             # aperta dal pannello amministratore anche a chi non ha vinto
static var _pools := {}

var campaign := "forte"     # quella che si sta giocando
var parked := {}              # campagna -> la sua partita lasciata a meta'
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
var dark := false             # si sta giocando la Storia Segreta
var dark_key := false         # la carta nera aspetta: si guadagna vincendo la Storia, e vale una volta sola
var dark_tries := 0           # quante volte ci si e' entrati
var dark_best := 0            # record nella Storia Segreta
var duel := {}                # duello in corso: numero della partita e risposte date, per riprenderlo
var rng := RandomNumberGenerator.new()


func _init() -> void:
	rng.randomize()


static func data() -> Dictionary:
	if _data.is_empty():
		_data = JSON.parse_string(FileAccess.get_file_as_string("res://data/story.json"))
		_data.first = _data.stages.size()
		_data.stages.append_array(_data.dark.stages)
	return _data


## Quante sono le sfide della Storia normale: da questo numero in poi stages() ha quelle segrete.
static func main_count() -> int:
	return data().first


static func is_dark(n: int) -> bool:
	return n >= main_count()


## Quante sfide ha la scala di adesso.
func count() -> int:
	return stages().size() - main_count() if dark else main_count()


## La prossima sfida, come posizione in stages(). E' anche la fase delle bustine.
func here() -> int:
	return step + (main_count() if dark else 0)


## La carta nera serve solo a scoprire la Storia Segreta: chi l'ha gia' vinta la trova tra le campagne.
func dark_unlocked() -> bool:
	return (dark_key or dark_open) and not dark_won() and campaign == "forte"


func dark_won() -> bool:
	return dark_best >= stages().size() - main_count()


# ---------------------------------------------------------------- campagne

## Averla gia' cominciata non basta: puo' averla aperta l'interruttore del pannello, poi spento.
func can_play(name: String) -> bool:
	return name != "segreta" or dark_won() or dark_open


## Passa a un'altra campagna: la partita di adesso aspetta dov'e'.
func select(name: String) -> bool:
	if not CAMPAIGNS.has(name) or not can_play(name):
		return false
	if name == campaign:
		return true
	if phase != "intro":
		parked[campaign] = _run()
	var next: Dictionary = parked.get(name, {})
	parked.erase(name)
	campaign = name
	if next.is_empty():
		restart()
	else:
		_load_run(next)
		save()
	return true


## La partita di una campagna com'e' nel salvataggio, vuota se non e' cominciata.
func peek(name: String) -> Dictionary:
	if name != campaign:
		return parked.get(name, {})
	return {} if phase == "intro" else _run()


## La carta nera lasciata sul tavolo: per rivederla bisogna vincere di nuovo la Storia.
func skip_dark() -> void:
	dark_key = false
	save()


## La carta nera: si sceglie dalle stesse bustine, ma poi si scende. Comunque vada, la prossima va guadagnata di nuovo.
func enter_dark() -> bool:
	if phase != "draft" or dark or not dark_unlocked():
		return false
	dark = true
	dark_key = false
	dark_tries += 1
	save()
	return true


# ---------------------------------------------------------------- valori cambiati dal pannello amministratore

## Numeri di una sfida: chiave, testo, minimo, massimo, parole al posto di certi numeri.
const STAGE_NUMBERS := [
	["tokens", "Token tuoi", 0, 99, {}],
	["foe_tokens", "Token avversari", -1, 99, {-1: "Come i tuoi"}],
	["goal", "Passi per vincere", 1, 20, {}],
	["grow", "Il passo cresce ogni ... turni", 0, 50, {0: "Mai"}],
	["step", "Passi per ogni scontro vinto", 1, 10, {}],
	["hand", "Carte in mano", 1, 12, {}],
	["voids", "Carte Vuoto", 0, 30, {}],
	["brain", "Bravura dell'avversario", 0, 3, {0: "Facile", 1: "Normale", 2: "Spietata", 3: "Cheater"}],   # core/thinker.gd
	["slips", "Distrazione dell'avversario (su 100)", 0, 100, {0: "Mai"}],
]
## Numeri di una fase: carte sicure nella bustina, poi il peso di ogni rarita' nelle carte a sorpresa.
const PHASE_NUMBERS := [
	["sure_common", "Comuni sicure", 0, 5, {}],
	["sure_uncommon", "Non Comuni sicure", 0, 5, {}],
	["sure_secret", "Segrete sicure", 0, 5, {}],
	["Comune", "Comune", 0, 1000, {}],
	["Non Comune", "Non Comune", 0, 1000, {}],
	["Rara", "Rara", 0, 1000, {}],
	["Segreta", "Segreta (Bianche e Nere)", 0, 1000, {}],
]

## Solo cio' che e' diverso dal normale: {"stages": {"0": {"goal": 5, "deck": [...]}}, "phases": {"0": {"Rara": 40}},
## "cards": {"all": {"23_BLUE": 0}, "3": {...}}, "tales": {"intro": {"lines": [...]}}}. Nelle sfide anche i testi di STAGE_TEXTS e "face". Fase 0: le bustine iniziali; fase n: il premio della sfida n.
static var tuning := {}
static var _stages: Array = []


## I testi di ogni sfida: nome, lunghezza massima, se puo' andare a capo.
const STAGE_TEXTS := [["name", 32, false], ["place", 60, false], ["before", 400, true], ["after", 400, true]]
## I testi fuori dalle sfide, una schermata per voce.
const TALES := ["intro", "ending", "dark_intro", "dark_ending", "dark_gift"]
const TALE_LONG := 500


static func clean_text(v: Variant, most: int, lines: bool) -> String:
	if not v is String:
		return ""
	var out := ""
	for c in v.replace("\r", ""):
		if c.unicode_at(0) >= 32 or c == "\n":
			out += c if c != "\n" or lines else " "
	return out.strip_edges().left(most).strip_edges()


## I testi normali di una voce di TALES.
static func normal_tale(key: String) -> Array:
	var from: Variant = data().dark[key.trim_prefix("dark_")] if key.begins_with("dark_") else data()[key]
	return from if from is Array else [from]


static func tale(key: String) -> Array:
	return _part(_part(tuning, "tales"), key).get("lines", normal_tale(key))


static func _clean_tale(v: Variant, key: String) -> Array:
	var usual := normal_tale(key)
	if not v is Array or v.size() != usual.size():
		return usual
	return range(usual.size()).map(func(i):
		var t := clean_text(v[i], TALE_LONG, true)
		return t if t != "" else usual[i])


## Da qui in poi valgono questi valori, ripuliti: possono arrivare dalla rete o da un file rovinato.
static func use(t: Variant) -> void:
	tuning = clean(t)
	_pools = {}
	_stages = []


static func _part(from: Variant, key: String) -> Dictionary:
	var v: Variant = from.get(key) if from is Dictionary else null
	return v if v is Dictionary else {}


static func _numbers(from: Dictionary, table: Array) -> Dictionary:
	var out := {}
	for n in table:
		var v: Variant = from.get(n[0])
		if v is int or (v is float and is_finite(v)):
			out[n[0]] = clampi(int(v), n[2], n[3])
	return out


static func clean(t: Variant) -> Dictionary:
	var out := {"stages": {}, "phases": {}, "cards": {}, "tales": {}, "prizes": Prizes.clean(_part(t, "prizes"), clean_text), "music": Moods.clean(_part(t, "music"))}
	for k in TALES:
		var lines := _clean_tale(_part(_part(t, "tales"), k).get("lines"), k)
		if lines != normal_tale(k):
			out.tales[k] = {"lines": lines}
	for n in data().stages.size():
		var k := str(n)
		var from := _part(_part(t, "stages"), k)
		var s := _numbers(from, STAGE_NUMBERS)
		if good_deck(from.get("deck")):
			s.deck = from.deck.duplicate()
		for x in STAGE_TEXTS:
			if from.get(x[0]) is String:
				var words := clean_text(from[x[0]], x[1], x[2])
				if words != data().stages[n][x[0]] and (words != "" or x[0] != "name"):
					s[x[0]] = words
		var face: Variant = from.get("face")
		if face is String and face != data().stages[n].face and DB.cards().has(face) and not face.ends_with("VOID"):
			s.face = face
		if not s.is_empty():
			out.stages[k] = s
		var p := _numbers(_part(_part(t, "phases"), k), PHASE_NUMBERS)
		if not p.is_empty():
			out.phases[k] = p
	for k in ["all"] + range(data().stages.size()).map(func(n): return str(n)):
		var c := {}
		var from := _part(_part(t, "cards"), k)
		for id in from:
			if id is String and DB.cards().has(id) and not id in BANNED and not id.ends_with("VOID") and (from[id] is int or (from[id] is float and is_finite(from[id]))):
				c[id] = clampi(roundi(from[id] / 10.0) * 10, 0, 1000)
		if not c.is_empty():
			out.cards[k] = c
	return out


static func good_deck(d: Variant) -> bool:
	return d is Array and d.size() >= 10 and d.size() <= 60 \
		and d.all(func(id): return id is String and DB.cards().has(id) and not id.ends_with("VOID"))


## Tutte le sfide, con le modifiche: le 21 della Storia e poi quelle segrete.
static func stages() -> Array:
	if _stages.is_empty():
		for n in data().stages.size():
			var s: Dictionary = data().stages[n].duplicate()
			var t := _part(_part(tuning, "stages"), str(n))
			for k in t:
				s[k] = t[k] / 100.0 if k == "slips" else t[k]
			_stages.append(s)
	return _stages


## Valore normale di un numero di STAGE_NUMBERS.
static func normal(n: int, key: String) -> int:
	var s: Dictionary = data().stages[n]
	match key:
		"tokens":
			return int(s.get("tokens", FIRST_TOKENS + n))
		"slips":
			return roundi(s.get("slips", 0.0) * 100.0)
	return int(s.get(key, {"foe_tokens": -1, "step": 1, "hand": 6, "voids": 5, "brain": 1}.get(key, 0)))


## I numeri delle bustine in una fase.
static func odds(phase_n: int) -> Dictionary:
	var out := normal_odds(phase_n)
	out.merge(_part(_part(tuning, "phases"), str(phase_n)), true)
	return out


static func normal_odds(phase_n: int) -> Dictionary:
	var out := {"sure_common": 3, "sure_uncommon": 1, "sure_secret": 0}
	if is_dark(phase_n):   # la prima e' il dono all'ingresso; una Nera sicura li' e a meta' strada
		var gift: bool = (phase_n - main_count()) % 5 == 0
		return {"sure_common": 1, "sure_uncommon": 1, "sure_secret": 1 if gift else 0,
			"Comune": 0, "Non Comune": 50, "Rara": 40, "Segreta": 10}
	out.merge(SURPRISE)
	if phase_n < SECRET_FROM:   # senza Bianche, la loro parte va alle Non Comuni
		out["Non Comune"] += out.Segreta
		out.Segreta = 0
	return out


## Quanto spesso esce una carta rispetto al normale, in percentuale. Vale la fase, poi "tutte le fasi", poi il normale.
static func chance(id: String, phase_n: int) -> int:
	var c := _part(tuning, "cards")
	return _part(c, str(phase_n)).get(id, _part(c, "all").get(id, normal_chance(id, phase_n)))


static func normal_chance(id: String, phase_n := 0) -> int:
	if is_dark(phase_n):
		if id.ends_with("WHITE"):
			return 0
		if id.ends_with("PURPLE"):
			return DARK_PURPLE
	return STRONG if id in STRONG_CARDS else 100


# ---------------------------------------------------------------- bustine

## Rarita' come contano nelle bustine: le due "Comune" stanno insieme.
static func rarity(id: String) -> String:
	var r: String = DB.cards()[id].rarita
	return "Comune" if r.begins_with("Comune") else r


## Rarita' -> {id: peso} in una fase. Niente Carte Vuoto e niente carte escluse.
static func pool(r: String, phase_n := 0) -> Dictionary:
	if not _pools.has(phase_n):
		var all := {"Comune": {}, "Non Comune": {}, "Rara": {}, "Segreta": {}}
		for id in DB.cards():
			if DB.cards()[id].colore == "VOID" or id in BANNED:
				continue
			var base := DOUBLE if DB.cards()[id].rarita == "Comune (2)" else WEIGHT
			all[rarity(id)][id] = base * chance(id, phase_n) / 100
		_pools[phase_n] = all
	return _pools[phase_n][r]


## Una chiave a caso, con probabilita' proporzionale al suo peso.
func _draw(weights: Dictionary) -> String:
	var total := 0
	for k in weights:
		total += int(weights[k])
	if total <= 0:
		return "" if weights.is_empty() else weights.keys()[rng.randi_range(0, weights.size() - 1)]
	var n := rng.randi_range(1, total)
	for k in weights:
		n -= int(weights[k])
		if n <= 0:
			return k
	return ""


## Cinque carte diverse, con le probabilita' della fase "here()". Non escono carte di cui si hanno gia' tutte le copie
## giocabili: sarebbero sprecate. "have" sono le carte gia' possedute, comprese quelle di altre bustine ancora chiuse.
func new_pack(have: Dictionary) -> Array:
	var out: Array = []
	var o := odds(here())
	var secret: int = mini(o.sure_secret, PACK_SIZE)   # le ultime, cosi' si scoprono alla fine
	var surprise := {}
	for r in SURPRISE:
		if o[r] > 0:
			surprise[r] = o[r]
	for i in PACK_SIZE:
		var r := "Comune"
		if i >= PACK_SIZE - secret:
			r = "Segreta"
		elif i >= o.sure_common:
			r = "Non Comune" if i < o.sure_common + o.sure_uncommon else _draw(surprise)
		if r == "":   # tutti i pesi a zero
			r = "Comune"
		var can := {}
		# Se una rarita' e' finita si passa a un'altra. Le carte a peso zero escono solo se non resta altro:
		# una bustina con meno di cinque carte bloccherebbe la scelta iniziale.
		for spent in [false, true]:
			for k in [r, "Rara", "Non Comune", "Comune"]:
				var from := pool(k, here())
				for id in from:
					if (from[id] > 0 or spent) and not id in out and have.get(id, 0) < DB.max_copies(id):
						can[id] = from[id]
				if not can.is_empty():
					break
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
	dark = campaign == "segreta"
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
	dark = false   # le bustine iniziali sono quelle normali anche nella campagna segreta
	duel = {}
	if campaign == "segreta":
		dark_tries += 1
	else:
		tries += 1
	var have := owned.duplicate()
	for i in FIRST_PACKS:
		var p := new_pack(have)
		_count(p, have)
		packs.append(p)
	dark = campaign == "segreta"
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
		fresh = (fresh if step == 0 else []) + draft_cards()   # il dono segreto arriva insieme alle prime carte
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
	packs = [new_pack(owned)] if dark else []
	opened = 0
	phase = "reward" if dark else "ladder"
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

## Regole della sfida n (da 0): piu' si sale, piu' Token, piu' passi per vincere, e il passo cresce piu' in fretta.
static func rules(n: int) -> Dictionary:
	var s: Dictionary = stages()[n]
	var out := {"tokens": int(s.get("tokens", FIRST_TOKENS + n)), "goal": int(s.goal), "escalate": int(s.grow)}
	for k in ["foe_tokens", "step", "hand", "voids"]:
		if s.has(k):
			out[k] = int(s[k])
	return out


## Tutto cio' che serve per giocare la sfida n contro il suo avversario.
static func setup_of(n: int) -> Dictionary:
	var s: Dictionary = stages()[n]
	return {"rules": rules(n), "deck": s.deck, "slips": s.get("slips", 0.0), "brain": int(s.get("brain", 1))}


static func is_boss(n: int) -> bool:
	return stages()[n].get("boss", false)


## Sfida vinta: la bustina premio e' gia' decisa e salvata, anche se il gioco si chiude adesso.
func win() -> void:
	if phase != "ladder" or step >= count():
		return
	step += 1
	if dark:
		dark_best = maxi(dark_best, step)
	else:
		best = maxi(best, step)
	fresh = []
	duel = {}
	if step >= count():
		phase = "end"
		dark_key = dark_key or not dark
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
		duel = {"seed": rng.randi_range(0, 999999), "moves": [], "foe_moves": [], "stage": setup_of(here())}
	elif int(duel.get("game", 0)) != _game():   # carte o regole possono essere cambiate: si rigioca dall'inizio
		duel.moves = []
		duel.foe_moves = []
		duel.stage = setup_of(here())
	if not duel.get("foe_moves") is Array:   # prima della 2.19 non c'era
		duel.foe_moves = []
	duel.game = _game()
	save()
	return duel


## La sfida come era quando il duello e' cominciato: se intanto l'amministratore cambia qualcosa, vale dalla prossima.
func bout() -> Dictionary:
	var b: Variant = duel.get("stage")
	if not b is Dictionary or not good_deck(b.get("deck")) or not b.get("rules") is Dictionary:
		return setup_of(here())
	var numbers := {}
	for k in b.rules:   # dal file tornano tutti con la virgola
		numbers[k] = int(b.rules[k])
	return {"rules": numbers, "deck": b.deck, "slips": float(b.get("slips", 0.0)), "brain": clampi(int(b.get("brain", 1)), 0, 3)}


static func _game() -> int:
	return int(JSON.parse_string(FileAccess.get_file_as_string("res://data/version.json")).code)


# ---------------------------------------------------------------- salvataggio

## Nella Storia Segreta la fase si salva con questo davanti: una versione del gioco che non la conosce
## rifiuta il salvataggio e chiede di aggiornare, invece di scambiarla per la Storia normale.
const DARK := "segreta:"
## E questo quando ci sono piu' campagne: prima della 2.23 le altre andrebbero perse.
const MORE := "campagne:"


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


func _parts() -> Dictionary:
	return {"phase": (DARK if dark else "") + phase, "owned": owned, "found": found, "deck": deck, "packs": packs, "fresh": fresh,
		"opened": opened, "step": step, "duel": duel}


## Una copia della partita di adesso, identica a come torna dal file.
func _run() -> Dictionary:
	return JSON.parse_string(JSON.stringify(_parts()))


func save() -> void:
	var d := _parts()
	if campaign != "forte" or not parked.is_empty():
		d.phase = MORE + d.phase
	d.merge({"version": 1, "campaign": campaign, "parked": parked, "dark_key": dark_key, "dark_tries": dark_tries, "dark_best": dark_best, "tries": tries, "best": best})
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
	campaign = d.get("campaign", "forte")   # prima della 2.23 c'era solo questa
	parked = d.get("parked", {})
	_load_run(d)
	dark_tries = int(d.get("dark_tries", 0))
	dark_best = int(d.get("dark_best", 0))
	tries = maxi(0 if phase == "intro" else 1, int(d.get("tries", 1)))   # la versione 2.0 non li salvava; una Storia azzerata riparte da 0
	best = maxi(0 if dark else step, int(d.get("best", 0)))
	dark_key = d.get("dark_key", best >= main_count()) == true   # prima della 2.14 non c'era: chi ha gia' vinto la trova
	return true


func _load_run(d: Dictionary) -> void:
	var now: String = d.phase.trim_prefix(MORE)
	dark = now.begins_with(DARK)
	phase = now.trim_prefix(DARK)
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
	var pending: Variant = d.get("duel", {})
	duel = pending if pending is Dictionary and phase == "ladder" and pending.get("seed") is float and pending.get("moves") is Array else {}


static func _valid(d: Variant) -> bool:
	if not d is Dictionary:
		return false
	var name: Variant = d.get("campaign", "forte")
	var others: Variant = d.get("parked", {})
	if not name is String or not CAMPAIGNS.has(name) or not others is Dictionary or others.has(name):
		return false
	for k in others:
		if not CAMPAIGNS.has(k) or not _valid_run(others[k], k):
			return false
	return _valid_run(d, name)


static func _valid_run(d: Variant, name: String) -> bool:
	if not d is Dictionary or not d.has_all(["phase", "owned", "deck", "packs", "opened", "step"]) or not d.phase is String:
		return false
	var now: String = d.phase.trim_prefix(MORE)
	var below := now.begins_with(DARK)
	now = now.trim_prefix(DARK)
	var most := stages().size() - main_count() if below else main_count()
	if name == "segreta" and not below or name != "segreta" and below and now in ["intro", "packs"]:
		return false
	if not now in ["intro", "packs", "draft", "ladder", "reward", "over", "end"] or not d.owned is Dictionary or not d.deck is Array or not d.packs is Array:
		return false
	for n in ["opened", "step"]:
		if not d[n] is float or d[n] < 0:
			return false
	if d.step > most or (d.step == most) != (now == "end"):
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
