## Pagina "Canzoni" delle Opzioni: si ascoltano in anteprima e si spengono quelle che non piacciono.
extends "res://ui/options.gd"

const Playlist := preload("res://ui/playlist.gd")
const P := preload("res://net/protocol.gd")
const Story := preload("res://core/story.gd")

var listen := {}      # canzone -> pulsante Ascolta/Ferma
var toggles := {}     # canzone -> interruttore
var picks := {}       # "scalata_losing" -> tendina: quando parte la musica di tensione


func fill() -> void:
	var panel := PanelContainer.new()
	var box := Style.box(Color(0.04, 0.045, 0.13, 0.99), Style.GOLD, 2, 14, 16)
	box.set_content_margin_all(26)
	panel.add_theme_stylebox_override("panel", box)
	panel.position = Vector2(60, 40)
	panel.custom_minimum_size = Vector2(1800, 1000)
	add_child(panel)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 12)
	panel.add_child(col)
	var title := Style.label("Canzoni", int(Style.px(56, 50)), Color.WHITE, true)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(title)
	if Audio.me.silent():
		var l := Style.label("La musica è spenta: accendila nelle Opzioni per sentire le anteprime.", int(Style.px(20, 26)), Color("ff9f6b"))
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		col.add_child(l)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	col.add_child(scroll)
	var pages := HBoxContainer.new()
	pages.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pages.add_theme_constant_override("separation", 50)
	var all := VBoxContainer.new()
	all.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	all.add_theme_constant_override("separation", 22)
	scroll.add_child(all)
	_tension(all)
	all.add_child(pages)
	var lists := [["battle", "winning", "losing", "story_battle_a", "story_battle_b", "story_boss", "story_final"],
			["menu", "deck", "victory", "gameover", "story_intro", "story_map", "story_packs", "story_ending"]]
	lists[0] += P.DIVISIONS.map(func(d): return "ranked_" + d.to_lower())
	lists[1] += ["ranked_lobby", "ranked_ban", "ranked_winning", "ranked_losing", "ranked_up"]
	if _knows_dark():
		lists[0] += ["dark_battle", "dark_boss", "dark_final"]
		lists[1] += ["dark_intro", "dark_map", "dark_packs", "dark_ending"]
	for groups in lists:
		var side := VBoxContainer.new()
		side.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		side.add_theme_constant_override("separation", int(Style.px(8, 10)))
		pages.add_child(side)
		for g in groups:
			_head(side, Playlist.GROUPS[g][0])
			var h := Style.label(Playlist.GROUPS[g][1], int(Style.px(16, 21)), Color(1, 1, 1, 0.55))
			side.add_child(h)
			for song in Playlist.GROUPS[g][2]:
				_song(side, song)
	var row := HBoxContainer.new()
	var back := _button(row, Button.new(), close)
	back.text = "Indietro"
	Style.back_glow(back)
	col.add_child(row)
	Audio.me.preview_changed.connect(_names)
	_names()


## Per ogni modalita', quando lasciare la musica del duello per quelle di tensione.
func _tension(all: Control) -> void:
	_head(all, "Quando cambia la musica del duello")
	var h := Style.label("All'ultimo passo: a un passo dalla fine, finché il segnalino non torna al centro. Presto: quando il segnalino ha fatto circa un terzo della strada, finché non tocca all'altra. Mai: resta la musica del duello.", int(Style.px(17, 23)), Color(1, 1, 1, 0.65))
	h.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	h.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	all.add_child(h)
	if Playlist.master():
		all.add_child(Style.label("Adesso queste scelte sono uguali per tutti: le decide chi gestisce il gioco.", int(Style.px(19, 25)), Color("ff9f6b")))
	var table := GridContainer.new()
	table.columns = 3
	table.add_theme_constant_override("h_separation", 30)
	table.add_theme_constant_override("v_separation", int(Style.px(8, 12)))
	all.add_child(table)
	for text in ["", "Stai per vincere", "Stai per perdere"]:
		table.add_child(Style.label(text, int(Style.px(20, 27)), Style.GOLD))
	for mode in Playlist.MODES:
		var l := Label.new()
		l.text = Playlist.MODES[mode].name
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		table.add_child(l)
		for what in ["winning", "losing"]:
			var o := OptionButton.new()
			o.custom_minimum_size = Vector2(Style.px(300, 420), Style.px(44, 78))
			for v in Playlist.WHEN:
				o.add_item(Playlist.WHEN[v])
			o.select(Playlist.WHEN.keys().find(Playlist.when(mode, what)))
			o.disabled = Playlist.master()
			o.item_selected.connect(func(i):
				Audio.play("ui_click")
				Playlist.set_when(mode, what, Playlist.WHEN.keys()[i])
				get_tree().call_group("duello", "retune"))
			table.add_child(o)
			picks[mode + "_" + what] = o


## Le canzoni della Storia Segreta compaiono solo a chi ci e' gia' entrato, per non svelarla.
func _knows_dark() -> bool:
	var s := Story.new()
	return Story.dark_open or (s.restore() and s.dark_tries > 0)


func _song(side: Control, song: String) -> void:
	var row := _line(side, Playlist.info(song)[0], "")
	var b := Button.new()
	b.custom_minimum_size = Vector2(Style.px(130, 170), Style.px(42, 66))
	b.pressed.connect(func(): Audio.me.preview("" if Audio.me.previewing == song else song))
	row.add_child(b)
	listen[song] = b
	toggles[song] = _toggle(Playlist.is_on(song), func(on): Audio.me.set_song(song, on))
	row.add_child(toggles[song])


func _names() -> void:
	for song in listen:
		var on: bool = Audio.me.previewing == song
		listen[song].text = "Ferma" if on else "Ascolta"
		listen[song].modulate = Style.GOLD if on else Color.WHITE


func close() -> void:
	super()
	Audio.me.preview("")
