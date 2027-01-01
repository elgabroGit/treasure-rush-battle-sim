## Editor dei mazzi. Al centro le carte del mazzo; a sinistra la carta scelta; due pannelli a scomparsa:
## "Mazzi" entra da sinistra e spinge il resto, "Aggiungi carte" entra da destra con l'elenco completo.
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
const MENU_W := 294.0
const SIDE_W := 300.0
const GAP := 16.0
const TWICE_MS := 400      # due clic sulla stessa carta entro questo tempo la aggiungono

var start_with := ""       # mazzo da aprire all'inizio
var deck: Array = []
var current := ""          # nome del mazzo salvato aperto, vuoto se e' nuovo
var base := false          # e' aperto un mazzo di base, non ancora modificato
var dirty := false
var colour := ""
var picked := ""           # la carta mostrata a sinistra
var last_click := -TWICE_MS
var used_look := Vector2(0.6, 0.6)   # grigio e luce di una carta gia' presa al massimo
var views := {}            # id -> CardView nell'elenco completo
var tiles := {}            # id -> {box, card, many, plus}: le carte del mazzo al centro

var menu_open := false
var adding := false
var menu_t := 0.0          # quanto e' aperto ogni pannello, da 0 a 1: _layout() mette tutto al suo posto
var add_t := 0.0
var slides := {}

var drawer := Panel.new()
var bar := HBoxContainer.new()
var side := Control.new()
var deck_scroll := ScrollContainer.new()
var deck_grid := HFlowContainer.new()
var empty := Style.label("Il mazzo è vuoto.\nPremi \"Aggiungi carte\" per cominciare.", int(Style.px(28, 40)), Color(1, 1, 1, 0.75))
var list := Panel.new()
var grid := HFlowContainer.new()
var more := Control.new()       # finestrella "Altro"
var more_box := PanelContainer.new()
var deck_list := VBoxContainer.new()
var title := LineEdit.new()
var state := Label.new()
var stats := DeckStats.new()
var search := LineEdit.new()
var sorting := OptionButton.new()
var preview := CardView.new(SIDE_W)
var preview_many := Label.new()
var preview_text := Label.new()
var toast := Style.label("", int(Style.px(22, 30)), Style.GOLD)
var menu_btn: Button
var add_btn: Button
var close_btn: Button
var save_btn: Button
var delete_btn: Button
var minus_btn: Button
var plus_btn: Button
var filter_btns := {}
var overlay := ColorRect.new()


func _ready() -> void:
	material = Style.shader("nebula")
	_deck_area()
	_side()
	_list()
	_drawer()
	_bar()
	_more()
	toast.z_index = 210
	toast.modulate.a = 0.0
	toast.add_theme_stylebox_override("normal", Style.box(Color(0.02, 0.02, 0.07, 0.92), Color(Style.GOLD, 0.5), 1, 8))
	add_child(toast)
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.color = Color(0, 0, 0, 0.65)
	Style.cover(overlay)
	overlay.z_index = 200
	overlay.hide()
	add_child(overlay)
	_open(start_with if DB.all_decks().has(start_with) else DB.all_decks().keys()[0])
	_apply_filter()
	_layout()
	_load_faces()


# ---------------------------------------------------------------- regole (ui/story_deck.gd e ui/gallery.gd hanno le loro)

## Copie permesse di una carta. 0: non si puo' usare, nell'elenco e' oscurata.
func limit(id: String) -> int:
	return DB.max_copies(id)


## Carte che entrano nel mazzo.
func room() -> int:
	return P.MAX_DECK


func _listed(id: String) -> bool:
	return DB.cards()[id].colore != "VOID"


## Le linguette dell'elenco: [nome, valore di "colour"].
func _tabs() -> Array:
	var out := [["Tutte", ""], ["Blu", "BLUE"], ["Rosse", "RED"], ["Verdi", "GREEN"], ["Bianche", "WHITE"]]
	if DB.has_colour("PURPLE"):
		out.append(["Viola", "PURPLE"])
	if DB.has_colour("BLACK"):
		out.append(["Nere", "BLACK"])
	return out


func _in_tab(id: String) -> bool:
	return colour == "" or DB.cards()[id].colore == colour


## Ordine dell'elenco. Le carte che non si possono usare vanno in fondo.
func _before(a: String, b: String) -> bool:
	if (limit(a) > 0) != (limit(b) > 0):
		return limit(a) > 0
	var key: String = ["costo", "valore", "nome"][sorting.selected]
	var x = DB.cards()[a][key]
	var y = DB.cards()[b][key]
	return x < y if x != y else a < b


func _hint() -> String:
	return "Un tocco: scegli   Due tocchi: aggiungi   Tieni premuta: leggi" if Style.touch() else "Clic: scegli   Doppio clic: aggiungi   Clic destro: togli   Tieni premuto: ingrandisci"


## Perche' non si puo' aggiungere un'altra copia.
func _full(id: String) -> String:
	return "Massimo %s." % DB.limit_text(id)


func _status() -> String:
	var n := deck.size()
	var text := "%d carte: mazzo pronto" % n
	if n < P.MIN_DECK:
		text = "%d/%d carte: ne mancano %d per l'online" % [n, P.MIN_DECK, P.MIN_DECK - n]
	return text + ("  (di base)" if base else ("  (da salvare)" if dirty else ""))


func _can_save() -> bool:
	return dirty


# ---------------------------------------------------------------- spazi

## Lo schermo del telefono ha cambiato misura (es. e' ricomparsa la barra del browser).
func fit() -> void:
	_layout()


## Mette ogni parte al suo posto, anche a meta' di un'animazione. Sul telefono tre colonne non ci stanno:
## l'elenco copre il mazzo e la carta scelta compare solo mentre si aggiungono carte.
func _layout() -> void:
	var big := Style.touch()
	var l := Style.left(GAP)
	var r := Style.right(GAP)
	var top := Style.px(84, 108)
	var tall := 1080.0 - GAP - top
	drawer.visible = menu_t > 0.0
	drawer.position = Vector2(lerpf(Style.full().position.x - MENU_W - GAP, l, menu_t), GAP)
	drawer.size = Vector2(MENU_W, 1080.0 - GAP * 2.0)
	var x := l + (MENU_W + GAP) * menu_t
	bar.position = Vector2(x, GAP)
	bar.size = Vector2(r - x, top - GAP * 2.0)
	var side_t := add_t if big else 1.0
	side.visible = side_t > 0.0
	side.modulate.a = side_t
	side.position = Vector2(x - 40.0 * (1.0 - side_t), top)
	side.size = Vector2(SIDE_W, tall)
	var cx := x + (SIDE_W + GAP) * side_t
	var room := r - cx
	var wide := r - x - SIDE_W - GAP if big else floorf(room * 0.57)
	list.visible = add_t > 0.0
	list.position = Vector2(lerpf(Style.full().end.x + GAP, r - wide, add_t), top)
	list.size = Vector2(wide, tall)
	deck_scroll.visible = not big or add_t < 1.0
	deck_scroll.modulate.a = 1.0 - add_t if big else 1.0
	deck_scroll.position = Vector2(cx, top)
	deck_scroll.size = Vector2(room if big else room - (wide + GAP) * add_t, tall)
	empty.position = deck_scroll.position + Vector2(20, 40)
	empty.visible = deck.is_empty() and deck_scroll.visible
	empty.modulate.a = deck_scroll.modulate.a
	more_box.position = Vector2(r - more_box.size.x, top)
	toast.position = Vector2(cx, 1080.0 - GAP - toast.size.y)


func _slide(what: String, to: float) -> void:
	if slides.has(what):
		slides[what].kill()
	var tw := create_tween().set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tw.tween_method(func(t: float):
		set(what, t)
		_layout(), get(what), to, 0.3)
	slides[what] = tw


func show_menu(on: bool) -> void:
	menu_open = on
	_mark(menu_btn, on)
	_slide("menu_t", 1.0 if on else 0.0)


func show_list(on: bool) -> void:
	adding = on
	add_btn.text = "Chiudi elenco" if on else "Aggiungi carte"
	add_btn.get_node("Luce").visible = not on
	_mark(add_btn, on)
	if on and menu_open:   # serve spazio
		show_menu(false)
	_slide("add_t", 1.0 if on else 0.0)


func _mark(b: Button, on: bool) -> void:
	if on:
		b.add_theme_stylebox_override("normal", Style.box(Color(0.25, 0.18, 0.08, 0.95), Style.GOLD, 2, 10))
	else:
		b.remove_theme_stylebox_override("normal")


## Tasto Indietro di Android: chiude quello che e' aperto. Falso se non c'era niente da chiudere.
func back() -> bool:
	if more.visible:
		more.hide()
	elif adding:
		show_list(false)
	elif menu_open:
		show_menu(false)
	else:
		return false
	return true


## Le immagini arrivano in sottofondo, qualche carta per fotogramma: lo schermo non si blocca.
## Prima quelle del mazzo aperto, che si vedono subito.
func _load_faces() -> void:
	var todo := tiles.keys()
	for v in grid.get_children():
		var id: String = views.find_key(v)
		if not id in todo:
			todo.append(id)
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
				if tiles.has(id):
					tiles[id].card.show_face(id)
			todo.erase(id)
			if Time.get_ticks_msec() - t0 > 6:
				break
		await get_tree().process_frame


# ---------------------------------------------------------------- costruzione

func _deck_area() -> void:
	deck_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	deck_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	deck_grid.alignment = FlowContainer.ALIGNMENT_CENTER
	deck_grid.add_theme_constant_override("h_separation", 14)
	deck_grid.add_theme_constant_override("v_separation", 18)
	deck_scroll.add_child(deck_grid)
	add_child(deck_scroll)
	add_child(empty)


## La carta scelta, in grande. Un clic la porta al centro dello schermo.
func _side() -> void:
	add_child(side)
	preview.holdable = true
	preview.clicked.connect(func(): _zoom(picked, preview))
	preview.inspected.connect(func(): _zoom(picked, preview))
	side.add_child(preview)
	var y := preview.size.y + 10.0
	preview_many.position = Vector2(0, y)
	preview_many.size = Vector2(SIDE_W, 34)
	preview_many.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	preview_many.add_theme_color_override("font_color", Style.GOLD)
	preview_many.add_theme_font_size_override("font_size", int(Style.px(20, 28)))
	side.add_child(preview_many)
	y += Style.px(38, 48)
	var h := Style.px(46, 84)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	row.position = Vector2(0, y)
	row.size = Vector2(SIDE_W, h)
	side.add_child(row)
	minus_btn = _button(row, "Togli", func(): _remove(picked))
	plus_btn = _button(row, "Aggiungi", func(): _add(picked))
	for b in [minus_btn, plus_btn]:
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size.y = h
		b.add_theme_font_size_override("font_size", int(Style.px(20, 27)))
	y += h + 14.0
	preview_text.add_theme_font_size_override("font_size", int(Style.px(18, 25)))
	preview_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	preview_text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var s := ScrollContainer.new()
	s.position = Vector2(0, y)
	s.size = Vector2(SIDE_W, 1080.0 - GAP - Style.px(84, 108) - y)
	s.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	s.add_child(preview_text)
	side.add_child(s)


## L'elenco di tutte le carte, con ricerca e filtri.
func _list() -> void:
	list.add_theme_stylebox_override("panel", Style.box(Style.INK, Color(Style.CYAN, 0.35), 2, 12))
	add_child(list)
	var col := _column(list)
	var h := Style.px(44, 72)
	var top := _line(col)
	for c in _tabs():
		var b := _button(top, c[0], func():
			colour = c[1]
			_apply_filter())
		b.toggle_mode = true
		b.custom_minimum_size = Vector2(Style.px(84, 104), h)
		filter_btns[c[1]] = b
	var second := top if Style.touch() else _line(col)   # sul telefono c'e' piu' larghezza che altezza
	search.placeholder_text = "Cerca nome o effetto" if not Style.touch() else "Cerca"
	search.custom_minimum_size = Vector2(200, h)
	search.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	search.clear_button_enabled = true
	search.text_changed.connect(func(_t): _apply_filter())
	second.add_child(search)
	for t in ["Per costo", "Per Valore", "Per nome"]:
		sorting.add_item(t)
	sorting.custom_minimum_size = Vector2(170, h)
	sorting.item_selected.connect(func(_i): _apply_filter())
	second.add_child(sorting)
	if not Style.touch():
		var gap := Control.new()
		gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		top.add_child(gap)
	close_btn = _button(top, "Chiudi", func(): show_list(false))
	close_btn.custom_minimum_size = Vector2(Style.px(100, 140), h)
	grid.alignment = FlowContainer.ALIGNMENT_CENTER
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 8)
	var shelf := _scroll(col, grid)
	var how := Style.label(_hint(), int(Style.px(15, 25)), Color(1, 1, 1, 0.7))
	how.clip_text = true
	col.add_child(how)
	for id in DB.cards():
		if not _listed(id):
			continue
		var v := _card(id, Style.px(165, 240))
		v.clicked.connect(_click.bind(id))
		v.slides(shelf)
		grid.add_child(v)
		views[id] = v


## I mazzi, a scomparsa.
func _drawer() -> void:
	drawer.add_theme_stylebox_override("panel", Style.box(Style.INK, Color(Style.CYAN, 0.35), 2, 12))
	add_child(drawer)
	var col := _column(drawer)
	var h := Style.px(44, 80)
	Style.glow(_button(col, "Nuovo mazzo", func(): await _new())).custom_minimum_size.y = h
	_button(col, "Importa", func(): await _import()).custom_minimum_size.y = h
	deck_list.add_theme_constant_override("separation", 6)
	_scroll(col, deck_list)
	_button(col, "Torna al menu", func(): await _quit()).custom_minimum_size.y = h


func _bar() -> void:
	bar.add_theme_constant_override("separation", 10)
	add_child(bar)
	_name_bar()
	state.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	state.size_flags_vertical = Control.SIZE_FILL
	state.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	state.add_theme_font_size_override("font_size", int(Style.px(19, 24)))
	state.clip_text = true
	state.mouse_filter = Control.MOUSE_FILTER_STOP   # per leggere tutto il testo se e' tagliato
	bar.add_child(state)
	add_btn = Style.glow(_button(bar, "Aggiungi carte", func(): show_list(not adding)), Style.ADD)
	add_btn.custom_minimum_size.x = Style.px(180, 260)
	save_btn = _button(bar, "Salva", func(): await _save_pressed())
	save_btn.custom_minimum_size.x = Style.px(110, 130)
	_button(bar, "Altro", func(): more.visible = not more.visible).custom_minimum_size.x = Style.px(100, 130)


## La parte sinistra della barra: i mazzi e il nome.
func _name_bar() -> void:
	menu_btn = _button(bar, "Mazzi", func(): show_menu(not menu_open))
	menu_btn.icon = _bars()
	menu_btn.add_theme_constant_override("h_separation", 12)
	title.max_length = 40
	title.placeholder_text = "Nome del mazzo"
	title.custom_minimum_size.x = 240
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.text_changed.connect(func(_t): _touch(false))
	bar.add_child(title)


## I comandi nella finestrella "Altro".
func _extras() -> Array:
	return [["Duplica", func(): await _duplicate()], ["Copia codice", _export], ["Elimina", func(): await _delete()]]


## Statistiche e comandi usati di rado. Un clic fuori la chiude.
func _more() -> void:
	more.z_index = 100
	more.gui_input.connect(func(e): if e is InputEventMouseButton and e.pressed: more.hide())
	add_child(Style.bleed(more))
	more.hide()
	var box := Style.box(Color(0.04, 0.045, 0.13, 0.98), Style.GOLD, 2, 14, 12)
	box.set_content_margin_all(20)
	more_box.add_theme_stylebox_override("panel", box)
	more_box.z_index = 101
	add_child(more_box)
	more_box.hide()
	more.visibility_changed.connect(func():
		more_box.visible = more.visible
		_layout())
	more_box.resized.connect(_layout)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 10)
	more_box.add_child(col)
	col.add_child(stats)
	var row := _line(col)
	var h := Style.px(46, 80)
	for b in _extras():
		var btn := _button(row, b[0], func():
			more.hide()
			b[1].call())
		btn.custom_minimum_size.y = h
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		if b[0] == "Elimina":
			delete_btn = Style.glow(btn, Style.DANGER)


func _button(to: Control, text: String, action: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.pressed.connect(func():
		Audio.play("ui_click")
		action.call())
	to.add_child(b)
	return Style.back_glow(b)


func _column(panel: Control) -> VBoxContainer:
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 10)
	panel.add_child(col)
	col.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 14)
	return col


func _line(col: Control) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	col.add_child(row)
	return row


func _scroll(col: Control, child: Control) -> ScrollContainer:
	var s := ScrollContainer.new()
	s.size_flags_vertical = Control.SIZE_EXPAND_FILL
	s.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	child.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s.add_child(child)
	col.add_child(s)
	return s


## Le tre righe del pulsante "Mazzi": il carattere del gioco non ha quel simbolo.
static func _bars() -> ImageTexture:
	var n := int(Style.px(22, 34))
	var img := Image.create_empty(n, n, false, Image.FORMAT_RGBA8)
	for i in 3:
		img.fill_rect(Rect2i(0, int(n * (0.14 + 0.3 * i)), n, maxi(2, int(n * 0.12))), Color("dfe8ff"))
	return ImageTexture.create_from_image(img)


func _card(id: String, wide: float) -> CardView:
	var v := CardView.new(wide)
	v.mouse_filter = Control.MOUSE_FILTER_PASS  # il dito puo' scorrere la griglia
	v.holdable = true
	v.small = true
	if ResourceLoader.has_cached(CardView.art_path(id, true)):
		v.show_face(id)
	else:   # ci pensa _load_faces
		v.show_back(Style.BY_COLOUR[DB.cards()[id].colore])
	v.inspected.connect(func(): _zoom(id, v))
	v.gui_input.connect(func(e): if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_RIGHT: _remove(id))
	return v


## Linguetta in alto a destra su una carta: "NEW" nella Storia, "SUB" nella Scalata.
func _flag(v: CardView, wide: float, text: String, back_: Color, ink: Color) -> Label:
	var l := Style.label(text, int(wide * 0.12), ink)
	var box := Style.box(back_, Color.WHITE, 1, 6)
	box.set_content_margin_all(2)
	l.add_theme_stylebox_override("normal", box)
	l.add_theme_constant_override("outline_size", 0)
	l.add_theme_constant_override("shadow_offset_x", 0)
	l.add_theme_constant_override("shadow_offset_y", 0)
	l.add_theme_color_override("font_shadow_color", Color.TRANSPARENT)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.size = Vector2(wide * 0.34, 0)
	l.position = Vector2(wide * 0.68, wide * 0.27)   # sotto il costo, che deve restare leggibile
	v.body.add_child(l)
	return l


# ---------------------------------------------------------------- carte

func _zoom(id: String, from: CardView) -> void:
	if id != "":
		Inspector.zoom(self, id, from)


## Mostra una carta a sinistra.
func _pick(id: String) -> void:
	var old := picked
	picked = id
	for k in [old, id]:
		_outline(k)
	preview.visible = id != ""
	minus_btn.get_parent().visible = id != ""
	if id == "":
		preview_many.text = ""
		preview_text.text = "Scegli una carta per vederla qui."
		return
	var c: Dictionary = DB.cards()[id]
	preview.show_face(id)
	preview_text.text = "%s\nCosto %d   Valore %d\n%s" % [c.nome, c.costo, c.valore, c.effetto]
	if not c.keywords.is_empty():
		preview_text.text += "\nParole chiave: " + ", ".join(c.keywords)
	_count()


func _count() -> void:
	if picked != "":
		var n := deck.count(picked)
		preview_many.text = "%d / %d nel mazzo" % [n, limit(picked)] if limit(picked) > 0 else "Non ancora trovata"
		minus_btn.disabled = n == 0
		plus_btn.disabled = n >= limit(picked)


## Bordo di una carta che non e' quella scelta: nell'elenco o tra quelle del mazzo.
func _rim(id: String, in_list: bool) -> Color:
	return Style.GOLD if in_list and id in deck else Color.TRANSPARENT


func _outline(id: String) -> void:
	if views.has(id):
		views[id].outline(Color.WHITE if id == picked else _rim(id, true), 5 if id == picked else 3)
	if tiles.has(id):
		tiles[id].card.outline(Color.WHITE if id == picked and not Style.touch() else _rim(id, false), 4)


## Clic nell'elenco: il primo sceglie la carta, il secondo subito dopo la aggiunge.
func _click(id: String) -> void:
	var now := Time.get_ticks_msec()
	if id == picked and now - last_click < TWICE_MS:
		last_click = -TWICE_MS
		_add(id)
	else:
		last_click = now
		Audio.play("ui_click")
		_pick(id)


func _apply_filter() -> void:
	for k in filter_btns:
		filter_btns[k].set_pressed_no_signal(k == colour)
	var ids := views.keys()
	ids.sort_custom(_before)
	var words := search.text.strip_edges().to_lower()
	for i in ids.size():
		var c: Dictionary = DB.cards()[ids[i]]
		var v: CardView = views[ids[i]]
		grid.move_child(v, i)
		v.visible = _in_tab(ids[i]) and (words == "" or words in ("%s %s %s" % [c.nome, c.effetto, " ".join(c.keywords)]).to_lower())


func _add(id: String) -> void:
	if deck.count(id) >= limit(id):
		_say(_full(id), true)
	elif deck.size() >= room():
		_say("Un mazzo può avere al massimo %d carte." % room(), true)
	else:
		deck.append(id)
		Audio.play("card_place")
		_touch()
		var t: Dictionary = tiles[id]
		t.card.flash(Style.GOLD, 0.5)
		await get_tree().process_frame   # la carta nuova prende posto, poi si scorre fino a lei
		if is_instance_valid(t.box) and t.box.is_inside_tree() and deck_scroll.visible:
			deck_scroll.ensure_control_visible(t.box)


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
	else:
		state.text = _status()
	state.add_theme_color_override("font_color", RED if many != "" else (Style.GOLD if n < P.MIN_DECK else Color("7df09a")))
	state.tooltip_text = state.text
	save_btn.disabled = not _can_save()
	if delete_btn != null:
		delete_btn.disabled = current == ""
	stats.update(deck)
	var seen := {}
	for id in deck:
		seen[id] = seen.get(id, 0) + 1
	for id in views:
		var k: int = seen.get(id, 0)
		var top := limit(id)
		views[id].show_tag("%d / %d" % [k, top] if k > 0 or (top > 0 and top < DB.max_copies(id)) else "")
		if top == 0:
			views[id].set_look(0.9, 0.28)
		else:
			views[id].set_look(used_look.x if k >= top else 0.0, used_look.y if k >= top else 1.0)
	_refresh_deck(seen)
	for id in views:
		_outline(id)
	_count()
	empty.visible = deck.is_empty() and deck_scroll.visible
	_refresh_list()


## Le carte al centro: si tengono quelle che ci sono gia', cosi' un clic a meta' non va perso.
func _refresh_deck(seen: Dictionary) -> void:
	for id in tiles.keys():
		if not seen.has(id):
			tiles[id].box.hide()
			tiles[id].box.queue_free()
			tiles.erase(id)
	var ids := seen.keys()
	ids.sort_custom(func(a, b):
		var x: Dictionary = DB.cards()[a]
		var y: Dictionary = DB.cards()[b]
		return x.costo < y.costo if x.costo != y.costo else a < b)
	for i in ids.size():
		var id: String = ids[i]
		if not tiles.has(id):
			tiles[id] = _tile(id)
		var t: Dictionary = tiles[id]
		deck_grid.move_child(t.box, i)
		t.many.text = "x%d" % seen[id]
		t.many.add_theme_color_override("font_color", RED if seen[id] > limit(id) else Style.GOLD)
		t.plus.disabled = seen[id] >= limit(id)


func _tile(id: String) -> Dictionary:
	var box := VBoxContainer.new()
	box.mouse_filter = Control.MOUSE_FILTER_PASS
	box.add_theme_constant_override("separation", 6)
	deck_grid.add_child(box)
	var v := _card(id, Style.px(206, 270))
	# Sul telefono, mentre si guarda il mazzo, la carta a sinistra non c'e': un tocco la apre in grande.
	v.clicked.connect(func():
		_pick(id)
		if Style.touch():
			_zoom(id, v))
	v.slides(deck_scroll)
	box.add_child(v)
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_PASS
	box.add_child(row)
	var many := Label.new()
	many.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	many.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	many.add_theme_font_size_override("font_size", int(Style.px(22, 32)))
	var plus: Button
	for b in [["−", _remove], ["+", _add]]:
		var btn := Button.new()
		btn.text = b[0]
		btn.custom_minimum_size = Vector2(Style.px(58, 86), Style.px(36, 62))
		btn.mouse_filter = Control.MOUSE_FILTER_PASS
		for s in ["normal", "hover", "pressed", "disabled"]:
			var look: StyleBoxFlat = Style.box(Color(0.1, 0.11, 0.25), Color(Style.CYAN, 0.15 if s == "disabled" else 0.5) if s != "hover" else Style.GOLD, 1, 6)
			look.set_content_margin_all(2)
			btn.add_theme_stylebox_override(s, look)
		btn.pressed.connect(b[1].bind(id))
		if b[0] == "+":
			row.add_child(many)
			plus = btn
		row.add_child(btn)
	return {"box": box, "card": v, "many": many, "plus": plus}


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
	_first()


## Aperto un mazzo, a sinistra c'e' la sua prima carta.
func _first() -> void:
	deck_scroll.scroll_vertical = 0
	_pick(tiles.keys()[0] if not tiles.is_empty() else "")


## Apre un mazzo non ancora salvato.
func _open_unsaved(n: String, cards: Array) -> void:
	base = false
	current = ""
	title.text = DB.free_name(n, DB.all_decks().keys())
	deck = cards.duplicate()
	dirty = true
	_refresh()
	_first()


func _new() -> void:
	if await _can_leave():
		_open_unsaved("Nuovo mazzo", [])
		dirty = false  # finche' e' vuoto non c'e' nulla da perdere
		_refresh()
		show_list(true)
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


func _save_pressed() -> void:
	await _save()


func _delete() -> void:
	if current == "" or await _ask(("Eliminare per sempre \"%s\"?" + ("\nSparirà anche dagli altri tuoi dispositivi." if DB.shared else "")) % current, ["Elimina", "Annulla"]) != 0:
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
	toast.reset_size()
	_layout()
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
