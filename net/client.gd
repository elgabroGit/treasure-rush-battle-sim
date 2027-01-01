## Collegamento al server. Vive nel menu principale e sopravvive ai cambi di schermata.
extends Node

signal got                    # nuovo messaggio di partita in coda
signal room_ready(code)       # stanza creata o trovata
signal started(info)
signal waiting                # richiesta arrivata all'host, si aspetta la risposta
signal knocked                # e' cambiato l'elenco delle richieste ricevute
signal failed(text)           # rifiuto o collegamento impossibile
signal seeking(secs)          # Scalata: in coda, o e' cambiato "bots"
signal preparing              # Scalata: e' cambiata la fase di ban o del mazzo (vedi "prep")
signal refused(text)          # Scalata: mazzo non valido
signal timed(msg)            # il tempo esatto della propria domanda
signal talk                   # nuovo messaggio nella chat
signal line(text)             # stato della linea, vuoto quando e' tutto a posto

const P := preload("res://net/protocol.gd")
var bots := true               # Scalata: se manca un avversario arriva un bot
var retry_s := 2.0
const GIVE_UP_S := 115.0

var url := ""
var queue: Array = []
var secs := 90                # tempo per mossa deciso dal server
var gone := {}                # valorizzato quando la partita viene chiusa
var ws: WebSocketPeer = null
var hello := {}               # primo messaggio da mandare appena collegati
var token := ""
var last_seq := 0
var last_answer := {}
var thinking := 0             # numero della domanda sullo schermo, 0 se nessuna
var chat: Array = []          # messaggi con l'avversario: [mio?, testo]
var talked: Array = []        # quando sono partiti gli ultimi
var again := false            # rivincita chiesta e non ancora iniziata
var knocks: Array = []        # richieste per la propria stanza: {n, name, look}
var lost_for := -1.0          # secondi dalla caduta della linea, -1 se collegati
var retry := 0.0
var opening := 0.0
var closing: Array = []
var brought: Array = []       # il mazzo con cui si e' entrati: dopo i ban si vede cosa e' cambiato
var prep := {}                # Scalata, prima del duello: ultimo messaggio "ban" o "bans", con "foe" e "ends" (quando scade)


static func server_url() -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--server="):
			return a.trim_prefix("--server=")
	var cfg: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/server.json"))
	return cfg.url if cfg is Dictionary else ""


func enter(first: Dictionary) -> void:
	leave()
	hello = first
	hello.v = P.version()
	hello.chat = true
	_open()


## Chiudere il gioco vale come abbandonare: l'altro non resta ad aspettare.
func _exit_tree() -> void:
	leave()
	var t0 := Time.get_ticks_msec()
	while not closing.is_empty() and Time.get_ticks_msec() - t0 < 400:
		_poll_closing()
		OS.delay_msec(5)


func _poll_closing() -> void:
	for x in closing.duplicate():
		x.poll()
		while x.get_available_packet_count() > 0:
			x.get_packet()
		if x.get_ready_state() == WebSocketPeer.STATE_CLOSED:
			closing.erase(x)


func _open() -> void:
	opening = 0.0
	ws = WebSocketPeer.new()
	ws.inbound_buffer_size = 1 << 20
	ws.heartbeat_interval = 10.0
	if ws.connect_to_url(url) != OK:
		ws = null
		if token == "":
			failed.emit("Indirizzo del server non valido.")


func leave() -> void:
	if ws != null and ws.get_ready_state() == WebSocketPeer.STATE_OPEN:
		ws.send(P.encode({"t": "leave"}))
		ws.close()
		closing.append(ws)  # va seguita finche' il saluto non e' arrivato
	_reset()
	queue.clear()
	gone = {}


func _reset() -> void:
	ws = null
	token = ""
	hello = {}
	last_seq = 0
	last_answer = {}
	thinking = 0
	again = false
	knocks = []
	chat = []
	prep = {}
	lost_for = -1.0


## "over": nella Scalata e' finito il tempo del turno intero, la partita e' persa.
func answer(n: int, what: Variant, late := false, over := false) -> void:
	thinking = 0
	last_answer = {"t": "answer", "n": n, "what": what, "late": late, "got": last_seq}
	if over:
		last_answer.over = true
	_send(last_answer)


## La domanda e' sullo schermo: il server comincia a contare da qui.
func seen(n: int) -> void:
	thinking = n
	_send({"t": "seen", "n": n})


## Il gioco era fermo: chiede al server i tempi di adesso.
func ask_time() -> void:
	_send({"t": "clock"})


func admit(n: int, yes: bool) -> void:
	knocks = knocks.filter(func(k): return k.n != n)
	_send({"t": "admit", "n": n, "ok": yes})
	knocked.emit()


## Scalata: la carta da bannare (vuoto = nessuna), poi il mazzo ritoccato.
func ban(id: String) -> void:
	last_answer = {"t": "ban", "card": id}   # si rimanda se cade la linea
	_send(last_answer)


func ready_with(deck: Array) -> void:
	last_answer = {"t": "deck", "deck": deck}
	_send(last_answer)


func rematch() -> void:
	again = true
	_send({"t": "rematch"})


## Messaggio all'avversario. Falso se in questo momento non si puo' mandare.
func say(text: String) -> bool:
	text = P.clean_chat(text)
	var now := Time.get_ticks_msec()
	talked = talked.filter(func(at): return now - at < P.CHAT_MS + 1000)  # un po' piu' severo del server
	if text == "" or token == "" or lost_for >= 0.0 or talked.size() >= P.CHAT_MANY:
		return false
	talked.append(now)
	_send({"t": "chat", "text": text})
	chat.append([true, text])
	talk.emit()
	return true


func _send(msg: Dictionary) -> void:
	if ws != null and ws.get_ready_state() == WebSocketPeer.STATE_OPEN:
		ws.send(P.encode(msg))


func _process(dt: float) -> void:
	_poll_closing()
	if lost_for >= 0.0:
		lost_for += dt
		if lost_for > GIVE_UP_S:
			_end({"text": "Collegamento perso.", "win": false})
			return
	if ws == null:
		if token != "":
			retry -= dt
			if retry <= 0.0:
				_open()
		return
	ws.poll()
	match ws.get_ready_state():
		WebSocketPeer.STATE_CONNECTING:
			opening += dt
			if opening > 8.0:
				_lost()
		WebSocketPeer.STATE_OPEN:
			if not hello.is_empty():
				ws.send(P.encode(hello))
				hello = {}
			while ws != null and ws.get_available_packet_count() > 0:
				_receive(P.decode(ws.get_packet()))
		WebSocketPeer.STATE_CLOSED:
			_lost()


func _lost() -> void:
	ws = null
	if token == "":
		_reset()
		failed.emit("Il server non risponde. Riprova tra poco.")
		return
	if lost_for < 0.0:
		lost_for = 0.0
	line.emit("Collegamento perso: provo a rientrare...")
	hello = {"t": "resume", "v": P.version(), "token": token, "got": last_seq}
	retry = retry_s


func _end(info: Dictionary) -> void:
	_reset()
	gone = info
	got.emit()


func _receive(msg: Dictionary) -> void:
	if msg.has("seq"):
		if msg.seq <= last_seq:
			return
		last_seq = msg.seq
	match msg.get("t"):
		"room":
			token = msg.token
			secs = msg.secs
			room_ready.emit(msg.code)
		"error":
			_reset()
			failed.emit(msg.text)
		"seeking":
			bots = msg.get("bots") != false
			seeking.emit(msg.secs)
		"ban", "bans":
			var foe: Dictionary = prep.get("rival", {})
			prep = msg
			prep.rival = msg.foe if msg.t == "ban" else foe
			prep.ends = Time.get_ticks_msec() + int(msg.secs) * 1000
			last_answer = {}
			preparing.emit()
		"deck_bad":
			last_answer = {}
			refused.emit(msg.text)
		"waiting":
			waiting.emit()
		"knock":
			knocks.append({"n": msg.n, "name": msg.name, "look": P.clean_look(msg.get("look"))})
			knocked.emit()
		"unknock":
			knocks = knocks.filter(func(k): return k.n != msg.n)
			knocked.emit()
		"resumed":
			knocks = []  # il server rimanda quelle ancora valide
			knocked.emit()
			lost_for = -1.0
			line.emit("")
			if not last_answer.is_empty():
				last_answer.got = last_seq
				_send(last_answer)
			if thinking > 0:
				_send({"t": "seen", "n": thinking})
			_send({"t": "clock"})
			if again:
				_send({"t": "rematch"})
		"peer":
			line.emit("" if msg.on else "L'avversario ha perso la linea: ha %d secondi per rientrare." % msg.secs)
		"chat":
			chat.append([false, P.clean_chat(msg.text)])
			talk.emit()
		"gone":
			_end(msg)
		"start":
			queue.clear()
			knocks = []
			last_answer = {}
			again = false
			prep = {}
			started.emit(msg)
		"time":
			timed.emit(msg)
		"ev", "ask", "clock":   # anche l'orologio dell'avversario aspetta il suo turno, dopo le animazioni
			msg.at = Time.get_ticks_msec()
			queue.append(msg)
			got.emit()
