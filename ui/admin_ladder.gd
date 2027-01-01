## Pannello amministratore, linguetta "Scalata": punti, Token, bustine, negozio, materiali, ban list e Card Ban Phase.
## I valori stanno solo sul server (account/ladder.py), che manda anche quelli normali: qui si cambiano e si pubblicano.
extends Control

const DB := preload("res://core/card_db.gd")
const Style := preload("res://ui/style.gd")
const Stepper := preload("res://ui/stepper.gd")
const Inspector := preload("res://ui/inspector.gd")
const Forge := preload("res://ui/ladder_forge.gd")
const NAMES := {"win_points": "Punti per una vittoria", "lose_points": "Punti persi a Bronzo", "lose_more": "Punti persi in più a ogni divisione",
	"win_tokens": "Token per una vittoria", "lose_tokens": "Token persi con una sconfitta", "pack": "Costo di una bustina", "shop_many": "Carte nel negozio ogni giorno"}
const GROUPS := [["odds ", "Bustine: peso di ogni rarità"], ["price ", "Negozio: prezzo in Token"], ["shard ", "Officina: Frammenti sbriciolando"], ["craft ", "Officina: Frammenti per creare"]]
const SHOW := ["Tutte le carte", "Bannate o limitate", "Nella Card Ban Phase", "Nel negozio", "Nelle bustine", "Modificate"]
const LIMITS := {0: "Bannata", 1: "1 copia", 2: "2 copie", 3: "3 copie"}

var panel                      # ui/admin.gd
var view: Dictionary           # cio' che manda il server: rules, numbers, cards, players
var draft: Dictionary          # le regole in modifica: solo le differenze
var rows: VBoxContainer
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
	for k in NAMES:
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
	right.add_child(p._wrapped("Copie a 0 = carta bannata dalla Scalata. \"Ban\": si può scegliere nella Card Ban Phase prima dei duelli."))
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
	st.setup(number(k), int(n[0]), int(n[1]), {}, Style.px(130, 90))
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
		1: return value(id, "limit") < DB.max_copies(id)
		2: return value(id, "ban")
		3: return value(id, "shop")
		4: return value(id, "pack")
		5: return draft.cards.has(id)
	return true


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
		row.add_child(name_)
		var paint := func(): name_.add_theme_color_override("font_color", Color("ff7b6b") if value(id, "limit") == 0 else (Style.GOLD if draft.cards.has(id) else Style.BY_COLOUR[DB.cards()[id].colore].lightened(0.25)))
		paint.call()
		boxes[id] = {}
		for x in [["ban", "Ban"], ["shop", "Negozio"], ["pack", "Bustine"]]:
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
		var st := Stepper.new()
		st.setup(value(id, "limit"), 0, DB.max_copies(id), LIMITS, Style.px(96, 120))
		st.changed.connect(func(v):
			_change(id, "limit", v)
			paint.call())
		row.add_child(st)
		boxes[id].limit = st
