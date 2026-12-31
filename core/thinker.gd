## L'IA che ragiona (Spietata) e quella che bara (Cheater).
## Per ogni mossa possibile copia il duello, la prova, fa giocare qualche turno all'IA normale da tutte e due le parti
## e guarda come va a finire. Ripete molte volte e tiene la mossa che in media finisce meglio.
extends "res://core/ai_agent.gd"

const AI := preload("res://core/ai_agent.gd")
const LEVELS := ["Facile", "Normale", "Spietata", "Cheater"]   # l'ordine conta: il numero finisce nei salvataggi
const NORMAL := 1


## L'IA normale con meno conti: guarda una volta sola le mosse uguali. Gioca le partite di prova.
class Quick extends AI:
	func choose_play(d, p: int) -> Variant:
		var seen := {}
		var best: Variant = null
		var top := 0.0
		var from: int = d.rng.randi() % 3
		for card in d.sides[p].hand:
			for k in 3:
				var i: int = (from + k) % 3
				var foe = d.sides[1 - p].slots[i]
				# Dove non si vede una carta avversaria il voto e' quasi lo stesso: basta uno slot.
				var key: String = ("VOID" if card.is_void else card.id) + (str(i) if foe != null and foe.face_up or d.sides[p].slots[i] != null else "")
				if seen.has(key):
					continue
				if d.can_play(p, card, i):
					seen[key] = true
					var sc := _score(d, p, card, i)
					if sc > top:
						top = sc
						best = {"card": card, "slot": i}
		return best


var cheat := false             # conosce la mano e le carte coperte dell'altro, ma non l'ordine dei mazzi
var budget := 900              # millisecondi al massimo per una mossa; 0 = solo "rounds"
var rounds := 600              # prove al massimo per una mossa
var ahead := 1                 # turni giocati dopo quello in corso
var breath := Callable()       # chiamata ogni pochi millisecondi: lascia disegnare lo schermo
var peeked := Callable()       # chiamata quando il Cheater guarda le carte
var tried := 0                 # prove fatte nell'ultima mossa
var _quick := Quick.new()
var _rng := RandomNumberGenerator.new()


func _init(cheater := false) -> void:
	super(false)
	cheat = cheater


## L'avversario di un certo livello (vedi LEVELS).
static func make(level: int) -> AI:
	if level >= 2:
		return new(level == 3)
	return AI.new(level == 0)


func choose_play(d, p: int) -> Variant:
	if delay.is_valid():
		await delay.call()
	var plays := _different(d.legal_plays(p))
	# I numeri a caso sono suoi: quelli del duello non li tocca, cosi' una partita della Storia si puo' riprendere
	# ripetendo le sue mosse salvate senza doverle ripensare.
	_rng.seed = hash([d.rng.state, d.turn, d.sides[p].hand.size(), d.sides[p].avail])
	if slips > 0.0 and not plays.is_empty() and _rng.randf() < slips:
		return plays[_rng.randi() % plays.size()]
	if cheat and peeked.is_valid():
		peeked.call()
	plays.append(null)   # anche fermarsi e' una mossa
	var total: Array = plays.map(func(_x): return 0.0)
	var times: Array = plays.map(func(_x): return 0)
	var start := Time.get_ticks_msec()
	var pause := start
	tried = 0
	while tried < rounds:
		var i := _next(total, times)
		total[i] += await _try(d, p, plays[i])
		times[i] += 1
		tried += 1
		if d.over():
			return null
		var now := Time.get_ticks_msec()
		if budget > 0 and now - start >= budget and tried >= plays.size() * 2:
			break
		if breath.is_valid() and now - pause >= 9:
			await breath.call()
			pause = Time.get_ticks_msec()
			if d.over():
				return null
	var best := 0
	for i in plays.size():
		if times[i] > 0 and (times[best] == 0 or total[i] / times[i] > total[best] / times[best]):
			best = i
	return plays[best]


## Due copie della stessa carta nello stesso slot sono la stessa mossa. Le Vuoto sono tutte uguali.
func _different(plays: Array) -> Array:
	var seen := {}
	return plays.filter(func(x):
		var key := [x.card.id if not x.card.is_void else "VOID", x.slot]
		if seen.has(key):
			return false
		seen[key] = true
		return true)


## La mossa da provare adesso: tutte almeno una volta, poi piu' spesso quelle promettenti e quelle provate poco.
func _next(total: Array, times: Array) -> int:
	var best := 0
	var top := -INF
	for i in times.size():
		if times[i] == 0:
			return i
		var sc: float = total[i] / times[i] + 0.35 * sqrt(log(tried + 1.0) / times[i])
		if sc > top:
			top = sc
			best = i
	return best


## Una prova: da 0 (persa) a 1 (vinta).
func _try(d, p: int, play: Variant) -> float:
	var sim = d.copy()
	sim.rng.seed = _rng.randi()
	sim.agents = [_quick, _quick]
	if not cheat:
		_guess(sim, p)
	for q in 2:
		sim.shuffle(sim.sides[q].deck)
	if play == null:
		sim.passed[p] = true
	else:
		await sim.place(p, sim.sides[p].hand[d.sides[p].hand.find(play.card)], play.slot)
	if not sim.over():
		await sim.finish_turn(sim.turn_order().find(p) + 1)
	for i in ahead:
		if sim.over():
			break
		await sim.play_turn()
	if sim.winner == -1:
		return 0.5
	if sim.winner >= 0:
		return 1.0 if sim.winner == p else 0.0
	var mark: float = (sim.marker if p == 0 else -sim.marker) / float(sim.rules.goal)
	return 0.5 + 0.5 * tanh(1.8 * mark)


## Chi non bara non sa che cosa c'e' in mano all'altro ne' sotto le carte coperte: se lo immagina a caso,
## pescando tra tutte le carte che non ha ancora visto. Quante sono le Vuoto invece si vede.
func _guess(sim, p: int) -> void:
	var foe = sim.sides[1 - p]
	var unseen: Array = foe.deck.duplicate()
	var hidden: Array = []
	for c in foe.hand:
		if not c.is_void:
			unseen.append(c)
	for i in 3:
		var c = foe.slots[i]
		if c != null and not c.face_up:
			hidden.append(i)
	for i in hidden:
		if not foe.slots[i].is_void:
			unseen.append(foe.slots[i])
	# Le coperte e la mano si rimescolano insieme, Vuoto comprese: non si sa quale slot nasconde una Vuoto.
	var voids: Array = foe.hand.filter(func(c): return c.is_void)
	for i in hidden:
		if foe.slots[i].is_void:
			voids.append(foe.slots[i])
	sim.shuffle(unseen)
	var mine: Array = voids
	while mine.size() < foe.hand.size() + hidden.size():
		mine.append(unseen.pop_back())
	sim.shuffle(mine)
	for i in hidden:
		foe.slots[i] = mine.pop_back()
		foe.slots[i].reset()
		if foe.slots[i].id == "06_GREEN":   # Roditore: vale i Token spesi, che non si conoscono
			foe.slots[i].fixed_value = 4
	foe.hand = mine
	foe.deck = unseen
