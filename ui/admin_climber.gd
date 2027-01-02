## Pannello amministratore: la scheda di un giocatore. Rank, punti, Token, carte possedute e premi, per fare prove.
## Si manda al server solo cio' che cambia (account/ladder.py, admin_climber_save); ogni salvataggio si puo' annullare.
extends ColorRect

signal closed

const DB := preload("res://core/card_db.gd")
const P := preload("res://net/protocol.gd")
const Style := preload("res://ui/style.gd")
const Stepper := preload("res://ui/stepper.gd")
const Inspector := preload("res://ui/inspector.gd")
const Awards := preload("res://ui/awards.gd")
const Settings := preload("res://ui/settings.gd")
const NAMES := {"points": "Punti", "best": "Record di punti", "tokens": "Token", "shards": "Frammenti", "won": "Vinte", "lost": "Perse", "drawn": "Patte",
	"gained": "Carte ottenute in tutto", "earned": "Token ottenuti in tutto", "packs": "Bustine aperte", "crushed": "Carte sbriciolate", "quick": "Vittorie lampo"}
const SHOW := ["Tutte le carte", "Possedute", "Modificate"]

var people                     # ui/admin_people.gd
var panel                      # ui/admin.gd
var user := 0
var state := {}                # il giocatore, come lo conosce il server
var numbers := {}              # valori scritti
var pool := {}                 # copie scelte
var prizes := {}
var BY_HAND: Array = Awards.part("story") + Awards.part("all")   # gli altri seguono i numeri
var fields := {}
var steppers := {}
var rank: OptionButton
var rows: VBoxContainer
var total: Label
var note: Label
var search := ""
var show_only := 0


func setup(p, id: int) -> void:
	people = p
	panel = p.panel
	user = id
	color = Color(0.01, 0.01, 0.05, 0.97)
	size = Style.SIZE
	Style.cover(self)
	z_index = 40
	note = Style.label("Carico...", int(Style.px(24, 30)), Style.GOLD)
	note.position = Vector2(60, Style.px(936, 916))
	note.size = Vector2(1800, 40)
	note.clip_text = true
	add_child(note)
	_take(await people._ask("admin_climber", {"user": user}), "")


func _take(r: Dictionary, good: String) -> bool:
	if not is_inside_tree():
		return false
	if r.has("error"):
		note.text = r.error
		if state.is_empty():
			_bar([["Chiudi", shut]])
		return false
	state = r
	numbers = {}
	pool = {}
	prizes = {}
	for k in NAMES:
		numbers[k] = int(r.get(k, 0))
	for id in r.get("pool", {}):
		pool[id] = int(r.pool[id])
	for k in BY_HAND:
		prizes[k] = r.awards.has(k)
	_draw_all()
	note.text = good
	return true


## Cio' che e' diverso da quello che ha il server.
func changes() -> Dictionary:
	var out := {"set": {}, "pool": {}, "awards": {}}
	for k in numbers:
		if numbers[k] != int(state.get(k, 0)):
			out.set[k] = numbers[k]
	for id in DB.cards():
		if pool.get(id, 0) != int(state.get("pool", {}).get(id, 0)):
			out.pool[id] = pool.get(id, 0)
	for k in prizes:
		if prizes[k] != state.awards.has(k):
			out.awards[k] = prizes[k]
	return out


func dirty() -> bool:
	return state.get("started") == true and changes().values().any(func(x): return not x.is_empty())


func _touched() -> void:
	note.text = "Modifiche non ancora salvate." if dirty() else ""


func _bar(buttons: Array) -> void:
	var line := HBoxContainer.new()
	line.position = Vector2(60, Style.px(982, 966))
	line.size = Vector2(1800, Style.px(62, 90))
	line.add_theme_constant_override("separation", 14)
	add_child(line)
	for b in buttons:
		panel._button(line, b[0], b[1])


func _draw_all() -> void:
	for c in get_children():
		if c != note:
			c.hide()
			c.queue_free()
	fields = {}
	steppers = {}
	var title := Style.label(state.username, int(Style.px(48, 52)), Color.WHITE, true)
	title.position = Vector2(60, 24)
	add_child(title)
	if not state.started:
		var col: VBoxContainer = panel._box(self, Rect2(510, 260, 900, 0))
		col.add_child(panel._wrapped("Questo giocatore non ha ancora iniziato la Scalata. Puoi farla cominciare tu, con uno dei mazzi di partenza."))
		for s in [["BLUE", "Mazzo Blu"], ["RED", "Mazzo Rosso"], ["GREEN", "Mazzo Verde"]]:
			panel._button(col, s[1], func(): _take(await people._ask("admin_climber_start", {"user": user, "starter": s[0]}), "Scalata iniziata."))
		_bar([["Annulla l'ultima modifica", undo], ["Azzera Storia", reset_story], ["Chiudi", shut]])
		Style.glow(get_child(-1).get_child(1), Style.DANGER)
		get_child(-1).get_child(0).disabled = int(state.undo) == 0
		return
	var left: VBoxContainer = panel._box(self, Rect2(60, 120, 760, Style.px(800, 780)), true)
	rank = panel._pick(left, "Rank", range(P.DIVISIONS.size() * 3).map(func(i): return P.rank_name(i * P.RANK_STEP)), P.rank_index(numbers.points), func(i):
		fields.points.text = str(i * P.RANK_STEP)
		fields.points.text_changed.emit(fields.points.text))
	rank.custom_minimum_size.x = Style.px(300, 360)
	for k in NAMES:
		_number(left, k)
	left.add_child(panel._wrapped("Il record non può essere più basso dei punti. I Token non scendono sotto 10. I premi della Scalata seguono questi numeri e le carte: alzandoli arrivano, abbassandoli sotto la soglia si tolgono."))
	left.add_child(Style.label("Premi della Storia e premio finale", int(Style.px(24, 30)), Style.GOLD))
	for k in BY_HAND:
		var c := CheckBox.new()
		c.text = Awards.info(k).name
		c.button_pressed = prizes[k]
		c.mouse_filter = Control.MOUSE_FILTER_PASS
		c.custom_minimum_size.y = Style.px(40, 66)
		c.toggled.connect(func(on):
			prizes[k] = on
			_touched())
		left.add_child(c)
	var right: VBoxContainer = panel._box(self, Rect2(850, 120, 1010, Style.px(800, 780)))
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 12)
	right.add_child(top)
	var find := LineEdit.new()
	find.placeholder_text = "Cerca una carta"
	find.text = search
	find.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	find.custom_minimum_size.y = Style.px(46, 74)
	find.text_changed.connect(func(t):
		search = t
		_fill())
	top.add_child(find)
	var pick := OptionButton.new()
	pick.custom_minimum_size.x = Style.px(260, 320)
	for t in SHOW:
		pick.add_item(t)
	pick.select(show_only)
	pick.item_selected.connect(func(i):
		show_only = i
		_fill())
	top.add_child(pick)
	var some := HBoxContainer.new()
	some.add_theme_constant_override("separation", 12)
	right.add_child(some)
	total = Style.label("", int(Style.px(24, 30)), Style.GOLD)
	total.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	some.add_child(total)
	panel._button(some, "Tutte al massimo", func(): _all(true))
	panel._button(some, "Togli tutte", func(): _all(false))
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	right.add_child(scroll)
	rows = VBoxContainer.new()
	rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rows.add_theme_constant_override("separation", int(Style.px(5, 10)))
	scroll.add_child(rows)
	_fill()
	_bar([["Salva", save], ["Annulla l'ultima modifica", undo], ["Azzera Scalata e premi", reset], ["Azzera Storia", reset_story], ["Chiudi", shut]])
	for i in [2, 3]:
		Style.glow(get_child(-1).get_child(i), Style.DANGER)
	get_child(-1).get_child(1).disabled = int(state.undo) == 0


func _number(col: Control, k: String) -> void:
	var e := LineEdit.new()
	e.text = str(numbers[k])
	e.max_length = 6
	e.alignment = HORIZONTAL_ALIGNMENT_RIGHT
	e.virtual_keyboard_type = LineEdit.KEYBOARD_TYPE_NUMBER
	e.custom_minimum_size = Vector2(Style.px(180, 220), Style.px(44, 72))
	var l: Label = panel._row(col, NAMES[k], e)
	e.text_changed.connect(func(t: String):
		var ends: Array = state.limits[k]
		var good := t.is_valid_int() and int(t) >= int(ends[0]) and int(t) <= int(ends[1])
		numbers[k] = int(t) if good else int(state[k])
		l.add_theme_color_override("font_color", Color("ff7b6b") if not good else (Style.GOLD if numbers[k] != int(state[k]) else Color.WHITE))
		if k == "points":
			rank.select(P.rank_index(numbers.points))
		_touched()
		if not good:
			note.text = "%s: un numero da %d a %d." % [NAMES[k], int(ends[0]), int(ends[1])])
	fields[k] = e


func _all(on: bool) -> void:
	pool = {}
	if on:
		for id in DB.cards():
			if not id.ends_with("VOID"):
				pool[id] = DB.max_copies(id)
	_fill()
	_touched()


func _count() -> void:
	var n := 0
	for id in pool:
		n += pool[id]
	total.text = "%d carte possedute" % n


func _fill() -> void:
	for c in rows.get_children():
		c.hide()
		c.queue_free()
	steppers = {}
	_count()
	var change: Dictionary = changes().pool
	panel.search = search
	var ids: Array = DB.cards().keys().filter(func(id): return not id.ends_with("VOID") and panel._matches(id) and (show_only == 0 or show_only == 1 and pool.get(id, 0) > 0 or show_only == 2 and change.has(id)))
	panel.search = ""
	ids.sort_custom(func(a, b): return DB.cards()[a].nome < DB.cards()[b].nome)
	if ids.is_empty():
		rows.add_child(panel._wrapped("Nessuna carta."))
	for id in ids:
		var st := Stepper.new()
		st.setup(pool.get(id, 0), 0, 99, {}, Style.px(70, 90))
		var l: Label = panel._row(rows, DB.cards()[id].nome, st)
		var paint := func(): l.add_theme_color_override("font_color", Style.GOLD if pool.get(id, 0) != int(state.pool.get(id, 0)) else (Style.BY_COLOUR[DB.cards()[id].colore].lightened(0.25) if pool.get(id, 0) > 0 else Color(1, 1, 1, 0.45)))
		paint.call()
		st.changed.connect(func(v):
			if v > 0:
				pool[id] = v
			else:
				pool.erase(id)
			paint.call()
			_count()
			_touched())
		steppers[id] = st


func save() -> void:
	if not dirty():
		note.text = "Non hai cambiato niente."
		return
	if not await Inspector.confirm(self, "Salvo le modifiche a %s?\nValgono subito, anche online. Se ha la Scalata aperta le vede rientrandoci." % state.username, "Salva", "Annulla"):
		return
	if _take(await people._ask("admin_climber_save", changes().merged({"user": user})), "Salvato. Con \"Annulla l'ultima modifica\" torna com'era."):
		people.changed(user, int(state.points))


## Il giocatore riparte da zero, e sceglie di nuovo il mazzo iniziale.
func reset() -> void:
	if not await Inspector.confirm(self, "Azzero la Scalata di %s?\nSpariscono rank, Token, carte, mazzi della Scalata, duelli e tutti i premi, anche quelli della Storia. Dovrà ricominciare dal mazzo iniziale. Si può annullare." % state.username, "Azzera", "Annulla"):
		return
	if _take(await people._ask("admin_climber_reset", {"user": user}), "Azzerato. Con \"Annulla l'ultima modifica\" torna com'era."):
		people.changed(user, null)


## La Storia da capo, su tutti i suoi dispositivi. La Scalata non si tocca.
func reset_story() -> void:
	if not await Inspector.confirm(self, "Azzero la Storia di %s?\nSpariscono carte, mazzo, sfide vinte, record e campagne, anche la Storia Segreta, con le due stelle e il premio finale. La Scalata resta com'è. Si può annullare." % state.username, "Azzera", "Annulla"):
		return
	Settings.save("storia", "segreta", false)   # altrimenti qui la Storia Segreta resterebbe aperta senza averla vinta
	if _take(await people._ask("admin_climber_story", {"user": user}), "Storia azzerata. Con \"Annulla l'ultima modifica\" torna com'era."):
		people.changed(user, int(state.points) if state.started else null)


func undo() -> void:
	if not await Inspector.confirm(self, "Riporto %s a com'era prima della modifica del %s?\nSi perde anche ciò che ha guadagnato dopo." % [state.username, people.when(state.undo)], "Torna indietro", "Annulla"):
		return
	if _take(await people._ask("admin_climber_undo", {"user": user}), "Tornato com'era."):
		people.changed(user, int(state.points) if state.started else null)


func shut() -> void:
	if dirty() and not await Inspector.confirm(self, "Chiudo senza salvare le modifiche?", "Chiudi", "Resta"):
		return
	closed.emit()
	hide()
	queue_free()
