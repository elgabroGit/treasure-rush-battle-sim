## Editor dei mazzi. A sinistra i mazzi, al centro le carte, a destra il mazzo aperto.
## I mazzi di base non si modificano: alla prima modifica diventano una copia del giocatore.
extends ColorRect

signal closed(last)
signal chosen(k)

const DB := preload("res://core/card_db.gd")
const P := preload("res://net/protocol.gd")
const CardView := preload("res://ui/card_view.gd")
const DeckStats := preload("res://ui/deck_stats.gd")
const Style := preload("res://ui/style.gd")
const Audio := preload("res://ui/audio.gd")
const Inspector := preload("res://ui/inspector.gd")
const RED := Color("ff7b6b")

var start_with := ""       # mazzo da aprire all'inizio
var deck: Array = []
var current := ""          # nome del mazzo salvato aperto, vuoto se e' nuovo
var base := false          # e' aperto un mazzo di base, non ancora modificato
var dirty := false
var colour := ""
var views := {}            # id -> CardView nella griglia

var deck_list := VBoxContainer.new()
var grid := HFlowContainer.new()
var rows := VBoxContainer.new()
var title := LineEdit.new()
var state := Label.new()
var stats := DeckStats.new()
var stats_btn: Button      # solo sul telefono: le statistiche si vedono al posto dell'elenco
var x0 := 0.0               # sul telefono i pannelli laterali si spostano fino ai bordi
var x1 := 0.0
var left_side: Array = []
var right_side: Array = []
var search := LineEdit.new()
var sorting := OptionButton.new()
var preview := CardView.new(262)
var preview_text := Label.new()
var toast := Style.label("", 22, Style.GOLD)
var save_btn: Button
var delete_btn: Button
var filter_btns := {}
var overlay := ColorRect.new()


func _ready() -> void:
	material = Style.shader("nebula")
	x0 = Style.left(0)
	x1 = Style.right(0) - 1920.0
	_left()
	_middle()
	var after_middle := get_child_count()
	_right()
	left_side = get_children().slice(0, after_middle)   # la parte centrale segue il bordo sinistro
	right_side = get_children().slice(after_middle)
	grid.alignment = FlowContainer.ALIGNMENT_CENTER if Style.touch() else FlowContainer.ALIGNMENT_BEGIN
	toast.position = Vector2(330, 1036)
	add_child(toast)
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.color = Color(0, 0, 0, 0.65)
	Style.cover(overlay)
	overlay.z_index = 200
	overlay.hide()
	add_child(overlay)
	_open(start_with if DB.all_decks().has(start_with) else DB.all_decks().keys()[0])
	_apply_filter()
	_load_faces()


## Lo schermo del telefono ha cambiato misura (es. e' ricomparsa la barra del browser): i pannelli tornano ai bordi.
func fit() -> void:
	var a := Style.left(0)
	var b := Style.right(0) - 1920.0
	for n in left_side:
		n.position.x += a - x0
	for n in right_side:
		n.position.x += b - x1
	x0 = a
	x1 = b
	grid.get_parent().size.x = 1040.0 + x1 - x0


## Le immagini arrivano in sottofondo, qualche carta per fotogramma: lo schermo non si blocca.
func _load_faces() -> void:
	var todo := grid.get_children().map(func(v): return views.find_key(v))
	for id in todo:
		ResourceLoader.load_threaded_request(CardView.art_path(id, true))
	while not todo.is_empty():
		var t0 := Time.get_ticks_msec()
		for id in todo.duplicate():
			var path := CardView.art_path(id, true)
			if ResourceLoader.load_threaded_get_status(path) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
				continue
			var tex = ResourceLoader.load_threaded_get(path)  # resta in memoria per show_face
			if tex != null:
				views[id].show_face(id)
			todo.erase(id)
			if Time.get_ticks_msec() - t0 > 6:
				break
		await get_tree().process_frame


# ---------------------------------------------------------------- costruzione

func _panel(r: Rect2) -> void:
	var p := Panel.new()
	p.position = r.position
	p.size = r.size
	p.add_theme_stylebox_override("panel", Style.box(Style.INK, Color(Style.CYAN, 0.35), 2, 12))
	add_child(p)


func _left() -> void:
	_panel(Rect2(x0 + 16, 16, 294, 1048))
	var big := Style.touch()
	_button("Nuovo mazzo", Rect2(32, 32, 262, 44) if not big else Rect2(x0 + 32, 28, 262, 76), func(): await _new())
	_button("Importa", Rect2(32, 84, 262, 44) if not big else Rect2(x0 + 32, 114, 262, 76), func(): await _import())
	deck_list.add_theme_constant_override("separation", 6)
	_scroll(Rect2(32, 140, 262, 330) if not big else Rect2(x0 + 32, 202, 262, 560), deck_list)
	preview.position = Vector2(32, 484)
	preview.mouse_filter = Control.MOUSE_FILTER_IGNORE
	preview.hide()
	add_child(preview)
	preview_text.add_theme_font_size_override("font_size", 15)
	preview_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	preview_text.text = "Passa il mouse su una carta per leggerla.\n\nClic sinistro: aggiungi\nClic destro: togli" if not big else "Tocca: aggiungi\nTieni premuta: leggi\nTasto −: togli"
	if big:
		preview_text.add_theme_font_size_override("font_size", 28)
	_scroll(Rect2(32, 876, 262, 122) if not big else Rect2(x0 + 32, 780, 262, 190), preview_text)
	_button("Torna al menu", Rect2(32, 1006, 262, 44) if not big else Rect2(x0 + 32, 974, 262, 80), func(): await _quit())


func _middle() -> void:
	var top := HBoxContainer.new()
	var h := Style.px(44, 72)
	top.position = Vector2(x0 + 330, Style.px(20, 8))
	top.add_theme_constant_override("separation", 8)
	add_child(top)
	for c in [["Tutte", ""], ["Blu", "BLUE"], ["Rosse", "RED"], ["Verdi", "GREEN"], ["Bianche", "WHITE"]]:
		var b := Button.new()
		b.text = c[0]
		b.toggle_mode = true
		b.custom_minimum_size = Vector2(Style.px(92, 104), h)
		b.pressed.connect(func():
			Audio.play("ui_click")
			colour = c[1]
			_apply_filter())
		top.add_child(b)
		filter_btns[c[1]] = b
	search.placeholder_text = "Cerca nome o effetto" if not Style.touch() else "Cerca"
	search.custom_minimum_size = Vector2(Style.px(290, 220), h)
	search.clear_button_enabled = true
	search.text_changed.connect(func(_t): _apply_filter())
	top.add_child(search)
	for t in ["Per costo", "Per Valore", "Per nome"]:
		sorting.add_item(t)
	sorting.custom_minimum_size = Vector2(170, h)
	sorting.item_selected.connect(func(_i): _apply_filter())
	top.add_child(sorting)
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 8)
	_scroll(Rect2(x0 + 330, Style.px(78, 92), 1040 + x1 - x0, Style.px(950, 976)), grid)
	var wide := 165.0
	if Style.touch():  # carte larghe quanto basta a riempire la riga
		var room := 1040.0 + x1 - x0 - 24.0
		wide = floorf(room / floorf(room / 250.0)) - 6.0
	for id in DB.cards():
		if DB.cards()[id].colore == "VOID":
			continue
		var v := CardView.new(wide)
		v.mouse_filter = Control.MOUSE_FILTER_PASS  # il dito puo' scorrere la griglia
		v.inspected.connect(func(): Inspector.open(self, id))
		v.small = true
		v.show_back(Style.BY_COLOUR[DB.cards()[id].colore])
		v.clicked.connect(_add.bind(id))
		v.gui_input.connect(func(e): if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_RIGHT: _remove(id))
		v.hovered.connect(_show_card.bind(id))
		grid.add_child(v)
		views[id] = v


func _right() -> void:
	_panel(Rect2(x1 + 1386, 16, 518, 1048))
	title.position = Vector2(x1 + 1402, Style.px(32, 24))
	title.size = Vector2(486, Style.px(46, 58))
	title.max_length = 40
	title.placeholder_text = "Nome del mazzo"
	title.text_changed.connect(func(_t): _touch(false))
	add_child(title)
	state.position = Vector2(x1 + 1402, Style.px(84, 86))
	state.size = Vector2(486, 26)
	state.add_theme_font_size_override("font_size", int(Style.px(17, 23)))
	state.clip_text = true
	add_child(state)
	stats.position = Vector2(x1 + 1402, Style.px(116, 220))
	stats.size = Vector2(486, 262)
	stats.custom_minimum_size = Vector2.ZERO
	add_child(stats)
	rows.add_theme_constant_override("separation", 4)
	_scroll(Rect2(1402, 390, 486, 556) if not Style.touch() else Rect2(x1 + 1402, 206, 486, 678), rows)
	if Style.touch():
		stats.hide()
		stats_btn = _button("Statistiche", Rect2(x1 + 1402, 126, 486, 70), func():
			stats.visible = not stats.visible
			rows.get_parent().visible = not stats.visible
			stats_btn.text = "Elenco delle carte" if stats.visible else "Statistiche")
	var y1 := Style.px(956, 896)
	var y2 := Style.px(1006, 980)
	var h := Style.px(44, 76)
	save_btn = _button("Salva", Rect2(x1 + 1402, y1, 238, h), func(): await _save())
	_button("Duplica", Rect2(x1 + 1650, y1, 238, h), func(): await _duplicate())
	_button("Copia codice", Rect2(x1 + 1402, y2, 238, h), _export)
	delete_btn = _button("Elimina", Rect2(x1 + 1650, y2, 238, h), func(): await _delete())


func _button(text: String, r: Rect2, action: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.position = r.position
	b.size = r.size
	b.pressed.connect(func():
		Audio.play("ui_click")
		action.call())
	add_child(b)
	return b


func _scroll(r: Rect2, child: Control) -> void:
	var s := ScrollContainer.new()
	s.position = r.position
	s.size = r.size
	s.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	child.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s.add_child(child)
	add_child(s)


# ---------------------------------------------------------------- carte

## Anteprima a sinistra, solo col mouse: sul telefono si legge tenendo premuto.
func _show_card(id: String) -> void:
	if Style.touch():
		return
	var c: Dictionary = DB.cards()[id]
	preview.show()
	preview.show_face(id)
	preview_text.text = "%s\nCosto %d   Valore %d\n%s" % [c.nome, c.costo, c.valore, c.effetto]
	if not c.keywords.is_empty():
		preview_text.text += "\nParole chiave: " + ", ".join(c.keywords)


func _apply_filter() -> void:
	for k in filter_btns:
		filter_btns[k].set_pressed_no_signal(k == colour)
	var ids := views.keys()
	var key: String = ["costo", "valore", "nome"][sorting.selected]
	ids.sort_custom(func(a, b):
		var x = DB.cards()[a][key]
		var y = DB.cards()[b][key]
		return x < y if x != y else a < b)
	var words := search.text.strip_edges().to_lower()
	for i in ids.size():
		var c: Dictionary = DB.cards()[ids[i]]
		var v: CardView = views[ids[i]]
		grid.move_child(v, i)
		v.visible = (colour == "" or c.colore == colour) and (words == "" or words in ("%s %s %s" % [c.nome, c.effetto, " ".join(c.keywords)]).to_lower())


func _add(id: String) -> void:
	if deck.count(id) >= DB.max_copies(id):
		_say("Massimo %s." % DB.limit_text(id), true)
	elif deck.size() >= P.MAX_DECK:
		_say("Un mazzo puo' avere al massimo %d carte." % P.MAX_DECK, true)
	else:
		deck.append(id)
		Audio.play("card_place")
		_touch()


func _remove(id: String) -> void:
	if id in deck:
		deck.erase(id)
		Audio.play("card_draw")
		_touch()


## Il mazzo e' cambiato. Un mazzo di base diventa una copia con un altro nome.
func _touch(rename := true) -> void:
	dirty = true
	if base:
		base = false
		if rename:
			title.text = DB.free_name(title.text + " (copia)", DB.all_decks().keys())
	_refresh()


func _refresh() -> void:
	var n := deck.size()
	var many := DB.over_limit(deck)
	if many != "":
		state.text = "%d carte, troppe copie: massimo %s" % [n, many]
	elif n < P.MIN_DECK:
		state.text = "%d/%d carte: ne mancano %d per l'online" % [n, P.MIN_DECK, P.MIN_DECK - n]
	else:
		state.text = "%d carte: mazzo pronto" % n
	state.add_theme_color_override("font_color", RED if many != "" else (Style.GOLD if n < P.MIN_DECK else Color("7df09a")))
	if base:
		state.text += "  (di base)"
	elif dirty:
		state.text += "  (da salvare)"
	save_btn.disabled = not dirty
	delete_btn.disabled = current == ""
	stats.update(deck)
	var seen := {}
	for id in deck:
		seen[id] = seen.get(id, 0) + 1
	for id in views:
		var k: int = seen.get(id, 0)
		var top := DB.max_copies(id)
		views[id].show_tag("%d / %d" % [k, top] if k > 0 else "")
		views[id].outline(Style.GOLD if k > 0 else Color.TRANSPARENT, 3)
		views[id].set_look(0.6 if k >= top else 0.0, 0.6 if k >= top else 1.0)
	for c in rows.get_children():
		c.queue_free()
	var ids := seen.keys()
	ids.sort_custom(func(a, b):
		var x: Dictionary = DB.cards()[a]
		var y: Dictionary = DB.cards()[b]
		return x.costo < y.costo if x.costo != y.costo else a < b)
	for id in ids:
		rows.add_child(_row(id, seen[id]))
	_refresh_list()


func _row(id: String, n: int) -> Control:
	var c: Dictionary = DB.cards()[id]
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_PASS
	row.mouse_entered.connect(_show_card.bind(id))
	var strip := ColorRect.new()
	strip.color = Style.BY_COLOUR[c.colore]
	strip.custom_minimum_size = Vector2(6, Style.px(32, 56))
	strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(strip)
	var name := Label.new()
	name.text = c.nome
	name.clip_text = true
	name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(name)
	var numbers := Label.new()
	numbers.text = "%d / %d" % [c.costo, c.valore]
	numbers.custom_minimum_size.x = 70
	numbers.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(numbers)
	var many := Label.new()
	many.text = "x%d" % n
	many.custom_minimum_size.x = 34
	many.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	many.add_theme_color_override("font_color", RED if n > DB.max_copies(id) else Style.GOLD)
	for l in [name, numbers, many]:
		l.add_theme_font_size_override("font_size", int(Style.px(17, 25)))
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for b in [["−", _remove, false], ["+", _add, n >= DB.max_copies(id)]]:
		var btn := Button.new()
		btn.text = b[0]
		btn.disabled = b[2]
		btn.custom_minimum_size = Vector2(Style.px(36, 62), Style.px(32, 56))
		btn.mouse_filter = Control.MOUSE_FILTER_PASS
		for s in ["normal", "hover", "pressed", "disabled"]:
			var box: StyleBoxFlat = Style.box(Color(0.1, 0.11, 0.25), Color(Style.CYAN, 0.15 if s == "disabled" else 0.5) if s != "hover" else Style.GOLD, 1, 6)
			box.set_content_margin_all(2)
			btn.add_theme_stylebox_override(s, box)
		btn.pressed.connect(b[1].bind(id))
		if b[0] == "+":
			row.add_child(many)
		row.add_child(btn)
	return row


# ---------------------------------------------------------------- mazzi

func _refresh_list() -> void:
	for c in deck_list.get_children():
		c.queue_free()
	var mine := DB.user_decks()
	var open := title.text if base else current
	deck_list.add_child(Style.label("I tuoi mazzi", 17, Style.GOLD))
	if mine.is_empty():
		var l := Style.label("Ancora nessuno: creane uno\no modifica un mazzo di base.", int(Style.px(15, 19)), Color(1, 1, 1, 0.7))
		deck_list.add_child(l)
	for n in mine:
		_deck_button(n, mine[n], n == open and not base)
	deck_list.add_child(Style.label("Mazzi di base", 17, Style.GOLD))
	for n in DB.builtin_decks():
		_deck_button(n, DB.builtin_decks()[n], n == open and base)


func _deck_button(n: String, cards: Array, on: bool) -> void:
	var b := Button.new()
	b.text = n
	b.tooltip_text = "%s: %d carte" % [n, cards.size()]
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.clip_text = true
	b.custom_minimum_size = Vector2(Style.px(250, 240), Style.px(38, 76))
	b.mouse_filter = Control.MOUSE_FILTER_PASS
	b.add_theme_font_size_override("font_size", int(Style.px(16, 24)))
	if on:
		b.add_theme_stylebox_override("normal", Style.box(Color(0.25, 0.18, 0.08, 0.95), Style.GOLD, 2, 10))
	b.pressed.connect(func():
		Audio.play("ui_click")
		if not on and await _can_leave():
			_open(n))
	deck_list.add_child(b)


func _open(n: String) -> void:
	base = DB.builtin_decks().has(n)
	current = "" if base else n
	title.text = n
	deck = Array(DB.all_decks()[n]).duplicate()
	dirty = false
	_refresh()


## Apre un mazzo non ancora salvato.
func _open_unsaved(n: String, cards: Array) -> void:
	base = false
	current = ""
	title.text = DB.free_name(n, DB.all_decks().keys())
	deck = cards.duplicate()
	dirty = true
	_refresh()


func _new() -> void:
	if await _can_leave():
		_open_unsaved("Nuovo mazzo", [])
		dirty = false  # finche' e' vuoto non c'e' nulla da perdere
		_refresh()
		title.grab_focus()
		title.select_all()


func _duplicate() -> void:
	var cards := deck.duplicate()
	var n := title.text.trim_suffix(" (copia)") + " (copia)"
	if await _can_leave():
		_open_unsaved(n, cards)


func _save() -> bool:
	var n := DB.clean_deck_name(title.text)
	var mine := DB.user_decks()
	if n == "" or deck.is_empty():
		_say("Servono un nome e almeno una carta.", true)
		return false
	if DB.over_limit(deck) != "":
		_say("Troppe copie: massimo %s." % DB.over_limit(deck), true)
		return false
	if DB.builtin_decks().has(n):
		_say("\"%s\" e' un mazzo di base: scegli un altro nome." % n, true)
		return false
	if mine.has(n) and n != current:
		if await _ask("Hai gia' un mazzo \"%s\". Vuoi sostituirlo?" % n, ["Sostituisci", "Annulla"]) != 0:
			return false
	if current != "" and current != n:
		mine.erase(current)  # e' stato rinominato
	mine[n] = deck.duplicate()
	if not DB.save_user_decks(mine):
		_say("Salvataggio non riuscito.", true)
		return false
	current = n
	title.text = n
	dirty = false
	_refresh()
	_say("Mazzo \"%s\" salvato." % n)
	return true


func _delete() -> void:
	if current == "" or await _ask("Eliminare per sempre \"%s\"?" % current, ["Elimina", "Annulla"]) != 0:
		return
	var mine := DB.user_decks()
	mine.erase(current)
	if DB.save_user_decks(mine):
		_say("Mazzo eliminato.")
		_open((mine.keys() + DB.builtin_decks().keys())[0])
	else:
		_say("Non riesco a eliminarlo.", true)


func _export() -> void:
	if deck.is_empty() or DB.over_limit(deck) != "":
		_say("Prima sistema il mazzo: e' vuoto o ha troppe copie di una carta.", true)
		return
	var n := DB.clean_deck_name(title.text)
	DisplayServer.clipboard_set(DB.deck_to_code(n if n != "" else "Mazzo", deck))
	_say("Codice copiato: incollalo in chat a chi vuoi.")


func _import() -> void:
	if not await _can_leave():
		return
	if OS.has_feature("web"):  # il browser non fa leggere gli appunti: ci pensa la sua finestra
		var typed: Variant = JavaScriptBridge.eval("prompt('Incolla il codice del mazzo ricevuto')")
		if typed is String and typed.strip_edges() != "":
			import_code(typed.left(5000))
		return
	var field := LineEdit.new()
	field.placeholder_text = "TR1...."
	field.custom_minimum_size = Vector2(700, 48)
	var clip := DisplayServer.clipboard_get().left(5000)
	if DB.code_to_deck(clip).has("deck"):
		field.text = clip
	if await _ask("Incolla il codice del mazzo ricevuto (Ctrl+V)", ["Importa", "Annulla"], field) != 0:
		return
	import_code(field.get_meta("typed", ""))


func import_code(text: String) -> bool:
	var got := DB.code_to_deck(text)
	if got.has("error"):
		_say(got.error, true)
		return false
	_open_unsaved(got.name, got.deck)
	if await _save():
		_say("Mazzo \"%s\" importato." % current)
	return true


func _can_leave() -> bool:
	if not dirty:
		return true
	match await _ask("Il mazzo \"%s\" ha modifiche non salvate." % title.text, ["Salva", "Non salvare", "Annulla"]):
		0: return await _save()
		1: return true
	return false


func _quit() -> void:
	if await _can_leave():
		closed.emit(title.text if base else current)


# ---------------------------------------------------------------- messaggi

func _say(text: String, bad := false) -> void:
	toast.text = text
	toast.add_theme_color_override("font_color", RED if bad else Style.GOLD)
	toast.modulate.a = 1.0
	if bad:
		Audio.play("ui_error")
	if toast.has_meta("tw"):
		toast.get_meta("tw").kill()
	var tw := create_tween()
	tw.tween_interval(4.0)
	tw.tween_property(toast, "modulate:a", 0.0, 0.6)
	toast.set_meta("tw", tw)


func _ask(text: String, buttons: Array, field: LineEdit = null) -> int:
	for c in overlay.get_children():
		c.hide()
		c.queue_free()
	var box := PanelContainer.new()
	var style := Style.box(Color(0.04, 0.045, 0.13, 0.98), Style.GOLD, 2, 14, 16)
	style.set_content_margin_all(28)
	box.add_theme_stylebox_override("panel", style)
	box.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	box.grow_horizontal = Control.GROW_DIRECTION_BOTH
	box.grow_vertical = Control.GROW_DIRECTION_BOTH
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 20)
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(l)
	if field != null:
		col.add_child(field)
		field.text_submitted.connect(func(_t): chosen.emit(0))
	var line := HBoxContainer.new()
	line.alignment = BoxContainer.ALIGNMENT_CENTER
	line.add_theme_constant_override("separation", 14)
	for i in buttons.size():
		var b := Button.new()
		b.text = buttons[i]
		b.custom_minimum_size = Vector2(Style.px(170, 240), Style.px(48, 84))
		b.pressed.connect(func():
			Audio.play("ui_click")
			chosen.emit(i))
		line.add_child(b)
	col.add_child(line)
	box.add_child(col)
	overlay.add_child(box)
	overlay.show()
	if field != null:
		field.grab_focus()
	var k: int = await chosen
	if field != null:
		field.set_meta("typed", field.text)
	overlay.hide()
	return k
