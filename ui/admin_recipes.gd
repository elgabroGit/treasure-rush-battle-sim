## Pannello amministratore, da "Scalata": i mazzi che vincono di piu' in ogni rank, da copiare o salvare tra i propri.
## I conti li fa il server (account/ladder.py, ladder_recipes): qui si guardano soltanto.
extends ColorRect

const DB := preload("res://core/card_db.gd")
const P := preload("res://net/protocol.gd")
const Style := preload("res://ui/style.gd")
const Inspector := preload("res://ui/inspector.gd")
const WHO := ["Mazzi dei giocatori", "Mazzi giocati dai BOT"]
const FEW := 5                 # sotto questo numero di duelli la percentuale dice poco

var panel                      # ui/admin.gd
var data: Array = []           # per ogni rank {"players": [...], "bots": [...]}, dal piu' forte
var rank := 0
var bots := false
var picked := {}
var tabs: Array = []
var list: VBoxContainer
var cards: VBoxContainer
var title: Label
var note: Label
var copy: Button
var keep: Button


func setup(p) -> void:
	panel = p
	color = Color(0.01, 0.01, 0.05, 0.97)
	size = Style.SIZE
	Style.cover(self)
	z_index = 40
	var top := Style.label("Ricette più forti", int(Style.px(48, 52)), Color.WHITE, true)
	top.position = Vector2(60, 24)
	add_child(top)
	var line := HBoxContainer.new()
	line.position = Vector2(560, 30)
	line.size = Vector2(1300, Style.px(56, 80))
	line.add_theme_constant_override("separation", 12)
	add_child(line)
	for i in P.DIVISIONS.size():
		tabs.append(panel._button(line, P.DIVISIONS[i], func(): show_rank(i)))
	var who := OptionButton.new()
	for t in WHO:
		who.add_item(t)
	who.custom_minimum_size.x = Style.px(300, 380)
	who.item_selected.connect(func(i):
		bots = i == 1
		show_rank(rank))
	line.add_child(who)
	var left: VBoxContainer = panel._box(self, Rect2(60, 130, 980, Style.px(790, 770)), true)
	list = VBoxContainer.new()
	list.add_theme_constant_override("separation", int(Style.px(8, 12)))
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.add_child(list)
	var right: VBoxContainer = panel._box(self, Rect2(1070, 130, 790, Style.px(790, 770)))
	title = Style.label("", int(Style.px(26, 32)), Style.GOLD)
	title.clip_text = true
	right.add_child(title)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	right.add_child(scroll)
	cards = VBoxContainer.new()
	cards.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(cards)
	note = Style.label("Carico...", int(Style.px(22, 28)), Style.GOLD)
	note.position = Vector2(60, Style.px(936, 916))
	note.size = Vector2(1800, 40)
	note.clip_text = true
	add_child(note)
	var bar := HBoxContainer.new()
	bar.position = Vector2(60, Style.px(982, 966))
	bar.size = Vector2(1800, Style.px(62, 90))
	bar.add_theme_constant_override("separation", 14)
	add_child(bar)
	copy = panel._button(bar, "Copia il codice", _copy)
	keep = panel._button(bar, "Salva nei miei mazzi", _keep)
	panel._button(bar, "Chiudi", shut)
	show_rank(0)
	note.text = "Carico..."
	var r: Dictionary = await panel.main.account.ask("admin_ladder_recipes", {"admin": panel.state.token})
	if not is_inside_tree():
		return
	if r.has("error"):
		if r.error.contains("scaduto"):
			panel.state.token = ""
		note.text = r.error
		return
	take(r.ranks)


## Si parte dal rank piu' alto che ha qualcosa da mostrare.
func take(ranks: Array) -> void:
	data = ranks
	var at := 0
	for i in data.size():
		if not data[i].players.is_empty():
			at = i
	show_rank(at)


func show_rank(i: int) -> void:
	rank = i
	for k in tabs.size():
		tabs[k].add_theme_color_override("font_color", Style.GOLD if k == i else Color.WHITE)
	for c in list.get_children():
		c.hide()
		c.queue_free()
	var found: Array = [] if data.is_empty() else data[i]["bots" if bots else "players"]
	note.text = "Prima i mazzi più affidabili: 9 vittorie su 10 valgono più di 1 su 1. I mazzi quasi uguali contano insieme."
	if found.is_empty() and not data.is_empty():
		list.add_child(panel._wrapped("Ancora nessun duello registrato a %s. I mazzi si contano dalla versione 3.3.0 in poi." % P.DIVISIONS[i]))
	for n in found.size():
		var x: Dictionary = found[n]
		var b := Button.new()
		b.text = "%d.   %s\n%s" % [n + 1, score(x), _about(x)]
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.clip_text = true
		b.mouse_filter = Control.MOUSE_FILTER_PASS
		b.custom_minimum_size.y = Style.px(84, 116)
		b.add_theme_font_size_override("font_size", int(Style.px(22, 28)))
		b.pressed.connect(func(): show_deck(x, n + 1))
		list.add_child(b)
	show_deck({} if found.is_empty() else found[0], 1)


static func games(x: Dictionary) -> int:
	return int(x.won) + int(x.lost) + int(x.drawn)


static func score(x: Dictionary) -> String:
	var n := games(x)
	return "%d%% di vittorie    %d vinte, %d perse%s%s" % [roundi(x.won * 100.0 / n), int(x.won), int(x.lost), ", %d patte" % int(x.drawn) if x.drawn > 0 else "", "    (pochi duelli)" if n < FEW else ""]


func _about(x: Dictionary) -> String:
	var out: Array = []
	if not x.names.is_empty():
		out.append("di " + ", ".join(x.names))
	if not bots:
		out.append("contro persone: nessun duello" if x.human == 0 else "contro persone: %d su %d" % [int(x.human_won), int(x.human)])
	if x.variants > 1:
		out.append("%d varianti" % int(x.variants))
	if out.is_empty():
		out.append("%d carte" % x.deck.size())
	return "      " + "   ·   ".join(out)


func show_deck(x: Dictionary, place: int) -> void:
	picked = x
	for b in [copy, keep]:
		b.disabled = x.is_empty()
	copy.text = "Copia il codice"
	keep.text = "Salva nei miei mazzi"
	for c in cards.get_children():
		c.hide()
		c.queue_free()
	title.text = ""
	if x.is_empty():
		return
	picked = x.merged({"name": "%s n. %d" % [P.DIVISIONS[rank], place]})
	var deck: Array = x.deck.filter(func(id): return DB.cards().has(id))
	title.text = "%s: %d carte" % [picked.name, deck.size()]
	var ids: Array = []
	for id in deck:
		if not id in ids:
			ids.append(id)
	ids.sort_custom(func(a, b): return [DB.cards()[a].colore, DB.cards()[a].costo, a] < [DB.cards()[b].colore, DB.cards()[b].costo, b])
	for id in ids:
		var b := Button.new()
		b.flat = true
		b.text = "%d ×  %s" % [deck.count(id), DB.cards()[id].nome]
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.clip_text = true
		b.mouse_filter = Control.MOUSE_FILTER_PASS
		b.add_theme_color_override("font_color", Style.BY_COLOUR[DB.cards()[id].colore].lightened(0.25))
		b.pressed.connect(func(): Inspector.open(self, id))
		cards.add_child(b)


func _copy() -> void:
	DisplayServer.clipboard_set(DB.deck_to_code(picked.name, picked.deck))
	copy.text = "Copiato"


func _keep() -> void:
	var mine := DB.user_decks()
	mine[DB.free_name(picked.name, DB.all_decks().keys())] = picked.deck.duplicate()
	if DB.save_user_decks(mine):
		keep.text = "Salvato"
		keep.disabled = true
	else:
		keep.text = "Non riesco a salvarlo"


func shut() -> void:
	hide()
	queue_free()
