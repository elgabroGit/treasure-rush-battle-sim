## Schermata dell'account: accesso, registrazione, recupero della password, profilo, partite e dati.
extends Control

const DB := preload("res://core/card_db.gd")
const Style := preload("res://ui/style.gd")
const Inspector := preload("res://ui/inspector.gd")
const Awards := preload("res://ui/awards.gd")
const Picker := preload("res://ui/card_picker.gd")
const SHOWN := {"bio": "Descrizione", "place": "Città", "favorite": "Carta preferita", "stats": "Partite nelle stanze online", "matches": "Ultime partite"}

## I test non aprono il browser.
static var launch := func(url: String) -> void: OS.shell_open(url)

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
var keep_wait := Timer.new()   # il profilo si salva da solo poco dopo l'ultima modifica
var kept := {}                 # com'era all'ultimo salvataggio
var google := false            # il server accetta l'accesso con Google
var g_key := ""                # accesso con Google in corso
var g_mail := ""
var mail := ""                 # email a cui e' stato mandato il codice di recupero


func setup(menu, then := Callable(), why := "") -> void:
	main = menu
	acc = menu.account
	after = then
	keep_wait.one_shot = true
	keep_wait.wait_time = 0.8
	keep_wait.timeout.connect(_keep)
	add_child(keep_wait)
	acc.profile_kept.connect(_on_kept)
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
		_ways()
		return
	_ways()
	show_page("loading")
	var r: Dictionary = await acc.ask("me")
	if is_inside_tree():
		show_page("profile" if acc.inside() and not r.has("error") else "login")
		status.text = r.get("error", "")


func back() -> void:
	for c in get_children():
		if c is Picker and not c.is_queued_for_deletion():
			c.shut()
			return
	if page in ["register", "forgot", "reset", "google", "google_name"]:
		show_page("login")
	elif page == "other":
		show_page("matches")
	elif page == "avatar":
		show_page("profile")
	else:
		main.show_menu()


func show_page(k: String) -> void:
	_keep()
	page = k
	f = {}
	status.text = ""
	for c in tabs.get_children() + body.get_children():
		c.hide()
		c.queue_free()
	title.text = {"google": "Entra con Google", "google_name": "Nuovo account", "register": "Nuovo account", "forgot": "Password dimenticata", "reset": "Password dimenticata", "login": "Entra"}.get(k, "Il tuo account")
	if k in ["profile", "awards", "matches", "safety", "other"]:
		for t in [["profile", "Profilo"], ["awards", "Bacheca"], ["matches", "Partite"], ["safety", "Sicurezza e dati"]]:
			main._button(tabs, t[1], show_page.bind(t[0])).modulate = Style.GOLD if t[0] == k else Color.WHITE
	main._button(tabs, "Indietro" if k in ["register", "forgot", "reset", "google", "google_name", "other", "avatar"] else "Torna al menu", back)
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
	if not acc.inside() and page in ["profile", "awards", "avatar", "matches", "safety", "other"]:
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
	_google_button("Entra con Google")
	main._button(body, "Crea un account", show_page.bind("register"))
	main._button(body, "Ho dimenticato la password", show_page.bind("forgot"))
	_note("L'account serve per giocare online e per ritrovare la tua Storia su Windows, Android e browser. Contro il computer si gioca anche senza: la Storia resta su questo dispositivo.")


func _login() -> void:
	if not (await _ask("login", _values())).is_empty():
		_entered()


func _ways() -> void:
	var r: Dictionary = await acc.ask("ways")
	google = r.get("google") == true
	if is_inside_tree() and f.has("google"):
		f.google.visible = google


## Compare solo se il server ha le credenziali di Google.
func _google_button(text: String) -> void:
	var b: Button = main._button(body, text, _google)
	for k in ["normal", "hover", "pressed"]:
		b.add_theme_stylebox_override(k, Style.box(Color.WHITE if k != "hover" else Color("dfe8ff"), Color("8fc7ff"), 2, 10))
	for k in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		b.add_theme_color_override(k, Color("1f2433"))
	b.visible = google
	f.google = b


## Apre il browser subito, dentro il clic: dopo un'attesa i browser lo bloccherebbero come finestra indesiderata.
func _google() -> void:
	g_key = acc.google_key()
	launch.call(acc.google_page(g_key))
	show_page("google")
	_google_wait(g_key)


func _page_google() -> void:
	var l := _note("Ho aperto Google nel browser. Scegli il tuo account, poi controlla che la pagina mostri questo codice:", false)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var n := Style.label(acc.google_pin(g_key), int(Style.px(84, 110)), Style.GOLD)
	n.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	body.add_child(n)
	l = _note("Quando premi \"Sì, entra\" torna qui: il gioco va avanti da solo.", false)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	main._button(body, "Apri di nuovo la pagina", func(): launch.call(acc.google_page(g_key)))
	_note("Da Google riceviamo solo la tua email. La password di Google non la vediamo mai.")


## Chiede al server se nel browser e' finita. Smette se si cambia pagina.
func _google_wait(key: String) -> void:
	var t0 := Time.get_ticks_msec()
	while true:
		await get_tree().create_timer(1.5).timeout
		if not is_inside_tree() or page != "google" or g_key != key:
			return
		if Time.get_ticks_msec() - t0 > 600_000:
			show_page("login")
			status.text = "Tempo scaduto: riprova con Google."
			return
		var r: Dictionary = await acc.ask("google_poll", {"key": key})
		if not is_inside_tree() or page != "google" or g_key != key:
			return
		if r.has("me"):
			_entered()
			return
		if r.get("new") == true:
			g_mail = r.email
			show_page("google_name")
			return
		if r.has("error") and not r.error.contains("non risponde. Riprova"):   # la linea puo' tornare
			show_page("login")
			status.text = r.error
			return


func _page_google_name() -> void:
	_note("Manca solo il nome con cui ti vedranno gli altri. La tua email è %s: non la vede nessuno." % g_mail, false)
	_field("username", "Nome utente", "da 3 a 16 lettere o numeri", 16)
	_terms()
	main._button(body, "Crea l'account", func():
		if _accepted() and not (await _ask("google_register", {"key": g_key, "username": f.username.text.strip_edges(), "accept": true})).is_empty():
			_entered())


## Termini di servizio: senza la spunta l'account non si crea.
func _terms() -> void:
	var c := CheckButton.new()
	c.text = "Ho almeno 14 anni, o il permesso di un genitore, e accetto i termini di servizio"
	c.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	c.custom_minimum_size.y = Style.px(44, 76)
	body.add_child(c)
	f.terms = c
	_pair("Leggi i termini", func(): launch.call(acc.SITE + "termini.html"), "Come usiamo i tuoi dati", func(): launch.call(acc.SITE + "privacy.html"))


func _accepted() -> bool:
	if not f.terms.button_pressed:
		status.text = "Per creare l'account devi accettare i termini di servizio."
	return f.terms.button_pressed


func _page_register() -> void:
	_google_button("Registrati con Google")
	_field("username", "Nome utente", "da 3 a 16 lettere o numeri", 16)
	_field("email", "Email", "per recuperare la password", 120)
	_field("password", "Password", "almeno 8 caratteri", 200, true)
	_field("again", "Ripeti la password", "", 200, true)
	_terms()
	main._button(body, "Crea l'account", _register)
	_note("Il server conserva nome utente, email, ciò che scrivi nel profilo, immagine e premi, i tuoi mazzi, la tua Storia e le partite online. Gli altri non vedono mai l'email. La password non viene salvata: ne resta solo un'impronta, da cui non si può risalire. Puoi scaricare o eliminare tutto quando vuoi, da \"Sicurezza e dati\".")


func _register() -> void:
	if f.password.text != f.again.text:
		status.text = "Le due password sono diverse."
		return
	if not _accepted():
		return
	var v := _values()
	v.erase("again")
	v.accept = true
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
	return "%s, %s, %s%s" % [_many(s.played, "partita", "partite"), _many(s.won, "vinta", "vinte"), _many(s.lost, "persa", "perse"), draws(s.drawn)]


static func _many(n: float, one: String, more: String) -> String:
	return "%d %s" % [n, one if n == 1 else more]


## I duelli della Scalata, compresi quelli contro i BOT. Le stanze online si contano a parte.
static func climbed(climb: Variant) -> String:
	if not climb is Dictionary:
		return "Scalata non ancora giocata"
	var drawn: float = climb.get("drawn", 0)
	return _score({"played": climb.won + climb.lost + drawn, "won": climb.won, "lost": climb.lost, "drawn": drawn})


## Una patta capita solo al turno 60 con il segnalino al centro: si nomina a chi ne ha avuta una.
static func draws(n: float) -> String:
	return "" if n == 0 else (", 1 patta" if n == 1 else ", %d patte" % n)


## Cio' che c'e' scritto nella pagina del profilo, vuoto se non e' aperta.
func _written() -> Dictionary:
	if page != "profile" or not f.has("show_bio"):
		return {}
	var v := {"shown": SHOWN.keys().filter(func(k): return f["show_" + k].button_pressed)}
	for k in ["name", "place", "favorite", "bio"]:
		v[k] = f[k].text
	return v


## Salva il profilo se e' cambiato: poco dopo ogni modifica, cambiando pagina e uscendo.
func _keep() -> void:
	keep_wait.stop()
	var v := _written()
	if v.is_empty() or v == kept or not acc.inside():
		return
	kept = v
	acc.keep_profile(v)


func _on_kept(r: Dictionary) -> void:
	if r.has("error"):
		kept = {}   # si riprova alla prossima modifica o uscendo
		status.text = "Profilo non salvato. " + r.error
	elif page == "profile" and keep_wait.is_stopped():
		status.text = "Profilo salvato."


func _exit_tree() -> void:
	_keep()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED:   # sul telefono: si passa a un'altra app
		_keep()


func _page_profile() -> void:
	var me: Dictionary = acc.me.merged(acc.keeping, true)   # anche cio' che si sta ancora salvando
	var top := _card(me, me.name)
	top.add_child(Style.label("%s, iscritto dal %s" % [me.username, _day(me.created)], int(Style.px(22, 28))))
	for line in [("Scalata: " if me.get("ladder") is Dictionary else "") + climbed(me.get("ladder")), "Stanze online: " + _score(me.stats)]:
		top.add_child(Style.label(line, int(Style.px(18, 24)), Color(1, 1, 1, 0.7)))
	var bar := HBoxContainer.new()
	bar.add_theme_constant_override("separation", 12)
	top.add_child(bar)
	main._button(bar, "Cambia immagine", show_page.bind("avatar")).size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	main._button(bar, "Come ti vedono gli altri", func():
		_keep()
		while not acc.keeping.is_empty():
			await acc.profile_kept
		if not is_inside_tree() or page != "profile":
			return
		main.PlayerCard.show_player(self, {"avatar": me.get("avatar", ""), "user": me.username}, acc.me.name)).size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	if not me.verified:
		_note("Conferma la tua email: ti abbiamo mandato un codice a %s. Serve per poter recuperare la password." % me.email)
		_code_row()
	_field("name", "Nome mostrato in partita", me.username, 16).text = me.name
	_field("place", "Città", "facoltativa", 60).text = me.place
	var fav := _field("favorite", "Carta preferita", "scegli o scrivi quello che vuoi", 60)
	fav.text = me.favorite
	fav.custom_minimum_size.x -= Style.px(232, 312)   # il pulsante accanto: i campi restano allineati
	var pick: Button = main._button(fav.get_parent(), "Scegli dall'elenco", _pick_favorite)
	pick.custom_minimum_size.x = Style.px(228, 308)
	pick.size_flags_horizontal = Control.SIZE_SHRINK_END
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
		c.toggled.connect(func(_on): keep_wait.start())
	for k in ["name", "place", "favorite"]:
		f[k].text_changed.connect(func(_t): keep_wait.start())
	bio.text_changed.connect(func(): keep_wait.start())
	kept = _written()
	_note("Le modifiche si salvano da sole.")


## Una carta dall'elenco. Il campo resta libero: ci si puo' scrivere anche altro.
func _pick_favorite() -> void:
	var p := Picker.new()
	add_child(p)
	p.setup(-1)
	p.picked.connect(func(id, _place):
		p.shut()
		f.favorite.text = DB.cards()[id].nome
		f.show_favorite.button_pressed = true   # scelta apposta: si vede, e si puo' togliere
		_keep())


## Immagine a sinistra, una colonna da riempire, poi il rank e il premio scelto.
func _card(p: Dictionary, who: String) -> VBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 18)
	body.add_child(row)
	var wide := Style.px(120, 150)
	row.add_child(Awards.portrait(p.get("avatar", ""), who, wide))
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_child(col)
	if p.get("ladder") is Dictionary:
		var points := int(p.ladder.points)
		var climb := VBoxContainer.new()
		climb.alignment = BoxContainer.ALIGNMENT_CENTER
		climb.add_theme_constant_override("separation", 0)
		climb.add_child(Awards.explain(Awards.rank(points, wide), "%s\nIl rank nella Scalata." % Awards.P.rank_name(points)))
		var l := Style.label("%s · %d punti" % [Awards.P.rank_name(points), points], int(Style.px(18, 24)), Style.GOLD)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		climb.add_child(l)
		row.add_child(climb)
	var m := Awards.chosen(p.get("face", {}), wide, false)   # il rank c'e' gia'
	if m != null:
		var show := VBoxContainer.new()
		show.set_meta("premio", p.face.badge)   # lo cercano le prove
		show.alignment = BoxContainer.ALIGNMENT_CENTER
		show.add_theme_constant_override("separation", 0)
		m.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		show.add_child(m)
		show.add_child(Style.label(Awards.info(p.face.badge).name, int(Style.px(18, 24)), Style.GOLD))
		show.get_child(-1).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		row.add_child(show)
	return col


## L'immagine del profilo: l'illustrazione di una carta qualsiasi, Carte Vuoto comprese (per ultime).
func _page_avatar() -> void:
	title.text = "Scegli la tua immagine"
	var flow := HFlowContainer.new()
	flow.alignment = FlowContainer.ALIGNMENT_CENTER
	flow.add_theme_constant_override("h_separation", 12)
	flow.add_theme_constant_override("v_separation", 12)
	body.add_child(flow)
	var wide := Style.px(122, 168)
	var all: Array = DB.cards().keys()
	var empty := all.filter(func(x): return DB.cards()[x].colore == "VOID")
	for id in [""] + all.filter(func(x): return not x in empty) + empty:
		var b := Button.new()
		b.custom_minimum_size = Vector2(wide, wide)
		b.mouse_filter = Control.MOUSE_FILTER_PASS   # si scorre anche trascinando sulle immagini
		b.tooltip_text = DB.cards()[id].nome if id != "" else "Nessuna immagine"
		b.set_meta("avatar", id)
		for s in ["normal", "pressed"]:
			b.add_theme_stylebox_override(s, Style.box(Color.TRANSPARENT, Style.GOLD if id == acc.me.get("avatar", "") else Color.TRANSPARENT, 3, 12))
		var art := Awards.portrait(id, acc.me.name, wide - 14)
		art.position = Vector2(7, 7)
		b.add_child(art)
		b.pressed.connect(func():
			if not (await _ask("avatar", {"avatar": id})).is_empty():
				show_page("profile")
				status.text = "Immagine salvata.")
		flow.add_child(b)


const PARTS := {"all": "Il premio finale", "story": "Storia", "ladder": "Scalata"}

## I premi conquistati, e quelli che mancano, divisi per modalita'.
func _page_awards() -> void:
	_note("I premi li vedono anche gli altri giocatori. %s su un premio per sapere a cosa è dovuto." % ("Tieni premuto" if Style.touch() else "Passa il mouse"))
	_fill_awards()
	var was := str(acc.me)
	var r := await _ask("me")   # un premio puo' essere appena arrivato, anche da un altro dispositivo
	if page == "awards" and not r.is_empty() and str(acc.me) != was:
		show_page_quiet()


func show_page_quiet() -> void:
	for c in body.get_children().slice(1):
		c.hide()
		c.queue_free()
	_fill_awards()


func _fill_awards() -> void:
	_choose_badge()
	_head(PARTS.all)
	_crown(acc.me.get("awards", {}), acc.me.get("progress", {}))
	_head(PARTS.story)
	_shelf(acc.me.get("awards", {}))
	_ranks(acc.me.get("ladder"))
	_medals(Awards.part("ladder"), acc.me.get("awards", {}), acc.me.get("progress", {}))


## Il premio da mostrare accanto al nome: in classifica, nell'elenco delle partite e in duello.
func _choose_badge() -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	body.add_child(row)
	row.add_child(Style.label("Accanto al tuo nome mostri", int(Style.px(24, 30))))
	var keys := ["", "none"]
	if acc.me.get("ladder") is Dictionary:
		keys.append("rank")
	keys += Awards.ALL.keys().filter(func(k): return acc.me.get("awards", {}).has(k))
	var pick := OptionButton.new()
	pick.set_meta("scelta", keys)   # la cercano le prove
	pick.custom_minimum_size = Vector2(Style.px(430, 540), Style.px(50, 80))
	for k in keys:
		pick.add_item({"": "Scelta automatica", "none": "Nessun premio", "rank": "Il rank della Scalata"}.get(k, Awards.info(k).name if Awards.ALL.has(k) else ""))
	pick.select(maxi(0, keys.find(acc.me.get("badge", ""))))
	pick.item_selected.connect(func(i):
		if not (await _ask("badge", {"badge": keys[i]})).is_empty() and page == "awards":
			status.text = "Salvato. Gli altri giocatori lo vedono da adesso."
			show_page_quiet())
	row.add_child(pick)
	row.add_child(Awards.face(acc.me.get("face", {}).merged({"avatar": acc.me.get("avatar", "")}), acc.me.name, Style.px(60, 76)))
	row.add_child(Style.label(acc.me.name, int(Style.px(28, 34)), Style.GOLD))


## Il premio di chi ha tutti gli altri. Finche' manca si vede quanti ne restano.
func _crown(won: Dictionary, progress: Dictionary) -> void:
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 30)
	row.set_meta("finale", true)   # la cercano le prove
	body.add_child(row)
	var has := won.has("winner")
	var a := Awards.info("winner")
	row.add_child(Awards.explain(Awards.mark("winner", Style.px(270, 290), has), a.text if has else a.how))
	var col := VBoxContainer.new()
	col.custom_minimum_size.x = Style.px(620, 760)
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_child(col)
	var p: Variant = progress.get("winner")
	_lines(col, [[a.name, Style.px(38, 46), Style.GOLD if has else Color(1, 1, 1, 0.6)], [a.text if has else a.how, Style.px(20, 26), Color(1, 1, 1, 0.8)],
		["Conquistato il %s" % _day(won.winner) if has else ("%d su %d" % [p[0], p[1]] if p is Array else ""), Style.px(20, 26), Color(1, 1, 1, 0.55) if has else Style.CYAN]])


func _shelf(won: Dictionary) -> void:
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 40)
	body.add_child(row)
	for k in Awards.part("story"):
		var has := won.has(k)
		var a := Awards.info(k)
		var known := has or not a.has("secret")
		var col := VBoxContainer.new()
		col.custom_minimum_size.x = Style.px(420, 560)
		row.add_child(col)
		var star := Awards.star(k if known else "story", Style.px(240, 270), has)
		star.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		Awards.explain(star, a.text if has else a.how)
		col.add_child(star)
		_lines(col, [[a.name if known else "???", Style.px(32, 40), Style.GOLD if has else Color(1, 1, 1, 0.6)],
				[a.text if has else a.how, Style.px(20, 26), Color(1, 1, 1, 0.8)], ["Conquistata il %s" % _day(won[k]) if has else "", Style.px(18, 24), Color(1, 1, 1, 0.55)]])


func _lines(col: Control, lines: Array) -> void:
	for t in lines:
		var l := Style.label(t[0], int(t[1]), t[2])
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		col.add_child(l)


## Una griglia di premi. Di quelli che mancano si dice come averli e a che punto si e'.
func _medals(keys: Array, won: Dictionary, progress := {}) -> void:
	var grid := GridContainer.new()
	grid.columns = 5 if not Style.touch() else 4
	grid.set_meta("medaglie", true)   # la cercano le prove
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 18)
	body.add_child(grid)
	for k in keys:
		var has := won.has(k)
		var a := Awards.info(k)
		var col := VBoxContainer.new()
		col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		col.add_theme_constant_override("separation", 0)
		grid.add_child(col)
		var m := Awards.mark(k, Style.px(150, 170), has)
		m.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		col.add_child(Awards.explain(m, a.text if has else a.how))
		var p: Variant = progress.get(k)
		_lines(col, [[a.name, Style.px(23, 29), Style.GOLD if has else Color(1, 1, 1, 0.6)], [a.text if has else a.how, Style.px(18, 23), Color(1, 1, 1, 0.75 if has else 0.6)],
			["Ottenuto il %s" % _day(won[k]) if has else ("%d su %d" % [p[0], p[1]] if p is Array else ""), Style.px(18, 23), Color(1, 1, 1, 0.55) if has else Style.CYAN]])


## Gli stemmi della Scalata: per ogni divisione il gradino piu' alto raggiunto. Non si perdono scendendo.
func _ranks(climb: Variant) -> void:
	_head("Scalata")
	var best := -1 if not climb is Dictionary else Awards.P.rank_index(int(climb.best))
	var when: Array = climb.get("reached", []) if climb is Dictionary else []
	_note("Il rank più alto che hai raggiunto è %s. Gli stemmi restano anche se poi scendi." % Awards.P.rank_name(best * Awards.P.RANK_STEP) if best >= 0 else "Gioca la Scalata, dal menu, per conquistare gli stemmi.")
	var row := HBoxContainer.new()
	row.set_meta("stemmi", true)   # lo cercano le prove
	row.add_theme_constant_override("separation", 8)
	body.add_child(row)
	for d in Awards.P.DIVISIONS.size():
		var lit := clampi(best - d * 3 + 1, 0, 3)
		var col := VBoxContainer.new()
		col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(col)
		var at := d * 3 + lit - 1
		col.add_child(Awards.explain(Awards.division(d, lit, Style.px(200, 220), lit > 0), "%s\nIl gradino più alto che hai raggiunto in questa divisione." % Awards.P.rank_name(at * Awards.P.RANK_STEP) if lit > 0 else "%s\nNon ancora raggiunto." % Awards.P.DIVISIONS[d]))
		var note := "Dal %s" % _day(when[at]) if lit > 0 and at < when.size() else ("" if lit > 0 else ("Inizia la Scalata" if d == 0 else "A %d punti" % (d * 3 * Awards.P.RANK_STEP)))
		for t in [[Awards.P.rank_name(at * Awards.P.RANK_STEP) if lit > 0 else Awards.P.DIVISIONS[d], Style.px(27, 34), Style.GOLD if lit > 0 else Color(1, 1, 1, 0.55)], [note, Style.px(18, 24), Color(1, 1, 1, 0.55)]]:
			var l := Style.label(t[0], int(t[1]), t[2])
			l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			col.add_child(l)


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
	_card(p, p.name).add_child(Style.label("Nome utente: %s, iscritto dal %s" % [p.username, _day(p.created)], int(Style.px(22, 28))))
	if not p.get("awards", {}).is_empty():
		for part in PARTS:
			var won := Awards.part(part).filter(func(k): return p.awards.has(k))
			if not won.is_empty():
				_head("Bacheca: " + PARTS[part])
				_medals(won, p.awards)
	for k in ["place", "favorite", "bio"]:
		if p.get(k, "") != "":
			_head(SHOWN[k])
			_note(p[k], false)
	if p.get("ladder") is Dictionary:
		_head("Duelli della Scalata")
		_note(climbed(p.ladder), false)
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
	_note("Con l'accesso sono gli stessi su telefono, PC e browser: si aggiornano da soli ogni volta che li cambi o torni al menu. Un mazzo eliminato sparisce ovunque.")
	main._button(body, "Aggiorna adesso", sync_decks)
	_head("I tuoi dati")
	_note("Un file con profilo, mazzi, Storia e tutte le partite.")
	_pair("Scarica i miei dati", _export, "Esci da questo dispositivo", func():
		await acc.leave()
		show_page("login"))
	_head("Email e password")
	if acc.me.get("password", true):
		_note("Per cambiarle, o per eliminare l'account, scrivi prima la password attuale.%s" % ("\nPuoi entrare anche con Google." if acc.me.get("google", false) else ""))
		_field("old", "Password attuale", "", 200, true)
	else:
		_note("Entri con Google, senza password. Se vuoi puoi aggiungerne una. Per queste modifiche devi essere entrato da meno di 15 minuti.")
	_field("password", "Nuova password", "almeno 8 caratteri", 200, true)
	_field("email", "Nuova email", acc.me.get("email", ""), 120)
	_pair("Cambia password", func(): _change_password(),
		"Cambia email", func():
			var r := await _ask("email", {"old": _old(), "email": f.email.text.strip_edges()})
			if not r.is_empty():
				show_page("profile")
				if acc.me.verified:
					_code_row()
				status.text = r.text)
	main._button(body, "Elimina l'account", _delete).modulate = Color("ff8a8a")


## La password attuale. Chi entra solo con Google non ce l'ha.
func _old() -> String:
	return f.old.text if f.has("old") else ""


func _change_password() -> void:
	var r := await _ask("password", {"old": _old(), "password": f.password.text})
	if not r.is_empty() and not acc.me.get("password", true):
		await acc.ask("me")
		show_page("safety")
		status.text = r.text


func _pair(a: String, on_a: Callable, b: String, on_b: Callable) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	body.add_child(row)
	main._button(row, a, on_a)
	main._button(row, b, on_b)


func sync_decks() -> void:
	busy = true
	status.text = "Un momento..."
	var err: String = await main.deck_sync.run()
	if not is_inside_tree():
		return
	busy = false
	status.text = err if err != "" else "Mazzi aggiornati: %d nell'account." % acc.me.get("decks", 0)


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
	var old := _old()
	if old == "" and f.has("old"):
		status.text = "Scrivi prima la password attuale."
		return
	if not await Inspector.confirm(self, "Eliminare per sempre account, profilo, mazzi e Storia salvati?\nNon si può annullare.", "Elimina", "Annulla"):
		return
	if not (await _ask("delete", {"old": old})).is_empty():
		main.DeckSync.forget()
		acc._keep("")
		show_page("login")
		status.text = "Account eliminato."
