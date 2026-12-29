## Elenco delle stanze, aggiornato dal server. Collegamento separato da quello di gioco.
extends Node

signal changed

const P := preload("res://net/protocol.gd")
const RETRY_S := 3.0

var url := ""
var rooms: Array = []
var state := "Cerco le partite..."   # vuoto quando l'elenco e' aggiornato
var ws: WebSocketPeer = null
var asked := false
var retry := 0.0
var opening := 0.0


func _process(dt: float) -> void:
	if ws == null:
		retry -= dt
		if retry <= 0.0:
			asked = false
			opening = 0.0
			ws = WebSocketPeer.new()
			ws.inbound_buffer_size = 1 << 18
			ws.heartbeat_interval = 10.0
			if ws.connect_to_url(url) != OK:
				_lost()
		return
	ws.poll()
	match ws.get_ready_state():
		WebSocketPeer.STATE_CONNECTING:
			opening += dt
			if opening > 8.0:
				_lost()
		WebSocketPeer.STATE_OPEN:
			if not asked:
				asked = true
				ws.send(P.encode({"t": "list", "v": P.version()}))
			while ws != null and ws.get_available_packet_count() > 0:
				var msg := P.decode(ws.get_packet())
				if msg.get("t") == "rooms" and msg.get("rooms") is Array:
					rooms = msg.rooms
					state = ""
					changed.emit()
				elif msg.get("t") == "error":
					rooms = []
					state = str(msg.get("text", ""))
					set_process(false)
					changed.emit()
		WebSocketPeer.STATE_CLOSED:
			_lost()


func _lost() -> void:
	ws = null
	retry = RETRY_S
	rooms = []
	state = "Il server non risponde: riprovo..."
	changed.emit()


func _exit_tree() -> void:
	if ws != null:
		ws.close()
		ws.poll()
