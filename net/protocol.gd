## Cio' che server e client condividono: versione, limiti e "fotografie" del duello.
## Ogni giocatore vede il tavolo dal proprio lato: per lui e' sempre il lato 0, in basso.
extends RefCounted

const Card := preload("res://core/card.gd")
const DB := preload("res://core/card_db.gd")

const PROTOCOL := 15          # da aumentare quando cambiano regole, effetti o messaggi
const MIN_DECK := 25
const MAX_DECK := 60
const GOALS := [2, 3, 4, 5]
const ESCALATE := [10, 5, 0]
const TOKENS := [10, 15, 20, 30]
const MAX_CHAT := 200         # caratteri di un messaggio
const CHAT_MANY := 8          # messaggi di chat al massimo...
const CHAT_MS := 10_000       # ...in questo tempo
const VISIBILITY := ["open", "invite", "hidden"]   # in lista con richiesta, in lista ma solo col codice, mai in lista
const STATE := ["face_up", "defeated", "stay", "as_void", "bonus", "fixed_value", "void_value", "copied_id", "copied_value"]


## Client e server devono avere lo stesso protocollo e le stesse carte.
static func version() -> String:
	return "%d-%s" % [PROTOCOL, FileAccess.get_file_as_string("res://data/cards.json").replace("\r", "").md5_text().left(8)]


static func encode(msg: Dictionary) -> PackedByteArray:
	return var_to_bytes(msg)


## Dizionario vuoto se il pacchetto non e' valido. bytes_to_var non crea mai oggetti.
static func decode(raw: PackedByteArray) -> Dictionary:
	if raw.size() < 4:
		return {}
	var v: Variant = bytes_to_var(raw)
	return v if v is Dictionary else {}


static func deck_error(deck: Variant) -> String:
	if not deck is Array or deck.size() < MIN_DECK or deck.size() > MAX_DECK:
		return "Il mazzo deve avere da %d a %d carte." % [MIN_DECK, MAX_DECK]
	for id in deck:
		if not id is String or not DB.cards().has(id) or DB.cards()[id].colore == "VOID":
			return "Il mazzo contiene una carta non valida."
	var many := DB.over_limit(deck)
	if many != "":
		return "Troppe copie nel mazzo: massimo %s." % many
	return ""


## Accetta solo i valori previsti dal menu.
## Tempo di un turno nelle stanze online, scelto da chi crea la stanza: [nome, secondi].
## 0 = quello deciso dall'amministratore, -1 = nessun limite.
const PACES := {"normale": ["Normale", 0], "libero": ["Senza limiti", -1], "breve": ["Breve: 2 minuti", 120],
	"veloce": ["Veloce: 1 minuto", 60], "lampo": ["Lampo: 30 secondi", 30]}


static func clean_rules(r: Variant) -> Dictionary:
	var src: Dictionary = r if r is Dictionary else {}
	var out := {"goal": 3, "escalate": 10, "tokens": 10, "advantage": "costo", "open_slot_hits": true, "pace": "normale"}
	for pair in [["goal", GOALS], ["escalate", ESCALATE], ["tokens", TOKENS], ["advantage", ["costo", "doppio"]], ["open_slot_hits", [true, false]], ["pace", PACES.keys()]]:
		var v: Variant = src.get(pair[0])
		if typeof(v) == typeof(pair[1][0]) and v in pair[1]:
			out[pair[0]] = v
	return out


const AWARDS := ["story", "dark"]   # premi che si vedono online: vedi ui/awards.gd

## Immagine e premi di un giocatore, come li manda account/server.py. "user" e' il nome utente: serve ad aprire il suo profilo.
static func clean_look(r: Variant) -> Dictionary:
	if not r is Dictionary or not r.get("avatar") is String or not r.get("awards") is Array:
		return {}
	var out := {"avatar": r.avatar.left(20), "awards": AWARDS.filter(func(k): return k in r.awards)}
	var user: Variant = r.get("user", r.get("username"))
	if user is String and user != "":
		out.user = user.left(16)
	# Il premio mostrato accanto al nome. Un server di prima della 3.1 non lo manda: vale la stella piu' difficile.
	var badge: Variant = r.get("badge", out.awards.back() if not out.awards.is_empty() else "")
	out.badge = badge.left(20) if badge is String else ""
	if out.badge == "rank":
		var n: Variant = r.get("rank")
		out.rank = clampi(int(n), 0, 1000000) if n is int or (n is float and is_finite(n)) else 0
	return out


static func clean_name(n: Variant) -> String:
	var out := ""
	for ch in (n if n is String else "").left(40):
		if ch.unicode_at(0) >= 32 and not ch in "[]":
			out += ch
	out = out.strip_edges().left(16)
	return out if out != "" else "Ospite"


## Messaggio della chat: una riga sola, senza caratteri di controllo. Vuoto se non resta nulla.
static func clean_chat(t: Variant) -> String:
	var out := ""
	for ch in (t if t is String else "").left(MAX_CHAT * 2):
		var n: int = ch.unicode_at(0)
		if n >= 32 and n != 127 and not (n >= 0x202A and n <= 0x202E) and not (n >= 0x2066 and n <= 0x2069):
			out += ch
	return out.strip_edges().left(MAX_CHAT)


# ---------------------------------------------------------------- vista di un giocatore (lato server)

## Traduce il duello per un solo giocatore e toglie cio' che non puo' sapere.
class View:
	var duel
	var me: int
	var alias := {}          # carta -> numero, solo per le carte che il giocatore vede sul tavolo
	var next_alias := 1
	var frozen: Array = []   # Token avversari all'inizio del posizionamento, per non rivelare i costi

	func _init(d, seat: int) -> void:
		duel = d
		me = seat

	func side(p: int) -> int:
		return p if me == 0 else 1 - p

	func slot(i: int) -> int:
		return i if me == 0 else 2 - i

	func seen(c) -> bool:
		return c.face_up or duel.side_of(c) != 1 - me

	## Riferimento a una carta: quelle coperte dell'avversario restano anonime.
	func ref(c, known := false) -> Dictionary:
		var r := {"a": alias.get(c, 0), "o": side(c.owner)}
		if not known and not seen(c):
			return r
		r.id = c.id
		for k in STATE:
			if c.get(k) != (-1 if k == "fixed_value" else ("" if k == "copied_id" else (false if c.get(k) is bool else 0))):
				r[k] = c.get(k)
		if not c.under.is_empty():
			r.under = c.under.map(func(u): return u.id)
		return r

	func snapshot() -> Dictionary:
		# Una carta che torna nel mazzo o in mano all'avversario perde il suo numero:
		# altrimenti la si potrebbe riconoscere quando viene rigiocata coperta.
		var now := {}
		for p in 2:
			var s = duel.sides[p]
			for c in s.slots + s.discard + (s.hand if p == me else []):
				if c != null:
					if alias.has(c):
						now[c] = alias[c]
					else:
						now[c] = next_alias
						next_alias += 1
		alias = now
		var out := {"turn": duel.turn, "marker": duel.marker if me == 0 else -duel.marker,
			"winner": duel.winner if duel.winner < 0 else side(duel.winner),
			"blocked": duel.blocked.map(func(b): return [side(b[0]), slot(b[1])]),
			"blue": duel.blue_supremacy, "cancelled": duel.cancelled.map(slot), "sides": []}
		for q in 2:
			var p := side(q)
			var s = duel.sides[p]
			var tokens: Array = frozen if q == 1 and not frozen.is_empty() else [s.avail, s.spent]
			out.sides.append({"avail": tokens[0], "spent": tokens[1], "half": s.half_cost,
				"deck": s.deck.size(), "voids": s.voids.size(), "used": s.used_voids.size(),
				"hand": s.hand.map(func(c): return ref(c)) if q == 0 else s.hand.size(),
				"discard": s.discard.map(func(c): return ref(c, true)),
				"slots": [0, 1, 2].map(func(i): return null if s.slots[slot(i)] == null else ref(s.slots[slot(i)]))})
		return out

	## Evento tradotto, oppure vuoto se rivelerebbe qualcosa.
	func event(type: String, e: Dictionary) -> Dictionary:
		if type == "choice" and e.p != me and (not e.card.face_up or e.card.id == "17_GREEN"):
			return {}
		var out := e.duplicate()
		if type == "clash" and me == 1:
			out = {"a": e.b, "b": e.a, "va": e.vb, "vb": e.va, "result": -e.result}
		for k in out:
			if k == "p":
				out.p = side(e.p)
			elif k == "slot":
				out.slot = slot(e.slot)
			elif k == "winner":
				out.winner = e.winner if e.winner < 0 else side(e.winner)
			elif out[k] is Card:
				out[k] = ref(out[k])
		return out

	func request(req: Dictionary) -> Dictionary:
		var out := {"card": ref(req.card, true)}
		if req.has("options"):
			out.title = req.title
			out.options = []
			for o in req.options:
				var x := {"label": o.label}
				if o.has("card"):
					x.card = ref(o.card, true)
				out.options.append(x)
			if req.has("pairs"):  # scambi da scegliere sul tavolo: le opzioni dalla seconda in poi
				out.pairs = req.pairs.map(func(pair): return pair.map(func(c): return alias.get(c, 0)))
		else:
			out.side = side(req.side)
			out.orders = []
			for o in req.orders:
				var row: Array = o.slots.map(func(c): return 0 if c == null else alias.get(c, 0))
				if me == 1:
					row.reverse()
				out.orders.append(row)
		return out


# ---------------------------------------------------------------- copia del duello (lato client)

## Tiene un Duel locale, senza motore in funzione, allineato alle fotografie del server.
## L'interfaccia lo legge come se fosse quello vero.
class Mirror:
	var duel
	var known := {}   # numero -> carta

	func _init(d) -> void:
		duel = d

	func apply(snap: Dictionary) -> void:
		duel.turn = snap.turn
		duel.marker = snap.marker
		duel.winner = snap.winner
		duel.blocked = snap.blocked
		duel.blue_supremacy = snap.blue
		duel.cancelled = snap.cancelled
		var used := {}
		for p in 2:
			var from: Dictionary = snap.sides[p]
			var s = duel.sides[p]
			s.avail = from.avail
			s.spent = from.spent
			s.half_cost = from.half
			for pair in [[s.deck, from.deck], [s.voids, from.voids], [s.used_voids, from.used]]:
				pair[0].clear()
				pair[0].resize(pair[1])
			if from.hand is Array:
				s.hand = from.hand.map(func(r): return card(r, used))
			else:
				s.hand = []
				s.hand.resize(from.hand)
			s.discard = from.discard.map(func(r): return card(r, used))
			for i in 3:
				s.slots[i] = null if from.slots[i] == null else card(from.slots[i], used)
		known = used

	func card(r: Dictionary, used = null):
		var c = known.get(r.a) if r.a > 0 else null
		if c == null and used != null:
			c = used.get(r.a)
		if c == null:
			c = Card.new("", {"nome": "Carta coperta", "colore": "", "costo": 0, "valore": 0, "keywords": []}, r.o)
		if r.has("id"):
			if c.id != r.id:
				c.id = r.id
				c.data = DB.cards()[r.id]
				c.is_void = c.data.colore == "VOID"
			c.reset()
			for k in STATE:
				if r.has(k):
					c.set(k, r[k])
			for id in r.get("under", []):
				c.under.append(Card.new(id, DB.cards()[id], r.o))
		if used != null and r.a > 0:
			used[r.a] = c
		return c

	func event(e: Dictionary) -> Dictionary:
		var out := e.duplicate()
		for k in out:
			if out[k] is Dictionary:
				out[k] = card(out[k])
		return out

	func request(q: Dictionary) -> Dictionary:
		var out := q.duplicate()
		out.card = card(q.card)
		if q.has("options"):
			out.options = q.options.map(func(o): return {"label": o.label, "card": card(o.card)} if o.has("card") else {"label": o.label})
			if q.has("pairs"):
				out.pairs = q.pairs.map(func(pair): return pair.map(func(a): return known.get(a)))
		else:
			out.orders = q.orders.map(func(row): return {"slots": row.map(func(a): return null if a == 0 else known.get(a))})
		return out


# ---------------------------------------------------------------- Scalata: rank e ban (i conti li fa account/ladder.py)

const DIVISIONS := ["Bronzo", "Argento", "Oro", "Platino", "Maestro"]
const RANK_STEP := 100         # punti di ogni sotto rank
const TOKEN_GAP := 5           # vantaggio massimo di Token in un duello della Scalata
const PLAY_TOKENS := 30        # Token giocabili al massimo


## Da 0 (Bronzo I) a 14 (Maestro III).
static func rank_index(points: int) -> int:
	return clampi(points / RANK_STEP, 0, DIVISIONS.size() * 3 - 1)


static func rank_name(points: int) -> String:
	var n := rank_index(points)
	return "%s %s" % [DIVISIONS[n / 3], ["I", "II", "III"][n % 3]]


## I Token dei due giocatori: ognuno gioca con i suoi, ma con un vantaggio limitato.
static func fair_tokens(a: int, b: int) -> Array:
	a = clampi(a, 10, PLAY_TOKENS)
	b = clampi(b, 10, PLAY_TOKENS)
	return [mini(a, b + TOKEN_GAP), mini(b, a + TOKEN_GAP)]


## Le carte che si possono mettere in un mazzo della Scalata: id -> copie.
static func ladder_usable(pool: Dictionary, limits: Dictionary, bans: Array) -> Dictionary:
	var out := {}
	for id in pool:
		if DB.cards().has(id) and not id in bans:
			var n := mini(int(pool[id]), int(limits.get(id, DB.max_copies(id))))
			if n > 0:
				out[id] = n
	return out


## Con meno di 25 carte si gioca solo se, tolte le bannate, non se ne hanno altre.
static func ladder_least(usable: Dictionary) -> int:
	var have := 0
	for id in usable:
		have += usable[id]
	return mini(MIN_DECK, have)


static func ladder_error(deck: Variant, usable: Dictionary) -> String:
	if not deck is Array or deck.size() > MAX_DECK or deck.size() < ladder_least(usable):
		return "Il mazzo deve avere da %d a %d carte." % [ladder_least(usable), MAX_DECK]
	for id in deck:
		if not id is String or deck.count(id) > usable.get(id, 0):
			return "Il mazzo contiene una carta bannata o che non hai."
	return ""


## Carte in prestito per un solo duello, quando dopo i ban non se ne hanno abbastanza per arrivare a 25.
## Comuni, Non Comuni e Rare, con colore e costo vicini alle bannate che stavano nel mazzo. Mai una bannata.
static func ladder_loans(deck: Array, usable: Dictionary, limits: Dictionary, bans: Array) -> Array:
	var have := {}
	var total := 0
	for id in usable:
		have[id] = usable[id]
		total += usable[id]
	var gone := deck.filter(func(id): return id in bans)
	var colours := deck.map(func(id): return DB.cards()[id].colore)
	var out: Array = []
	while total < MIN_DECK:
		var like: Dictionary = DB.cards()[gone[out.size() % gone.size()]] if not gone.is_empty() else {"colore": "", "costo": 4}
		var far := func(id: String) -> int:
			var c: Dictionary = DB.cards()[id]
			return absi(int(c.costo) - int(like.costo)) + (0 if c.colore == like.colore else 100 if c.colore in colours else 200)
		var some := DB.cards().keys().filter(func(id):
			var c: Dictionary = DB.cards()[id]
			return c.colore != "VOID" and c.rarita != "Segreta" and not id in bans and have.get(id, 0) < int(limits.get(id, DB.max_copies(id))))
		if some.is_empty():
			break
		some.sort_custom(func(a, b): return far.call(a) < far.call(b) if far.call(a) != far.call(b) else a < b)
		var id: String = some.slice(0, 5).pick_random()
		have[id] = have.get(id, 0) + 1
		out.append(id)
		total += 1
	return out


## Toglie dal mazzo cio' che non si puo' usare e lo completa con altre carte possedute, le piu' economiche prima.
static func ladder_repair(deck: Array, usable: Dictionary) -> Array:
	var out: Array = []
	for id in deck:
		if out.count(id) < usable.get(id, 0) and out.size() < MAX_DECK:
			out.append(id)
	var spare := usable.keys()
	spare.sort_custom(func(a, b): return DB.cards()[a].costo < DB.cards()[b].costo if DB.cards()[a].costo != DB.cards()[b].costo else a < b)
	while out.size() < ladder_least(usable):
		for id in spare:
			if out.count(id) < usable[id]:
				out.append(id)
				break
	return out
