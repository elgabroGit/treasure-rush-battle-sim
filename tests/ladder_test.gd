## Prova della Scalata senza grafica: coda, ban, mazzo, bot, risultati. Serve un server locale con gli account.
## godot --headless --path . --script res://tests/ladder_test.gd -- --server=ws://127.0.0.1:8795 --account=http://127.0.0.1:8792/api
extends SceneTree

const Net := preload("res://net/client.gd")
const Account := preload("res://net/account.gd")
const P := preload("res://net/protocol.gd")
const DB := preload("res://core/card_db.gd")
const Duel := preload("res://core/duel.gd")
var fails := 0
var checks := 0
var all: Array = []


class Who:
	var net := Net.new()
	var acc := Account.new()
	var mirror
	var info := {}
	var last := {}
	var error := ""
	var bad := ""
	var seek := 0


func ok(c: bool, what: String) -> void:
	checks += 1
	if not c:
		fails += 1
		print("FALLITO: ", what)


func until(cond: Callable, secs := 15.0) -> bool:
	var t0 := Time.get_ticks_msec()
	while not cond.call():
		if Time.get_ticks_msec() - t0 > secs * 1000:
			return false
		await process_frame
		for w in all:
			step(w)
	return true


func step(w: Who) -> void:
	while not w.net.queue.is_empty():
		var m: Dictionary = w.net.queue.pop_front()
		if m.t == "clock":
			continue
		w.mirror.apply(m.snap)
		w.last = m.snap
		if m.t == "ask":
			var what: Variant = 0
			if m.kind == "play":
				var d = w.mirror.duel
				var plays: Array = d.legal_plays(0)
				what = null
				if not plays.is_empty():
					var x: Dictionary = plays.pick_random()
					what = {"card": w.mirror.known.find_key(x.card), "slot": x.slot}
			w.net.answer(m.n, what)


func who(name: String, colour: String) -> Who:
	var w := Who.new()
	Account.file = "user://scalata_prova.cfg"
	DirAccess.remove_absolute(Account.file)
	w.net.url = Net.server_url()
	w.net.retry_s = 0.05
	root.add_child(w.acc)
	root.add_child(w.net)
	w.net.failed.connect(func(t): w.error = t)
	w.net.refused.connect(func(t): w.bad = t)
	w.net.seeking.connect(func(s): w.seek = s)
	w.net.started.connect(func(i):
		w.info = i
		w.mirror = P.Mirror.new(Duel.new([], [], i.rules))
		w.mirror.apply(i.snap))
	var r: Dictionary = await w.acc.ask("register", {"username": name, "email": name + "@prova.it", "password": "password1"})
	ok(not r.has("error"), "registrazione: %s" % r.get("error"))
	if colour != "":
		r = await w.acc.ask("ladder_start", {"starter": colour})
		ok(not r.has("error"), "inizio: %s" % r.get("error"))
	all.append(w)
	return w


func seek(w: Who) -> void:
	w.error = ""
	w.info = {}
	w.net.enter({"t": "ladder", "ticket": (await w.acc.ask("ticket")).get("ticket")})


func _initialize() -> void:
	create_timer(70.0).timeout.connect(func():
		print("FALLITO: tempo scaduto")
		quit(1))
	await process_frame
	ok(P.rank_name(0) == "Bronzo I" and P.rank_name(299) == "Bronzo III" and P.rank_name(300) == "Argento I" and P.rank_name(5000) == "Maestro III", "nomi dei rank")
	ok(P.fair_tokens(30, 12) == [17, 12] and P.fair_tokens(12, 80) == [12, 17] and P.fair_tokens(50, 28) == [30, 28] and P.fair_tokens(10, 10) == [10, 10], "Token con vantaggio limitato")
	var few := P.ladder_usable({"01_BLUE": 3, "02_BLUE": 20, "07_BLUE": 2}, {"01_BLUE": 1, "02_BLUE": 3}, ["07_BLUE"])
	ok(few == {"01_BLUE": 1, "02_BLUE": 3} and P.ladder_least(few) == 4 and P.ladder_repair(["07_BLUE", "01_BLUE", "01_BLUE"], few).size() == 4, "ban e limiti sul mazzo")
	var own := {}
	var deck: Array = DB.cards().keys().filter(func(id): return id.ends_with("_BLUE")).slice(0, 26)
	for id in deck:
		own[id] = 1
	var bans: Array = [deck[3], deck[7]]
	var none := {"01_WHITE": 0, "01_RED": 0}
	var loans := P.ladder_loans(deck, P.ladder_usable(own, none, bans), none, bans)
	ok(loans.size() == 1 and loans.all(func(id): return not id in bans and DB.cards()[id].rarita != "Segreta" and none.get(id, 1) > 0), "prestito: %s" % [loans])
	ok(P.ladder_loans(deck, P.ladder_usable(own, none, [deck[3]]), none, [deck[3]]).is_empty(), "con 25 carte nessun prestito")
	var tag := str(Time.get_ticks_msec() % 100000)
	var a := await who("ScalA" + tag, "BLUE")
	var b := await who("ScalB" + tag, "RED")
	var n := await who("ScalN" + tag, "")
	await seek(n)
	ok(await until(func(): return n.error != "") and "iniziato" in n.error, "chi non ha iniziato: %s" % n.error)
	# Due persone
	await seek(a)
	ok(await until(func(): return a.seek > 0), "in coda")
	var twin := Net.new()
	twin.url = a.net.url
	root.add_child(twin)
	var told := {"text": ""}
	twin.failed.connect(func(t): told.text = t)
	twin.enter({"t": "ladder", "ticket": (await a.acc.ask("ticket")).ticket})
	ok(await until(func(): return told.text != "") and "altro dispositivo" in told.text, "due code con lo stesso account: %s" % told.text)
	await seek(b)
	ok(await until(func(): return a.net.prep.get("t") == "ban" and b.net.prep.get("t") == "ban"), "fase di ban")
	ok(a.net.prep.rival.name == "ScalB" + tag and not a.net.prep.rival.bot and a.net.prep.list.size() == 23, "chi c'e' di fronte e cosa si banna")
	a.net.ban("05_BLUE")
	ok(not await until(func(): return a.net.prep.t == "bans", 0.6), "si aspetta la scelta di tutti e due")
	# cade la linea a meta' preparazione: si rientra
	a.net.ws.close(4000)
	await until(func(): return a.net.lost_for >= 0.0)
	await until(func(): return a.net.lost_for < 0.0)
	b.net.ban("01_RED")   # non e' nella lista: vale come nessuna
	ok(await until(func(): return a.net.prep.t == "bans" and b.net.prep.t == "bans"), "ban rivelati")
	ok(a.net.prep.mine == "05_BLUE" and a.net.prep.foe == "" and b.net.prep.foe == "05_BLUE" and a.net.prep.rival.name == "ScalB" + tag, "carte bannate: %s / %s" % [a.net.prep.mine, a.net.prep.foe])
	a.net.ready_with(["05_BLUE"])
	ok(await until(func(): return a.bad != ""), "mazzo non valido rifiutato")
	var mine: Array = a.net.prep.deck
	ok(not "05_BLUE" in mine and mine.size() >= 25, "mazzo riparato")
	a.net.ready_with(mine)
	b.net.ready_with(b.net.prep.deck)
	ok(await until(func(): return not a.info.is_empty() and not b.info.is_empty()), "duello iniziato")
	ok(a.info.rules.goal == 5 and a.info.rules.escalate == 10 and a.info.ladder.points == 0 and a.info.ladder.bans == ["05_BLUE"], "regole della Scalata")
	ok(await until(func(): return a.last.get("winner", -2) != -2 and b.last.get("winner", -2) != -2, 60.0), "duello finito")
	var w: int = a.last.winner
	a.net.rematch()
	b.net.rematch()
	a.info = {}
	ok(not await until(func(): return not a.info.is_empty(), 1.0), "niente rivincita")
	var s: Dictionary = await a.acc.ask("ladder")
	var t: Dictionary = await b.acc.ask("ladder")
	ok(s.won + s.lost + s.drawn == 1 and t.won + t.lost + t.drawn == 1 and (w < 0 or (s.points == 25) == (w == 0)) and s.log[0].foe == "ScalB" + tag, "risultato salvato: %s %s" % [w, s.log])
	# Contro un bot
	await seek(a)
	ok(await until(func(): return a.net.prep.get("t") == "ban") and a.net.prep.rival.bot and a.net.prep.rival.look.avatar != "", "senza altri giocatori arriva un bot")
	ok(a.net.prep.rival.name.length() >= 3, "nome del bot: %s" % a.net.prep.rival.name)
	# Non risponde a niente: decide il tempo
	ok(await until(func(): return not a.info.is_empty(), 15.0) and a.info.ladder.bans.size() == 1, "scaduto il tempo si gioca lo stesso")
	a.last = {}
	ok(await until(func(): return a.last.get("winner", -2) != -2, 60.0), "duello col bot finito")
	await until(func(): return false, 0.3)
	s = await a.acc.ask("ladder")
	ok(s.log.size() == 2 and s.log[0].bot == 1, "anche col bot conta")
	# Chi esce durante la preparazione perde; l'altro vince
	await seek(a)
	await seek(b)
	await until(func(): return a.net.prep.get("t") == "ban")
	ok(a.net.prep.rival.bot, "lo stesso avversario non torna subito")
	a.net.leave()
	await until(func(): return false, 0.8)
	s = await a.acc.ask("ladder")
	ok(s.log.size() == 3 and s.log[0].result == -1, "uscire durante i ban e' una sconfitta")
	b.net.leave()
	# Il tempo del turno: su questo server sono 3 secondi, piu' 1 di margine
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--short="):
			a.net.url = arg.trim_prefix("--short=")
			for honest in [false, true]:
				await seek(a)
				ok(await until(func(): return not a.info.is_empty(), 15.0), "duello con il tempo corto")
				a.net.gone = {}
				var left := {"is": -1.0}
				var t1 := Time.get_ticks_msec()
				while a.net.gone.is_empty() and Time.get_ticks_msec() - t1 < 9000:   # non risponde mai
					await process_frame
					while not a.net.queue.is_empty():
						var m: Dictionary = a.net.queue.pop_front()
						if m.t == "clock":
							continue
						if m.t == "ask":
							left.is = m.left
							if honest:
								a.net.answer(m.n, null, true, true)
				ok(left.is == 3.0 and a.net.gone.get("win") == false and "tavolino" in a.net.gone.get("text", ""), "tempo del turno finito: %s %s" % [left.is, a.net.gone])
				await until(func(): return false, 0.5)
				s = await a.acc.ask("ladder")
				ok(s.log[0].result == -1 and s.log.size() == (5 if honest else 4), "persa a tavolino")
			# Stanza libera: stesso limite. a non risponde, oppure b se tocca prima a lui
			b.net.url = a.net.url
			a.net.gone = {}
			b.net.gone = {}
			var deck2: Array = DB.builtin_decks().values()[0]
			var code := {"is": ""}
			a.net.room_ready.connect(func(c): code.is = c)
			a.net.enter({"t": "create", "deck": deck2, "vis": "hidden", "ticket": (await a.acc.ask("ticket")).get("ticket")})
			await until(func(): return code.is != "")
			b.net.enter({"t": "join", "code": code.is, "deck": deck2, "ticket": (await b.acc.ask("ticket")).get("ticket")})
			var seen := {"left": -1.0}
			var t2 := Time.get_ticks_msec()
			while (a.net.gone.is_empty() or b.net.gone.is_empty()) and Time.get_ticks_msec() - t2 < 12000:
				await process_frame
				for x in [a, b]:
					while not x.net.queue.is_empty():
						var m: Dictionary = x.net.queue.pop_front()
						if m.t == "clock":
							continue
						if m.t == "ask":
							seen.left = m.get("left", -1.0)
							await create_timer(0.7).timeout   # animazioni: non contano
							x.net.seen(m.n)   # la domanda compare, poi la scheda viene nascosta e non arriva piu' nulla
							seen.at = Time.get_ticks_msec()
			var gone_after := (Time.get_ticks_msec() - int(seen.get("at", 0))) / 1000.0
			ok(gone_after > 3.5 and gone_after < 5.0, "scheda nascosta: si perde in tempo, dopo %s secondi" % gone_after)
			ok(seen.left == 3.0 and "tavolino" in a.net.gone.get("text", "") and "tavolino" in b.net.gone.get("text", "") and a.net.gone.win != b.net.gone.win, "tempo del turno in una stanza libera: %s %s %s" % [seen.left, a.net.gone, b.net.gone])
			var me := {}
			for i in 20:   # il risultato arriva agli account un attimo dopo
				me = (await b.acc.ask("me")).me
				if me.stats.played > 0:
					break
				await create_timer(0.2).timeout
			ok(me.stats.played == 1 and me.ladder.won + me.ladder.lost + me.ladder.drawn == 2 and (await b.acc.ask("matches")).matches.size() == 2, "Scalata e stanze online contate a parte: %s %s" % [me.stats, me.ladder])
	print("scalata: %d controlli, %d errori" % [checks, fails])
	quit(1 if fails else 0)
