## Pagina "Canzoni" delle Opzioni: si ascoltano in anteprima e si spengono quelle che non piacciono.
extends "res://ui/options.gd"

const Playlist := preload("res://ui/playlist.gd")
const P := preload("res://net/protocol.gd")
const Story := preload("res://core/story.gd")

var listen := {}      # canzone -> pulsante Ascolta/Ferma
var toggles := {}     # canzone -> interruttore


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
	scroll.add_child(pages)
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
