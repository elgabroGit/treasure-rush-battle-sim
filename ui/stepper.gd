## Un numero con i pulsanti - e +. Tenendo premuto corre da solo.
extends HBoxContainer

signal changed(now)

const Style := preload("res://ui/style.gd")
const Audio := preload("res://ui/audio.gd")

var value := 0
var low := 0
var high := 99
var words := {}                # testo al posto di un numero, es. {0: "Mai"}
var shown := Label.new()
var buttons: Array = []
var held := 0                  # verso in cui sta correndo, 0 = fermo
var next_in := 0.0


func setup(now: int, from: int, to: int, names := {}, width := 0.0) -> void:
	low = from
	high = to
	words = names
	add_theme_constant_override("separation", 6)
	for dir in [-1, 1]:
		var b := Button.new()
		b.text = "−" if dir < 0 else "+"
		b.custom_minimum_size = Vector2(Style.px(44, 72), Style.px(40, 68))
		b.button_down.connect(func():
			Audio.play("ui_click")
			held = dir
			next_in = 0.4
			step(dir))
		b.button_up.connect(func(): held = 0)
		buttons.append(b)
	shown.custom_minimum_size.x = width if width > 0.0 else Style.px(130, 200)
	shown.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	shown.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	add_child(buttons[0])
	add_child(shown)
	add_child(buttons[1])
	show_number(now)


## Cambia il numero mostrato senza avvisare nessuno.
func show_number(n: int) -> void:
	value = clampi(n, low, high)
	shown.text = words.get(value, str(value))


func step(dir: int) -> void:
	var was := value
	show_number(value + dir)
	if value != was:
		changed.emit(value)


func enable(on: bool) -> void:
	for b in buttons:
		b.disabled = not on
	if not on:
		held = 0


func _process(dt: float) -> void:
	if held == 0:
		return
	next_in -= dt
	if next_in <= 0.0:
		next_in = 0.06
		step(held)
