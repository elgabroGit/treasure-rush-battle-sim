## Dice al server degli account "il gioco e' aperto, e sono qui": serve solo all'amministratore, per sapere quanti ci sono.
## Il server lo tiene in memoria per un minuto e mezzo e non lo salva (account/people.py, api_alive).
extends Node

const BEAT_S := 30.0

var acc                        # net/account.gd
var where := Callable()        # in che parte del gioco si e': una delle voci di PLACES in account/people.py
var id := ""                   # un numero a caso, nuovo a ogni avvio: distingue due ospiti senza dire chi sono


func _init(account: Node, place: Callable) -> void:
	acc = account
	where = place


func _ready() -> void:
	id = Crypto.new().generate_random_bytes(12).hex_encode()
	var t := Timer.new()
	t.wait_time = BEAT_S
	t.timeout.connect(beat)
	add_child(t)
	t.start()
	get_tree().create_timer(2.0).timeout.connect(beat)


func beat() -> void:
	if is_inside_tree() and acc.on() and not acc.trial() and not acc.acting():   # l'amministratore che impersona non e' quel giocatore
		acc.ask("alive", {"id": id, "where": where.call()}, 8.0)
