## Modalita' esperto: regole libere contro l'IA, debug e controllo completo di carte e motore.
extends Control

const DB := preload("res://core/card_db.gd")
const Duel := preload("res://core/duel.gd")
const Checker := preload("res://core/checker.gd")
const Style := preload("res://ui/style.gd")
const Stepper := preload("res://ui/stepper.gd")
const GAMES := 200
## Chiave, testo, minimo, massimo, parole al posto di certi numeri.
const NUMBERS := [
	["tokens", "Token tuoi", 0, 99, {}],
	["foe_tokens", "Token avversari", -1, 99, {-1: "Come i tuoi"}],
	["goal", "Passi del segnalino per vincere", 1, 20, {}],
	["step", "Passi per ogni scontro vinto", 1, 10, {}],
	["escalate", "Il passo aumenta ogni ... turni", 0, 50, {0: "Mai"}],
	["hand", "Carte in mano dopo la pesca", 1, 12, {}],
	["voids", "Carte Vuoto", 0, 30, {}],
	["max_turns", "Limite di turni", 1, 200, {}],
	["number", "Numero della partita", 0, 999999, {}],   # si scrive: 0 o vuoto = a caso
]

var main
var steppers := {}
var report := RichTextLabel.new()
var check_btn := Button.new()


## Valori salvati, ripuliti: il file potrebbe essere vecchio o modificato a mano.
static func clean(saved: Variant) -> Dictionary:
	var src: Dictionary = saved if saved is Dictionary else {}
	var out := {"number": 0, "advantage": "costo", "open_slot_hits": true, "debug": false}
	for n in NUMBERS:
		var v: Variant = src.get(n[0])
		out[n[0]] = clampi(v, n[2], n[3]) if v is int else int(Duel.DEFAULT_RULES.get(n[0], 0))
	if src.get("advantage") == "doppio":
		out.advantage = "doppio"
	for k in ["open_slot_hits", "debug"]:
		if src.get(k) is bool:
			out[k] = src[k]
	return out


## Solo le regole che conosce il motore.
static func rules_of(values: Dictionary) -> Dictionary:
	var out := {}
	for k in Duel.DEFAULT_RULES:
		out[k] = values[k]
	return out


func setup(m) -> void:
	main = m
	add_child(Style.bleed(Style.shader_rect("nebula", Style.full())))
	var title := Style.label("Modalità esperto", 76, Color.WHITE, true)
	title.position = Vector2(60, 14)
	add_child(title)
	var left := _panel(Rect2(60, 120, 900, 930))
	var decks: Array = DB.all_decks().keys()
	main._option(left, "Il tuo mazzo", "mine", decks)
	main._option(left, "Mazzo avversario", "foe", decks)
	main._option(left, "Avversario", "easy", ["Normale", "Facile (mosse casuali)"])
	for n in NUMBERS:
		if n[0] == "number":
			_number_field(left, n)
			continue
		var st := Stepper.new()
		st.setup(main.expert[n[0]], n[2], n[3], n[4])
		st.changed.connect(_store.bind(n[0]))
		steppers[n[0]] = st
		_row(left, n[1], st)
	_choice(left, "Vantaggio di colore", ["Valore + costo", "Valore raddoppiato"], 0 if main.expert.advantage == "costo" else 1,
		func(i): _store("costo" if i == 0 else "doppio", "advantage"))
	_choice(left, "Mostro senza avversario di fronte", ["Muove il segnalino", "Non succede nulla"], 0 if main.expert.open_slot_hits else 1,
		func(i): _store(i == 0, "open_slot_hits"))
	var right := _panel(Rect2(990, 120, 870, 930))
	main._button(right, "Inizia duello", main.start_expert).custom_minimum_size.y = Style.px(64, 90)
	var dbg := CheckButton.new()
	dbg.text = "Modalità debug: sbircia, modifica il tavolo, controlla ogni mossa"
	dbg.button_pressed = main.expert.debug
	dbg.toggled.connect(func(on): _store(on, "debug"))
	right.add_child(dbg)
	check_btn = main._button(right, "Controlla carte e motore", check)
	report.bbcode_enabled = true
	report.size_flags_vertical = Control.SIZE_EXPAND_FILL
	report.add_theme_font_size_override("normal_font_size", int(Style.px(18, 24)))
	report.add_theme_font_size_override("bold_font_size", int(Style.px(18, 24)))
	report.text = "\"Controlla carte e motore\" guarda i dati di tutte le carte e fa giocare %d partite casuali tra IA con le regole scelte qui a sinistra.\n\nLo stesso Numero della partita, con gli stessi mazzi e le stesse mosse, ripete la stessa partita." % GAMES
	right.add_child(report)
	main._button(right, "Valori normali", reset)
	main._button(right, "Menu", main.show_menu)


func _panel(r: Rect2) -> VBoxContainer:
	var p := PanelContainer.new()
	p.position = r.position
	p.size = r.size
	var b := Style.box(Style.INK, Color(Style.CYAN, 0.5), 2, 14, 14)
	b.set_content_margin_all(22)
	p.add_theme_stylebox_override("panel", b)
	add_child(p)
	var parent: Control = p
	if Style.touch():  # le righe sono piu' alte dello schermo
		var scroll := ScrollContainer.new()
		scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		p.add_child(scroll)
		parent = scroll
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_theme_constant_override("separation", 10)
	parent.add_child(col)
	return col


func _row(col: Control, text: String, what: Control) -> void:
	var row := HBoxContainer.new()
	var l := Label.new()
	l.text = text
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(l)
	row.add_child(what)
	col.add_child(row)


func _number_field(col: Control, n: Array) -> void:
	var e := LineEdit.new()
	e.placeholder_text = "A caso"
	e.max_length = 6
	e.virtual_keyboard_type = LineEdit.KEYBOARD_TYPE_NUMBER
	e.custom_minimum_size = Vector2(Style.px(230, 356), Style.px(40, 68))
	e.alignment = HORIZONTAL_ALIGNMENT_CENTER
	e.text = "" if main.expert.number == 0 else str(main.expert.number)
	e.text_changed.connect(func(t: String): _store(clampi(t.to_int(), n[2], n[3]), n[0]))
	_row(col, n[1], e)


func _choice(col: Control, text: String, items: Array, now: int, action: Callable) -> void:
	var o := OptionButton.new()
	o.custom_minimum_size = Vector2(Style.px(320, 400), Style.px(44, 72))
	for x in items:
		o.add_item(x)
	o.select(now)
	o.item_selected.connect(action)
	_row(col, text, o)


func _store(v: Variant, key: String) -> void:
	main.expert[key] = v
	main.save_setting("esperto", "valori", main.expert)


func reset() -> void:
	var debug: bool = main.expert.debug
	main.expert = clean({"debug": debug})
	main.save_setting("esperto", "valori", main.expert)
	main.show_expert()


func check() -> void:
	check_btn.disabled = true
	var cards := Checker.card_report()
	var lines := "[b]Carte[/b]\n" + _list(cards.errors, "ff6b6b", "Nessun errore nei dati.") + _list(cards.notes, "ffc64d", "")
	var bad: Array = []
	var rules := rules_of(main.expert)
	var last := Time.get_ticks_msec()
	for g in GAMES:
		bad.append_array(await Checker.random_game(g + 1, rules))
		if Time.get_ticks_msec() - last > 30:  # lascia respirare lo schermo
			report.text = lines + "\n[b]Partite[/b]\n%d di %d..." % [g + 1, GAMES]
			await get_tree().process_frame
			if not is_inside_tree():
				return
			last = Time.get_ticks_msec()
	report.text = lines + "\n[b]Partite[/b]\n%d giocate con queste regole.\n" % GAMES + _list(bad.slice(0, 30), "ff6b6b", "Nessun errore del motore.")
	check_btn.disabled = false


func _list(items: Array, c: String, none: String) -> String:
	if items.is_empty():
		return "" if none == "" else "[color=#3be05a]%s[/color]\n" % none
	return "".join(items.map(func(x): return "[color=#%s]• %s[/color]\n" % [c, String(x).replace("[", "[lb]")]))
