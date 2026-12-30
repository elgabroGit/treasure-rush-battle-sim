## Debug durante il duello: sbirciare, cambiare Token, segnalino e carte, vedere i controlli.
## Le modifiche si fanno solo mentre stai posizionando: li' il motore e' fermo ad aspettarti.
extends PanelContainer

const Style := preload("res://ui/style.gd")
const Audio := preload("res://ui/audio.gd")
const Card := preload("res://core/card.gd")
const DB := preload("res://core/card_db.gd")
const Checker := preload("res://core/checker.gd")
const Stepper := preload("res://ui/stepper.gd")
const Picker := preload("res://ui/card_picker.gd")

var screen                     # ui/duel_screen.gd
var status := Label.new()
var hint := Label.new()
var tokens: Array = []
var marker := Stepper.new()
var add_btn := Button.new()
var picker: Picker = null


func setup(s) -> void:
	screen = s
	position = Vector2(1570, 20)
	custom_minimum_size = Vector2(330, 0)
	z_index = 90
	add_theme_stylebox_override("panel", Style.box(Color(0.04, 0.045, 0.13, 0.98), Style.VOID, 2, 12))
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 8)
	add_child(col)
	col.add_child(_text("DEBUG · partita n. %d" % screen.seed_number, Style.VOID))
	col.add_child(status)
	var see := CheckButton.new()
	see.text = "Carte avversarie visibili"
	see.add_theme_font_size_override("font_size", 18)
	see.toggled.connect(func(on):
		screen.peek = on
		screen._refresh())
	col.add_child(see)
	for p in 2:
		col.add_child(_text("Token tuoi" if p == 0 else "Token avversari"))
		var st := Stepper.new()
		st.setup(0, 0, 999, {}, 130.0)
		st.changed.connect(_set_tokens.bind(p))
		tokens.append(st)
		col.add_child(st)
	col.add_child(_text("Segnalino (+ verso di te)"))
	var edge: int = int(screen.duel.rules.goal) - 1
	marker.setup(0, -edge, edge, {}, 130.0)
	marker.changed.connect(_set_marker)
	col.add_child(marker)
	_button(col, add_btn, "Aggiungi una carta...", _open_picker)
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint.custom_minimum_size.x = 300
	hint.add_theme_font_size_override("font_size", 16)
	hint.add_theme_color_override("font_color", Style.GOLD)
	hint.text = "Le modifiche si fanno quando tocca a te posizionare."
	col.add_child(hint)
	_button(col, Button.new(), "Copia il registro", _copy)
	_button(col, Button.new(), "Chiudi", hide)
	update()


func _text(t: String, c := Color("dfe8ff")) -> Label:
	var l := Label.new()
	l.text = t
	l.add_theme_font_size_override("font_size", 18)
	l.add_theme_color_override("font_color", c)
	return l


func _button(col: Control, b: Button, text: String, action: Callable) -> void:
	b.text = text
	b.custom_minimum_size.y = Style.px(42, 72)
	b.pressed.connect(func():
		Audio.play("ui_click")
		action.call())
	col.add_child(b)


## Allinea il pannello al duello.
func update() -> void:
	var bad: int = screen.problems.size()
	status.text = "Controlli fatti: %d\n%s" % [screen.tested, "Nessun errore" if bad == 0 else "ERRORI TROVATI: %d (vedi registro)" % bad]
	status.add_theme_color_override("font_color", Color("3be05a") if bad == 0 else Color("ff4d4d"))
	for p in 2:
		tokens[p].show_number(screen.duel.sides[p].avail)
		tokens[p].enable(screen.placing)
	marker.show_number(screen.duel.marker)
	marker.enable(screen.placing)
	add_btn.disabled = not screen.placing
	hint.visible = not screen.placing
	if not screen.placing and picker != null:
		picker.shut()
		picker = null


func _set_tokens(n: int, p: int) -> void:
	screen.duel.sides[p].avail = n
	_changed("Token %s: %d" % ["tuoi" if p == 0 else "avversari", n])


func _set_marker(n: int) -> void:
	screen.duel.marker = n
	screen.shown_marker = float(n) / float(screen.duel.rules.goal)
	screen.track.material.set_shader_parameter("pos", screen.shown_marker)
	screen._set_mood(screen.shown_marker)
	_changed("segnalino a %d" % n)


func _open_picker() -> void:
	picker = Picker.new()
	picker.setup(0)
	picker.picked.connect(add_card)
	screen.add_child(picker)


## Aggiunge una carta nuova. Nello slot va coperta e gratis, cosi' alla rivelazione l'effetto parte
## (tranne quelli che si pagano mentre la posizioni). La carta che c'era va negli scarti.
func add_card(id: String, place: Array) -> void:
	if not screen.placing:
		return
	var c := Card.new(id, DB.cards()[id], place[0])
	var side = screen.duel.sides[place[0]]
	if place[1] < 0:
		side.hand.append(c)
	else:
		if side.slots[place[1]] != null:
			screen.duel.leave_field(side.slots[place[1]])
		side.slots[place[1]] = c
	screen.selected = null
	_changed("aggiunta %s" % c.data.nome)


## Dopo una modifica voluta, i totali attesi sono quelli nuovi.
func _changed(what: String) -> void:
	screen.want = Checker.totals(screen.duel)
	screen._log("[color=#b79bff]Debug: %s[/color]" % what)
	screen._refresh()
	update()


func _copy() -> void:
	DisplayServer.clipboard_set("Partita n. %d, regole %s\n%s" % [screen.seed_number, JSON.stringify(screen.duel.rules), screen.log_box.get_parsed_text()])
	screen._log("[color=#b79bff]Registro copiato.[/color]")
