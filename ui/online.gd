## Schermata "Gioca online": elenco delle partite, creazione di una stanza, attesa e richieste.
extends Control

const DB := preload("res://core/card_db.gd")
const Style := preload("res://ui/style.gd")
const Audio := preload("res://ui/audio.gd")
const Lobby := preload("res://net/lobby.gd")
const Awards := preload("res://ui/awards.gd")
const PlayerCard := preload("res://ui/player_card.gd")
const P := preload("res://net/protocol.gd")

const VIS := ["Aperta: chi vuole chiede di entrare", "Solo su invito: in lista, serve il codice", "Nascosta: fuori dalla lista, serve il codice"]
const VIS_WAIT := ["La stanza è nell'elenco: quando qualcuno chiede di giocare compare qui sotto.\nPuoi anche mandare il codice a un amico.",
	"La stanza è nell'elenco, ma si entra solo col codice: mandalo al tuo amico.",
	"La stanza non è nell'elenco: manda il codice al tuo amico."]

var main                       # menu principale: fornisce campi e pulsanti
var net
var lobby := Lobby.new()
var pages := {}                # list, create, room, wait
var page := ""
var tabs := {}
var top: Control
var who: LineEdit
var code: LineEdit
var status: Label
var list: VBoxContainer
var empty: Label
var rows := {}                 # id stanza -> riga
var code_label: Label
var room_text: Label
var asks: VBoxContainer
var ask_rows := {}
var wait_face: HBoxContainer
var wait_text: Label
var refused := {}              # stanze che hanno detto no
var target := {}               # stanza a cui si sta chiedendo
var busy := false


func setup(menu) -> void:
	main = menu
	net = menu.net
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(Style.bleed(Style.shader_rect("nebula", Style.full())))
	var title := Style.label("Gioca online", Style.px(96, 72), Color.WHITE, true)
	title.size = Vector2(1920, 120)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.position = Vector2(0, Style.px(14, 0))
	add_child(title)
	var panel := PanelContainer.new()
	panel.position = Vector2(Style.px(260, 110), Style.px(150, 104))
	panel.custom_minimum_size = Vector2(Style.px(1400, 1700), Style.px(860, 950))
	var pbox := Style.box(Style.INK, Color(Style.CYAN, 0.5), 2, 14, 14)
	pbox.set_content_margin_all(24)
	panel.add_theme_stylebox_override("panel", pbox)
	add_child(panel)
	var col := _vbox(panel, 14)
	top = _vbox(col, 14)
	var you := _hbox(top, 40)
	who = main._field(you, "Il tuo nome", "Ospite", 16)
	who.text = main.nick
	if main.account.on():  # il nome e' quello dell'account
		who.editable = false
		who.text = main.account.me.get("name", "...")
	who.get_parent().size_flags_horizontal = Control.SIZE_EXPAND_FILL
	main._deck_option(you, "Il tuo mazzo", "mine")
	var bar := _hbox(top, 14)
	tabs.list = main._button(bar, "Partite", show_page.bind("list"))
	tabs.create = main._button(bar, "Crea una stanza", show_page.bind("create"))
	main._button(bar, "Torna al menu", main.show_menu)
	for k in ["list", "create", "room", "wait"]:
		pages[k] = _vbox(col, 12)
		pages[k].size_flags_vertical = Control.SIZE_EXPAND_FILL
	_build_list(pages.list)
	_build_create(pages.create)
	_build_room(pages.room)
	_build_wait(pages.wait)
	status = Style.label("", 24, Style.GOLD)
	status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(status)
	lobby.url = net.url
	lobby.changed.connect(_refresh_list)
	add_child(lobby)
	net.room_ready.connect(_on_room)
	net.failed.connect(_on_fail)
	net.waiting.connect(_on_waiting)
	net.knocked.connect(_refresh_asks)
	net.got.connect(_on_got)
	net.line.connect(_on_line)
	show_page("list")
	_refresh_list()


func _exit_tree() -> void:
	for pair in [[net.room_ready, _on_room], [net.failed, _on_fail], [net.waiting, _on_waiting], [net.knocked, _refresh_asks], [net.got, _on_got], [net.line, _on_line]]:
		if pair[0].is_connected(pair[1]):
			pair[0].disconnect(pair[1])


func show_page(k: String) -> void:
	page = k
	for x in pages:
		pages[x].visible = x == k
	top.visible = k in ["list", "create"]
	for x in tabs:
		tabs[x].modulate = Style.GOLD if x == k else Color.WHITE
	if status != null:
		status.text = ""


## Tasto Indietro: dall'attesa si torna all'elenco, dall'elenco al menu.
func back() -> void:
	if page in ["room", "wait"]:
		_cancel()
	elif page == "create":
		show_page("list")
	else:
		main.show_menu()


func _cancel() -> void:
	net.leave()
	busy = false
	show_page("list")


# ---------------------------------------------------------------- pagine

func _build_list(col: Control) -> void:
	var row := _hbox(col, 14)
	code = main._field(row, "Hai un codice?", "LUPO-42", 20)
	code.get_parent().size_flags_horizontal = Control.SIZE_EXPAND_FILL
	code.text_submitted.connect(func(_t): _join())
	main._button(row, "Entra col codice", _join)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	col.add_child(scroll)
	var inner := _vbox(scroll, 10)
	inner.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	empty = Style.label("", 28, Color(1, 1, 1, 0.75))
	empty.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	empty.custom_minimum_size.y = 220
	empty.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	inner.add_child(empty)
	list = _vbox(inner, 10)


func _build_create(col: Control) -> void:
	main._option(col, "Chi può entrare", "vis", VIS)
	col.get_child(-1).get_child(1).custom_minimum_size.x = Style.px(720, 960)
	col.add_child(HSeparator.new())
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 40)
	grid.add_theme_constant_override("v_separation", 14)
	col.add_child(grid)
	main._option(grid, "Passi per vincere", "goal", P.GOALS)
	main._option(grid, "Il passo aumenta di 1", "grow", ["Ogni 10 turni", "Ogni 5 turni", "Mai"])
	main._option(grid, "Token iniziali", "tokens", P.TOKENS)
	main._option(grid, "Vantaggio di colore", "adv", ["Valore + costo", "Valore raddoppiato"])
	main._option(grid, "Mostro senza nessuno di fronte", "open", ["Muove il segnalino", "Non succede nulla"])
	main._option(grid, "Tempo per ogni turno", "pace", P.PACES.values().map(func(x): return x[0]))
	for r in grid.get_children():
		r.get_child(1).custom_minimum_size.x = Style.px(290, 380)
	main._button(col, "Crea la stanza", _create)


func _build_room(col: Control) -> void:
	col.add_child(_center("La tua stanza", 28, Color.WHITE))
	code_label = _center("", 84, Style.GOLD)
	col.add_child(code_label)
	room_text = _center("", 26, Color(1, 1, 1, 0.85))
	col.add_child(room_text)
	var bar := _hbox(col, 14)
	main._button(bar, "Copia il codice", func():
		DisplayServer.clipboard_set(code_label.text)
		status.text = "Codice copiato.")
	main._button(bar, "Chiudi la stanza", _cancel)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	col.add_child(scroll)
	asks = _vbox(scroll, 10)
	asks.size_flags_horizontal = Control.SIZE_EXPAND_FILL


func _build_wait(col: Control) -> void:
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	wait_face = _hbox(col, 0)
	wait_face.alignment = BoxContainer.ALIGNMENT_CENTER
	wait_text = _center("", 34, Color.WHITE)
	col.add_child(wait_text)
	main._button(col, "Annulla", _cancel)


# ---------------------------------------------------------------- azioni

func _go(first: Dictionary) -> bool:
	if busy:
		return false
	var decks := DB.all_decks()
	var deck: Array = decks[main.deck_names()[main.opts.mine]]
	var err := P.deck_error(deck)
	if err != "":
		status.text = err
		return false
	busy = true
	status.text = "Mi collego..."
	if main.account.on():
		var r: Dictionary = await main.account.ask("ticket")
		if not is_inside_tree():
			return false
		if r.has("error"):
			_on_fail(r.error)
			return false
		first.ticket = r.ticket
	else:
		main.save_nick(who.text.strip_edges())
	first.merge({"name": main.nick, "deck": deck})
	net.enter(first)
	return true


func _create() -> void:
	target = {}
	_go({"t": "create", "rules": main._rules(), "vis": P.VISIBILITY[main.opts.vis]})


func _join() -> void:
	target = {}
	_go({"t": "join", "code": code.text})


func _ask(id: int) -> void:
	for r in lobby.rooms:
		if r.id == id:
			if await _go({"t": "knock", "id": id}):
				target = r
			return


func _on_room(c: String) -> void:
	busy = false
	if page == "wait" or page == "list":
		return  # si sta entrando: la partita parte subito
	code_label.text = c
	room_text.text = VIS_WAIT[main.opts.vis]
	show_page("room")
	_refresh_asks()


func _on_waiting() -> void:
	show_page("wait")
	for c in wait_face.get_children():
		c.hide()
		c.queue_free()
	var look := P.clean_look(target.get("looks", [{}])[0])
	if not look.is_empty():
		wait_face.add_child(Awards.face(look, target.names[0], 180))
		PlayerCard.link(wait_face.get_child(-1), self, look, target.names[0])
	wait_text.text = "Richiesta mandata a %s.\nSe accetta, la partita comincia da sola." % target.get("names", ["?"])[0]


func _on_fail(text: String) -> void:
	busy = false
	if page == "wait" and "rifiutato" in text:
		refused[target.get("id", -1)] = true
	if page in ["wait", "room"]:
		show_page("list")
	status.text = text
	_refresh_list()


func _on_got() -> void:
	if not net.gone.is_empty():
		_on_fail(net.gone.text)


func _on_line(text: String) -> void:
	status.text = text


# ---------------------------------------------------------------- elenco e richieste

## Le righe restano le stesse finche' la stanza esiste: un aggiornamento non annulla un clic a meta'.
func _refresh_list() -> void:
	var seen := {}
	for r in lobby.rooms:
		seen[r.id] = true
		if not rows.has(r.id):
			rows[r.id] = _row(list)
			rows[r.id].button.pressed.connect(func():
				Audio.play("ui_click")
				_ask(r.id))
		var w: Dictionary = rows[r.id]
		var full: bool = r.names.size() == 2
		w.name.text = "%s  contro  %s" % r.names if full else r.names[0]
		w.info.text = _rules_text(r.rules)
		_show_faces(w, r.names, r.get("looks", []))
		w.button.visible = not full and r.vis == "open"
		w.button.disabled = refused.has(r.id)
		w.button.text = "Rifiutata" if refused.has(r.id) else "Chiedi di giocare"
		w.note.visible = not w.button.visible
		w.note.text = ("In corso, turno %d" % maxi(1, r.turn) if r.playing else "Partita finita") if full else "Solo col codice"
		w.note.add_theme_color_override("font_color", Style.CYAN if full else Style.GOLD)
		w.order = 0 if w.button.visible and not w.button.disabled else (1 if not full else 2)
	for id in rows.keys():
		if not seen.has(id):
			rows[id].box.queue_free()
			rows.erase(id)
	var ids := rows.keys()
	ids.sort_custom(func(a, b): return a < b if rows[a].order == rows[b].order else rows[a].order < rows[b].order)
	for i in ids.size():
		if rows[ids[i]].box.get_index() != i:
			list.move_child(rows[ids[i]].box, i)
	empty.visible = rows.is_empty()
	empty.text = lobby.state if lobby.state != "" else "Nessuna partita in questo momento.\nCrea tu una stanza!"
	tabs.list.text = "Partite" if rows.is_empty() else "Partite (%d)" % rows.size()


func _refresh_asks() -> void:
	var seen := {}
	for k in net.knocks:
		seen[k.n] = true
		if ask_rows.has(k.n):
			continue
		var w := _row(asks)
		ask_rows[k.n] = w
		w.name.text = k.name
		w.info.text = "vuole giocare con te"
		_show_faces(w, [k.name], [k.look])
		w.note.hide()
		w.button.text = "Accetta"
		w.button.pressed.connect(_answer.bind(k.n, true))
		var no := Button.new()
		no.text = "Rifiuta"
		no.custom_minimum_size = Vector2(Style.px(170, 230), Style.px(48, 84))
		no.pressed.connect(_answer.bind(k.n, false))
		w.line.add_child(no)
		Audio.play("turn_start")
		DisplayServer.window_request_attention()
	for n in ask_rows.keys():
		if not seen.has(n):
			ask_rows[n].box.queue_free()
			ask_rows.erase(n)


func _answer(n: int, yes: bool) -> void:
	Audio.play("ui_click")
	net.admit(n, yes)


static func _rules_text(r: Dictionary) -> String:
	var t := "%d passi per vincere, %d Token" % [r.goal, r.tokens]
	t += ", passo +1 ogni %d turni" % r.escalate if r.escalate > 0 else ", passo fisso"
	if r.advantage == "doppio":
		t += ", vantaggio x2"
	if not r.open_slot_hits:
		t += ", slot scoperti senza effetto"
	var pace: String = r.get("pace", "normale")
	if pace != "normale" and P.PACES.has(pace):
		t = ("Senza limiti di tempo" if pace == "libero" else P.PACES[pace][0] + " a turno") + ", " + t
	return t


# ---------------------------------------------------------------- mattoncini

## I giocatori di una riga: per ognuno immagine, premio scelto e nome, insieme. Si rifanno solo se sono cambiati.
## Senza account (server di prova) resta la scritta semplice.
func _show_faces(w: Dictionary, names: Array, looks: Array) -> void:
	var key := str([names, looks])
	if w.faces.get_meta("key", "") == key:
		return
	w.faces.set_meta("key", key)
	for c in w.faces.get_children():
		c.hide()
		c.queue_free()
	var all: Array = range(names.size()).map(func(i): return P.clean_look(looks[i]) if i < looks.size() else {})
	var known := all.all(func(x): return not x.is_empty())
	w.name.visible = not known
	w.faces.visible = known
	if not known:
		return
	for i in names.size():
		if i > 0:
			w.faces.add_child(Style.label("contro", int(Style.px(22, 26)), Color(1, 1, 1, 0.6)))
		var who := Awards.face(all[i], names[i], Style.px(48, 62))
		var l := Style.label(names[i], 30, Color.WHITE)
		l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var gap := Control.new()
		gap.custom_minimum_size.x = 8
		gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
		who.add_child(gap)
		who.add_child(l)
		w.faces.add_child(who)
		PlayerCard.link(who, self, all[i], names[i])


func _row(parent: Control) -> Dictionary:
	var box := PanelContainer.new()
	var st := Style.box(Color(0.07, 0.08, 0.2, 0.9), Color(Style.CYAN, 0.35), 2, 10, 0)
	st.content_margin_left = 22
	st.content_margin_right = 16
	st.content_margin_top = 10
	st.content_margin_bottom = 10
	box.add_theme_stylebox_override("panel", st)
	box.mouse_filter = Control.MOUSE_FILTER_PASS   # si scorre anche trascinando sulle righe
	parent.add_child(box)
	var line := _hbox(box, 14)
	line.mouse_filter = Control.MOUSE_FILTER_PASS
	var texts := _vbox(line, 0)
	texts.mouse_filter = Control.MOUSE_FILTER_PASS
	texts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var faces := _hbox(texts, 16)
	faces.mouse_filter = Control.MOUSE_FILTER_PASS
	var title := Style.label("", 30, Color.WHITE)
	var info := Style.label("", Style.px(20, 24), Color(1, 1, 1, 0.7))
	for l in [title, info]:
		l.clip_text = true
		l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		texts.add_child(l)
	var note := Style.label("", 26, Style.GOLD)
	note.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	line.add_child(note)
	var b := Button.new()
	b.custom_minimum_size = Vector2(Style.px(230, 300), Style.px(48, 84))
	b.mouse_filter = Control.MOUSE_FILTER_PASS
	line.add_child(b)
	return {"box": box, "line": line, "faces": faces, "name": title, "info": info, "note": note, "button": b, "order": 0}


func _center(text: String, px: int, c: Color) -> Label:
	var l := Style.label(text, px, c)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l


func _vbox(parent: Control, gap: int) -> VBoxContainer:
	var b := VBoxContainer.new()
	b.add_theme_constant_override("separation", gap)
	parent.add_child(b)
	return b


func _hbox(parent: Control, gap: int) -> HBoxContainer:
	var b := HBoxContainer.new()
	b.add_theme_constant_override("separation", gap)
	parent.add_child(b)
	return b
