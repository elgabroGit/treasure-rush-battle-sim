## IA che ragiona (core/thinker.gd): la copia del duello, l'onesta' della Spietata, la ripresa nella Storia.
## godot --headless --path . --script res://tests/brain_test.gd
extends SceneTree

const Duel := preload("res://core/duel.gd")
const DB := preload("res://core/card_db.gd")
const AI := preload("res://core/ai_agent.gd")
const Thinker := preload("res://core/thinker.gd")
const Replay := preload("res://core/replay_agent.gd")
const Story := preload("res://core/story.gd")
var fails := 0
var checks := 0

func ok(c: bool, what: String) -> void:
	checks += 1
	if not c:
		fails += 1
		print("FALLITO: ", what)

## Tutto cio' che si puo' confrontare di un duello.
func state(d) -> String:
	var out := [d.turn, d.marker, d.winner, d.passed, d.blocked, d.next_blocked, d.cancelled, d.blue_supremacy]
	for s in d.sides:
		out.append([s.avail, s.spent, s.spent_this_turn, s.rested, s.half_cost])
		for pile in [s.deck, s.hand, s.discard, s.removed, s.voids, s.used_voids]:
			out.append(pile.map(func(c): return c.id))
		for c in s.slots:
			out.append(null if c == null else [c.id, c.owner, c.face_up, c.defeated, c.stay, c.exile, c.discard_end, c.as_void, c.bonus, c.fixed_value, c.void_value,
				c.copied_id, c.copied_value, c.under.map(func(u): return u.id)])
	return str(out)

func quick(cheat: bool, rounds := 14) -> Thinker:
	var t := Thinker.new(cheat)
	t.rounds = rounds
	t.budget = 0
	return t

## Un agente che, prima di ogni mossa, controlla che copiare e ragionare non cambi niente.
class Watch extends AI:
	var test
	var thinker
	var seen := 0
	func choose_play(d, p: int) -> Variant:
		var before: String = test.state(d)
		var dice: int = d.rng.state
		var c = d.copy()
		test.ok(test.state(c) == before, "la copia e' uguale")
		var play: Variant = await thinker.choose_play(d, p)
		test.ok(test.state(d) == before and d.rng.state == dice, "ragionare non cambia il duello")
		test.ok(play == null or d.can_play(p, play.card, play.slot), "la mossa si puo' fare")
		seen += 1
		return play

func _initialize() -> void:
	ok(Thinker.make(0).random_play and not Thinker.make(1).random_play and not Thinker.make(2).cheat and Thinker.make(3).cheat, "quattro livelli")
	ok(not Thinker.make(1) is Thinker and Thinker.make(2) is Thinker, "la normale resta quella di prima")
	var decks := DB.builtin_decks().values()
	var dark: Array = Story.data().stages[-1].deck
	for g in 6:
		var w := Watch.new()
		w.test = self
		w.thinker = quick(g % 2 == 1, 10)
		var d := Duel.new(decks[g * 2], dark if g > 3 else decks[g * 2 + 1], {}, g)
		d.agents = [w, AI.new()] if g % 3 else [AI.new(), w]
		await d.run()
		ok(d.over() and w.seen > 0, "partita %d finita" % g)
	_honest()
	await _resume()
	_admin()
	print("%s: %d controlli, %d falliti" % ["OK" if fails == 0 else "ERRORE", checks, fails])
	quit(1 if fails else 0)

## La Spietata non sa che cosa c'e' sotto le carte coperte; il Cheater si'.
func _honest() -> void:
	var d := Duel.new(DB.builtin_decks().values()[4], DB.builtin_decks().values()[7], {}, 9)
	for p in 2:
		for i in 6:
			d.draw_card(p)
	var hidden = d.sides[1].hand.pop_back()
	d.sides[1].slots[1] = hidden
	var t := quick(false)
	var real := 0
	for i in 300:
		var c = d.copy()
		c.rng.seed = i
		t._guess(c, 0)
		if c.sides[1].slots[1].id == hidden.id:
			real += 1
		if i == 0:
			var all := func(x): return (x.sides[1].hand + x.sides[1].deck + [x.sides[1].slots[1]]).map(func(k): return k.id)
			var a: Array = all.call(d)
			var b: Array = all.call(c)
			a.sort()
			b.sort()
			ok(a == b and c.sides[1].hand.size() == d.sides[1].hand.size(), "immaginare le carte non ne crea e non ne perde")
			ok(c.sides[0].hand.map(func(k): return k.id) == d.sides[0].hand.map(func(k): return k.id), "le proprie le conosce")
	ok(real < 90, "la carta coperta resta un segreto: indovinata %d volte su 300" % real)

## Un duello della Storia contro un'IA che ragiona, ripreso dal salvataggio, finisce uguale anche se ripensandoci cambierebbe mossa.
func _resume() -> void:
	var play := func(mine: Array, foes: Array, rounds: int) -> Array:
		var d := Duel.new(Story.data().stages[5].deck, Story.data().stages[9].deck, {}, 21)
		var foe := quick(true, rounds)
		foe.slips = 0.3
		var a := Replay.new(quick(false, 6), mine)   # non consuma i numeri del duello, come un giocatore vero
		var b := Replay.new(foe, foes)
		d.agents = [a, b]
		await d.run()
		return [state(d), a.moves, b.moves]
	var whole: Array = await play.call([], [], 12)
	var back := func(x: Array) -> Array: return JSON.parse_string(JSON.stringify(x))
	var again: Array = await play.call(back.call(whole[1]), back.call(whole[2]), 3)   # con meno prove penserebbe altro
	ok(again[0] == whole[0], "le mosse salvate si ripetono senza ripensarle")
	for part in [0.3, 0.7]:
		again = await play.call(back.call(whole[1].slice(0, int(whole[1].size() * part))), back.call(whole[2].slice(0, int(whole[2].size() * part))), 12)
		ok(again[0].length() > 0 and again[2].size() >= int(whole[2].size() * part), "ripreso a meta', il duello finisce")

func _admin() -> void:
	ok(range(Story.data().stages.size()).all(func(n): return Story.normal(n, "brain") == 1 and Story.setup_of(n).brain == 1), "di base tutte le sfide restano normali")
	Story.use({"stages": {"3": {"brain": 3}, "4": {"brain": 99}}})
	ok(Story.setup_of(3).brain == 3 and Story.setup_of(4).brain == 3 and Story.setup_of(5).brain == 1 and not Story.rules(3).has("brain"), "bravura cambiata dal pannello")
	Story.use({})
