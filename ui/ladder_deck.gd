## Editor dei mazzi della Scalata: lo stesso della modalita' libera, con le sole carte possedute.
## Serve anche subito prima di un duello ("prep"), con le carte bannate fuori gioco e il tempo che scorre.
extends "res://ui/deck_editor.gd"

signal done(name_, cards)      # premuto "Salva" o "Pronto"

var usable := {}               # carta -> copie che si possono mettere
var pool := {}                 # carta -> copie possedute
var bans: Array = []           # le carte bannate in questo duello
var loans: Array = []          # in prestito per questo duello
var subs: Array = []           # entrate nel mazzo al posto di carte bannate: hanno la linguetta "SUB"
var first_name := ""
var first_deck: Array = []
var taken: Array = []          # nomi degli altri mazzi
var prep := false
var ends := 0                  # quando scade il tempo, in millisecondi
var clock: Label


func limit(id: String) -> int:
	return usable.get(id, 0)


func _tabs() -> Array:
	return [["Mie", "MINE"]] + super()


func _in_tab(id: String) -> bool:
	return pool.has(id) if colour == "MINE" else super(id)


func _before(a: String, b: String) -> bool:
	return super(a, b)


func _full(id: String) -> String:
	if id in bans:
		return "%s è bannata in questo duello." % DB.cards()[id].nome
	if not pool.has(id):
		return "Non hai questa carta: la trovi nelle bustine, nel negozio o nell'Officina."
	if limit(id) == 0:
		return "%s è bannata dalla Scalata." % DB.cards()[id].nome
	return "Hai già messo tutte le copie che puoi usare."


func _status() -> String:
	var least := P.ladder_least(usable)
	return "%d/%d carte: ne mancano %d" % [deck.size(), least, least - deck.size()] if deck.size() < least else "%d carte: mazzo pronto" % deck.size()


func _can_save() -> bool:
	return prep and P.ladder_error(deck, usable) == "" or not prep and (dirty or title.text != first_name)


func _rim(id: String, in_list: bool) -> Color:
	if id in bans:
		return RED
	if id in loans:
		return Style.PINK
	return Style.GOLD if in_list and id in deck else Color.TRANSPARENT


func _card(id: String, wide: float) -> CardView:
	var v := super(id, wide)
	if id in subs:
		_flag(v, wide, "SUB", Color("c8202c"), Color.WHITE).name = "Sub"
	return v


func _count() -> void:
	super()
	if picked != "" and limit(picked) == 0:
		preview_many.text = "Bannata" if pool.has(picked) else "Non ce l'hai"
	elif picked in loans:
		preview_many.text += " (in prestito)"


# ---------------------------------------------------------------- un solo mazzo

func _drawer() -> void:
	drawer.add_child(deck_list)
	add_child(drawer)


func _refresh_list() -> void:
	pass


func _name_bar() -> void:
	menu_btn = _button(bar, "Abbandona" if prep else "Indietro", func(): await _quit())
	menu_btn.custom_minimum_size.x = Style.px(130, 180)
	title.max_length = 24
	title.placeholder_text = "Nome del mazzo"
	title.custom_minimum_size.x = Style.px(300, 360)
	title.text_changed.connect(func(_t): _refresh())
	bar.add_child(title)
	title.visible = not prep
	if prep:
		clock = Style.label("", int(Style.px(36, 48)), Style.GOLD)
		clock.custom_minimum_size.x = Style.px(110, 140)
		clock.size_flags_vertical = Control.SIZE_FILL
		clock.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		bar.add_child(clock)


func _extras() -> Array:
	return [["Copia codice", _export]]


func _open(_n: String) -> void:
	title.text = first_name
	colour = "MINE"
	deck = first_deck.duplicate()
	dirty = false
	if prep:
		save_btn.text = "Pronto"
		_mark(save_btn, true)
	_refresh()
	_first()


func _process(_dt: float) -> void:
	if clock != null:
		var left := maxi(0, ceili((ends - Time.get_ticks_msec()) / 1000.0))
		clock.text = "%d s" % left
		clock.add_theme_color_override("font_color", RED if left <= 10 else Style.GOLD)


func _save() -> bool:
	var name_ := title.text.strip_edges()
	if not prep and name_ == "":
		_say("Scrivi un nome per il mazzo.", true)
		return false
	if not prep and name_ in taken:
		_say("Hai già un mazzo con questo nome.", true)
		return false
	dirty = false
	first_name = name_
	_refresh()
	done.emit(name_, deck.duplicate())
	return true


func _save_pressed() -> void:
	if prep:
		save_btn.disabled = true
		save_btn.text = "Aspetto..."
	await _save()


func _can_leave() -> bool:
	return true if prep else await super()
