## Finestre a tutto schermo sopra al gioco: carta in grande (telefono) e domande di conferma.
extends ColorRect

signal done(yes)

const DB := preload("res://core/card_db.gd")
const Style := preload("res://ui/style.gd")
const CardView := preload("res://ui/card_view.gd")
const Audio := preload("res://ui/audio.gd")

var opened := Time.get_ticks_msec()
var reading := false
var card: CardView            # solo con zoom(): la carta che vola e quella da cui e' partita
var source: CardView
var closing := false


## La carta grande quanto lo schermo e il testo accanto. "extra": cosa sta succedendo a quella carta adesso.
static func open(parent: Control, id: String, extra := "") -> void:
	if not DB.cards().has(id):
		return
	var me := new()
	me.reading = true
	parent.add_child(me)
	var c: Dictionary = DB.cards()[id]
	var from := Style.left(40)
	var v := CardView.new(700)
	v.show_face(id)
	v.outline(Style.BY_COLOUR[c.colore], 4)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.position = Vector2(from, 30)
	me.add_child(v)
	var body: String = c.effetto
	if not c.keywords.is_empty():
		body += "\n\nParole chiave: " + ", ".join(c.keywords)
	if c.note != "":
		body += "\n\nNota: " + c.note
	if extra != "":
		body += "\n\n" + extra
	var at := from + 760.0
	var wide := Style.right(40) - at
	var l := RichTextLabel.new()
	l.bbcode_enabled = true
	l.scroll_active = false
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.position = Vector2(at, 40)
	l.size = Vector2(wide, 910)
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	# Il testo e' il piu' grande possibile, purche' ci stia.
	var big := 54
	while big > 26 and Style.TEXT_FONT.get_multiline_string_size(body, HORIZONTAL_ALIGNMENT_LEFT, wide, big).y > 640.0:
		big -= 2
	for n in ["normal_font_size", "bold_font_size"]:
		l.add_theme_font_size_override(n, big)
	l.text = "[font_size=60][b]%s[/b][/font_size]\n[font_size=46][color=#ff6b8a]Costo %d[/color]    [color=#ffc64d]Valore %d[/color][/font_size]\n\n%s" % [c.nome, c.costo, c.valore, body.replace("[", "[lb]")]
	me.add_child(l)
	var hint := Style.label("Tocca per tornare indietro", 34, Style.GOLD)
	hint.position = Vector2(at, 985)
	me.add_child(hint)


## La carta vola dal suo posto al centro dello schermo e si ingrandisce; il testo le compare accanto.
static func zoom(parent: Control, id: String, from: CardView) -> void:
	var me := new()
	me.reading = true
	parent.add_child(me)
	var c: Dictionary = DB.cards()[id]
	var v := CardView.new(700)
	v.show_face(id)
	v.outline(Style.BY_COLOUR[c.colore], 4)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	me.add_child(v)
	me.card = v
	me.source = from
	me._put_back(0.0)
	from.modulate.a = 0.0   # e' lei che si muove
	v.go(Style.SIZE / 2.0, 1.0, 0.35)
	Audio.play("card_draw")
	var at := Style.SIZE.x / 2.0 + 380.0
	var body: String = c.effetto
	if not c.keywords.is_empty():
		body += "\n\nParole chiave: " + ", ".join(c.keywords)
	if c.note != "":
		body += "\n\nNota: " + c.note
	var l := Style.label("", 36)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.position = Vector2(at, 40)
	l.size = Vector2(Style.right(40) - at, 900)
	l.text = "%s\n\nCosto %d   Valore %d\n\n%s" % [c.nome, c.costo, c.valore, body]
	var big := 44
	while big > 22 and Style.TEXT_FONT.get_multiline_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, l.size.x, big).y > 860.0:
		big -= 2
	l.add_theme_font_size_override("font_size", big)
	me.add_child(l)
	var hint := Style.label("Tocca per tornare indietro" if Style.touch() else "Clicca per tornare indietro", int(Style.px(24, 34)), Style.GOLD)
	hint.position = Vector2(at, 985)
	me.add_child(hint)
	for n in [me.get_child(0, true), l, hint]:   # il primo e' lo sfondo scuro
		n.modulate.a = 0.0
		me.create_tween().tween_property(n, "modulate:a", 1.0, 0.3)


## Mette la carta dov'e' quella di partenza, che intanto puo' essersi spostata.
func _put_back(time: float) -> void:
	var at := source.get_global_rect().get_center() - global_position
	var k := source.get_global_rect().size.x / card.size.x
	if time > 0.0:
		card.go(at, k, time)
	else:
		card.place(at, k)


func close() -> void:
	if closing:
		return
	closing = true
	if card == null or not is_instance_valid(source) or not source.is_visible_in_tree():
		if is_instance_valid(source):
			source.modulate.a = 1.0
		queue_free()
		return
	_put_back(0.25)
	for n in get_children(true):
		if n != card:
			create_tween().tween_property(n, "modulate:a", 0.0, 0.2)
	await get_tree().create_timer(0.25).timeout
	if is_instance_valid(source):
		source.modulate.a = 1.0
	queue_free()


static func confirm(parent: Control, text: String, yes: String, no: String) -> bool:
	var me := new()
	parent.add_child(me)
	var box := PanelContainer.new()
	var style := Style.box(Color(0.04, 0.045, 0.13, 0.98), Style.GOLD, 2, 14, 16)
	style.set_content_margin_all(32)
	box.add_theme_stylebox_override("panel", style)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 24)
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(l)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 18)
	for pair in [[yes, true], [no, false]]:
		if pair[0] == "":
			continue
		var b := Button.new()
		b.text = pair[0]
		b.custom_minimum_size = Vector2(Style.px(190, 260), Style.px(52, 88))
		b.pressed.connect(func():
			Audio.play("ui_click")
			me.done.emit(pair[1]))
		row.add_child(b)
	col.add_child(row)
	box.add_child(col)
	box.grow_horizontal = Control.GROW_DIRECTION_BOTH
	box.grow_vertical = Control.GROW_DIRECTION_BOTH
	me.add_child(box)
	box.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	var k: bool = await me.done
	me.queue_free()
	return k


func _init() -> void:
	color = Color(0.01, 0.01, 0.04, 0.88)
	z_index = 300
	position = Vector2.ZERO
	size = Vector2(1920, 1080)
	Style.cover(self)


func _gui_input(e: InputEvent) -> void:
	# Il rilascio del dito che l'ha aperta non deve chiuderla, e nemmeno la rotellina.
	if reading and e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT and e.pressed and Time.get_ticks_msec() - opened > 150:
		close()
