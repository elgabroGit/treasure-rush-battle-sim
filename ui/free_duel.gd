## Duello Libero: una partita contro il computer con i mazzi e le regole che vuoi.
## Le regole di adesso e le modalita' salvate stanno nel profilo (ui/main.gd), quindi su questo dispositivo.
extends Control

const Style := preload("res://ui/style.gd")
const Audio := preload("res://ui/audio.gd")
const Stepper := preload("res://ui/stepper.gd")
const Inspector := preload("res://ui/inspector.gd")
const Options := preload("res://ui/options.gd")
## Chiave, testo, minimo, massimo, normale, parole al posto di certi numeri.
const NUMBERS := [
	["tokens", "Token iniziali", 1, 99, 10, {}],
	["goal", "Passi per vincere", 1, 20, 3, {}],
	["escalate", "Il passo aumenta ogni ... turni", 0, 50, 10, {0: "Mai"}],
]
## Modalita' veloci sempre presenti. Un'altra si aggiunge qui.
const READY := [
	{"name": "Classica", "rules": {"tokens": 10, "goal": 3, "escalate": 10, "advantage": "costo", "open_slot_hits": true}},
	{"name": "Epica", "rules": {"tokens": 30, "goal": 5, "escalate": 2, "advantage": "costo", "open_slot_hits": true}},
]
const MOST := 6               # modalita' salvate: con quelle pronte riempiono due file
const LONGEST := 18           # lettere del nome

var main
var steppers := {}
var adv: OptionButton
var open: OptionButton
var tiles := GridContainer.new()
var hint: Label               # nella fila ancora vuota


# ---------------------------------------------------------------- valori salvati

## Regole ripulite: il file potrebbe essere vecchio o modificato a mano.
static func clean(saved: Variant) -> Dictionary:
	var src: Dictionary = saved if saved is Dictionary else {}
	var out := {}
	for n in NUMBERS:
		var v: Variant = src.get(n[0])
		out[n[0]] = clampi(v, n[2], n[3]) if v is int else n[4]
	out.advantage = "doppio" if src.get("advantage") is String and src.advantage == "doppio" else "costo"
	out.open_slot_hits = src.open_slot_hits if src.get("open_slot_hits") is bool else true
	return out


static func clean_modes(saved: Variant) -> Array:
	var out: Array = []
	for m in (saved if saved is Array else []):
		if out.size() < MOST and m is Dictionary and m.get("name") is String and m.get("rules") is Dictionary:
			var name_ := clean_name(m.name)
			if name_ != "" and not taken(name_, out):
				out.append({"name": name_, "rules": clean(m.rules)})
	return out


static func clean_name(t: String) -> String:
	return t.replace("\n", " ").strip_edges().left(LONGEST).strip_edges()


static func taken(name_: String, modes: Array) -> bool:
	return (READY + modes).any(func(m): return m.name.to_lower() == name_.to_lower())


static func describe(r: Dictionary) -> String:
	return "%d Token · %d %s%s\n%s%s" % [r.tokens, r.goal, "passo" if r.goal == 1 else "passi", " · colore x2" if r.advantage == "doppio" else "",
		"passo fisso" if r.escalate == 0 else ("+1 a ogni turno" if r.escalate == 1 else "+1 ogni %d turni" % r.escalate),
		"" if r.open_slot_hits else " · slot vuoti innocui"]


# ---------------------------------------------------------------- schermata

func setup(m) -> void:
	main = m
	add_child(Style.bleed(Style.shader_rect("nebula", Style.full())))
	var title := Style.label("Duello Libero", 76, Color.WHITE, true)
	title.position = Vector2(60, 10)
	add_child(title)
	var head := Style.label("Modalità veloci", int(Style.px(28, 34)), Style.GOLD)
	head.position = Vector2(60, 122)
	add_child(head)
	tiles.columns = 4
	tiles.position = Vector2(60, 172)
	tiles.add_theme_constant_override("h_separation", 20)
	tiles.add_theme_constant_override("v_separation", 16)
	add_child(tiles)
	hint = Style.label("Scegli le regole qui sotto e salvale con un nome: le ritrovi qui ogni volta.", int(Style.px(26, 32)), Color(1, 1, 1, 0.6))
	hint.position = Vector2(64, 352)
	add_child(hint)
	var left := _panel(Rect2(60, 462, 860, 420), "Chi si sfida")
	main._deck_option(left, "Il tuo mazzo", "mine")
	main._deck_option(left, "Mazzo avversario", "foe")
	main._option(left, "Avversario", "brain", main.Thinker.LEVELS if Style.touch() else main.FOES)
	var right := _panel(Rect2(950, 462, 910, 420), "Regole")
	for n in NUMBERS:
		var st := Stepper.new()
		st.setup(main.free[n[0]], n[2], n[3], n[5])
		st.changed.connect(_store.bind(n[0]))
		steppers[n[0]] = st
		_row(right, n[1], st)
	adv = _choice(right, "Vantaggio di colore", ["Valore + costo", "Valore raddoppiato"], func(i): _store("costo" if i == 0 else "doppio", "advantage"))
	open = _choice(right, "Mostro senza nessuno di fronte", ["Muove il segnalino", "Non succede nulla"], func(i): _store(i == 0, "open_slot_hits"))
	_show_rules()
	var bar := HBoxContainer.new()
	bar.position = Vector2(60, 920)
	bar.size = Vector2(1800, 110)
	bar.add_theme_constant_override("separation", 20)
	add_child(bar)
	for b in [main._button(bar, "Torna al menu", main.show_menu), main._golden(main._button(bar, "Inizia duello", main.start_duel)), main._button(bar, "Modalità esperto", main.show_expert)]:
		b.size_flags_stretch_ratio = 2.0 if b.text == "Inizia duello" else 1.0
		if b.text != "Inizia duello":
			b.add_theme_font_size_override("font_size", int(Style.px(28, 36)))


## Tasto Indietro di Android.
func back() -> void:
	main.show_menu()


func _panel(r: Rect2, text: String) -> VBoxContainer:
	var p := PanelContainer.new()
	p.position = r.position
	p.size = r.size
	var b := Style.box(Style.INK, Color(Style.CYAN, 0.5), 2, 14, 14)
	b.set_content_margin_all(Style.px(22, 14))
	p.add_theme_stylebox_override("panel", b)
	if not Style.touch():
		var big := Theme.new()
		big.default_font_size = 27
		for k in ["Label", "Button", "OptionButton"]:
			big.set_font_size("font_size", k, 27)
		p.theme = big
	add_child(p)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", int(Style.px(14, 6)))
	p.add_child(col)
	if not Style.touch():   # sul telefono le righe sono alte e si spiegano da sole
		col.add_child(Style.label(text, 28, Style.GOLD))
	return col


func _row(col: Control, text: String, what: Control) -> void:
	var row := HBoxContainer.new()
	var l := Label.new()
	l.text = text
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(l)
	row.add_child(what)
	col.add_child(row)


func _choice(col: Control, text: String, items: Array, action: Callable) -> OptionButton:
	var o := OptionButton.new()
	o.custom_minimum_size = Vector2(Style.px(320, 356), Style.px(44, 68))
	o.clip_text = true
	for x in items:
		o.add_item(x)
	o.item_selected.connect(action)
	_row(col, text, o)
	return o


func _store(v: Variant, key: String) -> void:
	main.free[key] = v
	main.save_setting("libero", "regole", main.free)
	_fill()


## Porta sullo schermo le regole di main.free.
func _show_rules() -> void:
	for k in steppers:
		steppers[k].show_number(main.free[k])
	adv.select(0 if main.free.advantage == "costo" else 1)
	open.select(0 if main.free.open_slot_hits else 1)
	_fill()


# ---------------------------------------------------------------- modalita' veloci

func _fill() -> void:
	for c in tiles.get_children():
		c.hide()
		c.queue_free()
		tiles.remove_child(c)
	var known := false
	for m in READY + main.modes:
		var on: bool = m.rules == main.free
		known = known or on
		_tile(m, on, not m in READY)
	if main.modes.size() < MOST:
		var b := _tile_button("+ Salva queste regole", "Regole già tra le modalità" if known else describe(main.free), Color(Style.CYAN, 0.5), 2)
		b.name = "Salva"
		b.disabled = known
		b.modulate.a = 0.55 if known else 1.0
		b.pressed.connect(_ask_name)
	hint.visible = tiles.get_child_count() <= tiles.columns


func _tile(m: Dictionary, on: bool, mine: bool) -> void:
	var b := _tile_button(m.name, describe(m.rules), Style.GOLD if on else Color(Style.CYAN, 0.7), 4 if on else 2)
	b.pressed.connect(func():
		main.free = m.rules.duplicate()
		main.save_setting("libero", "regole", main.free)
		_show_rules())
	if not mine:
		return
	var x := Button.new()
	x.text = "×"
	x.name = "Togli"
	x.add_theme_font_size_override("font_size", int(Style.px(30, 42)))
	var side := Style.px(44, 72)
	x.size = Vector2(side, side)
	x.position = Vector2(b.custom_minimum_size.x - side - 8, 8)
	x.pressed.connect(func():
		Audio.play("ui_click")
		if await Inspector.confirm(self, "Eliminare la modalità \"%s\"?" % m.name, "Elimina", "Annulla"):
			main.modes.erase(m)
			_keep())
	b.add_child(x)
	b.find_child("Nome", true, false).custom_minimum_size.x = x.position.x - 26   # un nome lungo non finisce sotto la x


func _tile_button(name_: String, text: String, edge: Color, wide: int) -> Button:
	var b := Button.new()
	b.custom_minimum_size = Vector2(435, 126)
	for s in ["normal", "hover", "pressed", "disabled", "focus"]:
		var bg := Color(0.25, 0.18, 0.08, 0.95) if edge == Style.GOLD else Style.INK
		b.add_theme_stylebox_override(s, Style.box(bg.lightened(0.08) if s in ["hover", "pressed"] else bg, edge, wide, 10, 6))
	b.pressed.connect(func(): Audio.play("ui_click"))
	var col := VBoxContainer.new()
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.position = Vector2(18, 8)
	col.size = Vector2(399, 110)
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_theme_constant_override("separation", 0)
	var top := Style.label(name_, int(Style.px(30, 32)), Style.GOLD if edge == Style.GOLD else Color.WHITE)
	top.name = "Nome"
	top.clip_text = true
	top.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	top.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	top.custom_minimum_size.x = 399
	col.add_child(top)
	var small := Style.label(text, int(Style.px(21, 24)), Color(1, 1, 1, 0.75))
	small.add_theme_constant_override("line_spacing", -2)
	col.add_child(small)
	b.add_child(col)
	tiles.add_child(b)
	return b


func _keep() -> void:
	main.save_setting("libero", "modalita", main.modes)
	_fill()


func _ask_name() -> void:
	var page := Options.new()
	main.add_child(page)
	var col := page.window("Salva la modalità")
	if Style.touch():   # la tastiera copre la meta' di sotto
		var panel: Control = page.get_child(-1)
		panel.grow_vertical = Control.GROW_DIRECTION_END
		panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
		panel.offset_top = 20
	var what := Style.label(describe(main.free), int(Style.px(26, 34)), Color(1, 1, 1, 0.8))
	what.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(what)
	var field: LineEdit = main._field(col, "Nome", "La mia modalità", LONGEST)
	var note := Style.label("", int(Style.px(24, 30)), Color("ff9f6b"))
	note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(note)
	var done := func():
		var name_ := clean_name(field.text)
		if name_ == "":
			note.text = "Scrivi un nome."
		elif taken(name_, main.modes):
			note.text = "C'è già una modalità con questo nome."
		elif not page.is_queued_for_deletion():
			main.modes.append({"name": name_, "rules": main.free.duplicate()})
			page.close()
			_keep()
	field.text_submitted.connect(func(_t): done.call())
	var row: HBoxContainer = main._row(col)
	main._button(row, "Salva", done)
	main._button(row, "Annulla", page.close)
	field.grab_focus()
