## Server delle partite online: stanze con codice, partita gestita qui, ai giocatori solo cio' che vedono.
## godot --headless --path . res://net/server.tscn -- --port=8787 --bind=127.0.0.1
extends Node

const P := preload("res://net/protocol.gd")
const Duel := preload("res://core/duel.gd")
const Thinker := preload("res://core/thinker.gd")

const WORDS := ["LUPO", "DRAGO", "ORSO", "FALCO", "TIGRE", "CORVO", "VOLPE", "GUFO", "SQUALO", "CERVO", "LINCE", "PUMA",
	"COBRA", "TORO", "GRIFO", "IDRA", "KRAKEN", "FENICE", "CHIMERA", "DELFINO", "NARVALO", "TASSO", "PANDA", "RAGNO"]
const WORDS_S := 300.0         # ogni quanto si richiedono le parole vietate
const MAX_CONNECTIONS := 200
const MAX_ROOMS := 100
const MAX_WATCHERS := 100      # chi guarda l'elenco non toglie il posto a chi gioca
const MAX_KNOCKS := 5          # richieste in attesa per stanza
const KNOCK_MS := 60_000      # tempo per rispondere a una richiesta
const ENDLESS_MS := 86_400_000   # stanze senza limiti di tempo: un giorno per mossa
const MAX_STRIKES := 3        # mosse scadute di fila prima di perdere
const NEAR := 200             # Scalata: differenza massima di punti tra due giocatori
const AGAIN_MS := 600_000     # Scalata: per questo tempo non si ritrova lo stesso avversario

var port := 8787
var bind := "127.0.0.1"
var move_ms := 90_000
var slack_ms := 30_000        # margine per le animazioni ancora in corso dal giocatore
var grace_ms := 120_000       # tempo per rientrare dopo una disconnessione
var idle_ms := 1_800_000      # vita di una stanza senza partita in corso
var seek_ms := 15_000         # Scalata: quanto si aspetta un giocatore vero prima di chiamare un bot
var ban_ms := 30_000          # Scalata: tempo per scegliere la carta da bannare...
var edit_ms := 120_000        # ...e per ritoccare il mazzo
var turn_ms := 300_000        # Scalata: tempo di un giocatore per un turno intero, poi perde a tavolino
var free_ms := 300_000        # ...e nelle stanze libere
var fixed: Array = []         # tempi scelti all'avvio (prove): quelli del pannello amministratore non li cambiano

var tcp := TCPServer.new()
var conns: Array = []
var rooms := {}
var tokens := {}              # token -> giocatore
var crypto := Crypto.new()
var last_id := 0
var rude: RegEx = null         # parole da coprire nella chat (account/words.py)
var accounts := ""            # indirizzo di account/server.py; vuoto: si gioca senza account
var key := OS.get_environment("INTERNAL_KEY")
var listed: Array = []        # ultimo elenco mandato
var list_at := 0
var bot_wait := Vector2(0.6, 1.8)   # secondi prima di ogni mossa di un bot
var seekers: Array = []       # chi cerca un avversario nella Scalata
var met := {}                 # ultimo avversario nella Scalata: account -> [avversario, quando]


class Conn:
	var ws := WebSocketPeer.new()
	var born := Time.get_ticks_msec()
	var player = null
	var second := 0
	var count := 0
	var misses := 0
	var watching := false     # riceve l'elenco delle stanze
	var knock = null          # richiesta in attesa di risposta
	var checking := false     # si sta controllando il suo account
	var seek = null           # cerca un avversario nella Scalata


## Richiesta di entrare in una stanza aperta.
class Knock:
	var n := 0
	var conn = null
	var room = null
	var chat := false
	var name := ""
	var look := {}
	var user := 0
	var deck: Array = []
	var at := Time.get_ticks_msec()


## Chi cerca un avversario nella Scalata.
class Seeker:
	var conn = null
	var name := ""
	var look := {}
	var user := 0
	var chat := false
	var climb := {}           # punti, Token, mazzo, carte possedute e regole, da account/ladder.py
	var at := Time.get_ticks_msec()
	var calling := false      # sta arrivando un bot
	var bots := true          # falso: l'amministratore li ha spenti, si aspettano solo persone


## Un giocatore. Durante il duello e' anche il suo "agente": gira le domande al client.
class Player:
	signal answered(what)
	var conn = null
	var room = null
	var name := ""
	var user := 0             # numero dell'account, 0 senza account
	var look := {}            # immagine e premi, per gli altri giocatori
	var deck: Array = []
	var token := ""
	var view = null
	var outbox: Array = []    # messaggi non ancora confermati, per chi rientra
	var seq := 0
	var asked := 0            # numero dell'ultima domanda
	var pending := ""         # tipo di domanda in attesa
	var deadline := 0
	var turn := -1            # Scalata: turno a cui si riferisce "used"...
	var used := 0             # ...e quanto tempo ci ha gia' messo
	var asked_at := 0
	var seen := false         # il suo gioco ha detto "la domanda e' sullo schermo": da li' il tempo e' esatto
	var start_at := 0         # da quando conta il tempo di questa domanda
	var eased := 0            # tempo di animazioni gia' perdonato in questo turno, al massimo room.slack_ms
	var lost_at := 0          # quando e' caduta la linea, 0 se connesso
	var strikes := 0
	var again := false
	var chat := false         # la sua versione ha la chat
	var talked: Array = []    # quando ha mandato gli ultimi messaggi
	var climb := {}           # Scalata: vedi Seeker
	var ban: Variant = null   # carta scelta nella fase di ban, null finche' non decide
	var ready := false        # ha confermato il mazzo dopo i ban

	func raw(msg: Dictionary) -> void:
		if conn != null:
			conn.ws.send(P.encode(msg))

	func post(msg: Dictionary) -> void:
		seq += 1
		msg.seq = seq
		outbox.append(msg)
		raw(msg)

	func _ask(kind: String, info: Dictionary) -> Variant:
		if room.closed:
			return null
		asked += 1
		pending = kind
		asked_at = Time.get_ticks_msec()
		start_at = asked_at
		seen = false
		deadline = asked_at + room.think_ms
		var msg := {"t": "ask", "n": asked, "kind": kind, "snap": view.snapshot(), "info": info}
		if turn != room.duel.turn:
			turn = room.duel.turn
			used = 0
			eased = 0
		if room.turn_ms > 0:
			msg.left = clampi(room.turn_ms + room.slack_ms - used, 0, room.turn_ms) / 1000.0
		post(msg)
		show_clock()
		return await answered

	## All'avversario: quanto tempo mi resta. Non e' un messaggio numerato: a chi rientra si manda quello aggiornato.
	func show_clock() -> void:
		var msg := {"t": "clock", "secs": -1.0, "left": -1.0}   # fermo
		if pending != "":
			msg = time_left("clock")
		for x in room.players:
			if x != self:
				x.raw(msg)

	## "sure": il tempo e' esatto, non c'e' dentro il margine per le animazioni.
	func time_left(t: String) -> Dictionary:
		var now := Time.get_ticks_msec()
		var spare: int = room.tight_ms if seen else room.slack_ms
		var msg := {"t": t, "n": asked, "sure": seen, "secs": clampi(deadline - spare - now, 0, room.move_ms) / 1000.0, "left": -1.0}
		if room.turn_ms > 0:
			msg.left = clampi(room.turn_ms + (0 if seen else room.slack_ms) - used - (now - start_at), 0, room.turn_ms) / 1000.0
		return msg

	## La domanda e' comparsa sul suo schermo: da adesso il tempo scorre, anche se poi il suo gioco si ferma
	## (nel browser succede cambiando scheda). Le versioni vecchie non lo dicono: per loro resta il margine.
	func started() -> void:
		if seen or pending == "":
			return
		var free: int = mini(Time.get_ticks_msec() - asked_at, maxi(0, room.slack_ms - eased))
		eased += free
		start_at = asked_at + free
		deadline = start_at + room.move_ms + room.tight_ms
		seen = true
		raw(time_left("time"))
		show_clock()

	## Ha finito il tempo del turno. Conta anche quello passato senza linea, altrimenti basterebbe staccarla.
	func slow(now: int) -> bool:
		return room.turn_ms > 0 and pending != "" and used + now - start_at > room.turn_ms + (room.tight_ms if seen else room.slack_ms)

	func reply(what: Variant) -> void:
		used += Time.get_ticks_msec() - start_at
		pending = ""
		show_clock()
		answered.emit(what)

	func choose_voids(_d, _p: int, max_void: int, need: int) -> int:
		var a: Variant = await _ask("voids", {"max": max_void, "need": need})
		return a if a is int else 0

	func choose_play(d, p: int) -> Variant:
		room.freeze()
		var a: Variant = await _ask("play", {})
		if not a is Dictionary or not a.get("card") is int or not a.get("slot") is int:
			return null
		for c in d.sides[p].hand:
			if view.alias.get(c, 0) == a.card and a.card > 0:
				return {"card": c, "slot": view.slot(a.slot)}
		return null

	func choose(_d, _p: int, req: Dictionary) -> int:
		view.snapshot()  # assegna i numeri alle carte appena comparse
		var a: Variant = await _ask("choose", view.request(req))
		return a if a is int else 0

	func arrange(_d, _p: int, req: Dictionary) -> int:
		view.snapshot()
		var a: Variant = await _ask("arrange", view.request(req))
		return a if a is int else 0


## Avversario finto della Scalata: stesso posto di un giocatore, ma le risposte le da' l'IA.
class Bot extends Player:
	var brain

	func raw(_msg: Dictionary) -> void:
		pass

	func post(_msg: Dictionary) -> void:
		pass

	func choose_voids(d, p: int, max_void: int, need: int) -> int:
		return brain.choose_voids(d, p, max_void, need)

	func choose_play(d, p: int) -> Variant:
		room.freeze()
		return await brain.choose_play(d, p)

	func choose(d, p: int, req: Dictionary) -> int:
		return brain.choose(d, p, req)

	func arrange(d, p: int, req: Dictionary) -> int:
		return brain.arrange(d, p, req)


class Room:
	var code := ""
	var id := 0               # numero pubblico: il codice non va mai nell'elenco
	var vis := "hidden"
	var knocks: Array = []
	var rules := {}
	var players: Array = []
	var duel = null
	var playing := false
	var closed := false
	var think_ms := 0
	var move_ms := 0          # tempo per una mossa, senza il margine
	var turn_ms := 0          # 0: nessun limite per il turno intero
	var slack_ms := 0
	var tight_ms := 0         # margine per la sola linea, quando si sa da che momento contare
	var edit_ms := 0
	var touched := Time.get_ticks_msec()
	var began := 0
	var report := Callable()  # registra il risultato negli account
	var ladder := false       # partita della Scalata
	var phase := ""           # prima del duello della Scalata: "ban", poi "edit"
	var until := 0            # quando scade la fase
	var bans: Array = []

	func start() -> void:
		phase = ""
		playing = true
		began = Time.get_ticks_msec()
		players.shuffle()     # chi comincia e' a caso
		if ladder:
			var fair: Array = P.fair_tokens(players[0].climb.tokens, players[1].climb.tokens)
			rules.tokens = fair[0]
			rules.foe_tokens = fair[1]
		duel = Duel.new(players[0].deck, players[1].deck, rules)
		duel.agents = players.duplicate()
		duel.watcher = self
		for i in 2:
			var pl: Player = players[i]
			pl.view = P.View.new(duel, i)
			pl.again = false
			pl.strikes = 0
			pl.turn = -1
			pl.outbox.clear()
			var hello := {"t": "start", "rules": duel.rules, "flip": i == 1, "foe": players[1 - i].name, "look": players[1 - i].look, "me": pl.name, "mine": pl.look, "chat": players[1 - i].chat, "snap": pl.view.snapshot()}
			if ladder:
				hello.ladder = rival(pl)
			pl.post(hello)
		await duel.run()
		if not closed:
			report.call(self, duel.winner, "fine")
		playing = false
		touched = Time.get_ticks_msec()

	## Cio' che un giocatore della Scalata sa dell'altro.
	func rival(pl) -> Dictionary:
		var foe = players[1 - players.find(pl)]
		return {"name": foe.name, "look": foe.look, "points": foe.climb.points, "mine": pl.climb.points, "bot": foe is Bot, "bans": bans,
			"tokens": P.fair_tokens(pl.climb.tokens, foe.climb.tokens)}

	func freeze() -> void:
		for i in 2:
			var foe = duel.sides[1 - i]
			if players[i].view.frozen.is_empty():
				players[i].view.frozen = [foe.avail, foe.spent]

	func on_event(type: String, e: Dictionary) -> void:
		if closed:
			return
		for pl in players:
			if type == "reveal":
				pl.view.frozen = []
			var snap: Dictionary = pl.view.snapshot()
			var ev: Dictionary = pl.view.event(type, e)
			if not ev.is_empty() or e.is_empty():
				pl.post({"t": "ev", "type": type, "e": ev, "snap": snap})


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=")
		if kv.size() == 2:
			match kv[0]:
				"port": port = int(kv[1])
				"bind": bind = kv[1]
				"move": move_ms = int(kv[1]) * 1000
				"slack": slack_ms = int(kv[1]) * 1000
				"grace": grace_ms = int(kv[1]) * 1000
				"accounts": accounts = kv[1]
				"seek": seek_ms = int(kv[1]) * 1000
				"hurry": bot_wait = Vector2.ZERO   # prove: i bot non fanno finta di pensare
				"prepare":
					ban_ms = int(kv[1]) * 1000
					edit_ms = ban_ms
					fixed.append_array(["ban_secs", "edit_secs"])
				"turn":
					turn_ms = int(kv[1]) * 1000
					free_ms = turn_ms
					fixed.append_array(["turn_min", "free_min"])
	Engine.max_fps = 30
	var err := tcp.listen(port, bind)
	if err != OK:
		printerr("Porta %d non disponibile: %s" % [port, error_string(err)])
		get_tree().quit(1)
		return
	if accounts != "":
		var t := Timer.new()
		t.wait_time = WORDS_S
		t.timeout.connect(_learn_words)
		add_child(t)
		t.start()
		_learn_words()
		var l := Timer.new()
		l.wait_time = 5.0
		l.timeout.connect(_tell_live)
		add_child(l)
		l.start()
	print("Server Treasure Rush %s in ascolto su %s:%d" % [P.version(), bind, port])


## Chi sta giocando adesso, per il pannello amministratore: appena cambia, e comunque ogni 30 secondi.
var live_told := ""
var live_at := 0

func _tell_live() -> void:
	var tables: Array = []
	for r in rooms.values():
		var on: bool = r.playing or r.phase != ""
		if r.players.is_empty() or r.ladder and not on:
			continue
		tables.append({"ladder": r.ladder, "playing": on, "bot": r.players.any(func(x): return x is Bot),
			"users": r.players.filter(func(x): return x.user > 0 and x.conn != null).map(func(x): return x.user)})
	var out := {"seek": seekers.map(func(x): return x.user), "tables": tables, "lobby": conns.filter(func(x): return x.watching).size()}
	var raw := JSON.stringify(out)
	var now := Time.get_ticks_msec()
	if raw == live_told and now - live_at < 30000:
		return
	live_told = raw
	live_at = now
	if (await _account("live", out)).has("down"):
		live_told = ""


## Le parole vietate le sceglie l'amministratore: si richiedono ogni tanto. Se gli account non rispondono restano le ultime.
func _learn_words() -> void:
	var r := await _account("words", {})
	if not r.get("chat") is String:
		return
	var x := RegEx.new()
	rude = x if r.chat != "" and x.compile(r.chat) == OK else null


## Copre le parole vietate con gli asterischi.
func decent(text: String) -> String:
	if rude == null:
		return text
	var out := text
	for m in rude.search_all(text):
		out = out.left(m.get_start()) + "*".repeat(m.get_end() - m.get_start()) + out.substr(m.get_end())
	return out


func _process(_dt: float) -> void:
	var now := Time.get_ticks_msec()
	while tcp.is_connection_available():
		var stream := tcp.take_connection()
		if conns.size() >= MAX_CONNECTIONS:
			stream.disconnect_from_host()
			continue
		var c := Conn.new()
		c.ws.inbound_buffer_size = 16384
		c.ws.outbound_buffer_size = 1 << 20
		c.ws.heartbeat_interval = 10.0
		if c.ws.accept_stream(stream) == OK:
			conns.append(c)
	for c in conns.duplicate():
		_poll(c, now)
	for pl in tokens.values():
		_check_time(pl, now)
	_match(now)
	for r in rooms.values():
		if r.phase != "" and now > r.until:
			_next_phase(r)
		if not r.playing and now - r.touched > idle_ms:
			_close(r, "La stanza è scaduta.")
		for k in r.knocks.duplicate():
			if now - k.at > KNOCK_MS:
				_unknock(k, "Nessuna risposta: riprova o scegli un'altra stanza.")
	if now - list_at > 1000:
		list_at = now
		_push_list()


func _poll(c: Conn, now: int) -> void:
	c.ws.poll()
	var st := c.ws.get_ready_state()
	if st == WebSocketPeer.STATE_CLOSED:
		# Una chiusura pulita e' un abbandono: il messaggio "leave" puo' non fare in tempo a essere letto.
		if c.player != null and c.ws.get_close_code() == 1000:
			_leave(c.player, "L'avversario è uscito.")
		_drop(c)
		return
	if c.player == null and c.knock == null and c.seek == null and not c.watching and now - c.born > 15_000:
		c.ws.close(1000, "inattivo")
		if now - c.born > 20_000:
			_drop(c)
		return
	if now / 1000 != c.second:
		c.second = now / 1000
		c.count = 0
	while st == WebSocketPeer.STATE_OPEN and c.ws.get_available_packet_count() > 0:
		c.count += 1
		var raw := c.ws.get_packet()
		if c.count > 40:
			c.ws.close(1008, "troppi messaggi")
			_drop(c)
			return
		var msg := P.decode(raw)
		if msg.get("t") is String:
			_handle(c, msg)


func _drop(c: Conn) -> void:
	conns.erase(c)
	_unseek(c)
	if c.knock != null:
		_unknock(c.knock, "")
	var pl: Player = c.player
	c.player = null
	if pl == null or pl.conn != c:
		return
	pl.conn = null
	pl.lost_at = Time.get_ticks_msec()
	_tell_foe(pl, {"t": "peer", "on": false, "secs": grace_ms / 1000})


func _check_time(pl: Player, now: int) -> void:
	if pl.room == null:
		return
	if pl.lost_at > 0:
		if now - pl.lost_at > grace_ms:
			_leave(pl, "L'avversario non è rientrato in tempo.")
		return
	if pl.slow(now):
		_time_up(pl)
	elif pl.pending != "" and now > pl.deadline:
		pl.strikes += 1
		if pl.strikes >= MAX_STRIKES:
			pl.raw({"t": "gone", "text": "Troppe mosse scadute: hai perso.", "win": false})
			_leave(pl, "L'avversario non risponde più.")
		else:
			pl.reply(null)


## Scalata: il tempo del turno e' finito, l'altro vince.
func _time_up(pl: Player) -> void:
	pl.raw({"t": "gone", "text": "Hai finito il tempo del turno: hai perso a tavolino.", "win": false})
	_leave(pl, "L'avversario ha finito il tempo del turno: vinci a tavolino.")


func _handle(c: Conn, msg: Dictionary) -> void:
	var pl: Player = c.player
	match msg.t:
		"resume":
			if pl == null and c.knock == null and c.seek == null and not c.watching and not c.checking:
				_enter(c, msg)
		"create", "join":
			if pl == null and c.knock == null and c.seek == null and not c.watching and await _known(c, msg):
				_enter(c, msg)
		"list":
			if pl == null and c.knock == null and c.seek == null and not c.watching and not c.checking:
				_watch(c, msg)
		"knock":
			if pl == null and c.knock == null and c.seek == null and not c.watching and await _known(c, msg):
				_knock(c, msg)
		"ladder":
			if pl == null and c.knock == null and c.seek == null and not c.watching and await _known(c, msg):
				await _seek(c, msg)
		"ban", "deck":
			if pl != null:
				_prepare(pl, msg)
		"admit":
			if pl != null and msg.get("n") is int:
				for k in pl.room.knocks.duplicate():
					if k.n == msg.n:
						_admit(k, msg.get("ok") == true)
		"answer":
			if pl == null:
				return
			if msg.get("got") is int:
				while not pl.outbox.is_empty() and pl.outbox[0].seq <= msg.got:
					pl.outbox.pop_front()
			if pl.pending != "" and msg.get("n") is int and msg.n == pl.asked:
				if msg.get("over") == true and pl.room.turn_ms > 0:   # lo dice il suo gioco: qui c'e' ancora il margine
					_time_up(pl)
					return
				pl.strikes = pl.strikes + 1 if msg.get("late") == true else 0
				if pl.strikes >= MAX_STRIKES:
					pl.raw({"t": "gone", "text": "Troppe mosse scadute: hai perso.", "win": false})
					_leave(pl, "L'avversario non risponde più.")
				else:
					pl.reply(msg.get("what"))
		"seen":
			if pl != null and pl.room.playing and msg.get("n") is int and msg.n == pl.asked:
				pl.started()
		"clock":   # era fermo (scheda nascosta, telefono in tasca): vuole i tempi di adesso
			if pl != null and pl.room.playing:
				if pl.pending != "":
					pl.raw(pl.time_left("time"))
				for x in pl.room.players:
					if x != pl:
						x.show_clock()
		"chat":
			var text := P.clean_chat(msg.get("text"))
			if pl == null or text == "" or pl.room.players.size() < 2:
				return
			var now := Time.get_ticks_msec()
			pl.talked = pl.talked.filter(func(at): return now - at < P.CHAT_MS)
			if pl.talked.size() >= P.CHAT_MANY:
				return
			pl.talked.append(now)
			for x in pl.room.players:
				if x != pl and x.chat:
					x.post({"t": "chat", "text": decent(text)})
		"rematch":
			if pl == null or pl.room.playing or pl.room.ladder or pl.room.players.size() < 2:
				return
			pl.again = true
			if pl.room.players.all(func(x): return x.again):
				pl.room.start()
		"leave":
			if c.knock != null:
				_unknock(c.knock, "")
			_unseek(c)
			if pl != null:
				_leave(pl, "L'avversario ha abbandonato.")


func _enter(c: Conn, msg: Dictionary) -> void:
	if msg.get("v") != P.version():
		_refuse(c, "Hai una versione diversa del gioco: scarica l'ultima.")
		return
	if msg.t == "resume":
		var old: Player = tokens.get(msg.get("token")) if msg.get("token") is String else null
		if old == null:
			c.ws.send(P.encode({"t": "gone", "text": "La partita non c'è più.", "win": false}))
			return
		if old.conn != null:
			old.conn.player = null
			old.conn.ws.close()
		old.conn = c
		c.player = old
		if old.lost_at > 0:
			old.deadline += Time.get_ticks_msec() - old.lost_at
		old.lost_at = 0
		old.raw({"t": "resumed"})
		var got: int = msg.got if msg.get("got") is int else 0
		for m in old.outbox:
			if m.seq > got:
				old.raw(m)
		for k in old.room.knocks:
			old.raw({"t": "knock", "n": k.n, "name": k.name, "look": k.look})
		for x in old.room.players:
			if x != old and old.room.playing:
				x.show_clock()
		_tell_foe(old, {"t": "peer", "on": true})
		return
	var err := P.deck_error(msg.get("deck"))
	if err != "":
		_refuse(c, err)
		return
	var room: Room
	if msg.t == "create":
		if rooms.size() >= MAX_ROOMS:
			_refuse(c, "Il server è pieno, riprova tra poco.")
			return
		room = Room.new()
		room.report = _report
		last_id += 1
		room.id = last_id
		# Chi ha una versione senza elenco non sa rispondere alle richieste: stanza nascosta.
		room.vis = msg.vis if msg.get("vis") is String and msg.vis in P.VISIBILITY else "hidden"
		room.rules = P.clean_rules(msg.get("rules"))
		var pace: int = P.PACES[room.rules.pace][1]
		# Con pochi secondi a turno le animazioni pesano di piu': il margine raddoppia. Il conto vero lo tiene il gioco.
		room.slack_ms = slack_ms * (2 if pace > 0 else 1)
		room.tight_ms = mini(3000, slack_ms)
		room.move_ms = ENDLESS_MS if pace < 0 else move_ms
		room.think_ms = room.move_ms + room.slack_ms
		while room.code == "" or rooms.has(room.code):
			room.code = "%s-%d" % [WORDS.pick_random(), randi_range(10, 99)]
		rooms[room.code] = room
	else:
		var code: String = msg.code.strip_edges().to_upper().replace(" ", "-").left(20) if msg.get("code") is String else ""
		room = rooms.get(code)
		if room == null or room.players.size() != 1:
			c.misses += 1
			_refuse(c, "Nessuna stanza libera con questo codice.")
			if c.misses >= 10:
				c.ws.close(1008, "troppi tentativi")
			return
	if msg.user > 0 and room.players.any(func(x): return x.user == msg.user):
		_refuse(c, "Questa stanza è tua: per giocare serve un altro account.")
		return
	_seat(c, room, P.clean_name(msg.get("name")), msg.deck, msg.user, msg.get("chat") == true, msg.look)


func _seat(c: Conn, room: Room, who: String, deck: Array, user: int, chat: bool, look: Dictionary) -> void:
	var pl := Player.new()
	pl.chat = chat
	pl.user = user
	pl.look = look
	pl.conn = c
	pl.room = room
	pl.name = who
	pl.deck = deck
	pl.token = crypto.generate_random_bytes(16).hex_encode()
	c.player = pl
	tokens[pl.token] = pl
	room.players.append(pl)
	room.touched = Time.get_ticks_msec()
	pl.raw({"t": "room", "code": room.code, "token": pl.token, "secs": room.move_ms / 1000})
	if room.players.size() == 2:
		for k in room.knocks.duplicate():
			_unknock(k, "La stanza ha appena iniziato con un altro giocatore.")
		print("Partita iniziata, stanze aperte: %d" % rooms.size())
		var pace: int = P.PACES[room.rules.pace][1]
		room.turn_ms = free_ms if pace == 0 else maxi(0, pace * 1000)
		room.start()


# ---------------------------------------------------------------- account

## Domanda ad account/server.py. Dizionario con "error" se non va.
func _account(what: String, data: Dictionary) -> Dictionary:
	var http := HTTPRequest.new()
	http.timeout = 8.0
	add_child(http)
	var out := {"error": "Gli account non rispondono: riprova tra poco.", "down": true}
	if http.request("%s/internal/%s" % [accounts, what], ["Content-Type: application/json", "X-Key: " + key], HTTPClient.METHOD_POST, JSON.stringify(data)) == OK:
		var r: Array = await http.request_completed
		var got: Variant = JSON.parse_string(r[3].get_string_from_utf8()) if r[0] == HTTPRequest.RESULT_SUCCESS else null
		if got is Dictionary and r[1] < 500:
			out = got
	http.queue_free()
	return out


## Controlla il biglietto dell'account e scrive nel messaggio chi e'. Nome e numero li decide il server.
func _known(c: Conn, msg: Dictionary) -> bool:
	msg.user = 0
	msg.look = {}
	if accounts == "":
		return true
	if c.checking:
		return false
	if msg.get("v") != P.version():
		return true  # verra' rifiutato con l'invito ad aggiornare
	if not msg.get("ticket") is String:
		_refuse(c, "Per giocare online serve un account.")
		return false
	c.checking = true
	var r := await _account("ticket", {"ticket": msg.ticket.left(100)})
	c.checking = false
	if not c in conns:
		return false
	if r.has("error"):
		_refuse(c, r.error)
		return false
	msg.user = int(r.id)
	msg.name = r.name
	msg.look = P.clean_look(r)
	if r.has("free_min") and not "free_min" in fixed:   # lo sceglie l'amministratore: vale dalla prossima partita
		free_ms = int(r.free_min) * 60_000
	return true


## Salva il risultato. Se gli account non rispondono riprova un paio di volte.
func _report(room: Room, winner: int, reason: String) -> void:
	if accounts == "" or room.players.size() != 2:
		return
	if room.ladder:
		_climbed(room, winner, reason)
		if room.players.any(func(x): return x is Bot):
			return   # lo storico delle partite online e' solo tra persone
	var data := {"p0": room.players[0].user, "p1": room.players[1].user, "winner": winner, "turns": room.duel.turn if room.duel != null else 0,
		"secs": (Time.get_ticks_msec() - room.began) / 1000, "reason": reason, "rules": room.rules.merged({"ladder": true}) if room.ladder else room.rules}
	for i in 3:
		if not (await _account("match", data)).has("down"):
			return
		await get_tree().create_timer(10.0).timeout
	printerr("Risultato di una partita non salvato.")


# ---------------------------------------------------------------- Scalata

## Mette in coda chi vuole giocare. Punti, Token, carte e mazzo arrivano dal server degli account, mai dal gioco.
func _seek(c: Conn, msg: Dictionary) -> void:
	if msg.get("v") != P.version():
		_refuse(c, "Hai una versione diversa del gioco: scarica l'ultima.")
		return
	if msg.user == 0:
		_refuse(c, "Per la Scalata serve un account.")
		return
	c.checking = true
	var r := await _account("ladder_enter", {"user": msg.user})
	c.checking = false
	if not c in conns or c.player != null or c.seek != null:
		return
	if r.has("error"):
		_refuse(c, r.error)
		return
	if seekers.any(func(x): return x.user == msg.user) or rooms.values().any(func(x): return x.ladder and (x.playing or x.phase != "") and x.players.any(func(y): return y.user == msg.user)):
		_refuse(c, "Stai già giocando la Scalata su un altro dispositivo.")
		return
	if rooms.size() >= MAX_ROOMS:
		_refuse(c, "Il server è pieno, riprova tra poco.")
		return
	var s := Seeker.new()
	s.conn = c
	s.name = msg.name
	s.user = msg.user
	s.look = msg.look
	s.chat = msg.get("chat") == true
	s.climb = _climb(r)
	c.seek = s
	seekers.append(s)
	s.bots = r.get("bots") != false
	_tell_seeker(s)


func _tell_seeker(s: Seeker) -> void:
	s.conn.ws.send(P.encode({"t": "seeking", "secs": seek_ms / 1000, "bots": s.bots}))


## Dal server degli account i numeri arrivano con la virgola.
func _climb(r: Dictionary) -> Dictionary:
	var out := {"points": int(r.points), "tokens": int(r.tokens), "deck": r.deck, "pool": {}, "limits": {}, "bannable": []}
	for k in r.get("pool", {}):
		out.pool[k] = int(r.pool[k])
	for k in r.get("limits", {}):
		out.limits[k] = int(r.limits[k])
	out.bannable = r.get("bannable", [])
	out.times = r.get("times", {})
	return out


func _unseek(c: Conn) -> void:
	if c.seek != null:
		seekers.erase(c.seek)
		c.seek.conn = null
		c.seek = null
		c.born = Time.get_ticks_msec()


## Prima si cercano due persone della stessa divisione, o vicine di punti. Chi aspetta troppo trova un bot,
## se l'amministratore non li ha spenti: lo si richiede ogni volta, cosi' vale anche per chi sta gia' cercando.
func _match(now: int) -> void:
	for a in seekers.duplicate():
		if a.conn == null or a.calling:
			continue
		for b in seekers:
			if b == a or b.calling or b.user == a.user:
				continue
			var near: bool = absi(a.climb.points - b.climb.points) <= NEAR or P.rank_index(a.climb.points) / 3 == P.rank_index(b.climb.points) / 3
			var again: bool = met.has(a.user) and met[a.user][0] == b.user and now - met[a.user][1] < AGAIN_MS
			if near and not again:
				met[a.user] = [b.user, now]
				met[b.user] = [a.user, now]
				_open_ladder([_climber(a), _climber(b)])
				break
		if a.conn != null and now - a.at > seek_ms:
			a.calling = true
			_call_bot(a)


func _climber(s: Seeker) -> Player:
	var pl := Player.new()
	pl.conn = s.conn
	pl.name = s.name
	pl.user = s.user
	pl.look = s.look
	pl.chat = s.chat
	pl.climb = s.climb
	pl.deck = s.climb.deck
	pl.token = crypto.generate_random_bytes(16).hex_encode()
	_unseek(s.conn)
	pl.conn.player = pl
	tokens[pl.token] = pl
	return pl


func _call_bot(s: Seeker) -> void:
	var r := await _account("ladder_bot", {"user": s.user})
	if s.conn == null:
		return   # nel frattempo ha annullato
	if r.has("error"):
		var c: Conn = s.conn
		_unseek(c)
		_refuse(c, r.error)
		return
	if r.get("off") == true:
		s.calling = false
		s.at = Time.get_ticks_msec()
		if s.bots:
			s.bots = false
			_tell_seeker(s)
		return
	var bot := Bot.new()
	bot.name = P.clean_name(r.name)
	bot.look = {"avatar": str(r.avatar).left(20), "awards": []}
	bot.climb = _climb(r)
	bot.climb.limits = s.climb.limits
	bot.climb.bannable = s.climb.bannable
	bot.climb.pool = _bot_pool(r.deck)
	bot.deck = r.deck
	bot.brain = Thinker.make(int(r.brain))
	if "budget" in bot.brain:
		bot.brain.budget = 2500          # qui pensa a pezzetti, per non fermare le altre partite
		bot.brain.breath = func(): await get_tree().process_frame
	if bot_wait != Vector2.ZERO:
		bot.brain.delay = func(): await get_tree().create_timer(randf_range(bot_wait.x, bot_wait.y)).timeout
	_open_ladder([_climber(s), bot])


## Un tempo della Scalata in millisecondi: quello del pannello amministratore, se non e' stato scelto all'avvio.
func _time(climb: Dictionary, what: String, usual: int, unit := 1000) -> int:
	return usual if what in fixed or not climb.times.has(what) else int(climb.times[what]) * unit


## Le carte di un bot: il suo mazzo e delle Comuni degli stessi colori, per sostituire quelle bannate.
func _bot_pool(deck: Array) -> Dictionary:
	var out := {}
	var colours := {}
	for id in deck:
		out[id] = out.get(id, 0) + 1
		colours[P.DB.cards()[id].colore] = true
	for id in P.DB.cards():
		var c: Dictionary = P.DB.cards()[id]
		if not out.has(id) and colours.has(c.colore) and c.rarita.begins_with("Comune") and c.costo in [3, 4, 5, 6]:
			out[id] = 1
	return out


func _open_ladder(two: Array) -> void:
	var room := Room.new()
	last_id += 1
	room.id = last_id
	room.code = "SCALATA %d" % last_id   # con lo spazio: nessun codice scritto a mano puo' trovarla
	room.ladder = true
	room.report = _report
	room.rules = {"goal": 5, "escalate": 10, "tokens": 10, "advantage": "costo", "open_slot_hits": true}
	room.move_ms = move_ms
	room.tight_ms = mini(3000, slack_ms)
	room.think_ms = move_ms + slack_ms
	room.turn_ms = _time(two[0].climb, "turn_min", turn_ms, 60_000)
	room.slack_ms = slack_ms
	room.edit_ms = _time(two[0].climb, "edit_secs", edit_ms)
	var secs := _time(two[0].climb, "ban_secs", ban_ms) / 1000
	room.players = two
	rooms[room.code] = room
	for pl in two:
		pl.room = room
		pl.raw({"t": "room", "code": room.code, "token": pl.token, "secs": move_ms / 1000})
	room.phase = "ban"
	room.until = Time.get_ticks_msec() + secs * 1000
	var list: Array = two[0].climb.bannable
	for pl in two:
		if pl is Bot:
			# Un bot banna cio' che non usa lui.
			var picks := list.filter(func(id): return not id in pl.deck)
			pl.ban = picks.pick_random() if not picks.is_empty() else ""
		else:
			pl.post({"t": "ban", "foe": room.rival(pl), "list": list, "secs": secs})
	if list.is_empty():
		_next_phase(room)


## Risposte della preparazione: la carta da bannare, poi il mazzo ritoccato.
func _prepare(pl: Player, msg: Dictionary) -> void:
	var room: Room = pl.room
	if msg.t == "ban" and room.phase == "ban" and pl.ban == null:
		var id: Variant = msg.get("card")
		pl.ban = id if id is String and id in pl.climb.bannable else ""
		if room.players.all(func(x): return x.ban != null):
			_next_phase(room)
	elif msg.t == "deck" and room.phase == "edit" and not pl.ready:
		var err := P.ladder_error(msg.get("deck"), P.ladder_usable(pl.climb.pool, pl.climb.limits, room.bans))
		if err != "":
			pl.raw({"t": "deck_bad", "text": err})
			return
		pl.deck = msg.deck
		pl.ready = true
		if room.players.all(func(x): return x.ready):
			_next_phase(room)


func _next_phase(room: Room) -> void:
	if room.phase == "ban":
		room.phase = "edit"
		room.until = Time.get_ticks_msec() + room.edit_ms
		for pl in room.players:
			if pl.ban is String and pl.ban != "" and not pl.ban in room.bans:
				room.bans.append(pl.ban)
		for pl in room.players:
			# Se il tempo scade vale questo: il mazzo senza le bannate, completato con altre sue carte.
			# I prestiti stanno solo in questa copia della raccolta, che finisce con il duello.
			var loans := P.ladder_loans(pl.deck, P.ladder_usable(pl.climb.pool, pl.climb.limits, room.bans), pl.climb.limits, room.bans)
			for id in loans:
				pl.climb.pool[id] = pl.climb.pool.get(id, 0) + 1
			pl.deck = P.ladder_repair(pl.deck, P.ladder_usable(pl.climb.pool, pl.climb.limits, room.bans))
			pl.ready = pl is Bot
			var foe = room.players[1 - room.players.find(pl)]
			pl.post({"t": "bans", "mine": pl.ban if pl.ban is String else "", "foe": foe.ban if foe.ban is String else "", "deck": pl.deck,
				"pool": pl.climb.pool, "limits": pl.climb.limits, "loans": loans, "secs": room.edit_ms / 1000})
	else:
		print("Scalata: partita iniziata%s" % (" con un bot" if room.players.any(func(x): return x is Bot) else ""))
		room.start()


## Punti e Token dopo una partita. Se gli account non rispondono riprova: lo stesso risultato vale comunque una volta sola.
func _climbed(room: Room, winner: int, reason: String) -> void:
	var data := {"game": crypto.generate_random_bytes(12).hex_encode(), "players": [], "turns": room.duel.turn if room.duel != null else 0, "quit": reason != "fine"}
	for i in 2:
		var pl: Player = room.players[i]
		var foe: Player = room.players[1 - i]
		if not pl is Bot:
			data.players.append({"user": pl.user, "result": 0 if winner < 0 else (1 if winner == i else -1), "foe": foe.name, "foe_points": foe.climb.points, "bot": foe is Bot, "deck": pl.climb.deck})
			if foe is Bot:
				data.players[-1].foe_deck = foe.climb.deck
	for i in 5:
		if not (await _account("ladder_end", data)).has("down"):
			return
		await get_tree().create_timer(10.0).timeout
	printerr("Risultato della Scalata non salvato.")


# ---------------------------------------------------------------- elenco e richieste

func _watch(c: Conn, msg: Dictionary) -> void:
	if msg.get("v") != P.version():
		_refuse(c, "Hai una versione diversa del gioco: scarica l'ultima.")
		return
	if conns.filter(func(x): return x.watching).size() >= MAX_WATCHERS:
		_refuse(c, "Elenco non disponibile: troppi giocatori collegati.")
		return
	c.watching = true
	c.ws.send(P.encode({"t": "rooms", "rooms": _list()}))


## Cio' che tutti possono vedere: mai il codice, mai le stanze nascoste.
func _list() -> Array:
	var out: Array = []
	for r in rooms.values():
		if r.vis == "hidden" or r.players.is_empty():
			continue
		var full: bool = r.players.size() == 2
		if not full and r.players[0].lost_at > 0:
			continue
		out.append({"id": r.id, "vis": r.vis, "names": r.players.map(func(x): return x.name), "looks": r.players.map(func(x): return x.look), "rules": r.rules,
			"turn": r.duel.turn if r.duel != null else 0, "playing": r.playing})
	return out


func _push_list() -> void:
	var now_list := _list()
	if now_list == listed:
		return
	listed = now_list
	var raw := P.encode({"t": "rooms", "rooms": listed})
	for c in conns:
		if c.watching and c.ws.get_ready_state() == WebSocketPeer.STATE_OPEN:
			c.ws.send(raw)


func _knock(c: Conn, msg: Dictionary) -> void:
	if msg.get("v") != P.version():
		_refuse(c, "Hai una versione diversa del gioco: scarica l'ultima.")
		return
	var err := P.deck_error(msg.get("deck"))
	if err != "":
		_refuse(c, err)
		return
	var room: Room = null
	for r in rooms.values():
		if msg.get("id") is int and r.id == msg.id and r.vis == "open":
			room = r
	if room == null or room.players.size() != 1:
		_refuse(c, "La stanza non è più libera.")
		return
	if msg.user > 0 and room.players[0].user == msg.user:
		_refuse(c, "Questa stanza è tua: per giocare serve un altro account.")
		return
	if room.knocks.size() >= MAX_KNOCKS:
		_refuse(c, "Ci sono già troppe richieste per questa stanza.")
		return
	var k := Knock.new()
	last_id += 1
	k.n = last_id
	k.conn = c
	k.room = room
	k.name = P.clean_name(msg.get("name"))
	k.deck = msg.deck
	k.user = msg.user
	k.look = msg.look
	k.chat = msg.get("chat") == true
	c.knock = k
	room.knocks.append(k)
	c.ws.send(P.encode({"t": "waiting"}))
	room.players[0].raw({"t": "knock", "n": k.n, "name": k.name, "look": k.look})


func _admit(k: Knock, yes: bool) -> void:
	if not yes:
		_unknock(k, "%s ha rifiutato la richiesta." % k.room.players[0].name)
		return
	var c: Conn = k.conn
	var room: Room = k.room
	if room.players.size() != 1:
		return
	_unknock(k, "")
	_seat(c, room, k.name, k.deck, k.user, k.chat, k.look)


## Toglie una richiesta. Con un testo avvisa anche chi l'aveva mandata.
func _unknock(k: Knock, text: String) -> void:
	k.room.knocks.erase(k)
	k.conn.knock = null
	k.conn.born = Time.get_ticks_msec()
	if text != "":
		_refuse(k.conn, text)
	for x in k.room.players:
		x.raw({"t": "unknock", "n": k.n})
	k.room = null
	k.conn = null


func _refuse(c: Conn, text: String) -> void:
	c.ws.send(P.encode({"t": "error", "text": text}))


func _tell_foe(pl: Player, msg: Dictionary) -> void:
	for x in pl.room.players:
		if x != pl:
			x.raw(msg)


## Chi esce chiude la stanza. A partita in corso l'altro vince.
func _leave(pl: Player, text: String) -> void:
	_close(pl.room, text, pl)


func _close(room: Room, text: String, by: Player = null) -> void:
	if room.closed:
		return
	var was_playing := room.playing or room.phase != ""
	if was_playing and by != null:
		_report(room, 1 - room.players.find(by), "abbandono")
	room.closed = true
	for k in room.knocks.duplicate():
		_unknock(k, "La stanza è stata chiusa.")
	room.playing = false
	room.phase = ""
	rooms.erase(room.code)
	if room.duel != null:
		room.duel.aborted = true
	for x in room.players:
		if x != by:
			x.raw({"t": "gone", "text": text, "win": was_playing and by != null})
		tokens.erase(x.token)
		if x.conn != null:
			x.conn.player = null
			x.conn.born = Time.get_ticks_msec()
			x.conn = null
	for x in room.players:
		if x.pending != "":
			x.reply(null)
	# Scioglie i riferimenti circolari, altrimenti la memoria non si libera.
	if room.duel != null:
		room.duel.agents = [null, null]
		room.duel.watcher = null
	for x in room.players:
		x.view = null
		x.room = null
		if x is Bot:
			x.brain.delay = Callable()
			x.brain.set("breath", Callable())   # quella normale non ce l'ha
	room.players = []
	room.duel = null
