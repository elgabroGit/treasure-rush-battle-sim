## godot --headless --path . --script res://tests/run_tests.gd               test delle regole
## godot --headless --path . --script res://tests/run_tests.gd -- fuzz 0 400   partite casuali, semi 0..399
extends SceneTree

const Effects := preload("res://core/effects.gd")
const Duel := preload("res://core/duel.gd")
const Card := preload("res://core/card.gd")
const DB := preload("res://core/card_db.gd")
const AI := preload("res://core/ai_agent.gd")
const Checker := preload("res://core/checker.gd")
const P := preload("res://net/protocol.gd")

var failed := 0
var checks := 0

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() == 3 and args[0] == "fuzz":
		await _fuzz(int(args[1]), int(args[2]))
	else:
		await _run()
	print("%d controlli, %d falliti" % [checks, failed])
	quit(1 if failed > 0 or checks == 0 else 0)

func ok(cond: bool, what: String) -> void:
	checks += 1
	if not cond:
		failed += 1
		print("FALLITO: ", what)

func duel(rules := {}) -> Duel:
	var d := Duel.new([], [], rules, 1)
	d.agents = [AI.new(), AI.new()]
	d.turn = 1
	return d

func put(d: Duel, p: int, i: int, id: String, up := false) -> Card:
	var c := Card.new(id, DB.cards()[id], p)
	c.face_up = up
	d.sides[p].slots[i] = c
	return c

func battle(d: Duel) -> void:
	await d._reveal_phase()
	if not d.over():
		await d._combat_phase()
	if not d.over():
		d._cleanup()

## Il Macellaio: i Token extra sono persi per sempre, il costo base no. L'IA non li butta via.
func _butcher() -> void:
	for want in [[null, false, 0], ["08_BLUE", true, -1], ["01_RED", false, 0]]:
		var d := duel()
		if want[0] != null:
			put(d, 1, 0, want[0], want[1])
		var c := put(d, 0, 0, "25_RED")
		d.pay(0, 4)
		await Effects.on_pay(d, 0, c)
		var n: int = c.bonus / 4
		ok((n == 0) if want[2] == 0 else n <= 3, "Macellaio dell'IA davanti a %s: %d Token" % [want[0], n])
		ok(d.sides[0].avail == 6 - n and d.sides[0].spent == 4, "Macellaio: gli extra non finiscono tra gli spesi")
		d.recover(0)
		ok(d.sides[0].avail == 10 - n, "Macellaio: dopo il recupero mancano gli extra")
	# Contro un avversario visibile basta il minimo per vincere; se non basta mai, niente
	var wanted := {6: 0, 7: 1, 10: 1, 11: 2, 14: 2, 18: 3, 40: 0}
	for foe_value in wanted:
		var d := duel()
		put(d, 1, 0, "01_RED", true).fixed_value = foe_value
		var c := put(d, 0, 0, "25_RED")
		await Effects.on_pay(d, 0, c)
		ok(c.bonus == wanted[foe_value] * 4 and not c.face_up, "Macellaio contro %d: %d Token" % [foe_value, c.bonus / 4])


## Regole della Modalita' esperto, spiegazione dei Valori, controllore e scelta di Formicidae online.
func _run_tools() -> void:
	var d := Duel.new(["01_BLUE"], ["01_RED"], {"tokens": 40, "foe_tokens": 7, "step": 3, "escalate": 5}, 1)
	ok(d.sides[0].avail == 40 and d.sides[1].avail == 7, "Token diversi per i due giocatori")
	d.turn = 6
	ok(d.step_value() == 4, "passo iniziale piu' aumento")
	d = Duel.new([], [], {}, 1)
	ok(d.sides[1].avail == 10 and d.step_value() == 1, "regole normali invariate")
	# La spiegazione deve sempre dare come somma il Valore vero, per ogni carta e ogni vicina.
	var ids := DB.cards().keys()
	var r := RandomNumberGenerator.new()
	r.seed = 5
	var wrong := 0
	for n in 3000:
		d = duel({"advantage": "doppio" if n % 5 == 0 else "costo"})
		for p in 2:
			for i in 3:
				put(d, p, i, ids[r.randi() % ids.size()], true).bonus = r.randi() % 3
		for c in d.field():
			var why: Array = []
			var v := d.value(c, d.facing(c), why)
			var sum := 0
			for w in why:
				sum += w[1]
			if v != d.value(c, d.facing(c)) or (v != sum and v != 0 and not why.any(func(w): return w[1] < 0)):
				wrong += 1
	ok(wrong == 0, "spiegazione del Valore sbagliata %d volte" % wrong)
	# Il controllore: tace su un tavolo sano, parla su uno guasto.
	d = Duel.new(["01_BLUE", "02_BLUE"], ["01_RED"], {}, 1)
	var want := Checker.totals(d)
	ok(Checker.duel_errors(d, want).is_empty(), "controllore: falso allarme")
	d.sides[0].hand.append(d.sides[0].deck[0])
	d.sides[1].avail += 5
	d.marker = 9
	ok(Checker.duel_errors(d, want).size() >= 4, "controllore: guasti non visti %s" % [Checker.duel_errors(d, want)])
	for n in 30:
		for e in await Checker.random_game(n, {"tokens": 30, "goal": 8, "hand": 9, "step": 2}):
			ok(false, e)
	# Formicidae online: i due scambi arrivano alle carte giuste anche al giocatore 1, che vede tutto girato.
	d = duel()
	for x in [[0, 0, "28_GREEN"], [0, 2, "28_GREEN"], [1, 0, "05_BLUE"], [1, 1, "12_RED"]]:
		put(d, x[0], x[1], x[2], true)
	var view := P.View.new(d, 1)
	var copy := Duel.new([], [], {}, 1)
	var mirror := P.Mirror.new(copy)
	mirror.apply(view.snapshot())
	var pairs: Array = d.Effects._pairs(d.field(), d.field())
	var got := mirror.request(P.decode(P.encode(view.request({"title": "x", "card": d.sides[1].slots[0], "options": [{"label": "no"}], "pairs": pairs}))))
	var same: bool = got.pairs.size() == pairs.size()
	for n in pairs.size():
		for k in 2:
			var w: Array = d.where(pairs[n][k])
			same = same and copy.where(got.pairs[n][k]) == [1 - w[0], 2 - w[1]]
	ok(same, "scambi di Formicidae tradotti per l'altro giocatore")


## Prima espansione: Commodoro Pomodoro, Ad Block .exe e Don Sbrocco.
func _expansion() -> void:
	# Commodoro: le Blu vincono anche contro chi vale molto di piu', e l'effetto resta se lui viene sconfitto prima
	var d := duel({"goal": 9})
	var com := put(d, 0, 0, "37_BLUE")
	put(d, 1, 0, "01_GREEN").fixed_value = 50
	var a := put(d, 0, 1, "01_BLUE")
	put(d, 1, 1, "01_GREEN").fixed_value = 50
	put(d, 0, 2, "01_RED")
	put(d, 1, 2, "01_GREEN").fixed_value = 50
	await d._reveal_phase()
	ok(d.compare(com, d.facing(com)) == 1 and d.compare(a, d.facing(a)) == 1, "Commodoro: Supremazia alle Blu e a se' stesso")
	ok(d.compare(d.sides[0].slots[2], d.sides[1].slots[2]) == -1, "Commodoro: niente Supremazia alle altre")
	var copy := Duel.new([], [], {}, 1)
	P.Mirror.new(copy).apply(P.decode(P.encode(P.View.new(d, 1).snapshot())))
	ok(copy.blue_supremacy and copy.compare(copy.sides[1].slots[1], copy.sides[0].slots[1]) == 1, "Commodoro visto dal client online")
	d._begin_turn()
	ok(d.compare(a, d.facing(a)) == -1, "Commodoro: dura un turno solo")
	# Anche le Blu avversarie: tra due Supremazie decide il Valore
	d = duel({"goal": 9})
	com = put(d, 0, 0, "37_BLUE")
	put(d, 1, 0, "19_BLUE").fixed_value = 50
	put(d, 0, 1, "01_RED").fixed_value = 50
	put(d, 1, 1, "01_BLUE")
	await d._reveal_phase()
	ok(d.compare(com, d.facing(com)) == -1, "Commodoro: Blu contro Blu decide il Valore")
	ok(d.compare(d.sides[0].slots[1], d.sides[1].slots[1]) == -1, "Commodoro: Supremazia anche alle Blu avversarie")
	# Vaelor lo annulla
	d = duel({"goal": 9})
	put(d, 0, 0, "37_BLUE")
	put(d, 1, 0, "32_BLUE")
	await d._reveal_phase()
	ok(not d.blue_supremacy, "Vaelor annulla Commodoro")
	# Ad Block: tutti gli slot avversari, solo nel turno dopo; se perde niente
	for wins in [true, false]:
		d = duel({"goal": 9})
		put(d, 0, 0, "37_RED").fixed_value = 50 if wins else 0
		put(d, 1, 0, "01_RED").fixed_value = 20
		var ad: Card = d.sides[0].slots[0]
		await battle(d)
		ok(ad in d.sides[0].removed and d.sides[0].slots[0] == null and d.marker == (1 if wins else -1), "Ad Block esce dalla partita, vince %s" % wins)
		d._begin_turn()
		ok(d.blocked == ([[1, 0], [1, 1], [1, 2]] if wins else []) and d.slot_free(0, 1), "Ad Block, vince %s: %s" % [wins, d.blocked])
		d._begin_turn()
		ok(d.blocked.is_empty(), "Ad Block: il Blocco dura un turno")
	# Uno slot avversario occupato non si blocca
	d = duel({"goal": 9})
	put(d, 0, 0, "37_RED").fixed_value = 50
	put(d, 1, 0, "01_RED")
	put(d, 1, 2, "01_RED")
	await battle(d)
	d._begin_turn()
	ok(d.blocked == [[1, 0], [1, 1]], "Ad Block: lo slot occupato resta com'e' %s" % [d.blocked])
	# Senza uno scontro resta in campo; Vaelor lo annulla e lo batte
	d = duel({"goal": 9})
	var alone := put(d, 0, 0, "37_RED")
	await battle(d)
	ok(d.sides[0].slots[0] == alone and d.next_blocked.is_empty(), "Ad Block su slot scoperto resta in campo")
	d = duel({"goal": 9})
	alone = put(d, 0, 0, "37_RED")
	alone.fixed_value = 50
	put(d, 1, 0, "32_BLUE")
	await battle(d)
	ok(alone in d.sides[0].removed and d.marker == -1 and d.next_blocked.is_empty(), "Ad Block contro Vaelor: perde e niente Blocco")
	ok(Card.new("37_RED", DB.cards()["37_RED"], 0).has_name(".EXE"), "Ad Block e' una carta .EXE")
	# Don Sbrocco: Vendetta alle carte del suo lato, lui compreso, non alle avversarie
	d = duel({"goal": 9})
	var don := put(d, 0, 2, "04_WHITE")
	put(d, 1, 2, "01_VOID")
	put(d, 0, 0, "01_RED")
	var foe := put(d, 1, 0, "01_RED")
	foe.fixed_value = 50
	put(d, 0, 1, "01_BLUE").fixed_value = 50
	a = put(d, 1, 1, "01_BLUE")
	await battle(d)
	ok(foe in d.sides[1].discard and a in d.sides[1].discard and d.marker == 1, "Don Sbrocco: Vendetta solo dal suo lato (%d)" % d.marker)
	ok(d.sides[0].slots[2] == don and d.sides[0].slots[1] != null, "Don Sbrocco: chi vince resta")
	d = duel({"goal": 9})
	don = put(d, 0, 0, "04_WHITE")
	don.fixed_value = 1
	foe = put(d, 1, 0, "01_WHITE")
	foe.fixed_value = 60
	await battle(d)
	ok(d.marker == 0 and d.winner == -2 and d.field().is_empty(), "Don Sbrocco: Vendetta anche per se', prima dell'effetto di chi vince")
	# Le Carte Vuoto fanno solo da scudo
	d = duel({"goal": 9})
	put(d, 0, 2, "04_WHITE")
	put(d, 0, 0, "01_VOID")
	foe = put(d, 1, 0, "01_RED")
	await battle(d)
	ok(d.sides[1].slots[0] == foe, "Don Sbrocco: niente Vendetta alle Vuoto")


## Risponde sempre con la stessa opzione e ricorda le domande.
class Fixed extends RefCounted:
	var k := 0
	var asked: Array = []
	func choose(_d, _p: int, req: Dictionary) -> int:
		asked.append(req.options.map(func(o): return o.label))
		return k


## Master K: scarta se' stesso e una carta avversaria che non ha di fronte.
func _master_k() -> void:
	for p in 2:
		for k in 3:
			var d := duel({"goal": 9})
			var who := Fixed.new()
			who.k = k
			d.agents[p] = who
			var me := put(d, p, 1, "37_GREEN")
			var front := put(d, 1 - p, 1, "01_RED")
			var foes := [put(d, 1 - p, 0, "19_BLUE"), put(d, 1 - p, 2, "01_VOID")]
			await d._reveal_phase()
			ok(who.asked.size() == 1 and who.asked[0].size() == 3 and not who.asked[0].any(func(l): return front.data.nome in l), "Master K: scelte %s" % [who.asked])
			ok(d.sides[1 - p].slots[1] == front and d.marker == 0, "Master K: quella di fronte resta, segnalino fermo")
			if k == 0:
				ok(d.sides[p].slots[1] == me and d.field(1 - p).size() == 3, "Master K: si puo' rifiutare")
			else:
				var gone = foes[k - 1]
				ok(me in d.sides[p].discard and d.sides[p].slots[1] == null, "Master K: va negli scarti")
				ok(gone in (d.sides[1 - p].used_voids if gone.is_void else d.sides[1 - p].discard) and d.field(1 - p).size() == 2, "Master K: scarta la carta scelta")
	# Solo quella di fronte: niente da scegliere. Vaelor lo annulla.
	for foe in ["01_RED", "32_BLUE"]:
		var d := duel({"goal": 9})
		var who := Fixed.new()
		who.k = 1
		d.agents[0] = who
		put(d, 0, 1, "37_GREEN")
		put(d, 1, 1, foe)
		if foe == "32_BLUE":
			put(d, 1, 0, "01_RED")
		await d._reveal_phase()
		ok(who.asked.is_empty() and d.field().size() == (3 if foe == "32_BLUE" else 2), "Master K contro %s: nessuna domanda" % foe)
	# L'IA lo usa quando conviene: qui perderebbe due scontri
	var d := duel({"goal": 9})
	put(d, 0, 0, "37_GREEN")
	put(d, 1, 1, "01_RED").fixed_value = 50
	put(d, 0, 1, "01_BLUE")
	put(d, 1, 0, "01_RED").fixed_value = 50
	await d._reveal_phase()
	ok(d.sides[1].slots[1] == null and d.sides[0].slots[0] == null, "Master K: l'IA lo usa")


## Carte Viola: le regole del colore con una finta (tolta alla fine), poi Pinzimonio Edulcorato.
func _purple() -> void:
	DB.cards()["99_PURPLE"] = {"nome": "Viola di prova", "colore": "PURPLE", "costo": 4, "valore": 5, "effetto": "", "note": "", "keywords": [], "rarita": "Comune"}
	var d := duel({"goal": 9})
	var v := put(d, 0, 0, "99_PURPLE", true)
	for id in ["01_BLUE", "01_RED", "01_GREEN", "01_WHITE"]:
		var x := put(d, 1, 0, id, true)
		ok(not d.has_advantage(v, x) and not d.has_advantage(x, v), "Viola contro %s: nessun vantaggio" % id)
	put(d, 0, 1, "36_RED", true)
	ok(d.colour(v) == "PURPLE" and d.colour(d.sides[0].slots[1]) == "WHITE", "le Viola non diventano Bianche")
	ok(not d.has_advantage(v, d.sides[1].slots[0]), "Viola senza vantaggio anche con le altre Bianche")
	d = duel({"goal": 9})
	v = put(d, 0, 0, "99_PURPLE", true)
	put(d, 0, 1, "02_BLUE", true)   # Lupo Feroce: -5 alla carta alla sua destra
	ok(d.value(v) == 5 and d.value(put(d, 0, 2, "99_PURPLE", true)) == 0, "le Viola sentono gli effetti che non riguardano i colori")
	d = duel({"goal": 9})
	var judas := put(d, 0, 0, "23_BLUE", true)
	put(d, 0, 1, "99_PURPLE", true)
	ok(d.value(judas) == 5, "le Viola non contano per chi conta i colori")
	var back := DB.code_to_deck(DB.deck_to_code("Viola", ["99_PURPLE", "99_PURPLE", "01_RED"]))
	ok(back.get("deck", []).count("99_PURPLE") == 2, "codice del mazzo con le Viola")
	DB.cards().erase("99_PURPLE")
	# Pinzimonio Edulcorato: Vendetta, e riceve i bonus dei Pinzimonio
	d = duel({"goal": 9})
	v = put(d, 0, 0, "01_PURPLE")
	var foe := put(d, 1, 0, "19_BLUE")
	put(d, 0, 1, "01_VOID")
	await battle(d)
	ok(v in d.sides[0].discard and foe in d.sides[1].discard and d.marker == 0, "Edulcorato: Vendetta")
	d = duel({"goal": 9})
	v = put(d, 0, 0, "01_PURPLE", true)
	put(d, 0, 1, "10_RED", true)
	var ultra := put(d, 0, 2, "16_RED", true)
	ok(d.value(v) == 6 and d.value(ultra) == 3 + 5 + 12, "Edulcorato conta come Pinzimonio: %d %d" % [d.value(v), d.value(ultra)])


## Le altre Viola: Adgjar, Lupa Effimera, Ispettore Goblin, Cuoco e CronJob.
func _purple_cards() -> void:
	# Adgjar: protegge solo le adiacenti, che pero' danno ancora il loro vantaggio
	var d := duel({"goal": 9})
	var adg := put(d, 0, 1, "02_PURPLE", true)
	var red := put(d, 0, 0, "08_RED", true)
	var blue := put(d, 1, 0, "08_BLUE", true)
	ok(not d.has_advantage(blue, red) and d.value(blue, red) == 3, "Adgjar: niente vantaggio contro l'adiacente")
	var white := put(d, 1, 0, "01_WHITE", true)
	ok(not d.has_advantage(white, red), "Adgjar: nemmeno le Bianche")
	var green := put(d, 1, 0, "01_GREEN", true)
	ok(d.has_advantage(red, green), "Adgjar: l'adiacente tiene il proprio vantaggio")
	blue = put(d, 1, 0, "08_BLUE", true)
	put(d, 1, 1, "32_BLUE", true)
	ok(d.has_advantage(blue, red), "Adgjar annullato da Vaelor")
	put(d, 1, 1, "01_VOID", true)
	d.sides[0].slots[1] = null
	d.sides[0].slots[2] = adg
	ok(d.has_advantage(blue, red), "Adgjar: chi non e' accanto non e' protetto")
	# Lupa: se perde riprende un Lupo, non un'altra carta; esce dalla partita
	for k in 2:
		d = duel({"goal": 9})
		var who := Fixed.new()
		who.k = k
		d.agents[0] = who
		var lupa := put(d, 0, 0, "03_PURPLE")
		put(d, 1, 0, "19_BLUE")
		var wolf := Card.new("13_BLUE", DB.cards()["13_BLUE"], 0)
		var other := Card.new("01_RED", DB.cards()["01_RED"], 0)
		d.sides[0].discard.append_array([other, wolf])
		await battle(d)
		ok(who.asked.size() == 1 and who.asked[0].size() == 2, "Lupa: solo i Lupi %s" % [who.asked])
		ok(lupa in d.sides[0].removed and other in d.sides[0].discard, "Lupa: esce dalla partita")
		ok((wolf in d.sides[0].hand) != (wolf in d.sides[0].discard), "Lupa: il Lupo sta in un posto solo")
	d = duel({"goal": 9})
	put(d, 0, 0, "03_PURPLE")
	put(d, 1, 0, "19_BLUE")
	d.sides[0].discard.append(Card.new("13_BLUE", DB.cards()["13_BLUE"], 0))
	await battle(d)
	ok(d.sides[0].hand.size() == 1 and d.marker == -1, "Lupa: l'IA riprende il Lupo")
	d = duel({"goal": 9})
	put(d, 0, 0, "03_PURPLE")
	put(d, 1, 0, "01_BLUE")
	d.sides[0].discard.append(Card.new("13_BLUE", DB.cards()["13_BLUE"], 0))
	await battle(d)
	ok(d.sides[0].hand.is_empty() and d.sides[0].slots[0] != null, "Lupa: se vince resta e non riprende niente")
	# Conta come Lupo: riceve il bonus di Ulfur
	d = duel({"goal": 9})
	put(d, 0, 0, "03_BLUE").fixed_value = 1
	put(d, 1, 0, "19_BLUE")
	var she := put(d, 0, 2, "03_PURPLE")
	put(d, 1, 2, "01_VOID")
	await battle(d)
	ok(she.has_name("Lupo") and not she.has_name("Goblin") and d.value(she) == 9, "Lupa: conta come Lupo, vale %d" % d.value(she))
	# Ispettore: almeno 6 di base ai Goblin accanto, i bonus si sommano dopo
	d = duel({"goal": 9})
	var isp := put(d, 0, 1, "04_PURPLE", true)
	var weak := put(d, 0, 0, "11_GREEN", true)
	var strong := put(d, 0, 2, "14_GREEN", true)
	ok(d.value(weak) == 6 and d.value(strong) == 8 and d.value(isp) == 3, "Ispettore: %d %d %d" % [d.value(weak), d.value(strong), d.value(isp)])
	weak.bonus = 2
	ok(d.value(weak) == 8, "Ispettore: i bonus si aggiungono al 6")
	var soldier := put(d, 0, 0, "07_RED", true)
	ok(d.value(soldier) == 8, "Ispettore col Soldato Goblin: 6 + 2")
	ok(d.value(put(d, 0, 0, "01_RED", true)) == DB.cards()["01_RED"].valore, "Ispettore: solo i Goblin")
	put(d, 0, 0, "11_GREEN", true)
	d.sides[0].slots[1] = null
	ok(d.value(d.sides[0].slots[0]) == 2, "Ispettore: finisce quando lascia il campo")
	# Cuoco: +3 agli altri Atelassyan, ovunque dal suo lato
	d = duel({"goal": 9})
	var cook := put(d, 0, 0, "05_PURPLE", true)
	var king := put(d, 0, 2, "14_BLUE", true)
	var foe := put(d, 1, 2, "14_BLUE", true)
	ok(d.value(cook) == 4 and d.value(king) == 11 and d.value(foe) == 8, "Cuoco: +3 agli altri")
	ok(d.value(put(d, 0, 1, "05_PURPLE", true)) == 7 and d.value(cook) == 7 and d.value(king) == 14, "due Cuochi si aiutano")
	# Bughunter: Supremazia a chi costa piu' di quanto vale, lui compreso; contano i numeri stampati
	d = duel({"goal": 9})
	var bug := put(d, 0, 1, "07_PURPLE", true)
	var judas := put(d, 0, 0, "23_BLUE", true)
	judas.bonus = 50
	var plain := put(d, 0, 2, "19_BLUE", true)
	for i in 3:
		put(d, 1, i, "01_RED", true).fixed_value = 90
	ok(d.compare(bug, d.facing(bug)) == 1 and d.compare(judas, d.facing(judas)) == 1, "Bughunter: Supremazia a se' stesso e a Judas, anche col bonus")
	ok(d.compare(plain, d.facing(plain)) == -1, "Bughunter: non a chi vale piu' del costo")
	put(d, 1, 0, "23_BLUE", true).fixed_value = 90
	ok(d.compare(judas, d.facing(judas)) == 1, "Bughunter: non aiuta le carte avversarie")
	ok(d.compare(put(d, 0, 2, "01_VOID", true), d.facing(plain) if d.facing(plain) != null else d.sides[1].slots[2]) == -1, "Bughunter: non alle Carte Vuoto")
	put(d, 1, 1, "32_BLUE", true)
	ok(d.compare(judas, d.facing(judas)) == -1, "Vaelor annulla Bughunter")
	d.sides[0].slots[1] = null
	ok(d.compare(judas, d.facing(judas)) == -1, "Bughunter: solo finche' e' in campo")
	# CronJob: turni pari
	d = duel({"goal": 9})
	var cron := put(d, 0, 0, "06_PURPLE", true)
	for turn in [1, 2, 3, 4]:
		d.turn = turn
		ok(d.value(cron) == (7 if turn % 2 == 0 else 3), "CronJob al turno %d" % turn)
	var copy := Duel.new([], [], {}, 1)
	P.Mirror.new(copy).apply(P.decode(P.encode(P.View.new(d, 0).snapshot())))
	ok(copy.value(copy.sides[0].slots[0]) == 7, "CronJob visto dal client online")


## Carte Nere: il colore, e il Mietitore.
func _black() -> void:
	# Con una Nera in campo nessun vantaggio, da nessun lato, e chi conta i colori non trova niente
	var d := duel({"goal": 9})
	var red := put(d, 0, 0, "08_RED", true)
	var blue := put(d, 1, 0, "08_BLUE", true)
	var judas := put(d, 0, 2, "23_BLUE", true)
	ok(d.has_advantage(blue, red) and d.value(judas) == 15, "senza Nere i colori contano")
	var reaper := put(d, 1, 1, "01_BLACK")
	ok(d.has_advantage(blue, red), "una Nera coperta non conta")
	reaper.face_up = true
	ok(not d.has_advantage(blue, red) and d.value(judas) == 5, "Nera: niente vantaggi e niente colori da contare")
	var white := put(d, 1, 2, "01_WHITE", true)
	ok(not d.has_advantage(white, judas) and not d.has_advantage(white, reaper), "Nera: nemmeno le Bianche")
	d.blue_supremacy = true
	ok(d.compare(judas, white) == -1, "Nera: spegne anche la Supremazia alle Blu")
	d.blue_supremacy = false
	put(d, 0, 1, "32_BLUE", true)
	ok(not d.has_advantage(blue, red), "Vaelor non annulla la regola del colore")
	d.sides[1].slots[1] = null
	ok(d.has_advantage(blue, red), "tolta la Nera tornano i vantaggi")
	var back := DB.code_to_deck(DB.deck_to_code("Nero", ["01_BLACK", "01_BLUE", "01_BLUE"]))
	ok(back.get("deck", []).count("01_BLACK") == 1 and back.deck.count("01_BLUE") == 2, "codice: Nera e Blu non si confondono %s" % [back])
	ok(DB.over_limit(["01_BLACK", "01_BLACK"]) != "", "una sola copia per ogni Nera")
	# Rivelazione: tutte le altre fuori dalla partita, poi puo' eliminare solo se' stesso
	for p in 2:
		d = duel({"goal": 9})
		var who := Fixed.new()
		d.agents[p] = who
		reaper = put(d, p, 1, "01_BLACK")
		var mine := put(d, p, 0, "01_RED", true)
		var foe := put(d, 1 - p, 1, "19_BLUE")
		var shield := put(d, 1 - p, 2, "01_VOID")
		await d._reveal_phase()
		ok(mine in d.sides[p].removed and foe in d.sides[1 - p].removed and shield in d.sides[1 - p].removed and d.field() == [reaper], "Mietitore: elimina tutte le altre")
		ok(who.asked.size() == 1 and who.asked[0].size() == 2 and d.marker == 0, "Mietitore: scelte %s" % [who.asked])
	# Turni dopo: -3 all'inizio, e una propria carta per un passo. Le Vuoto no.
	for k in 3:
		d = duel({"goal": 9})
		var who := Fixed.new()
		who.k = k
		d.agents[0] = who
		reaper = put(d, 0, 0, "01_BLACK", true)
		put(d, 0, 1, "01_VOID")
		var gift := put(d, 0, 2, "01_RED")
		await d._reveal_phase()
		ok(who.asked.size() == 1 and who.asked[0].size() == 3, "Mietitore: niente Vuoto tra le scelte %s" % [who.asked])
		ok(d.marker == (0 if k == 0 else 1), "Mietitore: passo %d con la scelta %d" % [d.marker, k])
		ok((reaper in d.sides[0].removed) == (k == 1) and (gift in d.sides[0].removed) == (k == 2), "Mietitore: eliminata la carta scelta %d" % k)
	d = duel({"goal": 9})
	reaper = put(d, 0, 0, "01_BLACK", true)
	for want in [12, 9, 6, 3]:
		await Effects.wear_out(d)
		ok(d.value(reaper) == want, "Mietitore: vale %d invece di %d" % [d.value(reaper), want])
	await Effects.wear_out(d)
	ok(reaper in d.sides[0].removed and d.slot_free(0, 0), "Mietitore: a 0 esce dalla partita")
	# Vince la partita se il passo basta, e l'IA lo sa
	d = duel({"goal": 3})
	d.marker = -2
	put(d, 1, 0, "01_BLACK", true)
	put(d, 1, 2, "01_RED", true)
	await d._reveal_phase()
	ok(d.winner == 1, "Mietitore: l'IA chiude la partita")
	# Vaelor di fronte: niente passo e niente calo
	d = duel({"goal": 9})
	reaper = put(d, 0, 0, "01_BLACK", true)
	put(d, 1, 0, "32_BLUE", true)
	put(d, 0, 1, "01_RED", true)
	await d._reveal_phase()
	await Effects.wear_out(d)
	ok(d.marker == 0 and reaper.bonus == 0, "Vaelor annulla il Mietitore")


## Compagna di morte, Zjerdonich, Snatcher, Vakoou.
func _black_cards() -> void:
	for p in 2:
		# Compagna di morte: consuma tutto meno uno, e l'avversario poi lo recupera
		var d := duel({"goal": 9})
		var bride := put(d, p, 0, "02_BLACK")
		d.sides[1 - p].avail = 8
		d.sides[1 - p].spent = 2
		await d._reveal_phase()
		ok(d.value(bride) == 7 and d.sides[1 - p].avail == 1 and d.sides[1 - p].spent == 9, "Compagna: vale %d" % d.value(bride))
		await d._reveal_phase()
		ok(d.value(bride) == 7, "Compagna: solo quando si rivela")
		# Zjerdonich: ogni sconfitta dei due lati, Vuoto comprese, pareggi e turni dopo
		d = duel({"goal": 9})
		var z := put(d, p, 0, "03_BLACK")
		put(d, 1 - p, 0, "01_RED")
		put(d, p, 1, "01_VOID")
		put(d, 1 - p, 1, "19_BLUE")
		put(d, p, 2, "01_BLUE")
		put(d, 1 - p, 2, "01_BLUE")
		await battle(d)
		ok(d.value(z) == 26, "Zjerdonich: 4 sconfitte, vale %d" % d.value(z))
		put(d, 1 - p, 0, "01_VOID")
		await battle(d)
		ok(d.value(z) == 25, "Zjerdonich: continua nei turni dopo, vale %d" % d.value(z))
		# Snatcher: k=0 niente, k=1 annulla lo scontro ed elimina la propria carta
		for k in 2:
			d = duel({"goal": 9})
			var who := Fixed.new()
			who.k = k
			d.agents[p] = who
			var thief := put(d, p, 0, "04_BLACK")
			var foe := put(d, 1 - p, 0, "19_BLUE")
			put(d, 1 - p, 1, "01_VOID")
			await battle(d)
			ok(who.asked[0].size() == 2, "Snatcher: solo gli scontri veri %s" % [who.asked])
			ok(d.marker == (0 if k == 1 else (-1 if p == 0 else 1)), "Snatcher: segnalino %d con %d" % [d.marker, k])
			ok((thief in d.sides[p].removed) == (k == 1) and (thief in d.sides[p].discard) == (k == 0) and d.sides[1 - p].slots[0] == foe, "Snatcher: elimina se' stesso solo se scelto")
			d._begin_turn()
			ok(d.cancelled.is_empty(), "Snatcher: lo scontro torna nel turno dopo")
		# L'IA annulla lo scontro che perderebbe e tiene la carta
		d = duel({"goal": 9})
		var kept := put(d, p, 2, "04_BLACK")
		put(d, 1 - p, 2, "19_BLUE")
		await battle(d)
		ok(d.marker == 0 and d.sides[p].slots[2] == kept, "Snatcher: l'IA si salva")
	# Vakoou: niente effetti, da nessun lato
	var d := duel({"goal": 9})
	var v := put(d, 0, 0, "05_BLACK")
	var vaelor := put(d, 1, 0, "32_BLUE", true)
	var vyx := put(d, 1, 1, "36_BLUE")
	var copy := put(d, 0, 1, "04_GREEN")
	put(d, 0, 2, "03_WHITE", true)
	await d._reveal_phase()
	ok(d.marker == 0 and not d.active(vyx), "Vakoou: Vyxion non avanza")
	ok(d.active(v) and d.value(v) == 8 and not d.silenced(v), "Vakoou: nemmeno Vaelor lo annulla, vale %d" % d.value(v))
	ok(copy.copied_id == "" and d.value(copy) == copy.data.valore, "Vakoou: il Bastardo non copia e la Bianca non aiuta")
	ok(d.value(vaelor) == vaelor.data.valore, "Vakoou: i Valori stampati restano")
	d.sides[0].slots[0] = null
	ok(d.active(vyx) and d.value(copy) == copy.data.valore + 10, "tolto Vakoou gli effetti tornano")
	d = duel({"goal": 9})
	put(d, 0, 0, "05_BLACK", true)
	var butcher := put(d, 0, 1, "25_RED")
	var agent := Fixed.new()
	d.agents[0] = agent
	await Effects.on_pay(d, 0, butcher)
	ok(agent.asked.is_empty(), "Vakoou: niente Token extra da pagare")
	var ven := put(d, 1, 0, "01_RED", true)
	ven.data = ven.data.duplicate()
	ven.data.keywords = ["Vendetta"]
	ok(not Effects.revenge(d, ven, d.sides[0].slots[0]), "Vakoou: annulla la Vendetta")
	var story := preload("res://core/story.gd")
	ok(["01", "02", "03", "04", "05"].all(func(n): return story.rarity(n + "_BLACK") == "Segreta"), "Storia: le Nere sono Segrete")


## Goblin Franchino e Goblin Francone, e Rodolfo con 10 Token.
func _franchino() -> void:
	for p in 2:
		var d := duel({"goal": 9})
		var small := put(d, p, 0, "08_PURPLE", true)
		var big := put(d, 1 - p, 0, "19_BLUE", true)
		ok(not Effects.supremacy(d, small, big), "Franchino: da solo niente Supremazia")
		var other := put(d, p, 1, "01_VOID", true)
		ok(not Effects.supremacy(d, small, big), "Franchino: le Vuoto non contano")
		other = put(d, p, 1, "08_RED", true)
		ok(Effects.supremacy(d, small, big) and signi(d.compare(small, big)) == 1, "Franchino: con un 3 accanto batte tutto")
		put(d, p, 2, "03_GREEN", true)
		ok(d.value(other) == 6 and Effects.supremacy(d, small, big), "Franchino: il Consiglio vale 1")
		d.sides[p].slots[2] = null
		other.bonus = 1
		ok(not Effects.supremacy(d, small, big), "Franchino: conta il Valore di adesso")
		put(d, 1 - p, 2, "08_RED", true)
		ok(not Effects.supremacy(d, small, big), "Franchino: le carte avversarie non contano")
		other.bonus = 0
		put(d, 1 - p, 0, "32_BLUE", true)
		ok(not Effects.supremacy(d, small, d.sides[1 - p].slots[0]), "Franchino: Vaelor lo annulla")
		# Francone sopra Franchino
		d = duel({"goal": 9})
		small = put(d, p, 1, "08_PURPLE")
		var huge := Card.new("09_PURPLE", DB.cards()["09_PURPLE"], p)
		d.sides[p].hand = [huge]
		ok(not d.can_play(p, huge, 1) and d.cheapest(p, huge) == 31, "Francone: non sopra un Franchino coperto")
		small.face_up = true
		ok(d.can_play(p, huge, 1) and not d.can_play(p, huge, 0) and d.price(p, huge, 1) == 5 and d.price(p, huge, 0) == 31, "Francone: 5 sopra Franchino, 31 altrove")
		ok(d.legal_plays(p).size() == 1, "Francone: una sola mossa")
		put(d, p, 0, "05_BLACK", true)
		ok(not d.can_play(p, huge, 1), "Francone: Vakoou annulla lo sconto")
		d.sides[p].slots[0] = null
		d.sides[p].avail = 4
		ok(not d.can_play(p, huge, 1), "Francone: servono 5 Token")
		d.sides[p].avail = 10
		await d._placement_phase()
		ok(d.sides[p].slots[1] == huge and small in d.sides[p].discard and d.sides[p].avail == 5 and d.sides[p].spent == 5 and not huge.face_up, "Francone: prende il posto, e l'IA lo sa fare")
		d.sides[p].avail = 40
		var second := Card.new("09_PURPLE", DB.cards()["09_PURPLE"], p)
		d.sides[p].hand = [second]
		ok(d.can_play(p, second, 0) and not d.can_play(p, second, 1), "Francone: con 31 Token anche in uno slot libero")
	# Rodolfo
	for have in [[20, 10], [6, 0]]:
		var d := duel({"goal": 9})
		var rod := put(d, 0, 0, "30_RED")
		d.sides[0].avail = have[0]
		await Effects.on_pay(d, 0, rod)
		ok(d.sides[0].avail == have[1], "Rodolfo: con %d ne restano %d" % [have[0], d.sides[0].avail])


func _run() -> void:
	await _run_tools()
	await _expansion()
	await _master_k()
	await _purple()
	await _purple_cards()
	await _black()
	await _black_cards()
	await _franchino()
	await _butcher()
	var d := duel({"goal": 9})
	# Colori
	var a := put(d, 0, 0, "08_BLUE", true)
	var b := put(d, 1, 0, "08_RED", true)
	ok(d.value(a, b) == 6 and d.value(b, a) == 3, "Blu>Rosso somma il costo")
	d.rules.advantage = "doppio"
	a = put(d, 0, 0, "13_BLUE", true)
	ok(d.value(a, b) == 14, "variante valore doppio")
	# Vittoria, vincitrice in campo, segnalino
	d = duel({"goal": 9})
	a = put(d, 0, 0, "19_BLUE")
	b = put(d, 1, 0, "01_BLUE")
	await battle(d)
	ok(d.marker == 1 and d.sides[0].slots[0] == a and b in d.sides[1].discard, "scontro base")
	# Pareggio
	d = duel({"goal": 9})
	put(d, 0, 1, "01_BLUE")
	put(d, 1, 1, "01_BLUE")
	await battle(d)
	ok(d.marker == 0 and d.field().is_empty(), "pareggio scarta entrambe")
	# Vuoto
	d = duel({"goal": 9})
	put(d, 0, 1, "19_BLUE")
	put(d, 1, 1, "01_VOID")
	await battle(d)
	ok(d.marker == 0 and d.sides[1].used_voids.size() == 1, "Vuoto fa da scudo")
	# Slot scoperto
	d = duel({"goal": 9})
	put(d, 1, 1, "01_BLUE")
	await battle(d)
	ok(d.marker == -1, "slot scoperto colpito")
	d = duel({"goal": 9, "open_slot_hits": false})
	put(d, 1, 1, "01_BLUE")
	await battle(d)
	ok(d.marker == 0, "slot scoperto disattivato")
	# Vendetta
	d = duel({"goal": 9})
	put(d, 0, 0, "24_GREEN")
	put(d, 1, 0, "19_BLUE")
	put(d, 0, 1, "01_VOID")
	await battle(d)
	ok(d.value(Card.new("24_GREEN", DB.cards()["24_GREEN"], 0)) == 6, "Grumsh base")
	d = duel({"goal": 9})
	put(d, 0, 0, "24_GREEN")
	put(d, 1, 0, "28_GREEN")
	await battle(d)
	ok(d.marker == 0 and d.field().is_empty(), "Vendetta: entrambe scartate, segnalino fermo")
	# Vaelor
	d = duel({"goal": 9})
	a = put(d, 0, 0, "32_BLUE", true)
	b = put(d, 1, 0, "23_BLUE", true)
	ok(d.value(b, a) == 5, "Vaelor annulla Judas")
	# Destra e sinistra dipendono dal lato
	d = duel({"goal": 9})
	put(d, 0, 1, "02_BLUE", true)
	ok(d.value(put(d, 0, 2, "19_BLUE", true)) == 5 and d.value(put(d, 0, 0, "19_BLUE", true)) == 10, "Lupo Feroce, lato 0")
	put(d, 1, 1, "02_BLUE", true)
	ok(d.value(put(d, 1, 0, "19_BLUE", true)) == 5 and d.value(put(d, 1, 2, "19_BLUE", true)) == 10, "Lupo Feroce, lato 1")
	# Supremazia
	d = duel({"goal": 9})
	a = put(d, 0, 0, "02_GREEN", true)
	b = put(d, 0, 1, "11_GREEN", true)
	ok(d.compare(b, put(d, 1, 1, "28_GREEN", true)) == 1, "Ridente Capo da' Supremazia a destra")
	ok(d.compare(put(d, 0, 2, "27_GREEN", true), put(d, 1, 2, "27_BLUE", true)) == 1, "Kost contro Terrore")
	# Kida
	d = duel()
	ok(d.compare(put(d, 0, 0, "26_RED", true), put(d, 1, 0, "14_RED", true)) == 1, "Kida batte chi e' piu' forte")
	ok(d.compare(d.sides[0].slots[0], put(d, 1, 0, "09_RED", true)) == -1, "Kida perde contro i piu' deboli")
	# Judas, Panthamimius, Pinzimonio
	d = duel()
	a = put(d, 0, 0, "23_BLUE", true)
	put(d, 0, 1, "01_BLUE", true)
	put(d, 1, 1, "01_GREEN", true)
	ok(d.value(a) == 25, "Judas +10 per Blu e Verdi")
	put(d, 0, 2, "36_RED", true)
	ok(d.colour(a) == "WHITE" and d.value(a) == 15, "Panthamimius rende Bianche")
	d = duel()
	a = put(d, 0, 0, "16_RED", true)
	put(d, 0, 1, "10_RED", true)
	ok(d.value(a) == 3 + 8 + 5, "Pinzimonio")
	# Costi
	d = duel()
	put(d, 0, 0, "33_BLUE", true)
	ok(d.cost_of(0, Card.new("35_BLUE", DB.cards()["35_BLUE"], 0)) == 6, "Wulfred a 6 con l'Archilich")
	d.sides[0].half_cost = true
	ok(d.cost_of(0, Card.new("12_RED", DB.cards()["12_RED"], 0)) == 2, "Nobile Verde dimezza")
	# Token
	d = duel()
	d.pay(0, 10)
	await d._draw_phase(0)
	ok(d.sides[0].avail == 10 and d.sides[0].spent == 0, "recupero a zero")
	d.pay(0, 4)
	await d._draw_phase(0)
	ok(d.sides[0].avail == 6, "nessun recupero parziale")
	d.sides[0].rested = true
	await d._draw_phase(0)
	ok(d.sides[0].avail == 10, "recupero per riposo")
	# Guntrox, Effimera
	d = duel({"goal": 9})
	a = put(d, 0, 0, "04_BLUE")
	put(d, 1, 0, "19_BLUE")
	await battle(d)
	ok(d.sides[0].avail == 12 and d.sides[1].avail == 8 and a in d.sides[0].removed, "Guntrox ruba e sparisce")
	# Mazzi di base: giocabili anche online, senza carte sparite
	for n in DB.builtin_decks():
		var deck: Array = DB.builtin_decks()[n]
		ok(deck.size() >= 25 and deck.size() <= 60 and DB.over_limit(deck) == "" and deck.all(func(id): return DB.cards().has(id)), "mazzo di base: " + n)
	# Piparguta: [Vuoto nella pila, usate] prima e dopo
	for k in [[5, 0, 5, 0], [3, 2, 5, 0], [1, 4, 4, 1], [0, 5, 3, 2], [2, 1, 3, 0]]:
		d = duel({"goal": 9})
		for i in 5 - k[0]:
			var x: Card = d.sides[0].voids.pop_back()
			(d.sides[0].used_voids if i < k[1] else d.sides[0].hand).append(x)
		put(d, 0, 1, "04_RED")
		await d._reveal_phase()
		ok(d.sides[0].voids.size() == k[2] and d.sides[0].used_voids.size() == k[3], "Piparguta con %d nella pila e %d usate" % [k[0], k[1]])
	# Maestro
	d = duel({"goal": 9})
	a = put(d, 0, 0, "23_GREEN")
	put(d, 1, 0, "12_GREEN")
	await battle(d)
	ok(a.under.size() == 1 and d.value(a) == 9, "Il Maestro accumula")
	# Olam, Vyxion, President, Totem, Centauro
	d = duel({"goal": 9})
	put(d, 0, 0, "01_WHITE")
	put(d, 1, 0, "12_GREEN")
	await battle(d)
	ok(d.winner == 0, "Olam'Akhel vince la partita")
	d = duel({"goal": 9})
	put(d, 1, 0, "36_BLUE")
	put(d, 0, 0, "01_VOID")
	await battle(d)
	ok(d.marker == -1, "Vyxion avanza di 1")
	d = duel({"goal": 9})
	put(d, 0, 0, "26_BLUE")
	b = put(d, 1, 0, "12_GREEN")
	await battle(d)
	ok(b in d.sides[1].removed and d.marker == 0, "Mr. President rimuove e non colpisce")
	d = duel({"goal": 9})
	put(d, 0, 0, "10_BLUE")
	for i in 3:
		put(d, 1, i, "12_GREEN")
	await battle(d)
	ok(d.marker == 3 and d.field().is_empty(), "Canocchiacentauro contro tre")
	# Meelena non rischia nulla quando sostituisce
	d = duel({"goal": 9})
	put(d, 0, 0, "09_RED")
	a = put(d, 0, 1, "33_RED")
	put(d, 1, 0, "12_RED")
	put(d, 1, 1, "01_VOID")
	await battle(d)
	ok(d.marker == 1 and d.sides[0].slots[0] != null, "Meelena sostituisce")
	# Due Meelena: nel proprio slot ognuna combatte da se', non si coprono a vicenda all'infinito
	d = duel({"goal": 9})
	put(d, 0, 0, "14_BLUE")
	put(d, 0, 1, "14_BLUE")
	a = put(d, 1, 0, "33_RED")
	b = put(d, 1, 1, "33_RED")
	await battle(d)
	ok(d.marker == 2 and a in d.sides[1].discard and b in d.sides[1].discard, "due Meelena non si sostituiscono tra loro: %d" % d.marker)
	# Sostituisce un'altra carta e poi combatte comunque il suo scontro
	d = duel({"goal": 9})
	put(d, 0, 0, "12_GREEN")
	put(d, 0, 1, "14_BLUE")
	put(d, 1, 0, "01_VOID")
	a = put(d, 1, 1, "33_RED")
	await battle(d)
	ok(a.owner == 1 and a in d.sides[1].discard, "dopo aver sostituito combatte anche nel suo slot")
	# Scambio di lato: la carta torna al proprietario
	d = duel({"goal": 9})
	put(d, 0, 0, "17_RED")
	put(d, 0, 1, "01_VOID")
	b = put(d, 1, 1, "28_GREEN")
	await battle(d)
	ok(d.side_of(b) == 0 and b.owner == 1, "Canguro ruba la carta")
	# Delfino: riordina il lato scelto, rispettando il Blocco
	d = duel({"goal": 9})
	a = put(d, 0, 0, "06_BLUE", true)
	put(d, 1, 0, "28_GREEN", true)
	b = put(d, 1, 1, "09_RED", true)
	var orders: Array = Duel.Effects._orders(d, 0, 1)
	ok(orders.size() == 6 and orders[0].slots == d.sides[1].slots, "sei ordini, il primo e' l'attuale")
	d.blocked = [[1, 2]]
	ok(Duel.Effects._orders(d, 0, 1).all(func(o): return o.slots[2] == null), "nessuna carta in uno slot bloccato")
	d.blocked = []
	await Duel.Effects._dolphin(d, 0, a)
	ok(d.sides[1].slots[0] == b, "l'IA mette Pinzimonio davanti al Delfino")
	# Passo crescente
	d = duel({"goal": 9})
	var steps := []
	for t in [1, 10, 11, 20, 21]:
		d.turn = t
		steps.append(d.step_value())
	ok(steps == [1, 1, 2, 2, 3], "passo +1 ogni 10 turni")
	d.turn = 11
	await d.move_marker(1, 1)
	ok(d.marker == -2, "al turno 11 il segnalino si muove di 2")
	d.rules.escalate = 0
	ok(d.step_value() == 1, "aumento disattivato")
	# Blocco
	d = duel()
	d.next_blocked = [[1, 0]]
	d._begin_turn()
	ok(not d.slot_free(1, 0) and d.slot_free(0, 0), "Blocco")

## Partite casuali con tutte le carte: nessuna carta o Token deve apparire o sparire.
func _fuzz(from: int, to: int) -> void:
	var ids: Array = DB.cards().keys().filter(func(k): return not k.ends_with("VOID"))
	var seen := {}
	for g in range(from, to):
		var r := RandomNumberGenerator.new()
		r.seed = g
		var decks := [[], []]
		for p in 2:
			for i in 25:
				decks[p].append(ids[r.randi() % ids.size()])
		var d := Duel.new(decks[0], decks[1], {"tokens": 30, "goal": 6, "max_turns": 25}, g)
		d.agents = [AI.new(g % 2 == 0), AI.new(g % 3 == 0)]
		while not d.over():
			await d.play_turn()
			for c in d.field():
				seen[c.id] = true
			var n := 0
			for s in d.sides:
				for pile in [s.deck, s.hand, s.discard, s.removed, s.voids, s.used_voids]:
					n += pile.size()
				for c in s.slots:
					if c != null:
						n += 1 + c.under.size()
				if s.avail < 0 or s.spent < 0:
					ok(false, "Token negativi, partita %d" % g)
					return
			if n != 60:
				ok(false, "carte in gioco %d invece di 60, partita %d turno %d" % [n, g, d.turn])
				return
	ok(true, "fuzz")
	print("Fuzz: partite %d-%d, %d carte diverse viste in campo a fine turno" % [from, to - 1, seen.size()])
