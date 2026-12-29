## Chat della partita online. Sul PC sta sotto al registro, sul telefono entra da destra quando serve.
## I messaggi stanno in net.chat e durano finche' si resta nella stanza: nessuno li salva.
extends PanelContainer

signal arrived(text)      # ha scritto l'avversario
signal closing            # premuto "Chiudi", solo sul telefono

const Style := preload("res://ui/style.gd")
const Audio := preload("res://ui/audio.gd")
const P := preload("res://net/protocol.gd")
const QUICK := ["Ciao!", "Bella mossa!", "Un attimo...", "Buona partita!"]

var net: Node
var foe := ""
var box := RichTextLabel.new()
var field := LineEdit.new()
var send_btn := Button.new()
var mute_btn := Button.new()
var close_btn := Button.new()
var muted := false
var shown := 0             # messaggi di net.chat gia' scritti


func setup(n: Node, foe_name: String, can_read: bool) -> void:
	net = n
	foe = foe_name
	add_theme_stylebox_override("panel", Style.box(Color(0.03, 0.035, 0.09, Style.px(0.88, 0.97)), Color(Style.GOLD, 0.6), 2, 12))
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", int(Style.px(6, 12)))
	add_child(col)
	box.scroll_following = true
	box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	for k in ["normal_font_size", "bold_font_size"]:
		box.add_theme_font_size_override(k, int(Style.px(17, 32)))
	var line := HBoxContainer.new()
	field.placeholder_text = "Scrivi..."
	field.max_length = P.MAX_CHAT
	field.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	field.custom_minimum_size.y = Style.px(40, 92)
	field.keep_editing_on_text_submit = true
	field.text_submitted.connect(func(_t): _send(field.text))
	line.add_child(field)
	_button(line, send_btn, "Invia", func(): _send(field.text))
	if Style.touch():  # la tastiera copre la meta' bassa: qui si scrive in alto
		col.add_child(line)
		var quick := HFlowContainer.new()
		for t in QUICK:
			_button(quick, Button.new(), t, func(): _send(t))
		col.add_child(quick)
		col.add_child(box)
	else:
		col.add_child(box)
		col.add_child(line)
	var last := HBoxContainer.new()
	col.add_child(last)
	_button(last, mute_btn, "", func():
		muted = not muted
		_name_mute())
	mute_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if Style.touch():
		_button(last, close_btn, "Chiudi", func(): closing.emit())
	_name_mute()
	if not can_read:
		_note("%s ha una versione del gioco senza chat: non può leggerti." % foe)
		field.editable = false
		for b in find_children("*", "Button", true, false):
			b.disabled = b != close_btn
	net.talk.connect(_update)
	_update()


func _button(row: Control, b: Button, text: String, action: Callable) -> void:
	b.text = text
	b.custom_minimum_size.y = Style.px(34, 80)
	b.add_theme_font_size_override("font_size", int(Style.px(16, 30)))
	b.pressed.connect(func():
		Audio.play("ui_click")
		action.call())
	row.add_child(b)


func _name_mute() -> void:
	mute_btn.text = "Mostra i messaggi di %s" % foe if muted else "Silenzia %s" % foe


func _send(text: String) -> void:
	if P.clean_chat(text) == "":
		return
	if net.say(text):
		field.clear()
	else:
		_note("Messaggio non inviato: aspetta qualche secondo.")


func _note(text: String) -> void:
	box.push_color(Color("ff9f6b"))
	box.add_text(text + "\n")
	box.pop()


## add_text e non append_text: cio' che scrivono i giocatori non deve diventare formattazione.
func _update() -> void:
	while shown < net.chat.size():
		var m: Array = net.chat[shown]
		shown += 1
		if muted and not m[0]:
			continue
		box.push_color(Style.CYAN if m[0] else Style.PINK)
		box.push_bold()
		box.add_text("Tu: " if m[0] else foe + ": ")
		box.pop()
		box.pop()
		box.add_text(m[1] + "\n")
		if not m[0]:
			arrived.emit(m[1])
