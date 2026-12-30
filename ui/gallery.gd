## Bacheca: tutte le carte del gioco, solo da guardare. E' l'elenco dell'editor dei mazzi, senza il mazzo.
extends "res://ui/deck_editor.gd"


func _ready() -> void:
	super()
	add_btn.hide()
	save_btn.hide()
	bar.get_child(-1).hide()   # "Altro": statistiche e comandi del mazzo
	close_btn.hide()
	minus_btn.get_parent().hide()
	preview_text.get_parent().position.y = minus_btn.get_parent().position.y   # il testo prende il posto dei pulsanti
	preview_text.get_parent().size.y = side.size.y - preview_text.get_parent().position.y
	_pick(views.find_key(grid.get_child(0)))


func _listed(_id: String) -> bool:
	return true


func _tabs() -> Array:
	return super() + [["Vuoto", "VOID"]]


## Le Carte Vuoto stanno in fondo.
func _before(a: String, b: String) -> bool:
	var x := a.ends_with("VOID")
	return b.ends_with("VOID") if x != b.ends_with("VOID") else super(a, b)


func _hint() -> String:
	return "Tocca una carta per vederla qui a sinistra, toccala ancora per ingrandirla" if Style.touch() else "Clic: mostra la carta a sinistra   Secondo clic o tieni premuto: ingrandisci"


## Solo la carta scelta e l'elenco, che prende tutto il resto.
func _layout() -> void:
	var l := Style.left(GAP)
	var r := Style.right(GAP)
	var top := Style.px(84, 108)
	var tall := 1080.0 - GAP - top
	bar.position = Vector2(l, GAP)
	bar.size = Vector2(r - l, top - GAP * 2.0)
	side.position = Vector2(l, top)
	side.size = Vector2(SIDE_W, tall)
	list.position = Vector2(l + SIDE_W + GAP, top)
	list.size = Vector2(r - list.position.x, tall)
	drawer.hide()
	deck_scroll.hide()
	empty.hide()


func _click(id: String) -> void:
	if id == picked:
		_zoom(id, views[id])
	else:
		Audio.play("ui_click")
		_pick(id)


func _pick(id: String) -> void:
	super(id)
	minus_btn.get_parent().hide()
	preview_text.get_parent().scroll_vertical = 0
	if id != "" and DB.cards()[id].note != "":
		preview_text.text += "\n\nNota: " + DB.cards()[id].note


func _count() -> void:
	if picked != "":
		var r: String = DB.cards()[picked].rarita
		preview_many.text = "Carta Vuoto" if DB.cards()[picked].colore == "VOID" else r.trim_suffix(" (2)")


func _apply_filter() -> void:
	super()
	grid.get_parent().scroll_vertical = 0
	_refresh()


func _status() -> String:
	var n := views.values().filter(func(v): return v.visible).size()
	return "Nessuna carta trovata" if n == 0 else ("1 carta" if n == 1 else "%d carte" % n)


# ---------------------------------------------------------------- niente mazzi

func _drawer() -> void:
	drawer.add_child(deck_list)
	add_child(drawer)


func _refresh_list() -> void:
	pass


func _name_bar() -> void:
	menu_btn = _button(bar, "Indietro", _quit)
	menu_btn.custom_minimum_size.x = Style.px(130, 180)
	bar.add_child(title)
	title.hide()
	var l := Style.label("Tutte le carte", int(Style.px(34, 44)), Color.WHITE, true)
	l.size_flags_vertical = Control.SIZE_FILL
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	bar.add_child(l)


func _open(_n: String) -> void:
	_refresh()


func _add(_id: String) -> void:
	pass


func _quit() -> void:
	closed.emit("")
