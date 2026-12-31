## Motore di un duello di Treasure Rush. Non conosce la grafica.
## Le decisioni arrivano dagli "agenti" (umano o IA), gli eventi vanno al "watcher".
extends RefCounted

const Card := preload("res://core/card.gd")
const DB := preload("res://core/card_db.gd")
const Effects := preload("res://core/effects.gd")

const DEFAULT_RULES := {
	"tokens": 10,            # Token iniziali
	"voids": 5,              # Carte Vuoto iniziali
	"hand": 6,               # carte in mano dopo la pesca
	"goal": 3,               # passi del segnalino per vincere
	"advantage": "costo",    # "costo" = Valore + costo, "doppio" = Valore x2
	"open_slot_hits": true,  # un mostro senza avversario di fronte muove il segnalino
	"escalate": 10,          # ogni quanti turni il passo del segnalino vale 1 in piu' (0 = mai)
	"max_turns": 60,         # oltre, la partita finisce in base al segnalino
	"foe_tokens": -1,        # Token iniziali del giocatore 1, se diversi (-1 = uguali). Solo Modalita' esperto
	"step": 1,               # valore di un passo all'inizio. Solo Modalita' esperto
}

class Board:
	var deck: Array = []
	var hand: Array = []
	var discard: Array = []
	var removed: Array = []
	var voids: Array = []
	var used_voids: Array = []
	var slots: Array = [null, null, null]
	var avail := 0
	var spent := 0
	var spent_this_turn := 0
	var rested := false
	var half_cost := false

var rules: Dictionary
var rng := RandomNumberGenerator.new()
var sides: Array = [Board.new(), Board.new()]
var agents: Array = [null, null]
var watcher: Object = null
var marker := 0      # positivo: verso la vittoria del giocatore 0
var turn := 0
var winner := -2     # -2 in corso, -1 patta, 0 o 1 vincitore
var aborted := false
var blocked: Array = []       # [lato, slot] bloccati in questo turno
var next_blocked: Array = []
var blue_supremacy := false    # Commodoro Pomodoro: in questo turno le carte Blu di tutti hanno Supremazia
var cancelled: Array = []      # Snatcher: slot in cui questo turno non si combatte
var passed := [false, false]    # chi ha finito di posizionare in questo turno
var _summon_depth := 0


func _init(deck0: Array, deck1: Array, custom_rules := {}, rng_seed := -1) -> void:
	rules = DEFAULT_RULES.duplicate()
	rules.merge(custom_rules, true)
	if rng_seed >= 0:
		rng.seed = rng_seed
	else:
		rng.randomize()
	var lists := [deck0, deck1]
	for p in 2:
		var s: Board = sides[p]
		for id in lists[p]:
			s.deck.append(Card.new(id, DB.cards()[id], p))
		for i in int(rules.voids):
			var vid := "%02d_VOID" % (i % 8 + 1)
			s.voids.append(Card.new(vid, DB.cards()[vid], p))
		s.avail = rules.tokens if p == 0 or int(rules.foe_tokens) < 0 else rules.foe_tokens
		shuffle(s.deck)


func shuffle(a: Array) -> void:
	for i in range(a.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var t: Variant = a[i]
		a[i] = a[j]
		a[j] = t


func emit(type: String, info := {}) -> void:
	if watcher != null:
		await watcher.on_event(type, info)


func over() -> bool:
	return aborted or winner != -2


# ---------------------------------------------------------------- turno

func run() -> int:
	while not over():
		await play_turn()
	if not aborted:
		await emit("end", {"winner": winner})
	return winner


func play_turn() -> void:
	turn += 1
	_begin_turn()
	await emit("turn", {"turn": turn})
	await Effects.wear_out(self)
	for p in turn_order():
		await _draw_phase(p)
		if over():
			return
	passed = [false, false]
	await finish_turn(0)


## Dal posizionamento in poi. "from" e' il posto nell'ordine di turno da cui riprendere:
## core/thinker.gd parte da meta' posizionamento, su una copia del duello.
func finish_turn(from: int) -> void:
	await _placement_phase(from)
	if over():
		return
	await _reveal_phase()
	if over():
		return
	await _combat_phase()
	if over():
		return
	_cleanup()
	await emit("cleanup")
	if turn >= int(rules.max_turns) and winner == -2:
		winner = -1 if marker == 0 else (0 if marker > 0 else 1)


## Chi inizia si alterna a ogni turno.
func turn_order() -> Array:
	return [0, 1] if turn % 2 == 1 else [1, 0]


func _begin_turn() -> void:
	blue_supremacy = false
	cancelled = []
	blocked = []
	for b in next_blocked:
		if sides[b[0]].slots[b[1]] == null:  # se e' occupato, il Blocco decade
			blocked.append(b)
	next_blocked = []


func _draw_phase(p: int) -> void:
	var s: Board = sides[p]
	if s.spent > 0 and (s.avail == 0 or s.rested):
		recover(p)
		await emit("recover", {"p": p})
	s.spent_this_turn = 0
	var need: int = maxi(0, int(rules.hand) - s.hand.size())
	var max_void: int = mini(need, s.voids.size())
	var n_void := 0
	if max_void > 0:
		n_void = clampi(await agents[p].choose_voids(self, p, max_void, need), 0, max_void)
	if over():
		return
	for i in n_void:
		s.hand.append(s.voids.pop_back())
	for i in need - n_void:
		if not draw_card(p):
			break
	await emit("draw", {"p": p, "voids": n_void})


func draw_card(p: int) -> bool:
	var s: Board = sides[p]
	if s.deck.is_empty():
		if s.discard.is_empty():
			return false
		s.deck = s.discard
		s.discard = []
		shuffle(s.deck)
	s.hand.append(s.deck.pop_back())
	return true


func recover(p: int) -> void:
	sides[p].avail += sides[p].spent
	sides[p].spent = 0


func _placement_phase(from := 0) -> void:
	var order := turn_order()
	while not (passed[0] and passed[1]):
		for k in range(from, 2):
			var p: int = order[k]
			if passed[p]:
				continue
			if legal_plays(p).is_empty():
				passed[p] = true
				continue
			var play: Variant = await agents[p].choose_play(self, p)
			if over():
				return
			if play == null or not can_play(p, play.card, play.slot):
				passed[p] = true
				await emit("pass", {"p": p})
				continue
			await place(p, play.card, play.slot)
			if over():
				return
		from = 0
	for p in 2:
		sides[p].rested = sides[p].spent_this_turn == 0


## Paga la carta e la mette coperta nello slot.
func place(p: int, card: Card, slot: int) -> void:
	var s: Board = sides[p]
	pay(p, price(p, card, slot))
	s.hand.erase(card)
	var old: Card = s.slots[slot]
	if old != null:   # Goblin Francone prende il posto di Goblin Franchino
		await emit("choice", {"p": p, "card": old, "label": "scartato, al suo posto arriva una carta coperta"})
		leave_field(old)
	s.slots[slot] = card
	await Effects.on_pay(self, p, card)
	if over():
		return
	await emit("place", {"p": p, "slot": slot})


func can_play(p: int, card: Card, slot: int) -> bool:
	return card in sides[p].hand and (slot_free(p, slot) or replaces(p, card, slot)) and price(p, card, slot) <= sides[p].avail


## La carta puo' essere giocata sopra quella che c'e' gia' in questo slot?
func replaces(p: int, card: Card, slot: int) -> bool:
	return slot in [0, 1, 2] and sides[p].slots[slot] != null and Effects.replaces(self, card, sides[p].slots[slot])


## Costo in un certo slot: sopra un'altra carta puo' essere diverso.
func price(p: int, card: Card, slot: int) -> int:
	return Effects.cost(self, p, card, true) if replaces(p, card, slot) else cost_of(p, card)


## Il costo piu' basso tra tutti gli slot.
func cheapest(p: int, card: Card) -> int:
	return [0, 1, 2].map(func(i): return price(p, card, i)).min()


func slot_free(p: int, slot: int) -> bool:
	return slot in [0, 1, 2] and sides[p].slots[slot] == null and not [p, slot] in blocked


func legal_plays(p: int) -> Array:
	var out: Array = []
	for card in sides[p].hand:
		for i in 3:
			if can_play(p, card, i):
				out.append({"card": card, "slot": i})
	return out


func cost_of(p: int, card: Card) -> int:
	if card.is_void:
		return 0
	return Effects.cost(self, p, card)


func pay(p: int, n: int) -> void:
	var s: Board = sides[p]
	n = mini(n, s.avail)
	s.avail -= n
	s.spent += n
	s.spent_this_turn += n


## Token persi per sempre: prima i disponibili, poi gli spesi.
func lose_tokens(p: int, n: int) -> int:
	var s: Board = sides[p]
	var a: int = mini(n, s.avail)
	s.avail -= a
	var b: int = mini(n - a, s.spent)
	s.spent -= b
	return a + b


# ---------------------------------------------------------------- rivelazione

func _reveal_phase() -> void:
	var fresh: Array = []
	for p in turn_order():
		for i in 3:
			var c: Card = sides[p].slots[i]
			if c != null and not c.face_up:
				c.face_up = true
				fresh.append(c)
	await emit("reveal")
	await trigger_reveals(fresh)
	if not over():
		await Effects.every_turn(self)


func trigger_reveals(fresh: Array) -> void:
	# Prima le copie, poi gli spostamenti, poi tutto il resto.
	for c in fresh:
		Effects.prepare(self, c)
	for stage in [0, 1]:
		for c in fresh:
			if over():
				return
			if where(c).is_empty() or Effects.stage(c) != stage or not active(c):
				continue
			if Effects.id_of(c) in Effects.ON_REVEAL:
				await emit("effect", {"p": side_of(c), "card": c})
			await Effects.on_reveal(self, side_of(c), c)
			if over():
				return
			await emit("state")


## Evoca una carta gratis in uno slot durante la rivelazione.
func summon(p: int, card: Card, slot: int) -> void:
	sides[p].slots[slot] = card
	card.face_up = true
	await emit("summon", {"p": p, "slot": slot, "card": card})
	if _summon_depth < 10:
		_summon_depth += 1
		await trigger_reveals([card])
		_summon_depth -= 1


# ---------------------------------------------------------------- copia

## Un duello uguale a questo ma separato, senza grafica: serve a provare una mossa senza farla davvero.
func copy() -> RefCounted:
	var bare := rules.duplicate()
	bare.voids = 0
	var d: RefCounted = get_script().new([], [], bare, 0)
	d.rules = rules
	for p in 2:
		var from: Board = sides[p]
		var to: Board = d.sides[p]
		for pile in ["deck", "hand", "discard", "removed", "voids", "used_voids"]:
			var cards: Array = to.get(pile)
			for c in from.get(pile):
				cards.append(Card.new(c.id, c.data, c.owner))   # fuori dal campo una carta non ha stato
		for i in 3:
			if from.slots[i] != null:
				to.slots[i] = from.slots[i].copy()
		to.avail = from.avail
		to.spent = from.spent
		to.spent_this_turn = from.spent_this_turn
		to.rested = from.rested
		to.half_cost = from.half_cost
	d.marker = marker
	d.turn = turn
	d.winner = winner
	d.blocked = blocked.duplicate(true)
	d.next_blocked = next_blocked.duplicate(true)
	d.blue_supremacy = blue_supremacy
	d.cancelled = cancelled.duplicate()
	d.passed = passed.duplicate()
	return d


# ---------------------------------------------------------------- lettura del campo

func where(card: Card) -> Array:
	for p in 2:
		var i: int = sides[p].slots.find(card)
		if i >= 0:
			return [p, i]
	return []


func side_of(card: Card) -> int:
	var w := where(card)
	return -1 if w.is_empty() else w[0]


func facing(card: Card) -> Card:
	var w := where(card)
	return null if w.is_empty() else sides[1 - w[0]].slots[w[1]]


## Carta a destra (dir=1) o a sinistra (dir=-1) dal punto di vista di chi la controlla.
## Gli slot sono numerati da sinistra per il giocatore 0, che siede in basso.
func neighbour(card: Card, dir: int) -> Card:
	var w := where(card)
	if w.is_empty():
		return null
	var i: int = w[1] + (dir if w[0] == 0 else -dir)
	return sides[w[0]].slots[i] if i >= 0 and i < 3 else null


func edge_slot(p: int, right: bool) -> int:
	return 2 if (p == 0) == right else 0


func field(p := -1) -> Array:
	var out: Array = []
	for q in 2:
		if p == -1 or p == q:
			for c in sides[q].slots:
				if c != null and c.face_up:
					out.append(c)
	return out


func active(card: Card) -> bool:
	return card.face_up and not card.voidlike() and not silenced(card) and not hushed(card)


## Vaelor annulla la carta di fronte. Due Vaelor non si annullano a vicenda.
func silenced(card: Card) -> bool:
	var f := facing(card)
	return f != null and f.face_up and not f.voidlike() \
		and Effects.id_of(f) == Effects.VAELOR and Effects.id_of(card) != Effects.VAELOR and not hushed(f)


## Vakoou annulla gli effetti di tutte le altre carte, anche di Vaelor. Il Valore non cambia.
func hushed(card: Card) -> bool:
	if card.voidlike() or Effects.id_of(card) == Effects.VAKOOU:
		return false
	for s in sides:
		for c in s.slots:
			if c != null and c.face_up and Effects.id_of(c) == Effects.VAKOOU and not c.voidlike():
				return true
	return false


func colour(card: Card) -> String:
	if card.voidlike():
		return "VOID"
	return Effects.colour(self, card)


func has_advantage(a: Card, b: Card) -> bool:
	var ca := colour(a)
	var cb := colour(b)
	if ca == "VOID" or cb == "VOID" or ca == cb:
		return false
	if "PURPLE" in [ca, cb] or "BLACK" in [ca, cb]:  # le Viola non danno e non subiscono vantaggi, nemmeno con le Bianche; le Nere li tolgono a tutti
		return false
	if Effects.shielded(self, b):
		return false
	return ca == "WHITE" or [ca, cb] in [["BLUE", "RED"], ["RED", "GREEN"], ["GREEN", "BLUE"]]


## Valore della carta contro "vs" (null: senza avversario).
## "why", se e' un elenco, viene riempito con i pezzi del calcolo: [motivo, quanto].
func value(card: Card, vs: Card = null, why = null) -> int:
	var v := Effects.value(self, card, vs, why)
	if vs != null and has_advantage(card, vs):
		var extra: int = v if rules.advantage == "doppio" else int(card.data.costo)
		v += extra
		if why != null:
			why.append(["Vantaggio di colore", extra])
	return maxi(0, v)


## Esito di uno scontro, senza effetti: 1 vince a, -1 vince b, 0 pari.
func compare(a: Card, b: Card) -> int:
	var va := value(a, b)
	var vb := value(b, a)
	var sa := Effects.supremacy(self, a, b)
	var sb := Effects.supremacy(self, b, a)
	var res := signi(va - vb)
	if sa != sb:
		res = 1 if sa else -1
	return Effects.adjust_result(self, a, b, res, sa != sb)


## Stima del movimento del segnalino a favore di p con il campo attuale (usata dall'IA).
func forecast(p: int) -> float:
	var total := 0.0
	for i in 3:
		if i in cancelled:
			continue
		var a: Card = sides[p].slots[i]
		var b: Card = sides[1 - p].slots[i]
		if a != null and not a.face_up:
			a = null
		if b != null and not b.face_up:
			b = null
		if a != null and b != null:
			var r := compare(a, b)
			if r > 0:
				total += 0.3 if b.voidlike() else 1.0
			elif r < 0:
				total -= 0.3 if a.voidlike() else 1.0
			total += clampf((value(a, b) - value(b, a)) * 0.005, -0.1, 0.1)
		elif rules.open_slot_hits:
			if a != null and Effects.can_hit(self, a):
				total += 1.0
			elif b != null and Effects.can_hit(self, b):
				total -= 1.0
	return total


# ---------------------------------------------------------------- combattimento

func _combat_phase() -> void:
	# Turni dispari da sinistra a destra, pari al contrario.
	var order := [0, 1, 2] if turn % 2 == 1 else [2, 1, 0]
	for i in order:
		await _resolve_slot(i)
		if over():
			return


func _resolve_slot(i: int) -> void:
	if i in cancelled:
		return
	var a: Card = sides[0].slots[i]
	var b: Card = sides[1].slots[i]
	if a != null and b != null:
		if not a.defeated and not b.defeated:
			var subs := [a, b]
			for p in turn_order():
				subs[p] = await Effects.substitute(self, p, subs[p], subs[1 - p])
				if over():
					return
			await fight(subs[0], subs[1], subs[0] != a, subs[1] != b)
	elif a != null or b != null:
		var c: Card = a if a != null else b
		if rules.open_slot_hits and not c.defeated and Effects.can_hit(self, c):
			await emit("open_hit", {"card": c})
			await move_marker(side_of(c), 1)
	if over():
		return
	for c in [a, b]:
		if c != null and not where(c).is_empty():
			await Effects.extra_attacks(self, c, i)
			if over():
				return


## sub0/sub1: la carta combatte al posto di un'altra (Meelena) e non rischia nulla.
func fight(a: Card, b: Card, sub0 := false, sub1 := false) -> void:
	var res := compare(a, b)
	a.fought = true
	b.fought = true
	await emit("clash", {"a": a, "b": b, "va": value(a, b), "vb": value(b, a), "result": res})
	if over():
		return
	if res == 0:
		if not sub0:
			_defeat(a)
		if not sub1:
			_defeat(b)
		await emit("state")
		return
	var win: Card = a if res > 0 else b
	var lose: Card = b if res > 0 else a
	if (sub1 if res > 0 else sub0):
		return
	var wp := side_of(win)
	_defeat(lose)
	if Effects.revenge(self, lose, win):
		_defeat(win)
		await emit("revenge", {"card": lose})
	elif not lose.voidlike():
		await move_marker(wp, 1)
	if over():
		return
	await Effects.after_fight(self, wp, win, lose)
	await emit("state")


func _defeat(c: Card) -> void:
	c.defeated = true
	Effects.on_defeat(self, c)


## Quanto vale un passo in questo turno: 1 nei turni 1-10, 2 negli 11-20...
func step_value() -> int:
	var every := int(rules.escalate)
	return int(rules.step) if every <= 0 else int(rules.step) + (turn - 1) / every


func move_marker(p: int, steps: int) -> void:
	steps *= step_value()
	marker += steps if p == 0 else -steps
	if absi(marker) >= int(rules.goal):
		marker = signi(marker) * int(rules.goal)
		winner = 0 if marker > 0 else 1
	await emit("marker", {"p": p, "steps": steps})


# ---------------------------------------------------------------- fine turno

func _cleanup() -> void:
	for p in 2:
		for i in 3:
			var c: Card = sides[p].slots[i]
			if c == null:
				continue
			var leaves: bool = (c.defeated and not c.stay) or c.discard_end or (c.is_void and c.fought and not c.stay)
			if leaves:
				leave_field(c, c.exile)
			else:
				c.defeated = false
				c.stay = false
				c.fought = false
				c.as_void = false
				c.void_value = 0


## Toglie una carta dal campo e la mette nella pila giusta del proprietario.
func leave_field(c: Card, exile := false) -> void:
	var w := where(c)
	if not w.is_empty():
		sides[w[0]].slots[w[1]] = null
	for u in c.under:
		leave_field(u)
	var s: Board = sides[c.owner]
	if c.is_void:
		(s.removed if exile else s.used_voids).append(c)
	elif exile or c.has_keyword("Effimera"):
		s.removed.append(c)
	else:
		s.discard.append(c)
	c.reset()
