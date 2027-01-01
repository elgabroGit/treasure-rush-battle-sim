## Editor dei mazzi della Storia: lo stesso della modalita' libera, con le sole carte trovate.
## Le altre si vedono in fondo all'elenco, oscurate. Il mazzo e' uno solo e deve avere 25 carte.
extends "res://ui/deck_editor.gd"

const Story := preload("res://core/story.gd")

var story: Story


## Copie che si possono mettere nel mazzo: quelle trovate, 0 se la carta manca.
func limit(id: String) -> int:
	return mini(story.owned.get(id, 0), DB.max_copies(id))


func room() -> int:
	return Story.DECK_SIZE


func _listed(id: String) -> bool:
	return super(id) and not id in Story.BANNED


## "NEW", aperta per prima: le carte trovate, dalle ultime alle prime.
func _tabs() -> Array:
	return [["NEW", "NEW"]] + super()


func _in_tab(id: String) -> bool:
	return limit(id) > 0 if colour == "NEW" else super(id)


func _before(a: String, b: String) -> bool:
	return story.found.find(a) > story.found.find(b) if colour == "NEW" else super(a, b)


func _apply_filter() -> void:
	sorting.disabled = colour == "NEW"   # qui l'ordine e' quello di ottenimento
	super()
	grid.get_parent().scroll_vertical = 0


func _full(id: String) -> String:
	if limit(id) == 0:
		return "Non hai ancora trovato questa carta."
	return "Hai già messo tutte le copie che possiedi."


func _status() -> String:
	var n := deck.size()
	if n < room():
		return "%d/%d carte: ne mancano %d" % [n, room(), room() - n]
	return "%d carte: mazzo completo" % n


func _can_save() -> bool:
	return dirty and story.problem(deck) == ""


## Oro per le carte appena trovate. Quelle gia' nel mazzo, che nell'editor libero sono d'oro, qui sono azzurre.
func _rim(id: String, in_list: bool) -> Color:
	if id in story.fresh:
		return Style.GOLD
	return Style.CYAN if in_list and id in deck else Color.TRANSPARENT


## Linguetta "NEW" in alto a destra sulle carte appena trovate.
func _card(id: String, wide: float) -> CardView:
	var v := super(id, wide)
	if id in story.fresh:
		_flag(v, wide, "NEW", Style.GOLD, Color("2a1600")).name = "New"
	return v


# ---------------------------------------------------------------- un solo mazzo

func _drawer() -> void:
	drawer.add_child(deck_list)
	add_child(drawer)


func _refresh_list() -> void:
	pass


func _name_bar() -> void:
	menu_btn = _button(bar, "Indietro", func(): await _quit())
	menu_btn.custom_minimum_size.x = Style.px(130, 180)
	bar.add_child(title)
	title.hide()
	var l := Style.label("Il tuo mazzo", int(Style.px(34, 44)), Color.WHITE, true)
	l.size_flags_vertical = Control.SIZE_FILL
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	bar.add_child(l)


func _extras() -> Array:
	return [["Copia codice", _export]]


func _open(_n: String) -> void:
	title.text = "Storia"
	colour = "NEW"
	used_look = Vector2(0.0, 0.8)   # molto scure sono solo quelle non trovate
	deck = story.deck.duplicate()
	dirty = false
	_refresh()
	_first()


func _save() -> bool:
	if not story.set_deck(deck):
		_say(story.problem(deck), true)
		return false
	dirty = false
	_refresh()
	return true


## Salvato il mazzo si torna alla scala.
func _save_pressed() -> void:
	if await _save():
		closed.emit("")
