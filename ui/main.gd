## Menu principale e passaggio tra le schermate.
extends Control

const DB := preload("res://core/card_db.gd")
const Style := preload("res://ui/style.gd")
const Audio := preload("res://ui/audio.gd")
const CardView := preload("res://ui/card_view.gd")
const Fx := preload("res://ui/fx.gd")
const DuelScreen := preload("res://ui/duel_screen.gd")
const DeckEditor := preload("res://ui/deck_editor.gd")
const Inspector := preload("res://ui/inspector.gd")
const Online := preload("res://ui/online.gd")
const Expert := preload("res://ui/expert.gd")
const Net := preload("res://net/client.gd")
const P := preload("res://net/protocol.gd")
static var profile := "user://online.cfg"   # i test usano un altro file

const GOALS := P.GOALS
const ESCALATE := P.ESCALATE
const TOKENS := P.TOKENS

var screen: Control
var net := Net.new()
var nick := ""
var in_lobby := false
var in_expert := false
var opts := {"mine": 0, "foe": 0, "easy": 0, "goal": 1, "grow": 0, "tokens": 0, "adv": 0, "open": 0, "vis": 0}
var expert := {}            # valori della Modalita' esperto
var three := false          # tavolo in 3D


func _ready() -> void:
	theme = Style.theme()
	add_child(Audio.new())
	net.url = Net.server_url()
	net.started.connect(_start_online)
	add_child(net)
	var cfg := ConfigFile.new()
	if cfg.load(profile) == OK:
		nick = str(cfg.get_value("online", "nome", ""))
		three = cfg.get_value("schermo", "3d", false) == true
	expert = Expert.clean(cfg.get_value("esperto", "valori", {}))
	show_menu()


## Tasto Indietro di Android.
func _notification(what: int) -> void:
	if what != NOTIFICATION_WM_GO_BACK_REQUEST or screen == null:
		return
	for c in screen.get_children() + get_children():
		if c is Inspector:
			if c.reading:
				c.queue_free()
			else:
				c.done.emit(false)
			return
	if screen is DuelScreen:
		screen._give_up()
	elif screen is DeckEditor:
		if screen.overlay.visible:
			screen.chosen.emit(2)  # Annulla
		else:
			screen._quit()
	elif in_lobby:
		screen.back()
	elif in_expert:
		show_menu()
	else:
		get_tree().quit()


func _swap(to: Control) -> void:
	in_lobby = false
	in_expert = false
	if screen != null:
		screen.queue_free()
	screen = to
	to.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(to)


func show_menu() -> void:
	net.leave()
	Audio.music("music_menu")
	var root := Style.shader_rect("nebula", Rect2(0, 0, 1920, 1080))
	_swap(root)
	var dust := Fx.particles(Style.VOID, 70, 9.0)
	dust.position = Vector2(960, 1100)
	dust.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	dust.emission_rect_extents = Vector2(1000, 10)
	dust.direction = Vector2.UP
	dust.gravity = Vector2.ZERO
	dust.initial_velocity_min = 50.0
	dust.initial_velocity_max = 150.0
	dust.preprocess = 9.0
	root.add_child(dust)
	var fan := ["17_RED", "02_WHITE", "14_BLUE", "10_GREEN"]
	for i in (0 if Style.touch() else fan.size()):
		var v := CardView.new(350)
		v.show_face(fan[i])
		v.outline(Style.BY_COLOUR[DB.cards()[fan[i]].colore], 3)
		v.mat.set_shader_parameter("foil", 0.4)
		v.pivot_offset = Vector2(175, 760)
		v.position = Vector2(330, 280)
		v.rotation = deg_to_rad(-24 + i * 16)
		root.add_child(v)
		var sway := v.create_tween().set_loops().set_trans(Tween.TRANS_SINE)
		sway.tween_property(v, "rotation", v.rotation + 0.025, 2.4 + i * 0.3)
		sway.tween_property(v, "rotation", v.rotation - 0.025, 2.4 + i * 0.3)
	var col: Container = VBoxContainer.new()
	col.add_theme_constant_override("separation", 10)
	if Style.touch():  # sul telefono due colonne, con righe piu' alte
		col = GridContainer.new()
		col.columns = 2
		col.add_theme_constant_override("h_separation", 36)
		col.add_theme_constant_override("v_separation", 16)
	var title := Style.label("Treasure Rush", 124, Color.WHITE, true)
	title.add_theme_constant_override("outline_size", 0)
	title.position = Vector2(1070, 40) if not Style.touch() else Vector2(600, 24)
	title.material = Style.shader("title")
	title.material.set_shader_parameter("height", 150.0)
	root.add_child(title)
	var panel := PanelContainer.new()
	panel.position = Vector2(1070, 215) if not Style.touch() else Vector2(110, 196)
	panel.custom_minimum_size.x = Style.px(720, 1700)
	var pbox := Style.box(Style.INK, Color(Style.CYAN, 0.5), 2, 14, 14)
	pbox.set_content_margin_all(26)
	panel.add_theme_stylebox_override("panel", pbox)
	panel.add_child(col)
	root.add_child(panel)
	var decks: Array = DB.all_decks().keys()
	opts.mine = mini(opts.mine, decks.size() - 1)
	opts.foe = mini(opts.foe, decks.size() - 1)
	_option(col, "Il tuo mazzo", "mine", decks)
	_option(col, "Mazzo avversario", "foe", decks)
	_option(col, "Avversario", "easy", ["Normale", "Facile (mosse casuali)"])
	_option(col, "Passi del segnalino per vincere", "goal", GOALS)
	_option(col, "Il passo aumenta di 1", "grow", ["Ogni 10 turni", "Ogni 5 turni", "Mai"])
	_option(col, "Token iniziali", "tokens", TOKENS)
	_option(col, "Vantaggio di colore", "adv", ["Valore + costo", "Valore raddoppiato"])
	_option(col, "Mostro senza avversario di fronte", "open", ["Muove il segnalino", "Non succede nulla"])
	_slider(col, "Musica")
	_slider(col, "Effetti")
	_button(col, "Inizia duello", start_duel).custom_minimum_size.y = Style.px(64, 96)
	_button(col, "Gioca online", show_online)
	var pair: Container = col
	if not Style.touch():  # sul PC stanno in una riga sola, altrimenti il menu esce dallo schermo
		pair = HBoxContainer.new()
		pair.add_theme_constant_override("separation", 10)
		col.add_child(pair)
	_button(pair, "Modalità esperto", show_expert)
	_button(pair, "Editor mazzi", func(): _open_editor())
	_button(col, "Esci", func(): get_tree().quit())


func show_expert() -> void:
	var e := Expert.new()
	_swap(e)
	in_expert = true
	e.setup(self)


func start_expert() -> void:
	start_duel(true)


func start_duel(free := false) -> void:
	var decks := DB.all_decks()
	var names := decks.keys()
	for k in [opts.mine, opts.foe]:
		var deck: Array = decks[names[k]]
		var many := DB.over_limit(deck)
		if deck.is_empty() or many != "":
			Inspector.confirm(self, "\"%s\" %s\nSistemalo nell'Editor mazzi." % [names[k],
				"è vuoto." if deck.is_empty() else "ha più di %s." % many], "OK", "")
			return
	var s := DuelScreen.new()
	s.decks = [decks[names[opts.mine]], decks[names[opts.foe]]]
	s.easy = opts.easy == 1
	s.rules = Expert.rules_of(expert) if free else _rules()
	if free:
		s.debug = expert.debug
		s.seed_number = expert.number if expert.number > 0 else -1
	s.quit_to_menu.connect(show_expert if free else show_menu)
	s.rematch.connect(start_duel.bind(free))
	_open_table(s)


func _open_table(s: DuelScreen) -> void:
	s.three = three
	s.view_changed.connect(func(on):
		three = on
		save_setting("schermo", "3d", on))
	_swap(s)


func _rules() -> Dictionary:
	return {"goal": GOALS[opts.goal], "escalate": ESCALATE[opts.grow], "tokens": TOKENS[opts.tokens],
		"advantage": "costo" if opts.adv == 0 else "doppio", "open_slot_hits": opts.open == 0}


## Partite online: elenco, stanze e richieste stanno in ui/online.gd.
func show_online() -> void:
	net.leave()
	var o := Online.new()
	_swap(o)
	in_lobby = true
	o.setup(self)


func save_nick(text: String) -> void:
	nick = text
	save_setting("online", "nome", nick)


func save_setting(section: String, key: String, value: Variant) -> void:
	var cfg := ConfigFile.new()
	cfg.load(profile)  # per non perdere le altre voci
	cfg.set_value(section, key, value)
	cfg.save(profile)


func _field(col: Control, text: String, hint: String, longest: int) -> LineEdit:
	var row := HBoxContainer.new()
	var l := Label.new()
	l.text = text
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var e := LineEdit.new()
	e.placeholder_text = hint
	e.max_length = longest
	e.custom_minimum_size = Vector2(Style.px(320, 420), Style.px(44, 72))
	row.add_child(l)
	row.add_child(e)
	col.add_child(row)
	return e


func _start_online(info: Dictionary) -> void:
	var s := DuelScreen.new()
	s.net = net
	s.info = info
	s.quit_to_menu.connect(show_menu)
	_open_table(s)


func _open_editor() -> void:
	Audio.music("music_deck")
	var e := DeckEditor.new()
	e.start_with = DB.all_decks().keys()[mini(opts.mine, DB.all_decks().size() - 1)]
	var foe: String = DB.all_decks().keys()[mini(opts.foe, DB.all_decks().size() - 1)]
	e.closed.connect(func(last: String):  # il mazzo appena preparato diventa il tuo
		var names := DB.all_decks().keys()
		opts.mine = maxi(0, names.find(last))
		opts.foe = maxi(0, names.find(foe))
		show_menu())
	_swap(e)


func _option(col: Control, text: String, key: String, items: Array) -> void:
	var row := HBoxContainer.new()
	var l := Label.new()
	l.text = text
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var o := OptionButton.new()
	o.custom_minimum_size = Vector2(Style.px(320, 400), Style.px(44, 72))
	o.clip_text = true
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if Style.touch():
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	for x in items:
		o.add_item(str(x))
	o.select(opts[key])
	o.item_selected.connect(func(i): opts[key] = i)
	row.add_child(l)
	row.add_child(o)
	col.add_child(row)


func _slider(col: Control, bus: String) -> void:
	var row := HBoxContainer.new()
	var l := Label.new()
	l.text = "Volume " + bus.to_lower()
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var s := HSlider.new()
	s.max_value = 1.0
	s.step = 0.05
	s.value = Audio.me.volume[bus]
	s.custom_minimum_size = Vector2(Style.px(320, 400), Style.px(34, 60))
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s.value_changed.connect(func(v): Audio.me.set_volume(bus, v))
	s.drag_ended.connect(func(_c): if bus == "Effetti": Audio.play("ui_click"))
	row.add_child(l)
	row.add_child(s)
	col.add_child(row)


func _button(col: Control, text: String, action: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size.y = Style.px(48, 84)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.pressed.connect(func():
		Audio.play("ui_click")
		action.call())
	col.add_child(b)
	return b
