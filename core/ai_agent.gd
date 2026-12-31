## Avversario automatico. Usa solo le informazioni che avrebbe un giocatore al tavolo:
## la propria mano, le carte scoperte e quali slot avversari sono coperti.
extends RefCounted

var random_play := false   # livello facile: mosse a caso
var sacrifice := 0.15      # quanto vale perdere una carta per cambiare mano, se si verrebbe colpiti comunque
var slips := 0.0           # quanto spesso si distrae e gioca una mossa a caso, da 0 a 1 (avversari della Storia)
var delay := Callable()    # pausa opzionale prima di giocare, per l'interfaccia


func _init(easy := false) -> void:
	random_play = easy


func choose_voids(d, p: int, max_void: int, _need: int) -> int:
	if random_play:
		return d.rng.randi_range(0, mini(1, max_void))
	var in_hand: int = d.sides[p].hand.filter(func(c): return c.is_void).size()
	return clampi(1 - in_hand, 0, max_void)


func choose_play(d, p: int) -> Variant:
	if delay.is_valid():
		await delay.call()
	var plays: Array = d.legal_plays(p)
	if random_play:
		return plays[d.rng.randi() % plays.size()] if d.rng.randf() < 0.85 else null
	if slips > 0.0 and not plays.is_empty() and d.rng.randf() < slips:
		return plays[d.rng.randi() % plays.size()]
	var best: Variant = null
	var best_score := 0.0
	for play in plays:
		var sc := _score(d, p, play.card, play.slot)
		if sc > best_score:
			best_score = sc
			best = play
	return best


func _score(d, p: int, card, slot: int) -> float:
	var s = d.sides[p]
	var foe = d.sides[1 - p].slots[slot]
	if card.is_void:
		# Uno scudo serve solo dove si rischia di perdere terreno.
		return 0.12 if foe != null else 0.05
	# Prova la carta sul campo per contare anche i bonus delle carte vicine.
	var hidden: Array = s.slots.filter(func(c): return c != null and not c.face_up)
	for c in hidden:
		c.face_up = true
	var cost: int = d.price(p, card, slot)
	var old = s.slots[slot]
	s.slots[slot] = card
	card.face_up = true
	var gain: int = maxi(0, d.sides[1 - p].avail - 1) if card.id == "02_BLACK" and d.active(card) else 0  # Compagna di morte
	card.bonus += gain
	var sc := 0.0
	if foe != null and foe.face_up:
		var r: int = d.compare(card, foe)
		sc = 1.2 if r > 0 else (0.35 if r == 0 else (sacrifice if d.rules.open_slot_hits else -0.3))
		if foe.voidlike():
			sc = 0.2
	else:
		sc = clampf(d.value(card) / 12.0, 0.0, 1.0) + 0.15
	if card.id == "04_BLACK" and d.active(card):  # Snatcher vale 0, ma ferma uno scontro a ogni turno
		sc = maxf(sc, 0.5)
	card.bonus -= gain
	card.face_up = false
	s.slots[slot] = old
	for c in hidden:
		c.face_up = false
	sc -= cost * 0.02
	if card.id == "30_RED":   # Rodolfo: piu' e' grande la parte di Token persa per sempre, meno conviene
		sc -= 0.9 * minf(1.0, 10.0 / maxf(1.0, s.avail + s.spent))
	# Arrivare a zero esatto fa recuperare tutti i Token.
	if cost > 0 and cost == s.avail:
		sc += 0.25
	return sc + d.rng.randf() * 0.04


func choose(d, _p: int, req: Dictionary) -> int:
	if random_play:
		return d.rng.randi() % req.options.size()
	var best := 0
	for i in req.options.size():
		if req.options[i].score > req.options[best].score:
			best = i
	return best


## Riordino delle carte di un lato (Delfino): restituisce l'indice dell'ordine scelto.
func arrange(d, p: int, req: Dictionary) -> int:
	return choose(d, p, {"options": req.orders})
