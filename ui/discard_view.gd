## Le carte negli scarti di un giocatore, dalla piu' recente. Un clic su una carta la mostra in grande.
extends ColorRect

const Style := preload("res://ui/style.gd")
const Audio := preload("res://ui/audio.gd")
const CardView := preload("res://ui/card_view.gd")
const Inspector := preload("res://ui/inspector.gd")

var who := 0                 # 0 = i tuoi, 1 = quelli avversari
var ids: Array = []          # le carte mostrate, nell'ordine in cui si vedono
var head := Label.new()
var flow := HFlowContainer.new()
var scroll := ScrollContainer.new()


func _init(p: int) -> void:
	who = p
	color = Color(0.01, 0.01, 0.04, 0.93)
	z_index = 200
	size = Vector2(1920, 1080)
	Style.cover(self)
	var bar := HBoxContainer.new()
	bar.position = Vector2(40, 24)
	bar.size = Vector2(1840, Style.px(50, 84))
	head.add_theme_font_size_override("font_size", int(Style.px(30, 42)))
	head.add_theme_color_override("font_color", (Style.CYAN if p == 0 else Style.PINK).lightened(0.3))
	head.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.add_child(head)
	var close := Button.new()
	close.text = "Chiudi"
	close.custom_minimum_size = Vector2(Style.px(160, 260), 0)
	close.pressed.connect(func():
		Audio.play("ui_click")
		shut())
	bar.add_child(close)
	add_child(bar)
	scroll.position = Vector2(40, Style.px(96, 130))
	scroll.size = Vector2(1840, 1060 - scroll.position.y)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	flow.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	flow.add_theme_constant_override("h_separation", 14)
	flow.add_theme_constant_override("v_separation", 14)
	scroll.add_child(flow)
	add_child(scroll)


## Riceve gli scarti del motore (l'ultima carta e' la piu' recente). Se non sono cambiati non fa nulla.
func fill(discard: Array) -> void:
	var now := discard.map(func(c): return c.id)
	now.reverse()
	if now == ids and head.text != "":
		return
	ids = now
	for v in flow.get_children():
		v.hide()
		v.queue_free()
	var whose := "I tuoi scarti" if who == 0 else "Scarti avversari"
	head.text = "%s: %s" % [whose, "nessuna carta" if ids.is_empty() else
			("1 carta" if ids.size() == 1 else "%d carte, dalla più recente" % ids.size())]
	for id in ids:
		var v := CardView.new(Style.px(190, 240))
		v.show_face(id)
		v.slides(scroll)
		v.clicked.connect(_read.bind(id))
		v.inspected.connect(_read.bind(id))
		flow.add_child(v)


func _read(id: String) -> void:
	Inspector.open(self, id)


func shut() -> void:
	hide()
	queue_free()
