## Verso degli scontri: frecce tra gli slot per tutto il turno e, dopo i posizionamenti,
## una scia che attraversa il tavolo e numera gli slot nell'ordine in cui combattono.
## Sta dentro "stage", in coordinate tavolo: nella vista 3D si inclina da sola.
extends Control

const Style := preload("res://ui/style.gd")

var way := 0               # 1 da sinistra a destra, -1 da destra a sinistra
var columns: Array = []    # x dei tre slot
var rows: Array = []       # y delle due file
var middle := 0.0          # y del tracciato, dove passa la scia
var _dir := 1.0            # come way, ma passa piano da un verso all'altro
var _time := 0.0
var _sweep := -1.0         # avanzamento della scia da 0 a 1, -1 ferma
var _fade := 0.0


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func place(x: Array, y: Array, track: float) -> void:
	columns = x
	rows = y
	middle = track


func aim(to: int) -> void:
	if to == way:
		return
	var first := way == 0
	way = to
	if first:
		_dir = to
	else:
		create_tween().tween_property(self, "_dir", float(to), 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## Slot nell'ordine in cui combattono, contati da sinistra di chi guarda.
func order() -> Array:
	return [0, 1, 2] if way >= 0 else [2, 1, 0]


## La scia. "time" e' il tempo per attraversare il tavolo, poi svanisce.
func sweep(time: float) -> void:
	_sweep = 0.0
	_fade = 1.0
	var tw := create_tween()
	tw.tween_property(self, "_sweep", 1.0, time)
	tw.tween_interval(time * 0.45)
	tw.tween_property(self, "_fade", 0.0, time * 0.3)
	tw.tween_callback(func(): _sweep = -1.0)


func _process(dt: float) -> void:
	_time += dt
	queue_redraw()


func _draw() -> void:
	if columns.is_empty() or way == 0:
		return
	# Tra uno slot e l'altro: prima si accende la freccia da cui si comincia, poi la seconda.
	for k in 2:
		var x: float = (columns[k] + columns[k + 1]) / 2.0
		var nth := k if way > 0 else 1 - k
		var glow := pow(maxf(0.0, sin(_time * 2.6 - nth * 0.9)), 3.0)
		for y in rows:
			_chevron(Vector2(x, y), Vector2(8, 24), _dir, Color(Style.GOLD, 0.4 + 0.6 * glow), 5.0)
	if _sweep < 0.0:
		return
	var from: float = columns[order()[0]] - way * 150.0
	var to: float = columns[order()[2]] + way * 150.0
	var head := lerpf(from, to, _sweep)
	for i in 9:
		var x := head - way * i * 34.0
		if (x - from) * way < 0.0:
			break
		_chevron(Vector2(x, middle), Vector2(15, 34), way, Color(Style.GOLD, (1.0 - i / 9.0) * _fade), 9.0)
	for n in 3:
		var at := Vector2(columns[order()[n]], middle)
		var passed := (head - at.x) * way / 90.0   # cresce quando la scia ci passa sopra
		if passed > 0.0:
			_number(at, n + 1, 1.0 + 0.5 * maxf(0.0, 1.0 - passed))


func _chevron(at: Vector2, half: Vector2, dir: float, c: Color, width: float) -> void:
	var tip := Vector2(half.x * dir, 0)
	var line := PackedVector2Array([at + Vector2(-tip.x, -half.y), at + tip, at + Vector2(-tip.x, half.y)])
	draw_polyline(line, Color(c, c.a * 0.25), width * 2.6, true)
	draw_polyline(line, c, width, true)


func _number(at: Vector2, n: int, s: float) -> void:
	var r := 31.0 * s
	draw_circle(at, r, Color(0.03, 0.02, 0.09, 0.95 * _fade))
	draw_arc(at, r, 0.0, TAU, 40, Color(Style.GOLD, _fade), 4.0, true)
	var px := int(38 * s)
	var wide := Style.BOLD_FONT.get_string_size(str(n), HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	draw_string(Style.BOLD_FONT, at + Vector2(-wide / 2.0, px * 0.36), str(n), HORIZONTAL_ALIGNMENT_LEFT, -1, px, Color(Style.GOLD, _fade))
