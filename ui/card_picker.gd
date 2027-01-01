## Tutte le carte, da cui sceglierne una cercando per nome. Nel debug anche dove metterla; con "place" -1 solo la carta.
extends ColorRect

signal picked(id, place)       # place: [giocatore, slot], slot -1 = in mano
const DB := preload("res://core/card_db.gd")
const Style := preload("res://ui/style.gd")
const Audio := preload("res://ui/audio.gd")
const CardView := preload("res://ui/card_view.gd")
const PLACES := [[0, -1], [0, 0], [0, 1], [0, 2], [1, -1], [1, 0], [1, 1], [1, 2]]
const PLACE_NAMES := ["La tua mano", "Tuo slot sinistro", "Tuo slot centrale", "Tuo slot destro",
	"Mano avversaria", "Slot avversario sinistro", "Slot avversario centrale", "Slot avversario destro"]

var where := OptionButton.new()
var views := {}


func _init() -> void:
	color = Color(0.01, 0.01, 0.04, 0.95)
	z_index = 200
	size = Vector2(1920, 1080)
	Style.cover(self)


func setup(place: int) -> void:
	var bar := HBoxContainer.new()
	bar.position = Vector2(40, 24)
	bar.size = Vector2(1840, Style.px(50, 80))
	bar.add_theme_constant_override("separation", 16)
	var find := LineEdit.new()
	find.placeholder_text = "Cerca una carta..."
	find.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	find.text_changed.connect(_filter)
	bar.add_child(find)
	for n in PLACE_NAMES:
		where.add_item("Metti in: " + n)
	where.select(maxi(place, 0))
	where.visible = place >= 0
	bar.add_child(where)
	var close := Button.new()
	close.text = "Chiudi"
	close.pressed.connect(func():
		Audio.play("ui_click")
		shut())
	bar.add_child(close)
	add_child(bar)
	var scroll := ScrollContainer.new()
	scroll.position = Vector2(40, Style.px(90, 120))
	scroll.size = Vector2(1840, 1060 - scroll.position.y)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var flow := HFlowContainer.new()
	flow.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(flow)
	add_child(scroll)
	for id in DB.cards():
		if id.ends_with("VOID") and id != DB.VOID_ID:
			continue
		var v := CardView.new(Style.px(150, 190))
		v.small = true
		v.show_face(id)
		v.slides(scroll)
		v.clicked.connect(func():
			Audio.play("card_place")
			picked.emit(id, PLACES[where.selected]))
		flow.add_child(v)
		views[id] = v


func _filter(text: String) -> void:
	for id in views:
		views[id].visible = text == "" or DB.cards()[id].nome.to_lower().contains(text.to_lower())


func shut() -> void:
	hide()
	queue_free()
