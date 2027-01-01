## Modalita' Storia senza grafica: bustine, mazzo, scala, salvataggio e tutti i 21 avversari.
## godot --headless --path . --script res://tests/story_test.gd
extends SceneTree

const Story := preload("res://core/story.gd")
const DB := preload("res://core/card_db.gd")
const Duel := preload("res://core/duel.gd")
const AI := preload("res://core/ai_agent.gd")
const Replay := preload("res://core/replay_agent.gd")
var fails := 0
var checks := 0

func ok(c: bool, what: String) -> void:
	checks += 1
	if not c:
		fails += 1
		print("FALLITO: ", what)

func _initialize() -> void:
	Story.file = "user://storia_test_regole.json"
	Story.erase()
	_packs()
	_tuning()
	_run_story()
	_broken()
	_old_save()
	_opponents()
	_dark()
	await _resume()
	await _duels()
	Story.erase()
	print("OK" if fails == 0 else "ERRORI", ": %d controlli, %d falliti" % [checks, fails])
	quit(1 if fails > 0 else 0)

## 20.000 bustine: rarita' nelle proporzioni promesse, tutte le carte escono, nessuna vietata.
func _packs() -> void:
	var s := Story.new()
	s.rng.seed = 7
	s.step = 10
	var early := 0
	for i in 20000:
		early += s.new_pack({}).filter(func(id): return id.ends_with("WHITE")).size()
	ok(early == 0, "niente Bianche prima delle ultime 10 sfide")
	s.step = 11
	var n := 20000
	var by := {}
	var each := {}
	var wrong := 0
	for i in n:
		var p := s.new_pack({})
		var set_ := {}
		for id in p:
			set_[id] = 1
			by[Story.rarity(id)] = by.get(Story.rarity(id), 0) + 1
			each[id] = each.get(id, 0) + 1
		if p.size() != 5 or set_.size() != 5:
			wrong += 1
	ok(wrong == 0, "cinque carte diverse in ogni bustina")
	for r in [["Comune", 3.0], ["Non Comune", 1.73], ["Rara", 0.25], ["Segreta", 0.02]]:
		ok(absf(by[r[0]] / float(n) - r[1]) < 0.012, "%s: %.3f a bustina invece di %.2f" % [r[0], by[r[0]] / float(n), r[1]])
	var all := DB.cards().keys().filter(func(id): return DB.cards()[id].colore != "VOID")
	ok(each.size() == all.size() and all.all(func(id): return each.has(id)), "escono tutte le carte, tranne i Vuoto")
	# A parita' di rarita' le carte escono con la stessa frequenza, le piu' forti un po' meno
	for r in ["Non Comune", "Rara", "Segreta"]:
		var ids: Array = Story.pool(r).keys().filter(func(id): return not id in Story.STRONG_CARDS)
		var strong: Array = Story.pool(r).keys().filter(func(id): return id in Story.STRONG_CARDS)
		var mean := 0.0
		for id in ids:
			mean += each[id] / float(ids.size())
		ok(strong.all(func(id): return each[id] > mean * 0.5 and each[id] < mean * 0.75), "%s: le carte forti escono un po' meno" % r)
		ok(ids.all(func(id): return absf(each[id] - mean) < 5.0 * sqrt(mean)), "%s: nessuna carta favorita" % r)
	# Con la collezione quasi piena non si superano mai le copie permesse
	var have := {}
	var packs := 0
	while packs < 1500:
		var p := s.new_pack(have)
		packs += 1
		for id in p:
			have[id] = have.get(id, 0) + 1
	ok(have.keys().all(func(id): return have[id] <= DB.max_copies(id)), "mai oltre le copie permesse")
	ok(all.all(func(id): return have.get(id, 0) == DB.max_copies(id)), "prima o poi si trovano tutte: mancano %s" % [all.filter(func(id): return have.get(id, 0) < DB.max_copies(id))])

## Valori del pannello amministratore: cambiano bustine e sfide, e niente di rovinato puo' bloccare il gioco.
func _tuning() -> void:
	var whole := JSON.stringify(Story.stages())
	for t in [null, 3, [], {"stages": 1}, {"stages": {"0": {"goal": "x", "deck": ["99_X"], "name": "  ", "before": 3, "face": "00_VOID", "place": null}, "77": {"goal": 1}}, "phases": {"0": {"Rara": null}, "x": {}}, "cards": {"all": {"99_RED": 100, "01_VOID": 5, "nulla": 1, "23_BLUE": "x"}}, "tales": {"intro": {"lines": ["una sola"]}, "ending": 4, "altro": {}}}]:
		Story.use(t)
		ok(Story.tuning == {"stages": {}, "phases": {}, "cards": {}, "tales": {}, "prizes": {}, "music": {}} and JSON.stringify(Story.stages()) == whole, "valori rovinati ignorati: %s" % [t])
	var deck := []
	for i in 25:
		deck.append("01_BLUE")
	Story.use(JSON.parse_string(JSON.stringify({"stages": {"2": {"tokens": 500, "foe_tokens": 7, "goal": 4, "grow": 0, "slips": 40, "deck": deck}},
		"phases": {"3": {"sure_common": 0, "sure_uncommon": 0, "Non Comune": 0, "Rara": 100, "Segreta": 0}, "4": {"Rara": 0, "Non Comune": 0, "Segreta": 0, "Comune": 0}},
		"cards": {"all": {"23_BLUE": 0, "05_BLUE": 103}, "5": {"23_BLUE": 1000}}})))
	ok(Story.rules(2) == {"tokens": 99, "goal": 4, "escalate": 0, "foe_tokens": 7} and Story.setup_of(2).slips == 0.4 and Story.setup_of(2).deck == deck, "sfida modificata: %s" % Story.rules(2))
	ok(Story.rules(3) == {"tokens": 13, "goal": int(Story.data().stages[3].goal), "escalate": int(Story.data().stages[3].grow)}, "le altre restano uguali")
	Story.use(JSON.parse_string(JSON.stringify({"stages": {"2": {"name": " Il\nCustode ", "before": "Prima\nriga", "after": "x".repeat(900), "face": "05_BLUE", "place": Story.data().stages[2].place}},
		"tales": {"intro": {"lines": ["Nuovo inizio", "", "Fine"]}, "dark_gift": {"lines": ["Un dono"]}}})))
	var x: Dictionary = Story.stages()[2]
	ok(x.name == "Il Custode" and x.before == "Prima\nriga" and x.after.length() == 400 and x.face == "05_BLUE" and not Story.tuning.stages["2"].has("place"), "testi di una sfida: %s" % [Story.tuning.stages])
	ok(Story.tale("intro") == ["Nuovo inizio", Story.data().intro[1], "Fine"] and Story.tale("dark_gift") == ["Un dono"] and Story.tale("ending") == Story.data().ending, "testi di inizio e fine")
	Story.use(JSON.parse_string(JSON.stringify({"phases": {"3": {"sure_common": 0, "sure_uncommon": 0, "Non Comune": 0, "Rara": 100, "Segreta": 0}, "4": {"Rara": 0, "Non Comune": 0, "Segreta": 0, "Comune": 0}},
		"cards": {"all": {"23_BLUE": 0, "05_BLUE": 103}, "5": {"23_BLUE": 1000}}})))
	var s := Story.new()
	s.rng.seed = 5
	var seen := {}
	for p in [3, 4, 5]:
		s.step = p
		seen[p] = {}
		for i in 600:
			for id in s.new_pack({}):
				seen[p][id] = seen[p].get(id, 0) + 1
	ok(seen[3].keys().all(func(id): return Story.rarity(id) == "Rara") and not seen[3].has("23_BLUE"), "fase di sole Rare, senza Judas")
	ok(seen[4].keys().all(func(id): return Story.rarity(id) in ["Comune", "Non Comune"]), "pesi a zero: Comuni")
	ok(seen[5].get("23_BLUE", 0) > 60 and Story.chance("05_BLUE", 0) == 100, "Judas dieci volte piu' spesso solo in una fase: %d" % seen[5].get("23_BLUE", 0))
	# Tutto a zero: le bustine restano comunque da cinque carte
	var none := {}
	for id in DB.cards():
		none[id] = 0
	Story.use({"cards": {"all": none}})
	s.step = 0
	ok(s.new_pack({}).size() == 5, "bustina piena anche con tutte le carte a zero")
	# Un duello gia' cominciato resta com'era
	Story.use({"stages": {"0": {"goal": 9, "deck": deck}}})
	s.begin()
	s.phase = "ladder"
	s.fight()
	Story.use({})
	var again := Story.new()
	ok(again.restore() and not again.fight().is_empty() and again.bout().rules.goal == 9 and again.bout().deck == deck and str(again.bout().rules.tokens) == "10", "duello in pausa: regole di quando e' cominciato")
	again.draw()
	again.fight()
	ok(again.bout().rules.goal == int(Story.stages()[0].goal), "il prossimo usa quelle nuove")
	Story.erase()


func _run_story() -> void:
	var decks := {}
	for i in 40:
		var s := Story.new()
		s.begin()
		decks[str(s.packs)] = 1
	ok(decks.size() == 40, "ogni storia ha bustine diverse")
	var s := Story.new()
	s.begin()
	ok(s.deck.size() == 15 and s.packs.size() == 5 and not s.draft([]), "si parte da 15 carte e 5 bustine")
	var again := Story.new()
	ok(again.restore() and str(again.packs) == str(s.packs), "chiudere il gioco non cambia le bustine")
	s.packs_done()
	ok(s.phase == "packs", "prima si aprono tutte")
	for i in 5:
		ok(s.open_pack().size() == 5, "bustina aperta")
	ok(s.open_pack().is_empty(), "non ce n'e' una sesta")
	s.packs_done()
	var c := s.draft_cards()
	ok(c.size() == 25 and not s.draft(c.slice(0, 9)) and not s.draft(c.slice(0, 11)), "se ne scelgono 10 esatte")
	ok(s.draft(c.slice(0, 10)) and s.deck.size() == 25 and s.phase == "ladder", "mazzo da 25")
	ok(not s.set_deck(s.deck + [c[12]]), "mai piu' di 25")
	ok(not s.set_deck(s.deck.slice(0, 24)), "mai meno di 25")
	var fake: Array = s.deck.slice(0, 24) + ["36_BLUE" if s.owned.get("36_BLUE", 0) == 0 else "26_BLUE"]
	ok(s.owned.get(fake[24], 0) > 0 or not s.set_deck(fake), "solo carte possedute")
	for n in 21:
		s.fight()
		ok(not s.set_deck(s.deck), "a duello in corso il mazzo non si tocca")
		s.draw()
		ok(s.step == n and s.phase == "ladder" and s.duel.is_empty(), "la patta si rigioca")
		s.win()
		s.win()   # la seconda non conta
		again = Story.new()
		ok(again.restore() and again.step == n + 1 and str(again.packs) == str(s.packs), "vittoria salvata")
		if n < 20:
			ok(s.phase == "reward" and s.open_pack().size() == 5, "bustina premio")
			s.packs_done()
	var total := 0
	for k in s.owned.values():
		total += k
	ok(s.phase == "end" and total == 15 + 25 + 100, "finita con 140 carte, non %d" % total)
	# Sconfitta: si ricomincia da capo con altre bustine, resta il record
	s.begin()
	var old := str(s.packs)
	while s.open_pack():
		pass
	s.packs_done()
	s.draft(s.draft_cards().slice(0, 10))
	s.win()
	s.open_pack()
	s.packs_done()
	s.lose()
	again = Story.new()
	ok(again.restore() and again.phase == "over" and again.step == 1 and again.best == 21, "sconfitta salvata")
	s.begin()
	ok(s.step == 0 and s.deck.size() == 15 and s.owned.size() == 15 and str(s.packs) != old and s.best == 21 and s.tries == 3, "si riparte da capo")


## Risponde sempre allo stesso modo nella stessa situazione, senza toccare il caso della partita.
class Steady extends RefCounted:
	var asked := 0
	func choose_voids(d, _p, most, _n) -> int:
		return d.turn % (most + 1)
	func choose_play(d, p) -> Variant:
		asked += 1
		var plays: Array = d.legal_plays(p)
		if plays.is_empty() or d.sides[p].avail % 5 == 1:
			return null
		return plays[(d.turn * 7 + d.sides[p].avail * 3) % plays.size()]
	func choose(d, _p, req) -> int:
		return d.turn % req.options.size()
	func arrange(d, _p, req) -> int:
		return d.turn % req.orders.size()

func _state(d: Duel) -> String:
	var out := [d.turn, d.marker, d.winner]
	for s in d.sides:
		for pile in [s.hand, s.deck, s.discard, s.slots]:
			out.append(pile.map(func(c): return "" if c == null else c.id))
		out.append([s.avail, s.spent])
	return str(out)

## Un duello interrotto in un punto qualsiasi e ripreso dal salvataggio finisce identico.
func _resume() -> void:
	var tried := 0
	for g in 12:
		var n := g * 2 % 21
		var decks := [Story.stages()[(n + 5) % 21].deck, Story.stages()[n].deck]
		var play := func(moves: Array) -> Array:
			var d := Duel.new(decks[0], decks[1], Story.rules(n), g)
			var foe := AI.new()
			foe.slips = 0.3
			var me := Replay.new(Steady.new(), moves)
			d.agents = [me, foe]
			await d.run()
			return [_state(d), me]
		var whole: Array = await play.call([])
		var all: Array = whole[1].moves
		for cut in [1, all.size() / 3, all.size() / 2, all.size() - 1, all.size()]:
			var part: Variant = JSON.parse_string(JSON.stringify(all.slice(0, cut)))
			var again: Array = await play.call(part)
			tried += 1
			ok(again[0] == whole[0], "duello %d ripreso dopo %d risposte su %d" % [g, cut, all.size()])
	ok(tried == 60, "duelli ripresi: %d" % tried)
	# Risposte senza senso: si gioca davvero da quel punto, senza bloccarsi
	var d := Duel.new(Story.stages()[0].deck, Story.stages()[1].deck, Story.rules(0), 3)
	d.agents = [Replay.new(Steady.new(), [2, [99, 0], "x", null]), AI.new()]
	await d.run()
	ok(d.over(), "salvataggio strano: il duello finisce lo stesso")

func _broken() -> void:
	for text in ["", "{", "[]", "{\"phase\":\"ladder\"}", "{\"phase\":\"ladder\",\"owned\":{\"99_X\":1},\"deck\":[],\"packs\":[],\"opened\":0,\"step\":0}",
			"{\"phase\":\"ladder\",\"owned\":{},\"deck\":[],\"packs\":[],\"opened\":0,\"step\":21}"]:
		var f := FileAccess.open(Story.file, FileAccess.WRITE)
		f.store_string(text)
		f.close()
		var s := Story.new()
		ok(not s.restore() and s.phase == "intro" and not Story.saved(), "file rovinato: " + text.left(30))
	DirAccess.remove_absolute(Story.file + ".rovinato")

## Un salvataggio di prima della 2.2.4 non ha l'ordine delle carte: si ricostruisce, con le nuove per ultime.
func _old_save() -> void:
	var s := Story.new()
	s.begin()
	while not s.open_pack().is_empty():
		pass
	s.packs_done()
	s.draft(s.draft_cards().slice(0, 10))
	s.win()
	s.open_pack()
	s.packs_done()
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(Story.file))
	d.erase("found")
	var f := FileAccess.open(Story.file, FileAccess.WRITE)
	f.store_string(JSON.stringify(d))
	f.close()
	var t := Story.new()
	ok(t.restore() and t.owned == s.owned and t.deck == s.deck and t.step == 1, "il salvataggio vecchio si riapre")
	ok(t.found.size() == t.owned.size() and t.found.slice(-5) == s.fresh, "ordine ricostruito, le nuove per ultime")

func _opponents() -> void:
	ok(Story.main_count() == 21 and Story.stages().slice(0, 21).filter(func(x): return x.boss).size() == 6, "15 avversari e 6 boss")
	ok(Story.rules(0).tokens == 10 and Story.rules(20).tokens == 30, "da 10 a 30 Token")
	for n in 21:
		var x: Dictionary = Story.stages()[n]
		var whites: int = x.deck.filter(func(id): return id.ends_with("WHITE")).size()
		ok(x.deck.size() == 25 and DB.over_limit(x.deck) == "", "mazzo della sfida %d" % (n + 1))
		ok(whites == 0 or (n >= 18 and whites <= 2), "poche Bianche, solo alla fine: sfida %d" % (n + 1))
		ok(x.name != "" and x.place != "" and x.before != "" and (x.after != "" or n == 20), "testi della sfida %d" % (n + 1))
		if n > 0:
			var a := Story.rules(n - 1)
			var b := Story.rules(n)
			ok(b.tokens == a.tokens + 1 and b.goal >= a.goal and b.escalate <= a.escalate and b.escalate > 0, "la sfida %d non e' piu' corta della precedente" % (n + 1))

## Storia Segreta: chi puo' entrarci, bustine, scala, salvataggio, e mazzi oscuri.
func _dark() -> void:
	var to_draft := func(s: Story) -> void:
		s.begin()
		while s.open_pack():
			pass
		s.packs_done()
	var s := Story.new()
	to_draft.call(s)
	ok(not s.enter_dark() and not s.dark, "chiusa a chi non ha vinto")
	# Si guadagna vincendo la Storia, e resta fino alla caccia dopo
	s.draft(s.draft_cards().slice(0, 10))
	for n in 21:
		ok(not s.dark_key, "niente carta nera prima dell'ultima sfida")
		s.win()
		while s.open_pack():
			pass
		s.packs_done()
	ok(s.phase == "end" and s.dark_key, "vinta la Storia, la carta nera aspetta")
	s.restart()
	to_draft.call(s)
	var t := Story.new()
	ok(t.restore() and t.dark_unlocked(), "carta nera salvata")
	# Chi la lascia deve vincere di nuovo
	t.skip_dark()
	t = Story.new()
	ok(t.restore() and not t.enter_dark() and t.phase == "draft" and t.best == 21, "lasciata: non torna")
	# Un salvataggio di prima della 2.14 con la Storia vinta la trova
	var old := Story.read(Story.path())
	old.erase("dark_key")
	Story.write(old)
	ok(s.restore() and s.dark_unlocked(), "chi aveva gia' vinto la trova")
	ok(s.enter_dark() and not s.enter_dark() and s.dark_tries == 1, "aperta a chi ha vinto")
	var again := Story.new()
	ok(again.restore() and again.dark and again.phase == "draft" and again.best == 21, "si resta nella Storia Segreta anche riaprendo")
	var raw: Dictionary = Story.read(Story.path())
	ok(raw.phase == "segreta:draft", "le versioni vecchie rifiutano il salvataggio")
	ok(s.draft(s.draft_cards().slice(0, 10)) and s.phase == "reward", "dopo la scelta arriva il dono")
	var gift := s.open_pack()
	ok(gift.any(func(id): return id.ends_with("BLACK")), "nel dono c'e' una Nera")
	s.packs_done()
	ok(s.phase == "ladder" and s.fresh.size() == 30, "nuove: le 25 e il dono")
	for n in 10:
		ok(s.here() == 21 + n and s.fight().stage.deck == Story.stages()[21 + n].deck, "ombra %d" % (n + 1))
		s.win()
		again = Story.new()
		ok(again.restore() and again.dark and again.step == n + 1 and again.best == 21 and again.dark_best == n + 1, "ombra %d salvata" % (n + 1))
		if n < 9:
			ok(s.phase == "reward" and s.open_pack().size() == 5, "bustina segreta")
			s.packs_done()
	ok(s.phase == "end", "finita")
	s.restart()
	ok(not s.dark and s.dark_best == 10 and s.phase == "intro", "si torna alla Storia normale, col record")
	to_draft.call(s)
	s.dark_key = true
	ok(not s.enter_dark(), "vinta la Segreta, niente piu' carta nera: sta tra le campagne")
	_campaigns(s)
	s.dark_best = 4   # come chi non l'ha ancora vinta
	raw.phase = "segreta:draft"
	for d in [{"phase": "segreta:packs"}, {"phase": "segreta:ladder", "step": 11.0}, {"phase": 3}, {"phase": "segreta:ladder", "step": 10.0}]:
		var bad := raw.duplicate()
		bad.merge(d, true)
		ok(not Story._valid(bad), "salvataggio segreto rovinato: %s" % [d])
	# Chi perde torna su
	s.enter_dark()
	s.draft(s.draft_cards().slice(0, 10))
	s.open_pack()
	s.packs_done()
	s.lose()
	again = Story.new()
	ok(again.restore() and again.dark and again.phase == "over", "sconfitta segreta salvata")
	again.restart()
	to_draft.call(again)
	ok(not again.enter_dark(), "persa la Segreta, si deve rivincere la Storia")
	# Bustine: Nere, mai Bianche, Viola piu' spesso
	var by := {}
	s = Story.new()
	s.rng.seed = 3
	s.step = 23
	for i in 6000:
		for id in s.new_pack({}):
			var k: String = id.get_slice("_", 1)
			by[k] = by.get(k, 0) + 1
	ok(not by.has("WHITE") and absf(by.BLACK / 6000.0 - 0.3) < 0.03, "bustine segrete: %s" % by)
	# Avversari
	var whole := Story.stages().slice(21)
	ok(whole.size() == 10 and whole.filter(func(x): return x.boss).size() == 5, "dieci ombre, cinque boss")
	for n in 10:
		var x: Dictionary = whole[n]
		ok(x.deck.size() == 25 and DB.over_limit(x.deck) == "" and x.deck.any(func(id): return id.ends_with("BLACK")), "mazzo dell'ombra %d" % (n + 1))
		ok(x.name != "" and x.place != "" and x.before != "" and (x.after != "" or n == 9) and DB.cards().has(x.face), "testi dell'ombra %d" % (n + 1))
		if n > 0:
			var a := Story.rules(20 + n)
			var b := Story.rules(21 + n)
			ok(b.tokens > a.tokens and b.goal >= a.goal and b.escalate <= a.escalate, "l'ombra %d non e' piu' corta" % (n + 1))
	Story.erase()


## Due campagne insieme: ognuna resta dov'era, anche riaprendo il gioco. "s" e' alla scelta delle carte, con la Segreta vinta.
func _campaigns(s: Story) -> void:
	var lone := Story.new()
	lone.best = 21
	ok(not lone.can_play("segreta") and not lone.select("segreta"), "coperta a chi non ha vinto la Segreta")
	ok(s.select("forte") and not s.select("boh") and s.peek("segreta").is_empty(), "scelta della campagna")
	s.draft(s.draft_cards().slice(0, 10))
	s.win()
	s.open_pack()
	s.packs_done()
	s.fight()
	s.duel.moves = [1, 2]
	s.save()
	ok(not JSON.parse_string(FileAccess.get_file_as_string(Story.path())).phase.begins_with(Story.MORE), "con una campagna sola il salvataggio si legge anche dalle versioni vecchie")
	var was := JSON.stringify(s._run())
	ok(s.select("segreta") and s.dark and s.phase == "intro" and s.owned.is_empty(), "l'altra parte da zero")
	ok(Story.read(Story.path()).phase == "campagne:segreta:intro", "con due le versioni vecchie lo rifiutano")
	var hunts := s.tries
	s.begin()
	ok(s.phase == "packs" and s.dark and s.tries == hunts and s.dark_tries == 2, "conta come discesa")
	ok(s.packs.all(func(p): return p.filter(func(id): return Story.rarity(id) == "Comune").size() == 3), "bustine iniziali normali")
	var t := Story.new()
	ok(t.restore() and t.campaign == "segreta" and t.phase == "packs" and JSON.stringify(t.parked.forte) == was, "salvate tutte e due")
	while t.open_pack():
		pass
	t.packs_done()
	t.draft(t.draft_cards().slice(0, 10))
	t.open_pack()
	t.packs_done()
	t.lose()
	t.restart()
	ok(t.dark and t.phase == "intro", "persa, si riparte dalla discesa")
	ok(t.select("forte") and JSON.stringify(t._run()) == was and t.parked.is_empty() and t.best == 21, "la Scalata e' identica a prima")
	# Salvataggi rovinati o di versioni future
	s.select("forte")
	var good := Story.read(Story.path())
	ok(good.parked.has("segreta"), "la discesa aspetta")
	for d in [{"campaign": "futura"}, {"campaign": 3}, {"parked": []}, {"parked": {"futura": {}}}, {"parked": {"segreta": {"phase": "ladder"}}}, {"campaign": "segreta", "parked": {}}]:
		var bad := good.duplicate(true)
		bad.merge(d, true)
		ok(not Story._valid(bad), "campagne rovinate: %s" % [d])
	s.parked = {}
	s.restart()
	s.begin()
	while s.open_pack():
		pass
	s.packs_done()


## Ogni avversario, con le regole vere della sua sfida, contro l'avversario prima di lui.
func _duels() -> void:
	var turns: Array = []
	for n in Story.stages().size():
		var sum := 0
		for g in 4:
			var d := Duel.new(Story.stages()[maxi(n - 1, 0)].deck, Story.stages()[n].deck, Story.rules(n), n * 10 + g)
			d.agents = [AI.new(), AI.new()]
			while not d.over() and d.turn < 200:
				await d.play_turn()
			ok(d.over(), "duello della sfida %d finito" % (n + 1))
			sum += d.turn
		turns.append(snappedf(sum / 4.0, 0.1))
	print("Turni medi per sfida: ", turns)
