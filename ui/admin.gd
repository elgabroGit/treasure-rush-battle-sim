## Pannello amministratore: prova le sfide della Storia e cambia avversari, bustine e carte.
## Nel gioco installato basta la password del gioco: apre il pannello e le modifiche valgono su questo dispositivo.
## Pubblicare per tutti chiede sempre la password della VPS, e a controllarla e' il server (account/server.py).
## Nel browser si entra solo con quella. Il codice e' pubblico: qui c'e' un'impronta, mai la password.
extends Control

const Story := preload("res://core/story.gd")
const Tuning := preload("res://net/tuning.gd")
const DB := preload("res://core/card_db.gd")
const Style := preload("res://ui/style.gd")
const Settings := preload("res://ui/settings.gd")
const StoryScreen := preload("res://ui/story.gd")
const Audio := preload("res://ui/audio.gd")
const CardView := preload("res://ui/card_view.gd")
const Stepper := preload("res://ui/stepper.gd")
const Inspector := preload("res://ui/inspector.gd")
const Picker := preload("res://ui/card_picker.gd")
const AdminLadder := preload("res://ui/admin_ladder.gd")
const AdminPeople := preload("res://ui/admin_people.gd")
const Awards := preload("res://ui/awards.gd")
const Moods := preload("res://core/moods.gd")
const PRIZE_NAMES := {"name": "Nome", "text": "Spiegazione, quando è stato vinto", "how": "Come si ottiene, quando manca"}
const TABS := ["Sfide", "Bustine", "Carte", "Scalata", "Giocatori", "Premi", "Musica"]
const TEXT_NAMES := {"name": "Nome della sfida", "place": "Luogo", "before": "Prima della partita", "after": "Dopo la vittoria"}
const TALE_NAMES := {"intro": "Inizio della Storia", "ending": "Finale della Storia", "dark_intro": "Segreta: inizio", "dark_ending": "Segreta: finale", "dark_gift": "Segreta: il dono"}
const LADDER := 3                      # questa linguetta ha regole sue, solo sul server
const PEOPLE := 4                      # questa si guarda e basta
const PRIZES := 5
const MUSIC := 6
const PACKS := 2000                    # bustine aperte per la prova
const ROUNDS := 60000                  # rende lento tirare a indovinare dall'impronta

static var salt := "842c125f5c34f345bedf33d8e37ef0d1"
static var mark := "bea04d7c0a02b58dd0283162b256940e33df90036c8e2f09d07dc946ee263bd5"

var main
var state: Dictionary          # sta in main.admin: resta mentre si prova una sfida
var body := Control.new()      # la linguetta aperta
var info := Label.new()
var tab_btns: Array = []
var story_btns: Array = []     # valgono solo per la Storia
var edit_btns: Array = []      # tutti quelli in basso: in "Giocatori" non c'e' niente da pubblicare
var steppers := {}
var words := {}                # campi di testo aperti
var report: RichTextLabel
var rows: VBoxContainer        # elenco delle carte
var search := ""


## Nel browser si apre da solo con l'indirizzo /admin/.
static func asked() -> bool:
	return OS.has_feature("web") and str(JavaScriptBridge.eval("location.search")).contains("admin")


static func stamp(password: String) -> String:
	var c := Crypto.new()
	var key := salt.hex_decode()
	var h := password.to_utf8_buffer()
	for i in ROUNDS:
		h = c.hmac_digest(HashingContext.HASH_SHA256, key, h)
	return h.hex_encode()


func setup(m) -> void:
	main = m
	state = main.admin
	if state.is_empty():
		state.merge({"in": false, "token": "", "draft": {}, "tab": 0, "stage": 0, "words": false, "prize": 0, "phase": 0, "scope": -1, "mine": 0, "peek": false, "ladder": {}, "ladder_draft": {}})
	add_child(Style.bleed(Style.shader_rect("nebula", Style.full())))
	if state.in:
		Story.use(state.draft)
		_panel()
	else:
		_ask_password("Pannello amministratore", "", main.show_menu, func(_token): _enter())


func back() -> void:
	main.show_menu()


# ---------------------------------------------------------------- accesso

## "local": vale anche la password del gioco installato. Poi chiama "then" con la chiave del server, se c'e'.
func _ask_password(title: String, why: String, no: Callable, then: Callable, local := true) -> void:
	var cover := ColorRect.new()
	cover.color = Color(0.01, 0.01, 0.04, 0.9 if state.in else 0.0)
	cover.size = Style.SIZE
	Style.cover(cover)
	add_child(cover)
	var col := _box(cover, Rect2(510, 200, 900, 0))
	var t := Style.label(title, int(Style.px(48, 54)), Color.WHITE, true)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(t)
	if why != "":
		col.add_child(_wrapped(why))
	var field := LineEdit.new()
	field.secret = true
	field.max_length = 200
	field.placeholder_text = "Password"
	field.custom_minimum_size.y = Style.px(60, 96)
	col.add_child(field)
	var wrong := _wrapped("")
	wrong.add_theme_color_override("font_color", Color("ff8a8a"))
	col.add_child(wrong)
	var yes := Button.new()
	var try := func() -> void:
		if yes.disabled or field.text == "":
			return
		yes.disabled = true
		wrong.text = "Controllo..."
		await get_tree().process_frame
		await get_tree().process_frame
		var token := ""
		var ok: bool = local and not OS.has_feature("web") and stamp(field.text) == mark
		if not ok:
			var r: Dictionary = {"error": "Password sbagliata."}
			if main.account.on():
				r = await main.account.ask("admin_login", {"password": field.text})
			if not is_instance_valid(wrong):
				return
			if r.has("error"):
				wrong.text = r.error
				yes.disabled = false
				return
			token = r.admin
			Tuning.publish(r.tuning)
		state.token = token
		cover.hide()
		cover.queue_free()
		then.call(token)
	yes = _button(col, "Entra", try)
	field.text_submitted.connect(func(_t): try.call())
	_button(col, "Annulla" if state.in else "Menu", func():
		cover.hide()
		cover.queue_free()
		no.call())
	if not Style.touch():
		field.grab_focus()


## Si parte dai valori che valgono adesso.
func _enter() -> void:
	state.in = true
	state.draft = Tuning.current().duplicate(true)
	Story.use(state.draft)
	_panel()


# ---------------------------------------------------------------- modifiche

func _edit(part: String, key: String, name: String, value: Variant, usual: Variant) -> void:
	var d: Dictionary = state.draft
	for k in ["stages", "phases", "cards", "tales", "prizes", "music"]:
		if not d.has(k):
			d[k] = {}
	if not d[part].has(key):
		d[part][key] = {}
	if value == usual:
		d[part][key].erase(name)
	else:
		d[part][key][name] = value
	Story.use(d)
	state.draft = Story.tuning.duplicate(true)   # gia' ripuliti: le voci vuote spariscono
	_tell()


func _tell(text := "") -> void:
	if state.tab == PEOPLE:
		info.text = text
		return
	if state.tab == LADDER:
		info.text = text if text != "" else ("Valori pubblicati: valgono per tutti. Giocatori nella Scalata: %d." % int(state.ladder.get("players", 0)) if _same_ladder() else "Modifiche non ancora pubblicate.")
		return
	var d := Story.clean(state.draft)
	var how := "Stai provando modifiche non ancora attive."
	if JSON.stringify(d) == JSON.stringify(Tuning.current()):
		how = "Attive solo su questo dispositivo." if Tuning.only_here else ("Pubblicate per tutti." if d != Story.clean({}) else "Valori originali, uguali per tutti.")
	info.text = text if text != "" else how


## "Per tutti" vale dalla prossima bustina o sfida di ogni giocatore.
func _publish() -> void:
	if state.tab == LADDER:
		if not state.ladder.is_empty() and await Inspector.confirm(self, "Pubblico queste regole della Scalata?\nValgono subito. Le carte bannate escono dai mazzi e vengono sostituite; chi le ha non le perde.", "Pubblica", "Annulla"):
			_ladder_answer(await main.account.ask("admin_ladder_save", {"admin": state.token, "rules": state.ladder_draft}), "Pubblicato: la Scalata usa queste regole.")
		return
	if not main.account.on():
		_tell("Qui non c'è un server a cui pubblicare.")
		return
	if state.token == "":
		_ask_password("Pubblica per tutti", "Per cambiare il gioco di tutti serve la password scelta sulla VPS.", func(): pass, func(_t): _publish(), false)
		return
	if not await Inspector.confirm(self, "Pubblico questi valori per tutti i giocatori?\nOgnuno li riceve tornando al menu: valgono dalla prossima bustina, sfida o partita.", "Pubblica", "Annulla"):
		return
	_answer(await main.account.ask("admin_save", {"admin": state.token, "tuning": state.draft}), "Pubblicato: da adesso vale per tutti.")


func _undo() -> void:
	if state.tab == LADDER:
		if not state.ladder.is_empty() and await Inspector.confirm(self, "Tolgo l'ultima pubblicazione della Scalata?\nTornano le regole pubblicate prima.", "Torna indietro", "Annulla"):
			_ladder_answer(await main.account.ask("admin_ladder_undo", {"admin": state.token}), "Tornate le regole pubblicate prima.")
		return
	if not main.account.on():
		_tell("Qui non c'è un server.")
		return
	if state.token == "":
		_ask_password("Annulla l'ultima pubblicazione", "Serve la password scelta sulla VPS.", func(): pass, func(_t): _undo(), false)
		return
	if await Inspector.confirm(self, "Tolgo l'ultima pubblicazione?\nPer tutti tornano i valori pubblicati prima.", "Torna indietro", "Annulla"):
		_answer(await main.account.ask("admin_undo", {"admin": state.token}), "Tornati i valori pubblicati prima.")


func _answer(r: Dictionary, good: String) -> void:
	if not is_inside_tree():
		return
	if r.has("error"):
		if r.error.contains("scaduto"):
			state.token = ""
		_tell(r.error)
		return
	Tuning.publish(r.tuning)
	Tuning.forget_here()
	state.draft = Tuning.current().duplicate(true)
	Story.use(state.draft)
	_open(state.tab)
	_tell(good)


func _here() -> void:
	Tuning.keep_here(state.draft)
	_open(state.tab)
	_tell("Fatto: il gioco su questo dispositivo usa questi valori.")


func _forget() -> void:
	Tuning.forget_here()
	state.draft = Tuning.current().duplicate(true)
	Story.use(state.draft)
	_open(state.tab)
	_tell("Su questo dispositivo valgono di nuovo i valori di tutti.")


func _original() -> void:
	if state.tab == LADDER:
		if not state.ladder.is_empty():
			state.ladder_draft = {"numbers": {}, "cards": {}}
			_open(LADDER)
			_tell("Valori originali. Per farli valere premi \"Pubblica per tutti\".")
		return
	state.draft = Story.clean({})
	Story.use(state.draft)
	_open(state.tab)
	_tell("Valori originali. Per farli valere usa uno dei due pulsanti accanto.")


# ---------------------------------------------------------------- la pagina

func _panel() -> void:
	var title := Style.label("Amministratore", int(Style.px(52, 54)), Color.WHITE, true)
	title.position = Vector2(60, 14)
	add_child(title)
	for i in TABS.size():
		var b := Button.new()
		b.text = TABS[i]
		b.position = Vector2(560 + i * 153, 22)
		b.size = Vector2(146, Style.px(60, 78))
		b.add_theme_font_size_override("font_size", int(Style.px(24, 29)))
		b.pressed.connect(func():
			Audio.play("ui_click")
			_open(i))
		add_child(b)
		tab_btns.append(b)
	_button(self, "Menu", main.show_menu).position = Vector2(1640, 22)
	get_child(-1).size = Vector2(220, Style.px(60, 78))
	body.size = Style.SIZE
	body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(body)
	info.position = Vector2(60, Style.px(936, 916))
	info.size = Vector2(1800, 40)
	info.add_theme_color_override("font_color", Style.GOLD)
	add_child(info)
	var line := HBoxContainer.new()
	line.position = Vector2(60, Style.px(982, 966))
	line.size = Vector2(1800, Style.px(62, 90))
	line.add_theme_constant_override("separation", 14)
	add_child(line)
	for b in [["Usa solo qui", _here], ["Pubblica per tutti", _publish], ["Valori originali", _original], ["Torna ai valori di tutti", _forget], ["Annulla pubblicazione", _undo]]:
		var made := _button(line, b[0], b[1])
		made.clip_text = true
		edit_btns.append(made)
		if b[1] in [_here, _forget]:
			story_btns.append(made)
		made.add_theme_font_size_override("font_size", int(Style.px(20, 27)))
	_open(state.tab)
	_tell()


func _open(tab: int) -> void:
	state.tab = tab
	for i in tab_btns.size():
		tab_btns[i].add_theme_color_override("font_color", Style.GOLD if i == tab else Color(1, 1, 1, 0.75))
	for c in body.get_children():
		c.hide()
		c.queue_free()
	steppers = {}
	words = {}
	for b in edit_btns:
		b.disabled = tab == PEOPLE or (tab == LADDER and b in story_btns)
	[_stages, _phases, _cards, _ladder, _people, _prizes, _music][tab].call()


# ---------------------------------------------------------------- Premi

func _prizes() -> void:
	var keys: Array = Awards.ALL.keys()
	var changed := {}
	for i in keys.size():
		if Story.tuning.get("prizes", {}).has(keys[i]):
			changed[str(i)] = true
	_list(keys.map(func(k): return Awards.info(k).name), state.prize, changed, func(i):
		state.prize = i
		_open(PRIZES))
	var key: String = keys[state.prize]
	var usual: Dictionary = Awards.ALL[key]
	var now: Dictionary = usual.merged(Story.tuning.get("prizes", {}).get(key, {}), true)
	var col := _box(body, Rect2(710, 120, 1150, Style.px(800, 780)), true)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 20)
	col.add_child(head)
	head.add_child(Awards.mark(key, Style.px(170, 180)))
	var title := Style.label(now.name, int(Style.px(36, 42)), Style.GOLD)
	head.add_child(title)
	for k in PRIZE_NAMES:
		words[k] = _writing(col, PRIZE_NAMES[k], now[k], usual[k], Awards.Prizes.TEXTS[k], 0.0, func(t):
			_edit("prizes", key, k, t, usual[k])
			title.text = Awards.info(key).name)
	if usual.has("goal"):
		var e := LineEdit.new()
		e.text = str(now.goal)
		e.max_length = 6
		e.alignment = HORIZONTAL_ALIGNMENT_RIGHT
		e.virtual_keyboard_type = LineEdit.KEYBOARD_TYPE_NUMBER
		e.custom_minimum_size = Vector2(Style.px(180, 220), Style.px(48, 76))
		var l := _row(col, "Entro quale turno" if key == "quick1" else "Quanto serve per averlo", e)
		var paint := func(good: bool): l.add_theme_color_override("font_color", Color("ff7b6b") if not good else (Color.WHITE if e.text == str(usual.goal) else Style.GOLD))
		paint.call(true)
		e.text_changed.connect(func(t: String):
			var good := t.is_valid_int() and int(t) >= 1 and int(t) <= Awards.Prizes.MOST
			if good:
				_edit("prizes", key, "goal", int(t), usual.goal)
			else:
				_tell("Un numero da 1 a %d." % Awards.Prizes.MOST)
			paint.call(good))
		words.goal = e
		col.add_child(_wrapped("Nei testi {n} diventa il numero qui sopra. Il numero vale solo dopo \"Pubblica per tutti\": chi ha già il premio non lo perde, chi ci arriva lo riceve aprendo la Scalata."))
	_button(col, "Torna al premio originale", func():
		for k in PRIZE_NAMES.keys() + (["goal"] if usual.has("goal") else []):
			_edit("prizes", key, k, usual[k], usual[k])
		_open(PRIZES))


# ---------------------------------------------------------------- Musica

## Quando cambia la musica dei duelli e dove le Nere la rallentano. Le canzoni da accendere restano nelle Opzioni di ognuno.
func _music() -> void:
	var col := _box(body, Rect2(60, 120, 1800, Style.px(800, 780)), true)
	col.add_theme_constant_override("separation", int(Style.px(16, 18)))
	col.add_child(Style.label("La musica dei duelli", int(Style.px(36, 42)), Style.GOLD))
	col.add_child(_wrapped("All'ultimo passo: a un passo dalla fine, finché il segnalino non torna al centro. Presto: quando il segnalino ha fatto circa un terzo della strada, finché non tocca all'altra. Mai: resta la musica del duello."))
	var table := GridContainer.new()
	table.columns = 4
	table.add_theme_constant_override("h_separation", 26)
	table.add_theme_constant_override("v_separation", int(Style.px(14, 16)))
	col.add_child(table)
	for text in ["", "Stai per vincere", "Stai per perdere", "Nera in campo: rallenta"]:
		table.add_child(Style.label(text, int(Style.px(22, 27)), Style.GOLD))
	for mode in Moods.MODES:
		var usual: Dictionary = Moods.MODES[mode]
		var now: Dictionary = usual.merged(Story.tuning.get("music", {}).get(mode, {}), true)
		var l := _wrapped(usual.name)
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		table.add_child(l)
		for what in ["winning", "losing"]:
			var o := OptionButton.new()
			o.custom_minimum_size = Vector2(Style.px(310, 370), Style.px(52, 78))
			for v in Moods.WHEN:
				o.add_item(Moods.WHEN[v])
			o.select(Moods.WHEN.keys().find(now[what]))
			var paint := func(): o.modulate = Color.WHITE if Moods.WHEN.keys()[o.selected] == usual[what] else Style.GOLD
			paint.call()
			o.item_selected.connect(func(i):
				Audio.play("ui_click")
				_edit("music", mode, what, Moods.WHEN.keys()[i], usual[what])
				paint.call())
			table.add_child(o)
			words[mode + "_" + what] = o
		var c := CheckBox.new()
		c.custom_minimum_size.y = Style.px(52, 78)
		c.button_pressed = now.slow
		var name_it := func():
			c.text = "Sì" if c.button_pressed else "No"
			c.modulate = Color.WHITE if c.button_pressed == usual.slow else Style.GOLD
		name_it.call()
		c.toggled.connect(func(on):
			Audio.play("ui_click")
			_edit("music", mode, "slow", on, usual.slow)
			name_it.call())
		table.add_child(c)
		words[mode + "_slow"] = c
	var boss := CheckButton.new()
	boss.text = "Master Rule: vale per tutti, anche per chi ha scelto altro nelle Opzioni"
	boss.custom_minimum_size.y = Style.px(56, 80)
	boss.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	boss.button_pressed = Story.tuning.get("music", {}).get("all", {}).get("master", false)
	var shine := func(): boss.modulate = Style.GOLD if boss.button_pressed else Color.WHITE
	shine.call()
	boss.toggled.connect(func(on):
		Audio.play("ui_click")
		_edit("music", "all", "master", on, false)
		shine.call())
	col.add_child(boss)
	words.master = boss
	col.add_child(_wrapped("Spenta: questi sono i valori di partenza, e ognuno può cambiare dalle Opzioni quando parte la musica. Accesa: nelle Opzioni quelle scelte sono bloccate. Il rallentamento con le Nere si decide sempre solo qui. In oro ciò che è diverso dall'originale."))
	_button(col, "Torna alla musica originale", func():
		_edit("music", "all", "master", false, false)
		for mode in Moods.MODES:
			for what in ["winning", "losing", "slow"]:
				_edit("music", mode, what, Moods.MODES[mode][what], Moods.MODES[mode][what])
		_open(MUSIC)).size_flags_horizontal = Control.SIZE_SHRINK_BEGIN


# ---------------------------------------------------------------- Giocatori

func _people() -> void:
	if not main.account.on():
		_tell("Qui non c'è un server: i giocatori si vedono solo da lì.")
		return
	if state.token == "":
		_ask_password("Giocatori e partite", "Sono dati personali e stanno sul server: serve la password scelta sulla VPS.", func(): _open(0), func(_t): _open(PEOPLE), false)
		return
	_tell("Carico...")
	var page := AdminPeople.new()
	body.add_child(page)
	page.setup(self)


# ---------------------------------------------------------------- Scalata

func _ladder() -> void:
	if not main.account.on():
		_tell("Qui non c'è un server: la Scalata si regola solo da lì.")
		return
	if state.token == "":
		_ask_password("Regole della Scalata", "Stanno sul server: serve la password scelta sulla VPS.", func(): _open(0), func(_t): _open(LADDER), false)
		return
	if state.ladder.is_empty():
		_tell("Carico le regole...")
		_ladder_answer(await main.account.ask("admin_ladder", {"admin": state.token}), "")
		return
	var page := AdminLadder.new()
	body.add_child(page)
	page.setup(self)
	_tell()


func _ladder_answer(r: Dictionary, good: String) -> void:
	if not is_inside_tree():
		return
	if r.has("error"):
		if r.error.contains("scaduto"):
			state.token = ""
		_tell(r.error)
		return
	for k in r.rules.numbers:   # dal server i numeri arrivano con la virgola
		r.rules.numbers[k] = int(r.rules.numbers[k])
	for k in r.rules.cards:
		if r.rules.cards[k].has("limit"):
			r.rules.cards[k].limit = int(r.rules.cards[k].limit)
	state.ladder = r
	state.ladder_draft = r.rules.duplicate(true)
	if state.tab == LADDER:
		_open(LADDER)
		_tell(good)


func _same_ladder() -> bool:
	if state.ladder.is_empty():
		return true
	return state.ladder.rules.numbers == state.ladder_draft.numbers and state.ladder.rules.cards == state.ladder_draft.cards


func _box(parent: Control, r: Rect2, scrolls := false) -> VBoxContainer:
	var p := PanelContainer.new()
	p.position = r.position
	p.custom_minimum_size = r.size
	p.size = r.size
	var b := Style.box(Style.INK, Color(Style.CYAN, 0.5), 2, 14, 14)
	b.set_content_margin_all(20)
	p.add_theme_stylebox_override("panel", b)
	parent.add_child(p)
	var home: Control = p
	if scrolls:
		var s := ScrollContainer.new()
		s.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		p.add_child(s)
		home = s
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_theme_constant_override("separation", int(Style.px(9, 14)))
	home.add_child(col)
	return col


func _button(col: Control, text: String, action: Callable) -> Button:
	return main._button(col, text, action)


func _wrapped(text: String) -> Label:
	var l := Label.new()
	l.text = text
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = 400
	return l


func _row(col: Control, text: String, what: Control) -> Label:
	var row := HBoxContainer.new()
	var l := Label.new()
	l.text = text
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.clip_text = true
	row.add_child(l)
	row.add_child(what)
	col.add_child(row)
	return l


## Un numero modificabile. Il nome diventa d'oro quando non e' quello originale.
func _number(col: Control, n: Array, now: int, usual: int, store: Callable) -> void:
	var st := Stepper.new()
	st.setup(now, n[2], n[3], n[4])
	var l := _row(col, n[1], st)
	var paint := func(v: int): l.add_theme_color_override("font_color", Color.WHITE if v == usual else Style.GOLD)
	paint.call(now)
	st.changed.connect(func(v: int):
		store.call(v)
		paint.call(v))
	steppers[n[0]] = st


func _pick(col: Control, text: String, items: Array, now: int, action: Callable) -> OptionButton:
	var o := OptionButton.new()
	o.custom_minimum_size = Vector2(Style.px(420, 520), Style.px(46, 78))
	o.clip_text = true
	for x in items:
		o.add_item(x)
	o.select(now)
	o.item_selected.connect(action)
	_row(col, text, o)
	return o


## Elenco a sinistra. "changed" dice quali voci sono diverse dall'originale.
func _list(names: Array, now: int, changed: Dictionary, action: Callable) -> void:
	var col := _box(body, Rect2(60, 120, 620, Style.px(800, 780)), true)
	for i in names.size():
		var b := _button(col, names[i], action.bind(i))
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.clip_text = true
		b.mouse_filter = Control.MOUSE_FILTER_PASS   # l'elenco si scorre anche dai pulsanti
		if i == now:
			b.add_theme_stylebox_override("normal", Style.box(Color(0.25, 0.18, 0.08, 0.95), Style.GOLD, 3, 10, 8))
			(func(): if is_instance_valid(b) and b.is_inside_tree(): col.get_parent().ensure_control_visible(b)).call_deferred()
		if changed.has(str(i)):
			b.text += "   ✎"
			b.add_theme_color_override("font_color", Style.GOLD)


# ---------------------------------------------------------------- sfide

func _stages() -> void:
	var n: int = state.stage
	var all := Story.stages()
	var changed: Dictionary = Story.tuning.get("stages", {}).duplicate()
	for i in Story.TALES.size():
		if Story.tuning.get("tales", {}).has(Story.TALES[i]):
			changed[str(all.size() + i)] = true
	_list(range(all.size()).map(func(i): return "%s · %s%s" % [_stage_number(i), all[i].name, "  (boss)" if Story.is_boss(i) else ""]) + TALE_NAMES.values(), n, changed, func(i):
		state.stage = i
		_open(0))
	if n >= all.size():
		_tale_page(Story.TALES[n - all.size()])
		return
	if state.words:
		_text_page(n)
		return
	var col := _box(body, Rect2(710, 120, 1150, Style.px(800, 780)), true)
	col.add_theme_constant_override("separation", int(Style.px(3, 8)))
	_stage_title(col, n, "Testuale")
	for x in Story.STAGE_NUMBERS:
		var usual := Story.normal(n, x[0])
		var changes: Dictionary = Story.tuning.get("stages", {}).get(str(n), {})
		_number(col, x, changes.get(x[0], usual), usual, func(v): _edit("stages", str(n), x[0], v, usual))
	var decks := _decks()
	var own: bool = Story.tuning.get("stages", {}).get(str(n), {}).has("deck")
	var names: Array = ["Originale"] + (["Modificato (quello di adesso)"] if own else []) + decks.keys()
	_pick(col, "Mazzo avversario", names, 1 if own else 0, func(i):
		if i == 0:
			_edit("stages", str(n), "deck", null, null)
		elif decks.has(names[i]):
			if not Story.good_deck(decks[names[i]]):
				_tell("\"%s\" non va bene: servono da 10 a 60 carte." % names[i])
				return
			_edit("stages", str(n), "deck", decks[names[i]], null)
		_open(0))
	if Story.is_dark(n):
		var open := CheckButton.new()
		open.text = "Storia Segreta aperta su questo dispositivo, anche senza aver vinto"
		open.button_pressed = StoryScreen.open_to_all()
		open.toggled.connect(func(on): Settings.save("storia", "segreta", on))
		col.add_child(open)
	col.add_child(HSeparator.new())
	state.mine = clampi(state.mine, 0, decks.size() - 1)
	_pick(col, "Provala con il mazzo", decks.keys(), state.mine, func(i): state.mine = i)
	var peek := CheckButton.new()
	peek.text = "Con il debug: carte avversarie, Token e segnalino modificabili"
	peek.button_pressed = state.peek
	peek.toggled.connect(func(on): state.peek = on)
	col.add_child(peek)
	var go := _button(col, "Prova questa sfida", func():
		var mine: Array = decks.values()[state.mine]
		if mine.is_empty():
			_tell("Questo mazzo è vuoto.")
			return
		main.start_trial(n, mine, Story.setup_of(n), state.peek))
	main._golden(go).add_theme_font_size_override("font_size", 36)
	go.custom_minimum_size.y = Style.px(76, 100)


## Il nome della sfida e il pulsante per passare dai numeri ai testi, e viceversa.
func _stage_title(col: Control, n: int, other: String) -> Label:
	var line := HBoxContainer.new()
	col.add_child(line)
	var l := Style.label("%s · %s" % [_stage_number(n), Story.stages()[n].name], int(Style.px(34, 40)), Style.GOLD)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.clip_text = true
	line.add_child(l)
	var b := _button(line, other, func():
		state.words = not state.words
		_open(0))
	b.size_flags_horizontal = Control.SIZE_SHRINK_END
	b.custom_minimum_size = Vector2(Style.px(220, 280), Style.px(52, 80))
	return l


## Un testo modificabile, con quanti caratteri restano. Il nome e' d'oro quando non e' quello originale.
func _writing(col: Control, title: String, now: String, usual: String, most: int, tall: float, store: Callable) -> Control:
	var l := Style.label("", int(Style.px(23, 29)))
	col.add_child(l)
	var e: Control = TextEdit.new() if tall > 0.0 else LineEdit.new()
	e.text = now
	if tall > 0.0:
		e.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
		e.custom_minimum_size.y = tall
		e.add_theme_stylebox_override("normal", Style.box(Color(0.03, 0.03, 0.09, 0.9), Color(Style.CYAN, 0.4), 2, 10))
	else:
		e.max_length = most
		e.custom_minimum_size.y = Style.px(48, 76)
	col.add_child(e)
	var paint := func():
		var many: int = e.text.length()
		l.text = "%s  (%d/%d%s)" % [title, many, most, ", il resto viene tagliato" if many > most else ""]
		l.add_theme_color_override("font_color", Color("ff7b6b") if many > most else (Color.WHITE if e.text.strip_edges() == usual else Style.GOLD))
	paint.call()
	var changed := func():
		store.call(e.text)
		paint.call()
	if tall > 0.0:
		e.text_changed.connect(changed)
	else:
		e.text_changed.connect(func(_t): changed.call())
	return e


func _text_page(n: int) -> void:
	var now: Dictionary = Story.stages()[n]
	var usual: Dictionary = Story.data().stages[n]
	var col := _box(body, Rect2(710, 120, 1150, Style.px(800, 780)), true)
	var title := _stage_title(col, n, "Numeri")
	var both := HBoxContainer.new()
	both.add_theme_constant_override("separation", 24)
	col.add_child(both)
	var left := VBoxContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	both.add_child(left)
	for x in Story.STAGE_TEXTS:
		var tall := Style.px(150, 190) if x[2] else 0.0
		words[x[0]] = _writing(left, TEXT_NAMES[x[0]], now[x[0]], usual[x[0]], x[1], tall, func(t):
			_edit("stages", str(n), x[0], t, usual[x[0]])
			title.text = "%s · %s" % [_stage_number(n), Story.stages()[n].name])
	if n in [Story.main_count() - 1, Story.stages().size() - 1]:
		left.add_child(_wrapped("Dopo l'ultima sfida il gioco mostra il Finale: lo trovi in fondo all'elenco a sinistra."))
	var right := VBoxContainer.new()
	right.add_theme_constant_override("separation", 12)
	both.add_child(right)
	right.add_child(Style.label("La sua carta", int(Style.px(23, 29)), Color.WHITE if now.face == usual.face else Style.GOLD))
	var v := CardView.new(Style.px(290, 300))
	v.show_face(now.face)
	v.clicked.connect(func(): Inspector.open(self, now.face))
	right.add_child(v)
	_button(right, "Cambia carta", func():
		var p := Picker.new()
		add_child(p)
		p.setup(-1)
		p.picked.connect(func(id, _place):
			p.shut()
			_edit("stages", str(n), "face", id, usual.face)
			_open(0)))
	_button(right, "Testi originali", func():
		for k in Story.STAGE_TEXTS.map(func(x): return x[0]) + ["face"]:
			_edit("stages", str(n), k, usual[k], usual[k])
		_open(0))


func _tale_page(key: String) -> void:
	var col := _box(body, Rect2(710, 120, 1150, Style.px(800, 780)), true)
	col.add_child(Style.label(TALE_NAMES[key], int(Style.px(34, 40)), Style.GOLD))
	var usual := Story.normal_tale(key)
	var lines := Story.tale(key).duplicate()
	for i in usual.size():
		words[i] = _writing(col, "Schermata %d di %d" % [i + 1, usual.size()] if usual.size() > 1 else "Testo", lines[i], usual[i], Story.TALE_LONG, Style.px(165, 200), func(t):
			lines[i] = t
			_edit("tales", key, "lines", lines.duplicate(), usual))
	_button(col, "Testi originali", func():
		_edit("tales", key, "lines", usual, usual)
		_open(0))


static func _stage_number(n: int) -> String:
	return "Ombra %d" % (n - Story.main_count() + 1) if Story.is_dark(n) else str(n + 1)


## I mazzi tra cui scegliere: quello della Storia, se c'e', e tutti quelli dell'editor.
func _decks() -> Dictionary:
	var out := {}
	var saved := Story.read(Story.path())
	if not saved.is_empty() and saved.deck.size() >= 10:
		out["Il mazzo della tua Storia"] = saved.deck
	out.merge(DB.all_decks())
	return out


# ---------------------------------------------------------------- bustine

static func _phase_name(n: int) -> String:
	if Story.is_dark(n):
		return "Segreta: il dono all'ingresso" if n == Story.main_count() else "Segreta: premio dell'ombra %d" % (n - Story.main_count())
	return "Inizio: le prime 5 bustine" if n == 0 else "Premio della sfida %d" % n


func _phases() -> void:
	var n: int = state.phase
	var changed: Dictionary = Story.tuning.get("phases", {}).duplicate()
	changed.merge(Story.tuning.get("cards", {}))
	_list(range(Story.stages().size()).map(_phase_name), n, changed, func(i):
		state.phase = i
		_open(1))
	var col := _box(body, Rect2(710, 120, 1150, Style.px(800, 780)), Style.touch())
	col.add_child(Style.label(_phase_name(n), int(Style.px(34, 40)), Style.GOLD))
	var odds := Story.odds(n)
	var usual := Story.normal_odds(n)
	var shares := _wrapped("")
	for x in Story.PHASE_NUMBERS:
		if x[0] == "Comune":
			col.add_child(shares)
		_number(col, x, odds[x[0]], usual[x[0]], func(v):
			_edit("phases", str(n), x[0], v, usual[x[0]])
			shares.text = _shares(n))
	shares.text = _shares(n)
	shares.add_theme_color_override("font_color", Color("9fd8ff"))
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 12)
	col.add_child(line)
	_button(line, "Apri una bustina", _one_pack)
	_button(line, "Aprine %d" % PACKS, _many_packs)
	_button(line, "Copia sulle fasi dopo", _copy_on)
	report = RichTextLabel.new()
	report.bbcode_enabled = true
	report.fit_content = Style.touch()
	report.custom_minimum_size.y = 220
	report.size_flags_vertical = Control.SIZE_EXPAND_FILL
	report.mouse_filter = Control.MOUSE_FILTER_PASS
	for k in ["normal_font_size", "bold_font_size"]:
		report.add_theme_font_size_override(k, int(Style.px(19, 27)))
	report.text = "Le carte singole si cambiano nella linguetta \"Carte\", anche solo per questa fase."
	col.add_child(report)


func _shares(n: int) -> String:
	var o := Story.odds(n)
	var free := maxi(0, Story.PACK_SIZE - o.sure_common - o.sure_uncommon - o.sure_secret)
	var total := 0.0
	for r in Story.SURPRISE:
		total += o[r]
	if free == 0:
		return "Nessuna carta a sorpresa: le cinque sono tutte sicure."
	if total == 0.0:
		return "Carte a sorpresa: %d, tutte Comuni perché i pesi sono a zero." % free
	return "Carte a sorpresa: %d. Probabilità: %s" % [free, ", ".join(Story.SURPRISE.keys().map(func(r): return "%s %s%%" % [r, String.num(o[r] * 100.0 / total, 1)]))]


## Le carte che si hanno gia' cambiano le probabilita': qui si parte dal mazzo iniziale.
func _trial() -> Story:
	var s := Story.new()
	s.step = state.phase
	return s


func _one_pack() -> void:
	var cover := ColorRect.new()
	cover.color = Color(0.01, 0.01, 0.04, 0.9)
	cover.size = Style.SIZE
	Style.cover(cover)
	add_child(cover)
	var ids := _trial().new_pack(_start_cards())
	for i in ids.size():
		var v := CardView.new(330)
		v.show_face(ids[i])
		v.outline(Style.BY_COLOUR[DB.cards()[ids[i]].colore], 4)
		v.place(Vector2(230 + i * 365, 480), 1.0)
		v.clicked.connect(func(): Inspector.open(cover, ids[i]))
		cover.add_child(v)
		var l := Style.label(Story.rarity(ids[i]), int(Style.px(26, 32)), Style.GOLD)
		l.position = Vector2(230 + i * 365 - 165, 740)
		l.size = Vector2(330, 40)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		cover.add_child(l)
	var line := HBoxContainer.new()
	line.position = Vector2(560, 860)
	line.size = Vector2(800, 100)
	line.add_theme_constant_override("separation", 20)
	cover.add_child(line)
	_button(line, "Un'altra", func():
		cover.hide()
		cover.queue_free()
		_one_pack())
	_button(line, "Chiudi", func():
		cover.hide()
		cover.queue_free())


func _start_cards() -> Dictionary:
	var have := {}
	for id in Story.data().start:
		have[id] = have.get(id, 0) + 1
	return have


func _many_packs() -> void:
	var s := _trial()
	var have := _start_cards()
	var by := {}
	var each := {}
	var last := Time.get_ticks_msec()
	var where := report
	for i in PACKS:
		for id in s.new_pack(have):
			by[Story.rarity(id)] = by.get(Story.rarity(id), 0) + 1
			each[id] = each.get(id, 0) + 1
		if Time.get_ticks_msec() - last > 30:   # lascia respirare lo schermo
			where.text = "Bustine aperte: %d..." % i
			await get_tree().process_frame
			if not is_instance_valid(where) or where.is_queued_for_deletion():
				return
			last = Time.get_ticks_msec()
	var order: Array = each.keys()
	order.sort_custom(func(a, b): return each[a] > each[b])
	var line := func(id): return "%s (%s)" % [DB.cards()[id].nome, _every(each[id] / float(PACKS))]
	where.text = "[b]%d bustine aperte.[/b] %s\n[b]Più frequenti:[/b] %s\n[b]Più rare:[/b] %s" % [PACKS,
		", ".join(Story.SURPRISE.keys().map(func(r): return "%s %s" % [r, String.num(by.get(r, 0) / float(PACKS), 2)])) + " a bustina.",
		", ".join(order.slice(0, 6).map(line)), ", ".join(order.slice(-6).map(line))]


static func _every(p: float) -> String:
	return "mai" if p <= 0.0 else ("1 bustina su %d" % maxi(1, roundi(1.0 / p)))


## Porta i numeri e le carte di questa fase su tutte le successive.
func _copy_on() -> void:
	var n: int = state.phase
	if not await Inspector.confirm(self, "Copio questi numeri su tutte le fasi dopo questa?", "Copia", "Annulla"):
		return
	var o := Story.odds(n)
	var special: Dictionary = Story.tuning.cards.get(str(n), {})
	for k in range(n + 1, Story.stages().size()):
		var usual := Story.normal_odds(k)
		for x in Story.PHASE_NUMBERS:
			_edit("phases", str(k), x[0], o[x[0]], usual[x[0]])
		state.draft.cards.erase(str(k))
		for id in special:
			_edit("cards", str(k), id, special[id], null)
	_open(1)
	_tell("Copiato sulle fasi dopo.")


# ---------------------------------------------------------------- carte

func _cards() -> void:
	var col := _box(body, Rect2(60, 120, 1800, Style.px(800, 780)))
	var scopes: Array = ["In tutte le fasi"] + range(Story.stages().size()).map(func(n): return "Solo: " + _phase_name(n))
	_pick(col, "Quanto spesso esce ogni carta rispetto al normale (100%). A 0 non esce.", scopes, state.scope + 1, func(i):
		state.scope = i - 1
		_fill())
	var find := LineEdit.new()
	find.placeholder_text = "Cerca per nome, colore o rarità (es. rara, blu, judas)"
	find.custom_minimum_size.y = Style.px(48, 78)
	find.text = search
	find.text_changed.connect(func(t):
		search = t
		_fill())
	col.add_child(find)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	col.add_child(scroll)
	rows = VBoxContainer.new()
	rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rows.add_theme_constant_override("separation", int(Style.px(5, 10)))
	scroll.add_child(rows)
	_fill()


func _fill() -> void:
	for c in rows.get_children():
		c.hide()
		c.queue_free()
	var key := "all" if state.scope < 0 else str(state.scope)
	var words := {}
	for i in 101:
		words[i] = "Mai" if i == 0 else "%d%%" % (i * 10)
	var ids: Array = DB.cards().keys().filter(func(id): return not id.ends_with("VOID") and not id in Story.BANNED and _matches(id))
	ids.sort_custom(func(a, b): return DB.cards()[a].nome < DB.cards()[b].nome)
	for id in ids:
		var c: Dictionary = DB.cards()[id]
		var tuned: Dictionary = Story.tuning.get("cards", {})
		# In una fase sola, "normale" e' cio' che vale per tutte le fasi.
		var usual: int = Story.normal_chance(id) if key == "all" else tuned.get("all", {}).get(id, Story.normal_chance(id, state.scope))
		var st := Stepper.new()
		st.setup(tuned.get(key, {}).get(id, usual) / 10, 0, 100, words)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 16)
		var name := Button.new()
		name.text = c.nome
		name.flat = true
		name.alignment = HORIZONTAL_ALIGNMENT_LEFT
		name.clip_text = true
		name.mouse_filter = Control.MOUSE_FILTER_PASS
		name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		name.add_theme_color_override("font_color", Style.BY_COLOUR[c.colore].lightened(0.25))
		name.pressed.connect(func(): Inspector.open(self, id))
		var kind := Label.new()
		kind.text = Story.rarity(id)
		kind.custom_minimum_size.x = Style.px(170, 230)
		var often := Label.new()
		often.custom_minimum_size.x = Style.px(330, 420)
		var paint := func():
			often.text = _often(id)
			var now: int = Story.tuning.get("cards", {}).get(key, {}).get(id, usual)
			kind.add_theme_color_override("font_color", Color.WHITE if now == usual else Style.GOLD)
			often.add_theme_color_override("font_color", Color(1, 1, 1, 0.7) if now == usual else Style.GOLD)
		paint.call()
		st.changed.connect(func(v):
			_edit("cards", key, id, v * 10, usual)
			paint.call())
		for x in [name, kind, often, st]:
			row.add_child(x)
		rows.add_child(row)
		steppers[id] = st


func _matches(id: String) -> bool:
	var c: Dictionary = DB.cards()[id]
	var colour: String = {"BLUE": "blu", "RED": "rosso rossa", "GREEN": "verde", "WHITE": "bianco bianca", "PURPLE": "viola", "BLACK": "nero nera"}[c.colore]
	var all := ("%s %s %s" % [c.nome, colour, Story.rarity(id)]).to_lower()
	return Array(search.to_lower().split(" ", false)).all(func(w): return all.contains(w))


## Stima: quante bustine servono in media per vederla, nella fase scelta o in quelle estreme.
func _often(id: String) -> String:
	if state.scope >= 0:
		return _every(_share(id, state.scope))
	var a := _every(_share(id, 0))
	var b := _every(_share(id, 20))
	return a if a == b else "%s → %s" % [a.trim_prefix("1 bustina "), b.trim_prefix("1 bustina ")]


func _share(id: String, n: int) -> float:
	var r := Story.rarity(id)
	var o := Story.odds(n)
	var weights := Story.pool(r, n)
	var total := 0.0
	for w in weights.values():
		total += w
	var sum := 0.0
	for k in Story.SURPRISE:
		sum += o[k]
	var secret := mini(o.sure_secret, Story.PACK_SIZE)
	var common := mini(o.sure_common, Story.PACK_SIZE - secret)
	var uncommon := mini(o.sure_uncommon, Story.PACK_SIZE - secret - common)
	var slots: float = (Story.PACK_SIZE - secret - common - uncommon) * (o[r] / sum if sum > 0.0 else float(r == "Comune"))
	slots += {"Comune": common, "Non Comune": uncommon, "Segreta": secret}.get(r, 0)
	return slots * weights[id] / total if total > 0.0 else 0.0
