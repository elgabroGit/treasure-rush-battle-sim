## Tutti gli effetti delle carte. Gli effetti continui sono calcolati al volo da
## value/cost/colour/supremacy; quelli a rivelazione stanno in on_reveal.
## Le interpretazioni dei casi dubbi sono elencate in docs/REGOLE.md.
extends RefCounted

const Card := preload("res://core/card.gd")

const VAELOR := "32_BLUE"
const VAKOOU := "05_BLACK"
const MOVERS := ["05_BLUE", "06_BLUE", "17_RED", "18_GREEN"]
const ON_REVEAL := ["05_BLUE", "18_GREEN", "17_RED", "06_BLUE", "09_BLUE", "18_BLUE", "20_BLUE", "26_BLUE", "36_BLUE", "37_BLUE",
	"04_RED", "06_RED", "19_RED", "20_RED", "09_GREEN", "17_GREEN", "30_GREEN", "35_GREEN", "36_GREEN", "37_GREEN", "01_BLACK", "02_BLACK"]
const PERMS := [[0, 1, 2], [0, 2, 1], [1, 0, 2], [1, 2, 0], [2, 0, 1], [2, 1, 0]]


static func id_of(c: Card) -> String:
	return c.copied_id if c.copied_id != "" else c.id


## Il Bastardo di Strada copia la carta piu' a destra del proprio lato.
static func prepare(d, c: Card) -> void:
	if c.id != "04_GREEN" or c.voidlike() or d.hushed(c):
		return
	var p: int = d.side_of(c)
	if p < 0:
		return
	for i in ([2, 1, 0] if p == 0 else [0, 1, 2]):
		var t: Card = d.sides[p].slots[i]
		if t != null:
			if t != c and not t.is_void:
				c.copied_id = id_of(t)
				c.copied_value = maxi(t.data.valore, t.fixed_value)
			return


static func stage(c: Card) -> int:
	return 0 if id_of(c) in MOVERS else 1


# ---------------------------------------------------------------- costi

## Goblin Francone si gioca sopra un proprio Goblin Franchino gia' scoperto, che finisce negli scarti.
static func replaces(d, c: Card, old: Card) -> bool:
	return c.id == "09_PURPLE" and old.id == "08_PURPLE" and old.face_up and not d.hushed(c)


## "over": la carta viene giocata sopra un'altra (vedi replaces).
static func cost(d, p: int, c: Card, over := false) -> int:
	var n: int = mini(c.data.costo, 5) if over else int(c.data.costo)
	for f in d.field(p):
		if not d.active(f):
			continue
		match id_of(f):
			"03_WHITE":
				return 0
			"31_RED":
				if c.has_name(".EXE"):
					return 0
			"33_BLUE":
				if c.id == "35_BLUE":
					n = mini(n, 6)
	return n / 2 if d.sides[p].half_cost else n


## Token aggiuntivi pagati al momento dell'evocazione.
static func on_pay(d, p: int, c: Card) -> void:
	if d.hushed(c):
		return
	var avail: int = d.sides[p].avail
	match c.id:
		"25_RED":
			var n := await _butcher(d, p, c, mini(3, avail))
			d.sides[p].spent_this_turn += d.lose_tokens(p, n)   # persi, ma il turno non conta come "senza spendere"
			c.bonus += n * 4
		"06_GREEN":
			var n := await _number(d, p, c, "Roditore: quanti Token spendi? (+1 Valore l'uno)", avail, 0.1)
			d.pay(p, n)
			c.fixed_value = n
		"07_GREEN":
			var n := await _number(d, p, c, "Giovane Cacciatore: spendi un Token per +1 Valore?", mini(1, avail), 0.1)
			d.pay(p, n)
			c.bonus += n
		"30_RED":
			d.lose_tokens(p, 10)   # se ne ha meno, li perde tutti


## Il Macellaio: i Token spesi non tornano piu'. L'IA ne perde solo se cambiano uno scontro che puo' gia' vedere.
static func _butcher(d, p: int, c: Card, most: int) -> int:
	if most <= 0:
		return 0
	var foe: Card = d.sides[1 - p].slots[d.where(c)[1]]
	var up: bool = c.face_up
	var options: Array = []
	c.face_up = true
	for n in most + 1:
		c.bonus += n * 4
		var fight: int = signi(d.compare(c, foe)) if foe != null and foe.face_up else 0
		c.bonus -= n * 4
		options.append({"label": str(n), "score": fight - n * 0.3})
	c.face_up = up
	return await _ask(d, p, c, "Il Macellaio: Token da perdere PER SEMPRE (+4 Valore l'uno)", options)


# ---------------------------------------------------------------- effetti continui

static func colour(d, c: Card) -> String:
	if c.data.colore in ["PURPLE", "BLACK"]:  # le Viola non cambiano mai colore
		return c.data.colore
	var p: int = d.side_of(c)
	if p >= 0:
		# Con una Nera in campo e' come se tutte fossero Viola. E' una regola del colore: Vaelor non la annulla.
		if d.field().any(func(x): return x.data.colore == "BLACK" and not x.voidlike()):
			return "PURPLE"
		for f in d.field(p):
			if id_of(f) == "36_RED" and d.active(f):
				return "WHITE"
	return c.data.colore


## Adgjar: le carte accanto a lui non subiscono il vantaggio di colore di chi hanno di fronte.
static func shielded(d, c: Card) -> bool:
	return d.side_of(c) >= 0 and _adjacent(d, c).any(func(f): return id_of(f) == "02_PURPLE" and d.active(f))


static func value(d, c: Card, vs: Card, why = null) -> int:
	var p: int = d.side_of(c)
	var on: bool = d.active(c)
	if p >= 0 and d.silenced(c):
		_note(why, "Annullata da " + d.facing(c).data.nome, d.facing(c).data.valore)
		return d.facing(c).data.valore
	var v: int
	if c.voidlike():
		v = c.void_value
	elif c.fixed_value >= 0:
		v = c.fixed_value + c.bonus
	elif c.copied_id != "":
		v = c.copied_value + c.bonus
	else:
		v = c.data.valore + c.bonus
	# Ispettore Goblin: alza il Valore di base, prima di ogni bonus.
	if p >= 0 and not c.voidlike() and c.has_name("Goblin") and _adjacent(d, c).any(func(f): return id_of(f) == "04_PURPLE" and d.active(f)):
		v = maxi(6, v - c.bonus) + c.bonus
	var kept: int = 0 if c.voidlike() else c.bonus
	if why != null:
		why.append(["Valore di base", v - kept])
	_note(why, "Bonus gia' ottenuti", kept)
	if p < 0:
		return v
	var s = d.sides[p]
	var foe = d.sides[1 - p]
	var was := v
	if on:
		match id_of(c):
			"07_BLUE":
				if d.field(p).any(func(x): return x != c and d.colour(x) == "BLUE"):
					v += 1
			"23_BLUE":
				v += 10 * _count_colours(d, c, ["BLUE", "GREEN"])
			"34_BLUE":
				if vs != null and vs.has_name("Drago"):
					v += 10
			"03_RED":
				if s.avail >= 3:
					v += 9
			"05_RED":
				v += 2 * s.used_voids.size()
			"07_RED":
				if _adjacent(d, c).any(func(x): return x.has_name("Goblin")):
					v += 2
			"16_RED":
				v += 4 * d.field(p).filter(func(x): return x.has_name("Pinzimonio")).size()
			"29_RED":
				v += s.discard.size() + foe.discard.size()
			"35_RED":
				v += 15 * _count_colours(d, c, ["RED"])
			"10_GREEN":
				v += foe.discard.size()
			"15_GREEN":
				v += d.field().size()
			"23_GREEN":
				for u in c.under:
					v += int(u.data.valore)
			"24_GREEN":
				v += d.field(p).filter(func(x): return x.has_name("Zuundarya")).size()
			"06_PURPLE":  # CronJob
				if d.turn % 2 == 0:
					v += 4
	_note(why, "Il suo effetto", v - was)
	# Bonus dati dalle altre carte dello stesso lato.
	for f in d.field(p):
		if not d.active(f):
			continue
		was = v
		var near: bool = f in _adjacent(d, c)
		match id_of(f):
			"02_BLUE":
				if d.neighbour(f, 1) == c:
					v -= 5
			"16_BLUE":
				if c.has_name("Squello"):
					v += 2
			"01_RED":
				if near:
					v += 1
			"10_RED":
				if near and c.has_name("Pinzimonio"):
					v += 5
			"15_RED":
				if c.voidlike() or c.has_name("Sogno"):
					v += 3 * _count_colours(d, null, ["RED"])
			"18_RED":
				if f != c and c.has_name("Sogno"):
					v += 5
			"03_GREEN":
				if near:
					v += 3
			"05_PURPLE":  # Cuoco
				if f != c and c.has_name("Atelassyan"):
					v += 3
			"03_WHITE":
				v += 10
		_note(why, f.data.nome, v - was)
	return maxi(0, v)


## Annota un pezzo del calcolo del Valore, se qualcuno lo ha chiesto (vedi Duel.value).
static func _note(why, reason: String, amount: int) -> void:
	if why != null and amount != 0:
		why.append([reason, amount])


static func supremacy(d, c: Card, vs: Card) -> bool:
	var p: int = d.side_of(c)
	if p < 0:
		return false
	if d.active(c) and id_of(c) == "27_GREEN" and vs.has_name("Terrore"):
		return true
	if d.active(c) and id_of(c) == "08_PURPLE":   # Goblin Franchino: conta il Valore che si vede sul tavolo
		for x in d.field(p):
			if x != c and not x.voidlike():
				var front: Card = d.facing(x)
				if d.value(x, front if front != null and front.face_up else null) <= 3:
					return true
	if d.blue_supremacy and d.colour(c) == "BLUE":
		return true
	for f in d.field(p):
		if not d.active(f):
			continue
		match id_of(f):
			"17_BLUE":
				if c.has_name("Atelassyan"):
					return true
			"02_GREEN":
				if d.neighbour(f, 1) == c:
					return true
			"20_GREEN":
				if f != c and d.sides[p].slots[d.edge_slot(p, false)] == f and d.sides[p].slots[d.edge_slot(p, true)] == c:
					return true
			"02_WHITE":
				if f in _adjacent(d, c):
					return true
			"07_PURPLE":  # Bughunter: contano i numeri stampati, non bonus e sconti
				if not c.voidlike() and int(c.data.costo) > int(c.data.valore):
					return true
	return false


## Regole speciali sull'esito: Kida lo inverte, Mr. President non vince mai.
static func adjust_result(d, a: Card, b: Card, res: int, _by_supremacy: bool) -> int:
	if d.active(a) and id_of(a) == "26_RED":
		res = -res
	if d.active(b) and id_of(b) == "26_RED":
		res = -res
	if res > 0 and d.active(a) and id_of(a) == "26_BLUE" or res < 0 and d.active(b) and id_of(b) == "26_BLUE":
		res = 0
	return res


## La carta puo' colpire uno slot vuoto?
static func can_hit(d, c: Card) -> bool:
	return not c.voidlike() and not (d.active(c) and id_of(c) == "26_BLUE")


# ---------------------------------------------------------------- rivelazione

## Quante Carte Vuoto usate riprende Piparguta: fino a 3, e la pila non supera 5.
static func refill(s) -> int:
	return clampi(5 - s.voids.size(), 0, mini(3, s.used_voids.size()))


static func on_reveal(d, p: int, c: Card) -> void:
	var s = d.sides[p]
	var foe = d.sides[1 - p]
	match id_of(c):
		"05_BLUE":  # Formicidae: scambia due carte qualsiasi
			await _swap_effect(d, p, c, "Formicidae: scambia due carte", _pairs(d.field(), d.field()))
		"18_GREEN":  # Fisk: scambia due carte avversarie
			await _swap_effect(d, p, c, "Fisk il Ladro: scambia due carte avversarie", _pairs(d.field(1 - p), d.field(1 - p)))
		"17_RED":  # Canguro: una tua Vuoto con una carta avversaria
			var mine: Array = d.field(p).filter(func(x): return x.voidlike())
			await _swap_effect(d, p, c, "Canguro del Sogno: scambia una tua Vuoto con una carta avversaria", _pairs(mine, d.field(1 - p)))
		"06_BLUE":  # Delfino: riordina le tue carte
			await _dolphin(d, p, c)
		"09_BLUE":  # Narvalo: al suo posto una Blu dagli scarti
			var blue: Array = s.discard.filter(func(x): return x.data.colore == "BLUE" and x.id != c.id)
			var pick: Card = await _pick_card(d, p, c, "Narvalo: gioca una carta Blu dagli scarti", blue, true)
			if pick != null and not d.over():
				var slot: int = d.where(c)[1]
				d.leave_field(c)
				s.discard.erase(pick)
				await d.summon(p, pick, slot)
		"18_BLUE":  # Papera: una carta dal mazzo in uno slot libero
			await _summon_from(d, p, c, "Papera: evoca una carta dal mazzo", [s.deck], 0)
		"20_BLUE":  # Contabile: dal mazzo o dagli scarti per 1 Token
			if s.avail >= 1:
				await _summon_from(d, p, c, "Contabile Fantasma: evoca per 1 Token", [s.deck, s.discard], 1)
		"26_BLUE":  # Mr. President
			for x in foe.slots.duplicate():
				if x != null:
					d.leave_field(x, true)
		"36_BLUE":  # Vyxion
			await d.move_marker(p, 1)
		"37_BLUE":  # Commodoro Pomodoro: vale fino a fine turno, anche se lui viene sconfitto
			d.blue_supremacy = true
		"04_RED":  # Piparguta
			for i in refill(s):
				s.voids.append(s.used_voids.pop_back())
		"06_RED":  # Shenlong
			for x in d.field(p):
				if x.voidlike():
					x.void_value = 5
		"19_RED":  # Serpente: una carta diventa Vuoto per il round
			await _snake(d, p, c)
		"20_RED":  # Chimera
			await _chimera(d, p, c)
		"09_GREEN":  # Guardiano: Blocco sul prossimo turno
			await _block(d, p, c)
		"17_GREEN":  # Cat of Cthulhu: decidi le prossime 3 pescate
			await _stack_deck(d, p, c)
		"30_GREEN":  # Mimic Astrale
			var n := await _number(d, p, c, "Mimic Astrale: Token da perdere PER SEMPRE (+5 Valore l'uno)", s.avail + s.spent, -0.3)
			c.bonus += 5 * d.lose_tokens(p, n)
		"35_GREEN":  # Totem Proibito
			for q in 2:
				for x in d.sides[q].slots.duplicate():
					if x != null and x != c:
						d.leave_field(x)
		"36_GREEN":  # Nobile Verde
			s.half_cost = true
		"37_GREEN":  # Master K: scarta se' stesso e una carta avversaria, non quella di fronte
			await _master_k(d, p, c)
		"01_BLACK":  # Mietitore: tutte le altre carte escono dalla partita
			for q in 2:
				for x in d.sides[q].slots.duplicate():
					if x != null and x != c:
						d.leave_field(x, true)
		"02_BLACK":  # Compagna di morte: Token spesi, non persi. L'avversario li recupera come gli altri
			var n: int = maxi(0, foe.avail - 1)
			d.pay(1 - p, n)
			c.bonus += n
			await d.emit("choice", {"p": p, "card": c, "label": "Token consumati all'avversario: %d" % n})


## Una carta e' stata sconfitta: Zjerdonich perde 1 Valore per ognuna, di qualsiasi lato, Vuoto comprese.
static func on_defeat(d, c: Card) -> void:
	for f in d.field():
		if f != c and id_of(f) == "03_BLACK" and d.active(f):
			f.bonus -= 1


## Effetti che si ripetono a ogni turno, dopo le rivelazioni e prima degli scontri.
static func every_turn(d) -> void:
	for p in d.turn_order():
		for c in d.field(p):
			if d.where(c).is_empty() or not d.active(c):
				continue
			match id_of(c):
				"01_BLACK":
					await _reap(d, p, c)
				"04_BLACK":
					await _snatch(d, p, c)
			if d.over():
				return


## Mietitore: elimina una propria carta (anche se' stesso, non le Vuoto) per far avanzare il segnalino.
static func _reap(d, p: int, c: Card) -> void:
	var mine: Array = d.field(p).filter(func(x): return not x.voidlike())
	var options: Array = [{"label": "Nessuna", "score": d.forecast(p)}]
	var wins: bool = (d.marker if p == 0 else -d.marker) + d.step_value() >= int(d.rules.goal)
	for x in mine:
		var i: int = d.where(x)[1]
		d.sides[p].slots[i] = null
		# Il passo vale 1, ma una carta che resta serve anche nei turni dopo.
		options.append({"label": "Slot %d tuo (%s)" % [_slot_number(p, i), x.data.nome],
			"score": 100.0 if wins else d.forecast(p) + 1.0 - (0.3 if x != c else 0.1 * _own_value(c))})
		d.sides[p].slots[i] = x
	var k: int = await _ask(d, p, c, "Mietitore: quale tua carta elimini per far avanzare la sfera?", options)
	if k > 0 and not d.over():
		d.leave_field(mine[k - 1], true)
		await d.emit("state")
		await d.move_marker(p, 1)


## Snatcher: annulla uno scontro, anche il suo, e poi puo' eliminare la propria carta di quello scontro.
## Lo slot resta fuori dal turno: chi era di fronte non colpisce nemmeno se rimane scoperto.
static func _snatch(d, p: int, c: Card) -> void:
	var options: Array = [{"label": "Nessuno", "score": d.forecast(p)}]
	var fights: Array = []
	for i in 3:
		var foe: Card = d.sides[1 - p].slots[i]
		if i in d.cancelled or foe == null or d.sides[p].slots[i] == null:
			continue
		d.cancelled.append(i)
		options.append({"label": "Slot %d avversario (%s)" % [_slot_number(p, i), foe.data.nome], "score": d.forecast(p)})
		d.cancelled.erase(i)
		fights.append(i)
	var k: int = await _ask(d, p, c, "Snatcher: quale combattimento annulli?", options)
	if k == 0 or d.over():
		return
	d.cancelled.append(fights[k - 1])
	await d.emit("state")
	var mine: Card = d.sides[p].slots[fights[k - 1]]
	k = await _ask(d, p, c, "Snatcher: elimini dalla partita %s, che doveva combattere?" % mine.data.nome, [
		{"label": "No", "score": 1.0}, {"label": "Si'", "score": 0.0}])
	if k == 1 and not d.over():
		d.leave_field(mine, true)
		await d.emit("state")


## Inizio del turno: il Mietitore gia' in campo perde 3 Valore, e a 0 esce dalla partita.
static func wear_out(d) -> void:
	for c in d.field():
		if id_of(c) != "01_BLACK" or not d.active(c):
			continue
		c.bonus -= 3
		if _own_value(c) <= 0:
			await d.emit("choice", {"p": d.side_of(c), "card": c, "label": "il suo Valore arriva a 0, esce dalla partita"})
			d.leave_field(c, true)
		await d.emit("state")


## Valore proprio, senza l'aiuto delle altre carte.
static func _own_value(c: Card) -> int:
	return (c.copied_value if c.copied_id != "" else int(c.data.valore)) + c.bonus


## Prima si sceglie quale lato riordinare (o nessuno), poi l'ordine.
static func _dolphin(d, p: int, c: Card) -> void:
	var options: Array = [{"label": "Non cambiare nulla", "score": d.forecast(p)}]
	var choices: Array = [[]]
	var sides: Array = [-1]
	for q in [p, 1 - p]:
		if d.field(q).is_empty():
			continue
		var orders := _orders(d, p, q)
		var best: float = -INF
		for o in orders:
			best = maxf(best, o.score)
		options.append({"label": "Riordina le mie carte" if q == p else "Riordina le carte avversarie", "score": best})
		choices.append(orders)
		sides.append(q)
	var k: int = await _ask(d, p, c, "Delfino Tattico Nucleare: vuoi cambiare l'ordine delle carte?", options)
	if k == 0 or d.over():
		return
	var slots: Array = d.sides[sides[k]].slots
	var before := slots.duplicate()
	var n: int = await d.agents[p].arrange(d, p, {"card": c, "side": sides[k], "orders": choices[k]})
	if d.over():
		return
	var after: Array = choices[k][clampi(n, 0, choices[k].size() - 1)].slots
	_restore(slots, after)
	if after != before:
		var names: Array = after.map(func(x): return "vuoto" if x == null else String(x.data.nome))
		if p == 1:  # da sinistra a destra per chi sceglie
			names.reverse()
		await d.emit("choice", {"p": p, "card": c, "label": "nuovo ordine: " + " · ".join(names)})


## Tutti gli ordini possibili per il lato q, valutati dal punto di vista di p. Il primo e' quello attuale.
static func _orders(d, p: int, q: int) -> Array:
	var slots: Array = d.sides[q].slots
	var before := slots.duplicate()
	var out: Array = []
	for perm in PERMS:
		var legal := true
		for i in 3:
			if perm[i] != i and before[perm[i]] != null and [q, i] in d.blocked:
				legal = false
		if not legal:
			continue
		for i in 3:
			slots[i] = before[perm[i]]
		if not out.any(func(o): return o.slots == slots):
			out.append({"slots": slots.duplicate(), "score": d.forecast(p)})
	_restore(slots, before)
	return out


static func _snake(d, p: int, c: Card) -> void:
	var options: Array = [{"label": "Nessuna", "score": d.forecast(p)}]
	var cards: Array = d.field().filter(func(x): return not x.voidlike())
	for x in cards:
		x.as_void = true
		options.append({"label": _label(d, p, x), "card": x, "score": d.forecast(p)})
		x.as_void = false
	var k: int = await _ask(d, p, c, "Serpente del Sogno: quale carta diventa Vuoto per questo round?", options)
	if k > 0:
		cards[k - 1].as_void = true


static func _chimera(d, p: int, c: Card) -> void:
	var s = d.sides[p]
	var slot: int = d.where(c)[1]
	var near := _adjacent(d, c)
	var options: Array = [{"label": "Non usare l'effetto", "score": d.forecast(p)}]
	var hand: Array = s.hand.duplicate()
	for x in hand:
		s.slots[slot] = x
		x.face_up = true
		for n in near:
			n.as_void = not n.is_void
		options.append({"label": x.data.nome, "card": x, "score": d.forecast(p)})
		for n in near:
			n.as_void = false
		x.face_up = false
	s.slots[slot] = c
	var k: int = await _ask(d, p, c, "Chimera: scambiala con una carta in mano (le adiacenti diventano Vuoto)", options)
	if k == 0 or d.over():
		return
	for n in near:
		n.as_void = not n.is_void
	var pick: Card = hand[k - 1]
	s.hand.erase(pick)
	c.reset()
	s.hand.append(c)
	await d.summon(p, pick, slot)


static func _master_k(d, p: int, c: Card) -> void:
	var foes: Array = d.field(1 - p).filter(func(x): return x != d.facing(c))
	var options: Array = [{"label": "Nessuna", "score": d.forecast(p)}]
	var mine: Array = d.where(c)
	for x in foes:
		var at: Array = d.where(x)
		d.sides[mine[0]].slots[mine[1]] = null
		d.sides[at[0]].slots[at[1]] = null
		options.append({"label": "Slot %d avversario (%s)" % [_slot_number(p, at[1]), x.data.nome], "score": d.forecast(p)})
		d.sides[mine[0]].slots[mine[1]] = c
		d.sides[at[0]].slots[at[1]] = x
	var k: int = await _ask(d, p, c, "Master K: quale carta avversaria scarti insieme a lui?", options)
	if k > 0 and not d.over():
		d.leave_field(c)
		d.leave_field(foes[k - 1])


static func _block(d, p: int, c: Card) -> void:
	var options: Array = []
	var targets: Array = []
	for q in [1 - p, p]:
		for i in 3:
			var free: bool = d.sides[q].slots[i] == null
			var who := "tuo" if q == p else "avversario"
			options.append({"label": "Slot %d %s%s" % [_slot_number(p, i), who, "" if free else " (occupato)"],
				"score": (1.0 if q != p else -1.0) + (0.5 if free else 0.0)})
			targets.append([q, i])
	var k: int = await _ask(d, p, c, "Guardiano della Soglia: quale slot blocchi nel prossimo turno?", options)
	d.next_blocked.append(targets[k])


static func _stack_deck(d, p: int, c: Card) -> void:
	var s = d.sides[p]
	var picked: Array = []
	for i in 3:
		var pick: Card = await _pick_card(d, p, c, "Cat of Cthulhu: pescata %d di 3" % (i + 1), s.deck, false)
		if pick == null or d.over():
			break
		s.deck.erase(pick)
		picked.append(pick)
	d.shuffle(s.deck)
	picked.reverse()
	s.deck.append_array(picked)


static func _summon_from(d, p: int, c: Card, title: String, piles: Array, price: int) -> void:
	var s = d.sides[p]
	var free: Array = [0, 1, 2].filter(func(i): return d.slot_free(p, i))
	var pool: Array = []
	for pile in piles:
		pool.append_array(pile)
	if free.is_empty() or pool.is_empty():
		return
	var pick: Card = await _pick_card(d, p, c, title, pool, true)
	if pick == null or d.over():
		return
	var slot: int = free[0]
	if free.size() > 1:
		var options: Array = []
		for i in free:
			s.slots[i] = pick
			pick.face_up = true
			options.append({"label": "Slot %d" % _slot_number(p, i), "score": d.forecast(p)})
			pick.face_up = false
			s.slots[i] = null
		slot = free[await _ask(d, p, c, "In quale slot?", options)]
		if d.over():
			return
	d.pay(p, price)
	for pile in piles:
		pile.erase(pick)
	await d.summon(p, pick, slot)


# ---------------------------------------------------------------- combattimento

## Meelena puo' combattere al posto di un'altra tua carta. Il suo scontro frontale deve farlo lei:
## altrimenti due Meelena si sostituirebbero a vicenda senza mai rischiare nulla.
static func substitute(d, p: int, mine: Card, foe: Card) -> Card:
	if id_of(mine) == "33_RED":
		return mine
	for m in d.field(p):
		if m == mine or m.defeated or id_of(m) != "33_RED" or not d.active(m):
			continue
		var now: int = d.compare(mine, foe)
		var then: int = d.compare(m, foe)
		var k: int = await _ask(d, p, m, "Meelena combatte al posto di %s contro %s?" % [mine.data.nome, foe.data.nome], [
			{"label": "No", "score": float(now)},
			{"label": "Si'", "score": maxf(0.0, then) - 0.01},
		])
		return m if k == 1 else mine
	return mine


## Vendetta: la carta sconfitta trascina con se' chi l'ha battuta.
static func revenge(d, lose: Card, win: Card) -> bool:
	var has: bool = lose.has_keyword("Vendetta") or lose.copied_id == "24_GREEN" \
		or d.field(d.side_of(lose)).any(func(f): return id_of(f) == "04_WHITE" and d.active(f))  # Don Sbrocco
	return has and d.active(lose) and not supremacy(d, win, lose)


static func after_fight(d, p: int, win: Card, lose: Card) -> void:
	var s = d.sides[p]
	var q := 1 - p
	# Effetti di chi perde.
	if d.active(lose):
		match id_of(lose):
			"03_BLUE":
				for x in d.field(q):
					if x != lose and x.has_name("Lupo"):
						x.bonus += 5
			"04_BLUE":
				d.sides[q].avail += d.lose_tokens(p, 2)
			"03_WHITE":
				lose.stay = true
			"03_PURPLE":  # Lupa Effimera
				var wolves: Array = d.sides[q].discard.filter(func(x): return x.has_name("Lupo"))
				var pick: Card = await _pick_card(d, q, lose, "Lupa Effimera: riprendi un \"Lupo\" dagli scarti", wolves, true)
				if pick != null and not d.over():
					d.sides[q].discard.erase(pick)
					d.sides[q].hand.append(pick)
	if not lose.stay:
		for f in d.field(q):
			if f != lose and id_of(f) == "16_GREEN" and d.active(f):
				var k: int = await _ask(d, q, f, "Soldato Durian: %s resta in campo?" % lose.data.nome, [
					{"label": "Resta", "score": 1.0}, {"label": "Scarta", "score": 0.0}])
				lose.stay = k == 0
				break
	if win.defeated or not d.active(win) or d.over():
		return
	# Effetti di chi vince.
	match id_of(win):
		"15_BLUE":
			var pick: Card = await _pick_card(d, p, win, "Falco: riprendi una carta dagli scarti", s.discard, true)
			if pick != null:
				s.discard.erase(pick)
				s.hand.append(pick)
		"28_BLUE":
			if lose.voidlike():
				d.recover(p)
				s.deck.append_array(s.discard)
				s.discard.clear()
				d.shuffle(s.deck)
		"37_RED":  # Ad Block: nel prossimo turno Blocco su tutti gli slot avversari rimasti liberi, poi esce dalla partita
			for i in 3:
				d.next_blocked.append([q, i])
			win.discard_end = true
			win.exile = true
		"10_GREEN":
			lose.exile = true
			lose.stay = false
		"23_GREEN":
			var w: Array = d.where(lose)
			d.sides[w[0]].slots[w[1]] = null
			win.under.append_array(lose.under)
			lose.reset()
			win.under.append(lose)
		"01_WHITE":
			d.marker = int(d.rules.goal) * (1 if p == 0 else -1)
			d.winner = p


## Canocchiacentauro: dopo il proprio scontro affronta gli altri nemici.
static func extra_attacks(d, c: Card, slot: int) -> void:
	if id_of(c) != "10_BLUE" or not d.active(c):
		return
	c.discard_end = true
	var p: int = d.side_of(c)
	for i in 3:
		var foe: Card = d.sides[1 - p].slots[i]
		if i == slot or foe == null or foe.defeated or c.defeated:
			continue
		if p == 0:
			await d.fight(c, foe)
		else:
			await d.fight(foe, c)
		if d.over():
			return


# ---------------------------------------------------------------- utilita'

static func _adjacent(d, c: Card) -> Array:
	return [d.neighbour(c, -1), d.neighbour(c, 1)].filter(func(x): return x != null and x.face_up)


static func _count_colours(d, except: Card, colours: Array) -> int:
	return d.field().filter(func(x): return x != except and d.colour(x) in colours).size()


## Numero dello slot contando da sinistra dal punto di vista di p.
static func _slot_number(p: int, i: int) -> int:
	return i + 1 if p == 0 else 3 - i


static func _restore(slots: Array, from: Array) -> void:
	for i in 3:
		slots[i] = from[i]


static func _label(d, p: int, c: Card) -> String:
	return "%s (%s)" % [c.data.nome, "tua" if d.side_of(c) == p else "avversaria"]


static func _pairs(a: Array, b: Array) -> Array:
	var out: Array = []
	for x in a:
		for y in b:
			if x != y and not [y, x] in out:
				out.append([x, y])
	return out


static func _swap(d, x: Card, y: Card) -> void:
	var wx: Array = d.where(x)
	var wy: Array = d.where(y)
	d.sides[wx[0]].slots[wx[1]] = y
	d.sides[wy[0]].slots[wy[1]] = x


## "pairs" permette all'interfaccia di far scegliere le due carte sul tavolo invece che da un elenco.
static func _swap_effect(d, p: int, c: Card, title: String, pairs: Array) -> void:
	if pairs.is_empty():
		return
	var options: Array = [{"label": "Nessuno scambio", "score": d.forecast(p)}]
	for pair in pairs:
		_swap(d, pair[0], pair[1])
		var score: float = d.forecast(p)
		_swap(d, pair[0], pair[1])
		options.append({"label": "%s  <->  %s" % [_label(d, p, pair[0]), _label(d, p, pair[1])], "score": score})
	var k: int = await _ask(d, p, c, title, options, {"pairs": pairs})
	if k > 0:
		_swap(d, pairs[k - 1][0], pairs[k - 1][1])


## Sceglie una carta da una pila. Punteggio IA: Valore stampato.
static func _pick_card(d, p: int, c: Card, title: String, pool: Array, optional: bool) -> Card:
	if pool.is_empty():
		return null
	var cards := pool.duplicate()
	cards.sort_custom(func(a, b): return a.id < b.id)  # non rivela l'ordine del mazzo
	var options: Array = []
	for x in cards:
		options.append({"label": x.data.nome, "card": x, "score": float(x.data.valore)})
	if optional:
		options.append({"label": "Nessuna", "score": 0.0})
	var k: int = await _ask(d, p, c, title, options)
	return cards[k] if k < cards.size() else null


static func _number(d, p: int, c: Card, title: String, most: int, weight: float) -> int:
	if most <= 0:
		return 0
	var options: Array = []
	for n in most + 1:
		options.append({"label": str(n), "score": n * weight})
	return await _ask(d, p, c, title, options)


static func _ask(d, p: int, c: Card, title: String, options: Array, more := {}) -> int:
	if options.size() <= 1:
		return 0
	var req := {"title": title, "card": c, "options": options}
	req.merge(more)
	var k: int = await d.agents[p].choose(d, p, req)
	k = clampi(k, 0, options.size() - 1)
	await d.emit("choice", {"p": p, "card": c, "label": options[k].label})
	return k
