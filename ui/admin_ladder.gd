## Pannello amministratore, linguetta "Scalata": punti, Token, bustine, negozio, materiali, ban list e Card Ban Phase.
## I valori stanno solo sul server (account/ladder.py), che manda anche quelli normali: qui si cambiano e si pubblicano.
extends Control

const DB := preload("res://core/card_db.gd")
const Style := preload("res://ui/style.gd")
const Stepper := preload("res://ui/stepper.gd")
const Inspector := preload("res://ui/inspector.gd")
const Recipes := preload("res://ui/admin_recipes.gd")
const Forge := preload("res://ui/ladder_forge.gd")
const NAMES := {"bots": "BOT se manca un avversario", "bot_decks": "BOT con mazzi dei giocatori", "win_points": "Punti per una vittoria", "lose_points": "Punti persi a Bronzo", "lose_more": "In più a ogni divisione",
	"win_tokens": "Token per una vittoria", "lose_tokens": "Token persi con una sconfitta", "pack": "Costo di una bustina", "shop_many": "Carte nel negozio ogni giorno",
	"turn_min": "Minuti per turno: Scalata", "free_min": "Minuti per turno: stanze", "ban_secs": "Secondi per bannare", "edit_secs": "Secondi per il mazzo"}
const GROUPS := [["odds ", "Bustine: peso di ogni rarità"], ["price ", "Negozio: prezzo in Token"], ["shard ", "Officina: Frammenti sbriciolando"], ["craft ", "Officina: Frammenti per creare"]]
const SHOW := ["Tutte le carte", "Ban list permanente", "In meno copie", "Nella lista della Ban Phase", "Nel negozio", "Nelle bustine", "Modificate"]
const WORDS := {"bots": {0: "Spenti", 1: "Accesi"}, "bot_decks": {0: "Mai", 1: "10%", 2: "20%", 3: "30%", 4: "40%", 5: "50%", 6: "60%", 7: "70%", 8: "80%", 9: "90%", 10: "Sempre"}}
const RED := Color("ff7b6b")
const LIMITS := {0: "Bannata", 1: "1 copia", 2: "2 copie", 3: "3 copie"}

var panel                      # ui/admin.gd
var view: Dictionary           # cio' che manda il server: rules, numbers, cards, players
var draft: Dictionary          # le regole in modifica: solo le differenze
var rows: VBoxContainer
var out_text: Label             # quante sono bannate
var out_row: HFlowContainer     # le carte bannate: un clic le riammette
var shares: Label
var search := ""
var show_only := 0
var steppers := {}
var boxes := {}                # carta -> i suoi comandi


func setup(p) -> void:
	panel = p
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	view = p.state.ladder
	draft = p.state.ladder_draft
	var left: VBoxContainer = p._box(self, Rect2(60, 120, 760, Style.px(800, 780)), true)
	Style.glow(p._button(left, "Ricette più forti per ogni rank", func():
		var r := Recipes.new()
		p.add_child(r)
		r.setup(p)), Style.GOLD)
	for k in NAMES:
		if view.numbers.has(k):
			_number(left, k, NAMES[k])
	for g in GROUPS:
		left.add_child(Style.label(g[1], int(Style.px(24, 30)), Style.GOLD))
		for k in view.numbers:
			if k.begins_with(g[0]):
				_number(left, k, k.trim_prefix(g[0]))
		if g[0] == "odds ":
			shares = p._wrapped("")
			shares.add_theme_color_override("font_color", Color("9fd8ff"))
			left.add_child(shares)
	_shares()
	var right: VBoxContainer = p._box(self, Rect2(850, 120, 1010, Style.px(800, 780)))
	out_text = Style.label("", int(Style.px(26, 32)), RED)
	right.add_child(out_text)
	var some := ScrollContainer.new()
	some.custom_minimum_size.y = Style.px(96, 84)
	some.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	right.add_child(some)
	out_row = HFlowContainer.new()
	out_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	some.add_child(out_row)
	_fill_out()
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 12)
	right.add_child(top)
	var find := LineEdit.new()
	find.placeholder_text = "Cerca per nome, colore o rarità"
	find.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	find.custom_minimum_size.y = Style.px(46, 74)
	find.text_changed.connect(func(t):
		search = t
		_fill())
	top.add_child(find)
	var pick := OptionButton.new()
	pick.custom_minimum_size.x = Style.px(300, 360)
	for t in SHOW:
		pick.add_item(t)
	pick.item_selected.connect(func(i):
		show_only = i
		_fill())
	top.add_child(pick)
	right.add_child(p._wrapped("Sono due liste diverse. \"Permanente\": mai nei mazzi della Scalata. \"Ban Phase\": i giocatori possono bannarla prima di un duello."))
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	right.add_child(scroll)
	rows = VBoxContainer.new()
	rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rows.add_theme_constant_override("separation", int(Style.px(5, 10)))
	scroll.add_child(rows)
	_fill()


func value(id: String, what: String) -> Variant:
	var v: Variant = draft.cards.get(id, {}).get(what, view.cards[id][what])
	return int(v) if what == "limit" else v


func number(k: String) -> int:
	return int(draft.numbers.get(k, view.numbers[k][2]))


func _number(col: Control, k: String, text: String) -> void:
	var n: Array = view.numbers[k]
	var usual := int(n[2])
	var st := Stepper.new()
	st.setup(number(k), int(n[0]), int(n[1]), WORDS.get(k, {}), Style.px(130, 90))
	var l: Label = panel._row(col, text, st)
	var paint := func(): l.add_theme_color_override("font_color", Color.WHITE if number(k) == usual else Style.GOLD)
	paint.call()
	st.changed.connect(func(v: int):
		if v == usual:
			draft.numbers.erase(k)
		else:
			draft.numbers[k] = v
		paint.call()
		_shares()
		panel._tell())
	steppers[k] = st


func _shares() -> void:
	if shares == null:
		return
	var odds: Array = view.numbers.keys().filter(func(k): return k.begins_with("odds "))
	var total := 0
	for k in odds:
		total += number(k)
	shares.text = "Tutti i pesi sono a zero: le rarità usciranno allo stesso modo." if total == 0 else "Probabilità di ogni carta: " + ", ".join(odds.map(func(k): return "%s %s%%" % [k.trim_prefix("odds "), String.num(number(k) * 100.0 / total, 1)]))


func _change(id: String, what: String, v: Variant) -> void:
	if not draft.cards.has(id):
		draft.cards[id] = {}
	if v == (int(view.cards[id][what]) if what == "limit" else view.cards[id][what]):
		draft.cards[id].erase(what)
	else:
		draft.cards[id][what] = v
	if draft.cards[id].is_empty():
		draft.cards.erase(id)
	panel._tell()


func _wanted(id: String) -> bool:
	match show_only:
		1: return banned(id)
		2: return not banned(id) and value(id, "limit") < DB.max_copies(id)
		3: return value(id, "ban")
		4: return value(id, "shop")
		5: return value(id, "pack")
		6: return draft.cards.has(id)
	return true


func banned(id: String) -> bool:
	return value(id, "limit") == 0


## Mette o toglie una carta dalla ban list, e aggiorna la sua riga se si vede.
func ban(id: String, on: bool) -> void:
	_change(id, "limit", 0 if on else DB.max_copies(id))
	if boxes.has(id):
		boxes[id].paint.call()
	_fill_out()


func _fill_out() -> void:
	for c in out_row.get_children():
		c.hide()
		c.queue_free()
	var ids: Array = view.cards.keys().filter(func(id): return DB.cards().has(id) and banned(id))
	ids.sort_custom(func(a, b): return DB.cards()[a].nome < DB.cards()[b].nome)
	out_text.text = "Ban list permanente: vuota" if ids.is_empty() else "Ban list permanente: %d (un clic riammette la carta)" % ids.size()
	for id in ids:
		var b := Button.new()
		b.text = DB.cards()[id].nome + "  ×"
		b.mouse_filter = Control.MOUSE_FILTER_PASS
		b.add_theme_color_override("font_color", RED)
		b.add_theme_font_size_override("font_size", int(Style.px(20, 26)))
		b.pressed.connect(func(): ban(id, false))
		out_row.add_child(b)


func _fill() -> void:
	for c in rows.get_children():
		c.hide()
		c.queue_free()
	boxes = {}
	panel.search = search
	var ids: Array = DB.cards().keys().filter(func(id): return view.cards.has(id) and panel._matches(id) and _wanted(id))
	panel.search = ""
	ids.sort_custom(func(a, b): return DB.cards()[a].nome < DB.cards()[b].nome)
	if ids.is_empty():
		rows.add_child(panel._wrapped("Nessuna carta."))
	for id in ids:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		rows.add_child(row)
		var name_ := Button.new()
		name_.text = DB.cards()[id].nome
		name_.flat = true
		name_.alignment = HORIZONTAL_ALIGNMENT_LEFT
		name_.clip_text = true
		name_.mouse_filter = Control.MOUSE_FILTER_PASS
		name_.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		name_.pressed.connect(func(): Inspector.open(panel, id))
		if Style.touch():   # sul telefono il nome sta sopra, altrimenti non si legge
			name_.size_flags_horizontal = Control.SIZE_FILL
			rows.add_child(name_)
			rows.move_child(name_, row.get_index())
			row.alignment = BoxContainer.ALIGNMENT_END
		else:
			row.add_child(name_)
		var never := CheckBox.new()
		var st := Stepper.new()
		var paint := func():
			var gone := banned(id)
			name_.add_theme_color_override("font_color", RED if gone else (Style.GOLD if draft.cards.has(id) else Style.BY_COLOUR[DB.cards()[id].colore].lightened(0.25)))
			never.set_pressed_no_signal(gone)
			st.low = 0 if gone else 1
			st.show_number(value(id, "limit"))
			st.enable(not gone)
			for k in ["ban", "shop", "pack"]:   # per una bannata non contano
				if boxes[id].has(k):
					boxes[id][k].disabled = gone
		boxes[id] = {"paint": paint, "never": never}
		never.text = "Permanente"
		never.mouse_filter = Control.MOUSE_FILTER_PASS
		never.add_theme_font_size_override("font_size", int(Style.px(17, 22)))
		for k in ["font_color", "font_pressed_color", "font_hover_color", "font_hover_pressed_color"]:
			never.add_theme_color_override(k, RED)
		never.toggled.connect(func(on): ban(id, on))
		row.add_child(never)
		for x in [["ban", "Ban Phase"], ["shop", "Negozio"], ["pack", "Bustine"]]:
			var c := CheckBox.new()
			c.text = x[1]
			c.button_pressed = value(id, x[0])
			c.mouse_filter = Control.MOUSE_FILTER_PASS
			c.add_theme_font_size_override("font_size", int(Style.px(17, 22)))
			c.toggled.connect(func(on):
				_change(id, x[0], on)
				paint.call())
			row.add_child(c)
			boxes[id][x[0]] = c
		st.setup(value(id, "limit"), 0, DB.max_copies(id), LIMITS, Style.px(80, 90))
		st.changed.connect(func(v):
			_change(id, "limit", v)
			paint.call())
		row.add_child(st)
		boxes[id].limit = st
		paint.call()
