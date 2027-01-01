## Finestra delle Opzioni, sopra al menu o al duello: volumi, vista 3D ed effetti grafici.
## Tutto si applica e si salva subito.
extends ColorRect

const Style := preload("res://ui/style.gd")
const Audio := preload("res://ui/audio.gd")
const Settings := preload("res://ui/settings.gd")

var switches := {}             # effetto -> interruttore
var sliders := {}              # canale audio -> cursore
var mutes := {}
var view: CheckButton
var confirm: CheckButton
var all_btn := Button.new()
var songs_btn := Button.new()
var songs: Control = null      # pagina delle canzoni, se aperta
var rules_btn := Button.new()
var rules: Control = null      # pagina delle regole, se aperta
var credits_btn := Button.new()
var credits: Control = null    # pagina dei crediti, se aperta


## three: la vista 3D e' accesa? on_three: cosa fare quando cambia.
static func open(parent: Control, three: bool, on_three: Callable, online := false) -> void:
	for c in parent.get_children():
		if c.get_script() == load("res://ui/options.gd") and not c.is_queued_for_deletion():
			return
	var me := new()
	parent.add_child(me)
	me._build(three, on_three, online)


func _init() -> void:
	color = Color(0.01, 0.01, 0.04, 0.8)
	z_index = 300
	size = Vector2(1920, 1080)
	Style.cover(self)


## Finestra vuota al centro dello schermo, con il titolo. Restituisce la colonna da riempire.
func window(text: String) -> VBoxContainer:
	var panel := PanelContainer.new()
	var box := Style.box(Color(0.04, 0.045, 0.13, 0.98), Style.GOLD, 2, 14, 16)
	box.set_content_margin_all(Style.px(30, 34))
	panel.add_theme_stylebox_override("panel", box)
	panel.custom_minimum_size.x = Style.px(900, 1760)
	panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	add_child(panel)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", int(Style.px(9, 18)))
	panel.add_child(col)
	var title := Style.label(text, int(Style.px(56, 62)), Color.WHITE, true)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(title)
	panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	return col


func _build(three: bool, on_three: Callable, online: bool) -> void:
	var col := window("Opzioni")
	var one: Container = col
	var two: Container = col
	if Style.touch():  # sul telefono due colonne: righe piu' alte e scritte piu' grandi
		var pages := HBoxContainer.new()
		pages.add_theme_constant_override("separation", 60)
		col.add_child(pages)
		one = VBoxContainer.new()
		two = VBoxContainer.new()
		for side in [one, two]:
			side.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			side.size_flags_stretch_ratio = 1.0
			side.add_theme_constant_override("separation", 18)
			pages.add_child(side)
	_head(one, "Audio")
	for bus in ["Musica", "Effetti"]:
		_volume(one, bus)
	_button(one, songs_btn, _open_songs).text = "Canzoni: ascolta, scegli e regola"
	_head(one, "Gioco")
	confirm = _switch(one, "Clicca e conferma", "Prima scegli, poi confermi: fino ad allora puoi annullare", Settings.confirm, Settings.set_confirm)
	_head(two, "Grafica")
	view = _switch(two, "Vista 3D", "Il tavolo inclinato verso di te, durante il duello", three, on_three)
	for e in Settings.EFFECTS:
		switches[e] = _switch(two, Settings.EFFECTS[e][0], Settings.EFFECTS[e][1], Settings.on(e), func(on):
			Settings.set_effect(e, on)
			_name_all())
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	_button(row, all_btn, func():
		var on := not _any()
		for e in switches:
			switches[e].button_pressed = on)
	_button(row, rules_btn, func(): rules = load("res://ui/rules.gd").show_in(self)).text = "Come si gioca"
	_button(row, credits_btn, _open_credits).text = "Crediti"
	var home := get_parent()
	if home.has_method("show_admin"):   # dal menu, non durante un duello
		_button(row, Button.new(), func():
			close()
			home.show_admin()).text = "Amministratore"
	_button(row, Button.new(), close).text = "Chiudi"
	col.add_child(row)
	_name_all()
	if online:
		var l := Style.label("La partita online non si ferma: il tempo della mossa continua a scorrere.", int(Style.px(18, 28)), Color("ff9f6b"))
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		col.add_child(l)


func _head(col: Control, text: String) -> void:
	col.add_child(Style.label(text, int(Style.px(26, 38)), Style.GOLD))


func _line(col: Control, text: String, hint: String) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 20)
	var names := VBoxContainer.new()
	names.add_theme_constant_override("separation", 0)
	names.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	names.alignment = BoxContainer.ALIGNMENT_CENTER
	var l := Label.new()
	l.text = text
	names.add_child(l)
	if hint != "":
		var h := Label.new()
		h.text = hint
		h.add_theme_font_size_override("font_size", int(Style.px(16, 27)))
		h.add_theme_color_override("font_color", Color(1, 1, 1, 0.6))
		if Style.touch():
			h.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		names.add_child(h)
	row.add_child(names)
	col.add_child(row)
	return row


func _volume(col: Control, bus: String) -> void:
	var row := _line(col, "Musica" if bus == "Musica" else "Effetti sonori", "")
	var s := HSlider.new()
	s.max_value = 1.0
	s.step = 0.05
	s.value = Audio.me.volume[bus]
	s.custom_minimum_size = Vector2(Style.px(380, 250), Style.px(40, 84))
	var number := Label.new()
	number.custom_minimum_size.x = Style.px(64, 84)
	number.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	number.text = "%d%%" % roundi(s.value * 100.0)
	var mute := _toggle(not Audio.me.muted[bus], func(on): Audio.me.set_muted(bus, not on))
	s.value_changed.connect(func(v):
		number.text = "%d%%" % roundi(v * 100.0)
		Audio.me.set_volume(bus, v)
		mute.button_pressed = true)  # chi muove il cursore vuole sentire
	s.drag_ended.connect(func(_c): if bus == "Effetti": Audio.play("ui_click"))
	for n in [s, number, mute]:
		row.add_child(n)
	sliders[bus] = s
	mutes[bus] = mute


func _switch(col: Control, text: String, hint: String, now: bool, action: Callable) -> CheckButton:
	var b := _toggle(now, action)
	_line(col, text, hint).add_child(b)
	return b


## Interruttore con scritto ACCESO o SPENTO: la sola levetta si vede poco, soprattutto sul telefono.
func _toggle(now: bool, action: Callable) -> CheckButton:
	var b := CheckButton.new()
	b.button_pressed = now
	b.custom_minimum_size = Vector2(Style.px(170, 230), Style.px(42, 84))
	b.text = "ACCESO" if now else "SPENTO"
	b.toggled.connect(func(on):
		b.text = "ACCESO" if on else "SPENTO"
		action.call(on)
		Audio.play("ui_click"))
	return b


func _button(row: Control, b: Button, action: Callable) -> Button:
	b.custom_minimum_size.y = Style.px(50, 100)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.pressed.connect(func():
		Audio.play("ui_click")
		action.call())
	row.add_child(b)
	return b


func _any() -> bool:
	return Settings.EFFECTS.keys().any(func(e): return Settings.on(e))


func _name_all() -> void:
	all_btn.text = "Spegni tutti gli effetti" if _any() else "Accendi tutti gli effetti"


func _open_songs() -> void:
	songs = load("res://ui/songs.gd").new()
	add_child(songs)
	songs.fill()


func _open_credits() -> void:
	credits = show_credits(self)


static func show_credits(parent: Control) -> Control:
	var me: Control = load("res://ui/credits.gd").new()
	parent.add_child(me)
	me.fill()
	return me


func close() -> void:
	for page in [songs, rules, credits]:
		if page != null and is_instance_valid(page) and not page.is_queued_for_deletion():
			page.close()
			return
	hide()
	queue_free()
