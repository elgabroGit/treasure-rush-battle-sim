## Controlli automatici della modalita' debug: cerca errori nel duello in corso, nei dati delle carte
## e in partite casuali tra IA. Non cambia mai nulla.
extends RefCounted

const Duel := preload("res://core/duel.gd")
const DB := preload("res://core/card_db.gd")
const AI := preload("res://core/ai_agent.gd")
const Effects := preload("res://core/effects.gd")

const KEYWORDS := ["Adiacente", "Effimera", "Supremazia", "Blocco", "Vendetta"]
## Momenti in cui il tavolo e' in ordine. Durante una scelta una carta puo' essere "in mano all'effetto".
const MOMENTS := ["turn", "recover", "draw", "place", "reveal", "summon", "state", "cleanup", "end"]


## Quante carte e quanti Token ci sono in tutto: durante il duello le carte non cambiano, i Token non crescono.
static func totals(d) -> Dictionary:
	var cards := 0
	var tokens := 0
	for s in d.sides:
		tokens += s.avail + s.spent
		for pile in [s.deck, s.hand, s.discard, s.removed, s.voids, s.used_voids, s.slots]:
			for c in pile:
				if c != null:
					cards += 1 + c.under.size()
	return {"cards": cards, "tokens": tokens}


## Errori del duello in questo momento. "want" sono i totali attesi.
static func duel_errors(d, want: Dictionary, moment := "") -> Array:
	var out: Array = []
	var now := totals(d)
	if now.cards != want.cards:
		out.append("carte in gioco %d invece di %d" % [now.cards, want.cards])
	if now.tokens > want.tokens:
		out.append("Token in gioco %d, dovrebbero essere al massimo %d" % [now.tokens, want.tokens])
	var seen := {}
	for p in 2:
		var s = d.sides[p]
		if s.avail < 0 or s.spent < 0:
			out.append("Token negativi per il giocatore %d" % p)
		for pile in [s.deck, s.hand, s.discard, s.removed, s.voids, s.used_voids]:
			for c in pile:
				_once(seen, c, out)
				if c.owner != p:
					out.append("%s e' nella pila del giocatore sbagliato" % c.data.nome)
				if c.face_up or c.defeated or c.bonus != 0:
					out.append("%s ha lasciato il campo senza azzerarsi" % c.data.nome)
		for c in s.slots:
			if c == null:
				continue
			_once(seen, c, out)
			for u in c.under:
				_once(seen, u, out)
			if c.face_up and d.value(c) < 0:
				out.append("%s ha un Valore negativo" % c.data.nome)
			if moment == "cleanup" and (c.defeated or c.as_void):
				out.append("%s e' rimasta sconfitta o Vuoto a fine turno" % c.data.nome)
	if absi(d.marker) > int(d.rules.goal):
		out.append("segnalino oltre il traguardo")
	if absi(d.marker) == int(d.rules.goal) and d.winner == -2:
		out.append("segnalino al traguardo ma nessun vincitore")
	return out


static func _once(seen: Dictionary, c, out: Array) -> void:
	if seen.has(c):
		out.append("%s e' in due posti" % c.data.nome)
	seen[c] = true


## Dati delle carte: "errors" sono sbagli, "notes" cose da guardare.
static func card_report() -> Dictionary:
	var errors: Array = []
	var notes: Array = []
	var all := DB.cards()
	var names := {}
	var dear := 0
	# Nel gioco esportato il testo del codice non c'e': questo controllo vale solo nell'editor.
	var code: String = (Effects as GDScript).source_code
	for id in all:
		var c: Dictionary = all[id]
		var missing: Array = ["nome", "colore", "costo", "valore", "effetto", "keywords", "rarita", "note"].filter(func(k): return not c.has(k))
		if not missing.is_empty():
			errors.append("%s: mancano i dati %s" % [id, ", ".join(missing)])
			continue
		for folder in ["cards", "cards_small"]:
			if not ResourceLoader.exists("res://assets/%s/%s.webp" % [folder, id]):
				errors.append("%s: manca l'immagine in %s" % [c.nome, folder])
		if c.colore == "VOID":
			continue
		if names.has(c.nome):
			errors.append("%s: nome usato da due carte" % c.nome)
		names[c.nome] = true
		if c.costo < 0 or c.valore < 0:
			errors.append("%s: costo o Valore negativo" % c.nome)
		if String(c.effetto).strip_edges() == "":
			errors.append("%s: testo vuoto" % c.nome)
		for pair in ["[]", "()", "{}"]:
			if String(c.effetto).count(pair[0]) != String(c.effetto).count(pair[1]):
				errors.append("%s: parentesi %s non chiusa bene nel testo" % [c.nome, pair])
		for k in c.keywords:
			if not k in KEYWORDS:
				errors.append("%s: parola chiave sconosciuta \"%s\"" % [c.nome, k])
		if c.costo > int(Duel.DEFAULT_RULES.tokens):
			dear += 1
		if code != "" and not c.rarita.begins_with("Comune") and c.keywords.is_empty() and not code.contains("\"%s\"" % id):
			notes.append("%s (%s) non ha nessun effetto" % [c.nome, c.rarita])
	for id in Effects.ON_REVEAL + Effects.MOVERS:
		if not all.has(id):
			errors.append("effects.gd usa la carta %s, che non esiste" % id)
	var decks := DB.all_decks()
	for n in decks:
		for id in decks[n]:
			if not all.has(id):
				errors.append("mazzo \"%s\": la carta %s non esiste" % [n, id])
		if errors.is_empty() and DB.over_limit(decks[n]) != "":
			errors.append("mazzo \"%s\": piu' di %s" % [n, DB.over_limit(decks[n])])
	if dear > 0:
		notes.append("%d carte costano piu' dei %d Token iniziali normali" % [dear, Duel.DEFAULT_RULES.tokens])
	return {"errors": errors, "notes": notes}


class Guard:
	extends RefCounted
	var duel
	var want: Dictionary
	var check: Callable   # duel_errors: da qui dentro non si puo' chiamare direttamente
	var found := {}

	func on_event(type: String, _info: Dictionary) -> void:
		if type in MOMENTS:
			for e in check.call(duel, want, type):
				found[e] = true


## Una partita tra IA con due mazzi casuali. Restituisce gli errori trovati.
static func random_game(number: int, rules := {}) -> Array:
	var ids: Array = DB.cards().keys().filter(func(k): return not k.ends_with("VOID"))
	var r := RandomNumberGenerator.new()
	r.seed = number
	var decks := [[], []]
	for p in 2:
		while decks[p].size() < 25:
			var id: String = ids[r.randi() % ids.size()]
			if decks[p].count(id) < DB.max_copies(id):
				decks[p].append(id)
	var own := rules.duplicate()
	own.max_turns = mini(25, own.get("max_turns", 25))
	var d := Duel.new(decks[0], decks[1], own, number)
	d.agents = [AI.new(number % 2 == 0), AI.new(number % 3 == 0)]
	var g := Guard.new()
	g.duel = d
	g.check = duel_errors
	g.want = totals(d)
	d.watcher = g
	await d.run()
	d.watcher = null
	return g.found.keys().map(func(e): return "partita %d: %s" % [number, e])
