## Schermata dell'account: accesso, registrazione, recupero della password, profilo, partite e dati.
extends Control

const DB := preload("res://core/card_db.gd")
const Style := preload("res://ui/style.gd")
const Inspector := preload("res://ui/inspector.gd")
const SHOWN := {"bio": "Descrizione", "place": "Città", "favorite": "Carta preferita", "stats": "Vittorie e sconfitte", "matches": "Ultime partite"}

var main
var acc                        # net/account.gd
var after: Callable            # dove andare dopo l'accesso
var title: Label
var tabs: HBoxContainer
var body: VBoxContainer
var status: Label
var page := ""
var f := {}                    # campi della pagina aperta
var busy := false
var mail := ""                 # email a cui e' stato mandato il codice di recupero


func setup(menu, then := Callable(), why := "") -> void:
	main = menu
	acc = menu.account
	after = then
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(Style.bleed(Style.shader_rect("nebula", Style.full())))
	title = Style.label("", Style.px(90, 64), Color.WHITE, true)
	title.size = Vector2(1920, 110)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.position = Vector2(0, Style.px(14, 0))
	add_child(title)
	var panel := PanelContainer.new()
	panel.position = Vector2(Style.px(360, 110), Style.px(145, 92))
	panel.custom_minimum_size = Vector2(Style.px(1200, 1700), Style.px(880, 970))
	var box := Style.box(Style.INK, Color(Style.CYAN, 0.5), 2, 14, 14)
	box.set_content_margin_all(24)
	panel.add_theme_stylebox_override("panel", box)
	add_child(panel)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 12)
	panel.add_child(col)
	tabs = HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 12)
	col.add_child(tabs)
	status = Style.label("", int(Style.px(22, 26)), Style.GOLD)
	status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(status)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	col.add_child(scroll)
	body = VBoxContainer.new()
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", int(Style.px(14, 12)))
	scroll.add_child(body)
	if not acc.inside():
		show_page("login")
		status.text = why
		return
	show_page("loading")
	var r: Dictionary = await acc.ask("me")
	if is_inside_tree():
		show_page("profile" if acc.inside() and not r.has("error") else "login")
		status.text = r.get("error", "")


func back() -> void:
	if page in ["register", "forgot", "reset"]:
		show_page("login")
	elif page == "other":
		show_page("matches")
	else:
		main.show_menu()


func show_page(k: String) -> void:
	page = k
	f = {}
	status.text = ""
	for c in tabs.get_children() + body.get_children():
		c.hide()
		c.queue_free()
	title.text = {"register": "Nuovo account", "forgot": "Password dimenticata", "reset": "Password dimenticata", "login": "Entra"}.get(k, "Il tuo account")
	if k in ["profile", "matches", "safety", "other"]:
		for t in [["profile", "Profilo"], ["matches", "Partite"], ["safety", "Sicurezza e dati"]]:
			main._button(tabs, t[1], show_page.bind(t[0])).modulate = Style.GOLD if t[0] == k else Color.WHITE
	main._button(tabs, "Indietro" if k in ["register", "forgot", "reset", "other"] else "Torna al menu", back)
	if has_method("_page_" + k):
		call("_page_" + k)


# ---------------------------------------------------------------- pezzi

func _field(key: String, text: String, hint: String, longest: int, secret := false) -> LineEdit:
	var e: LineEdit = main._field(body, text, hint, longest)
	e.custom_minimum_size.x = Style.px(560, 860)
	e.secret = secret
	f[key] = e
	return e


func _note(text: String, dim := true) -> Label:
	var l := Label.new()
	l.text = text
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	if dim:
		l.add_theme_font_size_override("font_size", int(Style.px(17, 22)))
		l.add_theme_color_override("font_color", Color(1, 1, 1, 0.65))
	body.add_child(l)
	return l


func _head(text: String) -> void:
	body.add_child(Style.label(text, int(Style.px(26, 30)), Style.GOLD))


func _values() -> Dictionary:
	var out := {}
	for k in f:
		if f[k] is LineEdit or f[k] is TextEdit:
			out[k] = f[k].text if k in ["password", "old"] else f[k].text.strip_edges()
	return out


## Manda una richiesta una volta sola, anche con un doppio clic. Risposta vuota se non e' andata.
func _ask(what: String, data := {}) -> Dictionary:
	if busy:
		return {}
	busy = true
	status.text = "Un momento..."
	var r: Dictionary = await acc.ask(what, data)
	busy = false
	if not is_inside_tree():
		return {}
	status.text = r.get("error", r.get("text", ""))
	if not acc.inside() and page in ["profile", "matches", "safety", "other"]:
		var why := status.text
		show_page("login")
		status.text = why
	return {} if r.has("error") else r


func _entered() -> void:
	if after.is_valid():
		after.call()
	else:
		show_page("profile")


# ---------------------------------------------------------------- accesso

func _page_login() -> void:
	_field("who", "Nome utente o email", "", 120)
	_field("password", "Password", "", 200, true).text_submitted.connect(func(_t): _login())
	main._button(body, "Entra", _login)
	main._button(body, "Crea un account", show_page.bind("register"))
	main._button(body, "Ho dimenticato la password", show_page.bind("forgot"))
	_note("L'account serve per giocare online e per ritrovare la tua Storia su Windows, Android e browser. Contro il computer si gioca anche senza: la Storia resta su questo dispositivo.")


func _login() -> void:
	if not (await _ask("login", _values())).is_empty():
		_entered()


func _page_register() -> void:
	_field("username", "Nome utente", "da 3 a 16 lettere o numeri", 16)
	_field("email", "Email", "per recuperare la password", 120)
	_field("password", "Password", "almeno 8 caratteri", 200, true)
	_field("again", "Ripeti la password", "", 200, true)
	main._button(body, "Crea l'account", _register)
	_note("Il server conserva nome utente, email, ciò che scrivi nel profilo, i mazzi che salvi, la tua Storia e le partite online. Gli altri non vedono mai l'email. La password non viene salvata: ne resta solo un'impronta, da cui non si può risalire. Puoi scaricare o eliminare tutto quando vuoi, da \"Sicurezza e dati\".")


func _register() -> void:
	if f.password.text != f.again.text:
		status.text = "Le due password sono diverse."
		return
	var v := _values()
	v.erase("again")
	if not (await _ask("register", v)).is_empty():
		_entered()


func _page_forgot() -> void:
	_field("email", "La tua email", "", 120)
	main._button(body, "Mandami un codice", func():
		var to: String = f.email.text.strip_edges()
		var r := await _ask("forgot", {"email": to})
		if not r.is_empty():
			mail = to
			show_page("reset")
			status.text = r.text)


func _page_reset() -> void:
	_field("code", "Codice ricevuto per email", "6 cifre", 12)
	_field("password", "Nuova password", "almeno 8 caratteri", 200, true)
	main._button(body, "Cambia password ed entra", func():
		var v := _values()
		v.email = mail
		if not (await _ask("reset", v)).is_empty():
			_entered())
	_note("Se non arriva, guarda nella posta indesiderata. Il codice vale 30 minuti.")


# ---------------------------------------------------------------- profilo

static func _day(at: float) -> String:
	var d := Time.get_datetime_dict_from_unix_time(int(at))
	return "%d/%d/%d" % [d.day, d.month, d.year]


static func _score(s: Dictionary) -> String:
	return "%d partite: %d vinte, %d perse, %d patte" % [s.played, s.won, s.lost, s.drawn]


func _page_profile() -> void:
	var me: Dictionary = acc.me
	_note("%s, iscritto dal %s. %s" % [me.username, _day(me.created), _score(me.stats)], false)
	if not me.verified:
		_note("Conferma la tua email: ti abbiamo mandato un codice a %s. Serve per poter recuperare la password." % me.email)
		_code_row()
	_field("name", "Nome mostrato in partita", me.username, 16).text = me.name
	_field("place", "Città", "facoltativa", 60).text = me.place
	_field("favorite", "Carta preferita", "facoltativa", 60).text = me.favorite
	_note("Descrizione", false)
	var bio := TextEdit.new()
	bio.text = me.bio
	bio.placeholder_text = "Racconta qualcosa di te (massimo 400 caratteri)"
	bio.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	bio.custom_minimum_size.y = Style.px(110, 140)
	bio.add_theme_stylebox_override("normal", Style.box(Color(0.03, 0.03, 0.09, 0.9), Color(Style.CYAN, 0.4), 2, 10))
	body.add_child(bio)
	f.bio = bio
	_note("Cosa possono vedere gli altri giocatori, oltre al nome:", false)
	var flow := HFlowContainer.new()
	flow.add_theme_constant_override("h_separation", 24)
	body.add_child(flow)
	for k in SHOWN:
		var c := CheckBox.new()
		c.text = SHOWN[k]
		c.button_pressed = k in me.shown
		c.custom_minimum_size.y = Style.px(40, 64)
		flow.add_child(c)
		f["show_" + k] = c
	main._button(body, "Salva il profilo", func():
		var v := {"shown": SHOWN.keys().filter(func(k): return f["show_" + k].button_pressed)}
		for k in ["name", "place", "favorite", "bio"]:
			v[k] = f[k].text
		if not (await _ask("update", v)).is_empty():
			status.text = "Profilo salvato.")


## Campo per il codice di conferma dell'email.
func _code_row() -> void:
	_field("code", "Codice", "6 cifre", 12)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	body.add_child(row)
	main._button(row, "Conferma", func():
		if not (await _ask("verify", {"code": f.code.text})).is_empty():
			show_page("profile")
			status.text = "Email confermata.")
	main._button(row, "Manda un altro codice", func(): _ask("resend"))


func _page_matches() -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	body.add_child(row)
	var who := LineEdit.new()
	who.placeholder_text = "Nome utente di un altro giocatore"
	who.max_length = 16
	who.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(who)
	f.search = who
	main._button(row, "Vedi il profilo", func(): _open(f.search.text.strip_edges()))
	var r := await _ask("matches")
	if r.is_empty() or page != "matches":
		return
	if r.matches.is_empty():
		_note("Qui compariranno le tue partite online.", false)
	for m in r.matches:
		_match(m, true)


func _match(m: Dictionary, mine: bool) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 20)
	var l := Style.label(m.result.to_upper(), int(Style.px(20, 26)), {"vinta": Style.CYAN, "persa": Style.PINK}.get(m.result, Style.VOID))
	l.custom_minimum_size.x = Style.px(90, 120)
	row.add_child(l)
	var t := Label.new()
	t.text = "contro %s   turno %d   %s" % [m.foe_name, m.turns, _day(m.at)]
	if mine and m.reason == "abbandono":
		t.text += "   (abbandono)"
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(t)
	body.add_child(row)
	if mine and m.foe != "":
		main._button(row, "Profilo", _open.bind(m.foe)).size_flags_horizontal = Control.SIZE_SHRINK_END


func _open(username: String) -> void:
	var r := await _ask("profile", {"username": username})
	if r.is_empty():
		return
	show_page("other")
	var p: Dictionary = r.profile
	title.text = p.name
	_note("Nome utente: %s, iscritto dal %s" % [p.username, _day(p.created)], false)
	for k in ["place", "favorite", "bio"]:
		if p.get(k, "") != "":
			_head(SHOWN[k])
			_note(p[k], false)
	if p.has("stats"):
		_head(SHOWN.stats)
		_note(_score(p.stats), false)
	if p.has("matches") and not p.matches.is_empty():
		_head(SHOWN.matches)
		for m in p.matches:
			_match(m, false)


# ---------------------------------------------------------------- sicurezza e dati

func _page_safety() -> void:
	_head("I tuoi mazzi")
	_note("Salvali nell'account e ritrovali su un altro telefono, PC o browser. Quelli che hai già qui non vengono cancellati. Ora nell'account: %d." % acc.me.get("decks", 0))
	_pair("Salva i mazzi nell'account", save_decks, "Prendi i mazzi dall'account", load_decks)
	_head("I tuoi dati")
	_note("Un file con profilo, mazzi, Storia e tutte le partite.")
	_pair("Scarica i miei dati", _export, "Esci da questo dispositivo", func():
		await acc.leave()
		show_page("login"))
	_head("Email e password")
	_note("Per cambiarle, o per eliminare l'account, scrivi prima la password attuale.")
	_field("old", "Password attuale", "", 200, true)
	_field("password", "Nuova password", "almeno 8 caratteri", 200, true)
	_field("email", "Nuova email", acc.me.get("email", ""), 120)
	_pair("Cambia password", func(): _ask("password", {"old": f.old.text, "password": f.password.text}),
		"Cambia email", func():
			var r := await _ask("email", {"old": f.old.text, "email": f.email.text.strip_edges()})
			if not r.is_empty():
				show_page("profile")
				if acc.me.verified:
					_code_row()
				status.text = r.text)
	main._button(body, "Elimina l'account", _delete).modulate = Color("ff8a8a")


func _pair(a: String, on_a: Callable, b: String, on_b: Callable) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	body.add_child(row)
	main._button(row, a, on_a)
	main._button(row, b, on_b)


func save_decks() -> void:
	var mine := DB.user_decks()
	if mine.is_empty():
		status.text = "Non hai ancora mazzi tuoi: creane uno nell'Editor mazzi."
		return
	var there := await _ask("decks")
	if there.is_empty():
		return
	var all: Dictionary = there.decks
	all.merge(mine, true)      # a parita' di nome vale quello di questo dispositivo
	if not (await _ask("save_decks", {"decks": all})).is_empty():
		acc.me.decks = all.size()


func load_decks() -> void:
	var r := await _ask("decks")
	if r.is_empty():
		return
	var mine := DB.user_decks()
	var added := 0
	for n in r.decks:
		var deck: Array = r.decks[n]
		if mine.get(n) == deck or not deck.all(func(id): return DB.cards().has(id)):
			continue
		mine[DB.free_name(n, DB.all_decks().keys() + mine.keys())] = deck
		added += 1
	status.text = "Mazzi aggiunti: %d." % added if added == 0 or DB.save_user_decks(mine) else "Non riesco a salvare i mazzi."


func _export() -> void:
	var r := await _ask("export")
	if r.is_empty():
		return
	var text := JSON.stringify(r.dump, "  ", false)
	var file := "treasure-rush-%s.json" % acc.me.username
	if OS.has_feature("web"):
		JavaScriptBridge.download_buffer(text.to_utf8_buffer(), file, "application/json")
		status.text = "File scaricato: " + file
		return
	var path := OS.get_system_dir(OS.SYSTEM_DIR_DOWNLOADS) + "/" + file
	var out := FileAccess.open(path, FileAccess.WRITE)
	if out != null and out.store_string(text):
		status.text = "Salvato in " + path
	else:  # il telefono puo' non dare il permesso
		DisplayServer.clipboard_set(text)
		status.text = "Dati copiati: incollali in un messaggio o in una nota."


func _delete() -> void:
	var old: String = f.old.text
	if old == "":
		status.text = "Scrivi prima la password attuale."
		return
	if not await Inspector.confirm(self, "Eliminare per sempre account, profilo, mazzi e Storia salvati?\nNon si può annullare.", "Elimina", "Annulla"):
		return
	if not (await _ask("delete", {"old": old})).is_empty():
		acc._keep("")
		show_page("login")
		status.text = "Account eliminato."
