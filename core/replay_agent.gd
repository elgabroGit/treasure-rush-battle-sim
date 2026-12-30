## Pausa a meta' duello (Storia). Sta tra il motore e il giocatore: annota ogni risposta e, quando si riprende,
## ripete da solo quelle gia' date. Stesso numero di partita + stesse risposte = stessa partita, IA compresa.
extends RefCounted

var player: Object              # chi risponde davvero (ui/duel_screen.gd)
var moves: Array                # risposte gia' date: numeri, null (fine posizionamento) o [posto in mano, slot]
var noted := Callable()         # chiamata a ogni risposta nuova, per salvarla
var live := Callable()          # chiamata quando si torna a giocare davvero
var at := 0
var playing := false


func _init(who: Object, done: Array) -> void:
	player = who
	moves = done


## Prima dell'ultima risposta salvata si torna dal vivo: cosi' si rivede che cosa ha provocato.
func start() -> void:
	if not playing and at >= moves.size() - 1:
		playing = true
		if live.is_valid():
			live.call()


## C'e' ancora una risposta salvata? "good" dice se ha senso adesso: se no, da qui si gioca davvero.
func _saved(good: Callable) -> bool:
	start()
	if at >= moves.size():
		return false
	if good.call(moves[at]):
		at += 1
		return true
	moves.resize(at)
	start()
	return false


func _note(move: Variant) -> void:
	moves.append(move)
	at = moves.size()
	if noted.is_valid():
		noted.call()


static func _number(m: Variant) -> bool:
	return m is int or m is float


func choose_voids(d, p: int, most: int, need: int) -> int:
	if _saved(_number):
		return int(moves[at - 1])
	var n: int = await player.choose_voids(d, p, most, need)
	if not d.over():
		_note(n)
	return n


func choose_play(d, p: int) -> Variant:
	var hand: Array = d.sides[p].hand
	var good := func(m): return m == null or (m is Array and m.size() == 2 and _number(m[0]) and _number(m[1])
		and int(m[0]) >= 0 and int(m[0]) < hand.size() and d.can_play(p, hand[int(m[0])], int(m[1])))
	if _saved(good):
		var m: Variant = moves[at - 1]
		return null if m == null else {"card": hand[int(m[0])], "slot": int(m[1])}
	var play: Variant = await player.choose_play(d, p)
	if not d.over():
		_note(null if play == null else [hand.find(play.card), play.slot])
	return play


func choose(d, p: int, req: Dictionary) -> int:
	if _saved(_number):
		return int(moves[at - 1])
	var n: int = await player.choose(d, p, req)
	if not d.over():
		_note(n)
	return n


func arrange(d, p: int, req: Dictionary) -> int:
	if _saved(_number):
		return int(moves[at - 1])
	var n: int = await player.arrange(d, p, req)
	if not d.over():
		_note(n)
	return n
