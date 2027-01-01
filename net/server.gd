## Server delle partite online: stanze con codice, partita gestita qui, ai giocatori solo cio' che vedono.
## godot --headless --path . res://net/server.tscn -- --port=8787 --bind=127.0.0.1
extends Node

const P := preload("res://net/protocol.gd")
const Duel := preload("res://core/duel.gd")

const WORDS := ["LUPO", "DRAGO", "ORSO", "FALCO", "TIGRE", "CORVO", "VOLPE", "GUFO", "SQUALO", "CERVO", "LINCE", "PUMA",
	"COBRA", "TORO", "GRIFO", "IDRA", "KRAKEN", "FENICE", "CHIMERA", "DELFINO", "NARVALO", "TASSO", "PANDA", "RAGNO"]
const MAX_CONNECTIONS := 200
const MAX_ROOMS := 100
const MAX_WATCHERS := 100      # chi guarda l'elenco non toglie il posto a chi gioca
const MAX_KNOCKS := 5          # richieste in attesa per stanza
const KNOCK_MS := 60_000      # tempo per rispondere a una richiesta
const MAX_STRIKES := 3        # mosse scadute di fila prima di perdere

var port := 8787
var bind := "127.0.0.1"
var move_ms := 90_000
var slack_ms := 30_000        # margine per le animazioni ancora in corso dal giocatore
var grace_ms := 120_000       # tempo per rientrare dopo una disconnessione
var idle_ms := 1_800_000      # vita di una stanza senza partita in corso

var tcp := TCPServer.new()
var conns: Array = []
var rooms := {}
var tokens := {}              # token -> giocatore
var crypto := Crypto.new()
var last_id := 0
var accounts := ""            # indirizzo di account/server.py; vuoto: si gioca senza account
var key := OS.get_environment("INTERNAL_KEY")
var listed: Array = []        # ultimo elenco mandato
var list_at := 0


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
	var lost_at := 0          # quando e' caduta la linea, 0 se connesso
	var strikes := 0
	var again := false
	var chat := false         # la sua versione ha la chat
	var talked: Array = []    # quando ha mandato gli ultimi messaggi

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
		deadline = Time.get_ticks_msec() + room.think_ms
		post({"t": "ask", "n": asked, "kind": kind, "snap": view.snapshot(), "info": info})
		return await answered

	func reply(what: Variant) -> void:
		pending = ""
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
	var touched := Time.get_ticks_msec()
	var began := 0
	var report := Callable()  # registra il risultato negli account

	func start() -> void:
		playing = true
		began = Time.get_ticks_msec()
		players.shuffle()     # chi comincia e' a caso
		duel = Duel.new(players[0].deck, players[1].deck, rules)
		duel.agents = players.duplicate()
		duel.watcher = self
		for i in 2:
			var pl: Player = players[i]
			pl.view = P.View.new(duel, i)
			pl.again = false
			pl.strikes = 0
			pl.outbox.clear()
			pl.post({"t": "start", "rules": duel.rules, "flip": i == 1, "foe": players[1 - i].name, "look": players[1 - i].look, "chat": players[1 - i].chat, "snap": pl.view.snapshot()})
		await duel.run()
		if not closed:
			report.call(self, duel.winner, "fine")
		playing = false
		touched = Time.get_ticks_msec()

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
	Engine.max_fps = 30
	var err := tcp.listen(port, bind)
	if err != OK:
		printerr("Porta %d non disponibile: %s" % [port, error_string(err)])
		get_tree().quit(1)
		return
	print("Server Treasure Rush %s in ascolto su %s:%d" % [P.version(), bind, port])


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
	for r in rooms.values():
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
	if c.player == null and c.knock == null and not c.watching and now - c.born > 15_000:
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
	if pl.pending != "" and now > pl.deadline:
		pl.strikes += 1
		if pl.strikes >= MAX_STRIKES:
			pl.raw({"t": "gone", "text": "Troppe mosse scadute: hai perso.", "win": false})
			_leave(pl, "L'avversario non risponde più.")
		else:
			pl.reply(null)


func _handle(c: Conn, msg: Dictionary) -> void:
	var pl: Player = c.player
	match msg.t:
		"resume":
			if pl == null and c.knock == null and not c.watching and not c.checking:
				_enter(c, msg)
		"create", "join":
			if pl == null and c.knock == null and not c.watching and await _known(c, msg):
				_enter(c, msg)
		"list":
			if pl == null and c.knock == null and not c.watching and not c.checking:
				_watch(c, msg)
		"knock":
			if pl == null and c.knock == null and not c.watching and await _known(c, msg):
				_knock(c, msg)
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
				pl.strikes = pl.strikes + 1 if msg.get("late") == true else 0
				if pl.strikes >= MAX_STRIKES:
					pl.raw({"t": "gone", "text": "Troppe mosse scadute: hai perso.", "win": false})
					_leave(pl, "L'avversario non risponde più.")
				else:
					pl.reply(msg.get("what"))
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
					x.post({"t": "chat", "text": text})
		"rematch":
			if pl == null or pl.room.playing or pl.room.players.size() < 2:
				return
			pl.again = true
			if pl.room.players.all(func(x): return x.again):
				pl.room.start()
		"leave":
			if c.knock != null:
				_unknock(c.knock, "")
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
		room.think_ms = move_ms + slack_ms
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
	pl.raw({"t": "room", "code": room.code, "token": pl.token, "secs": move_ms / 1000})
	if room.players.size() == 2:
		for k in room.knocks.duplicate():
			_unknock(k, "La stanza ha appena iniziato con un altro giocatore.")
		print("Partita iniziata, stanze aperte: %d" % rooms.size())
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
	return true


## Salva il risultato. Se gli account non rispondono riprova un paio di volte.
func _report(room: Room, winner: int, reason: String) -> void:
	if accounts == "" or room.players.size() != 2:
		return
	var data := {"p0": room.players[0].user, "p1": room.players[1].user, "winner": winner, "turns": room.duel.turn,
		"secs": (Time.get_ticks_msec() - room.began) / 1000, "reason": reason, "rules": room.rules}
	for i in 3:
		if not (await _account("match", data)).has("down"):
			return
		await get_tree().create_timer(10.0).timeout
	printerr("Risultato di una partita non salvato.")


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
	var was_playing := room.playing
	if was_playing and by != null:
		_report(room, 1 - room.players.find(by), "abbandono")
	room.closed = true
	for k in room.knocks.duplicate():
		_unknock(k, "La stanza è stata chiusa.")
	room.playing = false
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
	room.players = []
	room.duel = null
