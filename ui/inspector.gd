## Finestre a tutto schermo sopra al gioco: carta in grande (telefono) e domande di conferma.
extends ColorRect

signal done(yes)

const DB := preload("res://core/card_db.gd")
const Style := preload("res://ui/style.gd")
const CardView := preload("res://ui/card_view.gd")
const Audio := preload("res://ui/audio.gd")

var opened := Time.get_ticks_msec()
var reading := false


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
	# Il rilascio del dito che l'ha aperta non deve chiuderla.
	if reading and e is InputEventMouseButton and e.pressed and Time.get_ticks_msec() - opened > 150:
		queue_free()
