## Prova del server con due client senza grafica: partite intere, rivincita, segreti, cadute di linea.
## godot --headless --path . --script res://tests/net_test.gd -- --server=ws://127.0.0.1:8790 [partite]
extends SceneTree

const Net := preload("res://net/client.gd")
const P := preload("res://net/protocol.gd")
const Duel := preload("res://core/duel.gd")
const DB := preload("res://core/card_db.gd")
const Lobby := preload("res://net/lobby.gd")

var clients: Array = []
var fails := 0
var checks := 0


class Bot:
	var net := Net.new()
	var mirror
	var code := ""
	var error := ""
	var starts := 0
	var ends: Array = []
	var log: Array = []       # eventi pubblici, per confrontare le due viste
	var last := {}
	var stuck := false        # non risponde
	var passive := false      # non gioca carte
	var info := {}
	var drops := 0
	var clocks: Array = []    # tempi dell'avversario ricevuti


func ok(cond: bool, what: String) -> void:
	checks += 1
	if not cond:
		fails += 1
		print("FALLITO: ", what)


func bot() -> Bot:
	var b := Bot.new()
	b.net.url = Net.server_url()
	b.net.retry_s = 0.05
	root.add_child(b.net)
	b.net.room_ready.connect(func(c): b.code = c)
	b.net.failed.connect(func(t): b.error = t)
	b.net.started.connect(func(i):
		b.info = i
		b.starts += 1
		b.log = []
		b.mirror = P.Mirror.new(Duel.new([], [], i.rules))
		b.mirror.apply(i.snap))
	clients.append(b)
	return b


func until(cond: Callable, secs := 15.0) -> bool:
	var t0 := Time.get_ticks_msec()
	while not cond.call():
		if Time.get_ticks_msec() - t0 > secs * 1000:
			return false
		await process_frame
		for b in clients:
			step(b)
	return true


func step(b: Bot) -> void:
	while not b.net.queue.is_empty():
		var m: Dictionary = b.net.queue[0]
		if m.t == "ask" and b.stuck:
			return
		b.net.queue.pop_front()
		if m.t == "clock":
			b.clocks.append([m.secs, m.left])
			continue
		b.mirror.apply(m.snap)
		b.last = m.snap
		secret(b, m)
		if m.t == "ev":
			var e: Dictionary = b.mirror.event(m.e)
			if m.type in ["clash", "marker", "end"]:
				b.log.append([m.type, e, b.mirror.duel.marker])
			if m.type == "clash":  # il client deve calcolare gli stessi Valori del server
				ok(b.mirror.duel.value(e.a, e.b) == e.va and b.mirror.duel.value(e.b, e.a) == e.vb,
					"Valori diversi: %s %d/%d contro %s %d/%d" % [e.a.id, b.mirror.duel.value(e.a, e.b), e.va, e.b.id, b.mirror.duel.value(e.b, e.a), e.vb])
			if m.type == "end":
				b.ends.append(e.winner)
			continue
		var what: Variant = null
		var d = b.mirror.duel
		match m.kind:
			"voids": what = randi_range(0, mini(1, m.info.max))
			"play":
				var plays: Array = d.legal_plays(0)
				ok(not plays.is_empty(), "chiesta una mossa senza mosse possibili")
				if not plays.is_empty() and randf() < 0.95 and not b.passive:
					var x: Dictionary = plays.pick_random()
					what = {"card": b.mirror.known.find_key(x.card), "slot": x.slot}
			"choose":
				var q: Dictionary = b.mirror.request(m.info)
				ok(q.card.id != "" and q.options.all(func(o): return not o.has("card") or o.card.id != ""), "scelta con carte sconosciute")
				what = randi() % q.options.size()
			"arrange":
				var q: Dictionary = b.mirror.request(m.info)
				ok(d.sides[q.side].slots == q.orders[0].slots, "ordine iniziale del Delfino diverso dal tavolo")
				what = randi() % q.orders.size()
		b.net.answer(m.n, what)
		if b.drops > 0 and randf() < 0.3:  # cade la linea subito dopo la risposta
			b.drops -= 1
			b.net._lost()


## Nulla di cio' che arriva deve rivelare la mano, i costi o le carte coperte dell'avversario.
func secret(b: Bot, m: Dictionary) -> void:
	var foe: Dictionary = m.snap.sides[1]
	ok(foe.hand is int and foe.deck is int and m.snap.sides[0].deck is int, "mano o mazzo visibili")
	for c in foe.slots:
		if c != null and not c.get("face_up", false):
			ok(c.size() == 2, "carta coperta rivelata: %s" % c)


func base_deck() -> Array:
	return Array(DB.builtin_decks().values()[0])


func deck(i: int) -> Array:
	# Mazzi casuali: ogni effetto passa prima o poi dalla rete.
	var ids: Array = DB.cards().keys().filter(func(k): return DB.cards()[k].colore != "VOID")
	ids.shuffle()
	return ids.slice(0, 25) if i >= 0 else []


## Elenco delle stanze e richieste di ingresso.
func _lobby() -> void:
	var look := Lobby.new()
	look.url = Net.server_url()
	root.add_child(look)
	var tag := "P%d" % (randi() % 100000)   # sul server vero possono esserci altre stanze
	var mine := func(who: String) -> Dictionary:
		for r in look.rooms:
			if r.names[0] == tag + who:
				return r
		return {}
	var host := bot()
	var inv := bot()
	var hid := bot()
	var old := bot()
	var guest := bot()
	var other := bot()
	host.net.enter({"t": "create", "vis": "open", "deck": deck(0), "name": tag + "A"})
	inv.net.enter({"t": "create", "vis": "invite", "deck": deck(0), "name": tag + "I"})
	hid.net.enter({"t": "create", "vis": "hidden", "deck": deck(0), "name": tag + "N"})
	old.net.enter({"t": "create", "deck": deck(0), "name": tag + "V"})
	ok(await until(func(): return not mine.call("A").is_empty() and not mine.call("I").is_empty() and hid.code != "" and old.code != ""), "stanze non in elenco")
	await until(func(): return false, 1.3)
	ok(mine.call("N").is_empty() and mine.call("V").is_empty(), "stanza nascosta in elenco")
	for b in [host, inv, hid, old]:
		ok(not b.code in str(look.rooms), "codice rivelato dall'elenco")
	# Su invito: non si puo' chiedere, col codice si entra
	guest.net.enter({"t": "knock", "id": mine.call("I").id, "deck": deck(0), "name": "G"})
	ok(await until(func(): return guest.error != ""), "richiesta accettata da una stanza su invito")
	# Rifiuto
	guest.error = ""
	guest.net.enter({"t": "knock", "id": mine.call("A").id, "deck": deck(0), "name": "[Gino]"})
	ok(await until(func(): return host.net.knocks.size() == 1), "richiesta non arrivata")
	ok(host.net.knocks[0].name == "Gino", "nome della richiesta non ripulito")
	host.net.admit(host.net.knocks[0].n, false)
	ok(await until(func(): return "rifiutato" in guest.error), "rifiuto non arrivato")
	ok(guest.starts == 0, "entrato dopo un rifiuto")
	# Un estraneo non puo' accettare al posto dell'host; chi annulla sparisce
	guest.net.enter({"t": "knock", "id": mine.call("A").id, "deck": deck(0), "name": "G"})
	await until(func(): return host.net.knocks.size() == 1)
	inv.net.admit(host.net.knocks[0].n, true)
	await until(func(): return false, 0.4)
	ok(guest.starts == 0 and host.net.knocks.size() == 1, "accettato da un estraneo")
	guest.net.leave()
	ok(await until(func(): return host.net.knocks.is_empty()), "richiesta annullata ancora presente")
	# L'host perde la linea e rientra: la richiesta c'e' ancora. Poi accetta, l'altro in coda e' avvisato
	guest.net.enter({"t": "knock", "id": mine.call("A").id, "deck": deck(0), "name": "G"})
	await until(func(): return host.net.knocks.size() == 1)
	host.net._lost()
	host.net.knocks = []
	ok(await until(func(): return host.net.knocks.size() == 1), "richiesta persa rientrando")
	other.net.enter({"t": "knock", "id": mine.call("A").id if not mine.call("A").is_empty() else -1, "deck": deck(0), "name": "O"})
	await until(func(): return host.net.knocks.size() == 2 or other.error != "", 3.0)
	host.net.admit(host.net.knocks[0].n, true)
	ok(await until(func(): return host.starts == 1 and guest.starts == 1), "partita non iniziata dopo il si'")
	ok(await until(func(): return other.error != "" and other.starts == 0), "chi era in coda non e' avvisato")
	ok(await until(func():
		for r in look.rooms:
			if tag + "A" in r.names and r.names.size() == 2:
				return true
		return false), "partita in corso non in elenco")
	other.net.enter({"t": "join", "code": inv.code, "deck": deck(0), "name": "O"})
	ok(await until(func(): return inv.starts == 1), "codice di una stanza su invito rifiutato")
	for b in [host, inv, hid, old, guest, other]:
		b.net.leave()
	ok(await until(func(): return not tag in str(look.rooms)), "stanze chiuse ancora in elenco")
	look.queue_free()
	await until(func(): return false, 0.3)
	for b in [host, inv, hid, old, guest, other]:
		clients.erase(b)
		b.net.queue_free()


## Chat: arriva solo all'avversario, ripulita, anche se in quel momento era caduta la linea.
func _chat() -> void:
	var a := bot()
	var b := bot()
	var out := bot()
	for x in [a, b]:
		x.stuck = true
	a.net.enter({"t": "create", "deck": deck(0), "name": "A"})
	ok(await until(func(): return a.code != ""), "chat: stanza non creata")
	b.net.enter({"t": "join", "code": a.code, "deck": deck(0), "name": "B"})
	ok(await until(func(): return a.starts == 1 and b.starts == 1), "chat: partita non iniziata")
	ok(a.info.get("chat") == true and b.info.get("chat") == true, "chat non annunciata")
	ok(a.net.say("  ciao\n") and not a.net.say("   "), "messaggio valido rifiutato o vuoto accettato")
	ok(await until(func(): return b.net.chat == [[false, "ciao"]]), "messaggio non arrivato: %s" % [b.net.chat])
	b.net._lost()
	ok(not b.net.say("x"), "messaggio mandato senza linea")
	a.net.say("ci sei?")
	ok(await until(func(): return b.net.chat.size() == 2), "messaggio perso rientrando")
	# Un client modificato non puo' superare il limite
	for i in 20:
		a.net._send({"t": "chat", "text": "spam %d" % i})
	a.net._send({"t": "chat", "text": 5})
	await until(func(): return false, 0.8)
	ok(b.net.chat.size() == P.CHAT_MANY, "limite dei messaggi: %d" % b.net.chat.size())
	ok(a.net.gone.is_empty() and out.net.chat.is_empty(), "chat: effetti indesiderati")
	for x in [a, b, out]:
		x.net.leave()
	await until(func(): return false, 0.3)
	for x in [a, b, out]:
		clients.erase(x)
		x.net.queue_free()


## Tempo scelto da chi crea la stanza.
func _paces() -> void:
	ok(P.clean_rules({"pace": "boh"}).pace == "normale" and P.clean_rules({}).pace == "normale", "tempo inventato accettato")
	var all: Array = []
	var times: Array = []
	for pace in ["libero", "lampo"]:
		var a := bot()
		var b := bot()
		all += [a, b]
		a.net.enter({"t": "create", "deck": deck(0), "name": "A", "rules": {"pace": pace}})
		await until(func(): return a.code != "")
		a.stuck = true
		b.stuck = true
		b.net.enter({"t": "join", "code": a.code, "deck": deck(0), "name": "B"})
		ok(await until(func(): return a.starts == 1 and b.starts == 1), "%s: partita non iniziata" % pace)
		ok(a.info.rules.pace == pace and b.info.rules.pace == pace, "%s: i due giocatori non lo sanno" % pace)
	var asks: Callable = func(x): return x.net.queue.filter(func(m): return m.t == "ask")
	await until(func(): return false, 0.5)
	var free: Array = asks.call(all[0]) + asks.call(all[1])
	var fast: Array = asks.call(all[2]) + asks.call(all[3])
	ok(free.size() == 1 and not free[0].has("left") and all[0].net.secs == 86400 and all[1].net.secs == 86400, "senza limiti: %s" % [free.size()])
	ok(fast.size() == 1 and fast[0].get("left") == 30.0, "lampo: %s" % [fast.map(func(m): return m.get("left"))])
	var told: Array = all[2].clocks + all[3].clocks
	ok(told.size() == 1 and told[0][1] == 30.0, "lampo, tempo dell'avversario: %s" % [told])
	# La domanda e' comparsa: il tempo diventa esatto per tutti e due, e non si ricomincia dicendolo ancora
	var me: Bot = all[2] if not asks.call(all[2]).is_empty() else all[3]
	var foe: Bot = all[5 - all.find(me)]
	me.net.timed.connect(func(m): times.append(m))
	foe.clocks.clear()
	me.net.seen(fast[0].n)
	ok(await until(func(): return times.size() == 1 and foe.clocks.size() == 1, 2.0), "tempo esatto non arrivato")
	await until(func(): return false, 0.5)
	me.net.seen(fast[0].n)
	me.net.ask_time()
	ok(await until(func(): return times.size() == 2, 2.0) and times[0].sure and times[0].left > 29.9 and times[1].left < 29.7 and times[1].secs < times[0].secs, "il tempo scorre sul server: %s" % [times])
	if "--timeouts" in OS.get_cmdline_user_args():   # qui una mossa normale scade dopo 4 secondi
		await until(func(): return false, 6.0)
		ok((asks.call(all[0]) + asks.call(all[1])).size() == 1 and all[0].net.gone.is_empty(), "senza limiti la mossa non scade")
	for x in all:
		x.net.leave()
	await until(func(): return false, 0.3)
	for x in all:
		clients.erase(x)
		x.net.queue_free()


func _initialize() -> void:
	_go()


func _go() -> void:
	var games := 40
	for a in OS.get_cmdline_user_args():
		if a.is_valid_int():
			games = int(a)
	var a := bot()
	var b := bot()
	# Rifiuti
	b.net.enter({"t": "join", "code": "NIENTE-1", "deck": deck(0), "name": "B"})
	ok(await until(func(): return b.error != ""), "codice sbagliato accettato")
	b.error = ""
	b.net.enter({"t": "create", "deck": ["34_BLUE"], "name": "B"})
	ok(await until(func(): return "mazzo" in b.error), "mazzo corto accettato")
	b.error = ""
	b.net.enter({"t": "create", "deck": deck(0).slice(1) + ["01_VOID"], "name": "B"})
	ok(await until(func(): return "valida" in b.error), "Carta Vuoto nel mazzo accettata")
	b.error = ""
	b.net.enter({"t": "create", "deck": deck(0).slice(4) + ["08_BLUE", "08_BLUE", "08_BLUE", "08_BLUE"], "name": "B"})
	ok(await until(func(): return "copie" in b.error), "quattro copie accettate")
	b.error = ""
	b.net.enter({"t": "create", "deck": base_deck() + ["01_WHITE", "01_WHITE"], "name": "B"})
	ok(await until(func(): return "1 copia" in b.error), "due Bianche uguali accettate")
	var raw := WebSocketPeer.new()
	raw.connect_to_url(b.net.url)
	await until(func():
		raw.poll()
		return raw.get_ready_state() == WebSocketPeer.STATE_OPEN)
	raw.send(PackedByteArray([1, 2, 3, 250, 9, 9, 9, 9]))
	raw.send(P.encode({"t": "create", "v": "vecchia"}))
	raw.send(P.encode({"t": "answer", "n": "x"}))
	ok(await until(func():
		raw.poll()
		return raw.get_available_packet_count() > 0), "nessuna risposta alla versione vecchia")
	ok("versione" in P.decode(raw.get_packet()).get("text", ""), "versione vecchia accettata")
	raw.close()
	await _lobby()
	await _chat()
	await _paces()
	# Partite, con rivincite nella stessa stanza e cadute di linea
	a.net.enter({"t": "create", "deck": deck(0), "name": "[b]Anna", "rules": {"goal": 5, "tokens": 30, "escalate": "x", "max_turns": 9999}})
	ok(await until(func(): return a.code != ""), "stanza non creata")
	b.net.enter({"t": "join", "code": a.code.to_lower().replace("-", " "), "deck": deck(0), "name": ""})
	var seats := {}
	for g in games:
		a.drops = 2
		b.drops = 2
		if not await until(func(): return a.starts == g + 1 and b.starts == g + 1):
			ok(false, "partita %d non iniziata" % g)
			break
		seats[a.info.flip] = true
		if g == 0:
			ok(b.info.foe == "bAnna" or b.info.foe == "b]Anna" or not "[" in b.info.foe, "nome non ripulito")
			ok(a.info.foe == "Ospite" and a.info.rules.goal == 5 and a.info.rules.escalate == 10 and a.info.rules.max_turns == 60, "regole sbagliate")
		if not await until(func(): return a.ends.size() == g + 1 and b.ends.size() == g + 1, 40.0):
			ok(false, "partita %d non finita (turno %s, errori %s %s)" % [g, a.last.get("turn"), a.net.gone, b.net.gone])
			break
		ok(a.ends[g] == b.ends[g] and a.ends[g] == -1 or a.ends[g] + b.ends[g] == 1, "vincitori discordi")
		ok(a.log.size() == b.log.size(), "eventi persi o doppi: %d e %d" % [a.log.size(), b.log.size()])
		for i in mini(a.log.size(), b.log.size()):
			ok(a.log[i][0] == b.log[i][0] and a.log[i][2] == -b.log[i][2], "viste discordi")
		a.net.rematch()
		b.net.rematch()
	ok(games < 8 or seats.size() == 2, "comincia sempre lo stesso")
	print("Partite: %d" % a.ends.size())
	# Mossa scaduta: il server passa da solo, dopo tre scadenze la partita finisce (server con --move basso)
	if "--timeouts" in OS.get_cmdline_user_args():
		await until(func(): return a.starts > games and b.starts > games)
		a.stuck = true
		b.passive = true
		ok([a, b].any(func(x): return x.clocks.any(func(t): return t[0] > 0.0 and t[1] > 0.0)) and not a.clocks.any(func(t): return t[0] > 2.0), "tempo dell'avversario: %s %s" % [a.clocks, b.clocks])
		print("scadenze: inizi %d %d, coda %d" % [a.starts, b.starts, a.net.queue.size()])
		ok(await until(func(): return not b.net.gone.is_empty() and not a.net.gone.is_empty(), 50.0), "nessuna sconfitta per inattivita', turno %s, code %d %d, a in attesa %s" % [b.last.get("turn"), a.net.queue.size(), b.net.queue.size(), b.ends])
		ok(b.net.gone.get("win") == true and a.net.gone.get("win") == false, "vincitore sbagliato per inattivita': %s %s" % [a.net.gone, b.net.gone])
		# Chi non rientra perde
		var c := bot()
		var d := bot()
		c.net.enter({"t": "create", "deck": deck(0), "name": "C"})
		await until(func(): return c.code != "")
		d.net.enter({"t": "join", "code": c.code, "deck": deck(0), "name": "D"})
		await until(func(): return d.starts == 1)
		c.net.set_process(false)
		c.net.ws.close()
		c.net.ws.poll()
		c.net.ws = null
		ok(await until(func(): return d.net.gone.get("win") == true, 30.0), "chi sparisce non perde")
		# Abbandono
		var e := bot()
		var f := bot()
		e.net.enter({"t": "create", "deck": deck(0), "name": "E"})
		await until(func(): return e.code != "")
		f.net.enter({"t": "join", "code": e.code, "deck": deck(0), "name": "F"})
		await until(func(): return f.starts == 1 and e.starts == 1)
		e.net.leave()
		ok(await until(func(): return f.net.gone.get("win") == true, 3.0), "abbandono non segnalato")
	print("%s: %d controlli, %d falliti" % ["OK" if fails == 0 else "ERRORI", checks, fails])
	quit(1 if fails > 0 else 0)
