## Menu principale e passaggio tra le schermate.
extends Control

const DB := preload("res://core/card_db.gd")
const Style := preload("res://ui/style.gd")
const Audio := preload("res://ui/audio.gd")
const CardView := preload("res://ui/card_view.gd")
const Fx := preload("res://ui/fx.gd")
const DuelScreen := preload("res://ui/duel_screen.gd")
const DeckEditor := preload("res://ui/deck_editor.gd")
const Gallery := preload("res://ui/gallery.gd")
const Inspector := preload("res://ui/inspector.gd")
const Online := preload("res://ui/online.gd")
const Expert := preload("res://ui/expert.gd")
const FreeDuel := preload("res://ui/free_duel.gd")
const Options := preload("res://ui/options.gd")
const Rules := preload("res://ui/rules.gd")
const Tutorial := preload("res://ui/tutorial.gd")
const Admin := preload("res://ui/admin.gd")
const Tuning := preload("res://net/tuning.gd")
const StoryScreen := preload("res://ui/story.gd")
const Settings := preload("res://ui/settings.gd")
const Updater := preload("res://ui/updater.gd")
const Intro := preload("res://ui/intro.gd")
const Net := preload("res://net/client.gd")
const Account := preload("res://net/account.gd")
const StorySync := preload("res://net/story_sync.gd")
const DeckSync := preload("res://net/deck_sync.gd")
const Pulse := preload("res://net/pulse.gd")
const AccountScreen := preload("res://ui/account.gd")
const PlayerCard := preload("res://ui/player_card.gd")
const Prize := preload("res://ui/prize.gd")
const Ladder := preload("res://ui/ladder.gd")
const LadderDeck := preload("res://ui/ladder_deck.gd")
const LadderPrep := preload("res://ui/ladder_prep.gd")
const P := preload("res://net/protocol.gd")
static var profile := "user://online.cfg"   # i test usano un altro file

const TUO := preload("res://assets/ui/tuo.png")
const Thinker := preload("res://core/thinker.gd")
const FOES := ["Facile (mosse casuali)", "Normale", "Spietata (pensa in avanti)", "Cheater (vede le tue carte)"]

const Story := preload("res://core/story.gd")
const ACT_DIR := "user://impersona"   # file di passaggio, vedi impersonate()
const GOALS := P.GOALS
const ESCALATE := P.ESCALATE
const TOKENS := P.TOKENS

var screen: Control
var net := Net.new()
var account := Account.new()
var sync := StorySync.new(account)   # la Storia nell'account
var deck_sync := DeckSync.new(account)   # i mazzi nell'account
var deck_list: Array = []            # i mazzi a cui si riferiscono opts.mine e opts.foe: vedi deck_names()
var deck_boxes: Array = []           # le tendine dei mazzi sullo schermo
var nick := ""
var in_lobby := false
var doing := ""             # che partita contro il computer e' aperta, vedi where()
var in_expert := false
var opts := {"mine": 0, "foe": 0, "brain": 1, "goal": 1, "grow": 0, "tokens": 0, "adv": 0, "open": 0, "vis": 0, "pace": 0}
var admin := {}             # pannello amministratore: accesso e modifiche, solo finche' il gioco e' aperto
var free := FreeDuel.clean({})   # regole del Duello Libero
var modes: Array = []       # le modalita' salvate dal giocatore: {name, rules}
var climb := {}             # la Scalata, come l'ha mandata il server l'ultima volta
var prizes: Array = []       # premi vinti e non ancora annunciati
var told := {}               # quando e' stato annunciato ognuno
var usual_files: Array = []   # mentre si impersona un giocatore: i file veri dell'amministratore
var badge: CanvasLayer        # la scritta "Torna amministratore"
var climb_wait := 0         # 1: e' appena finito un duello della Scalata, si aspetta il risultato
var expert := {}            # valori della Modalita' esperto
var learned := false              # lezioni del tutorial finite su questo dispositivo
var three := false          # tavolo in 3D
var updater := Updater.new()
var intro: Intro = null       # solo all'avvio
var news: PanelContainer = null   # avviso di versione nuova, solo nel menu
var news_text: Label
var news_btn: Button


func _ready() -> void:
	theme = Style.theme()
	var fresh := not FileAccess.file_exists(profile) and not FileAccess.file_exists(Settings.file)   # mai aperto prima
	Settings.load_all()
	if Style.touch():
		get_window().content_scale_aspect = Window.CONTENT_SCALE_ASPECT_EXPAND
		set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
		get_window().size_changed.connect(_fit)
		_fit()
	if Updater.installing() != "":
		_install()
		return
	add_child(Audio.new())
	net.url = Net.server_url()
	net.started.connect(_start_online)
	net.preparing.connect(_prepare_ladder)
	account.changed.connect(func():
		if not account.inside():
			climb = {}
			climb_subs = {})
	add_child(net)
	add_child(account)
	PlayerCard.ask = account.ask
	account.won.connect(func(keys):
		for k in keys:
			if Prize.Awards.ALL.has(k) and not k in prizes and Time.get_ticks_msec() - told.get(k, -60000) > 20000:
				prizes.append(k))
	var clock := Timer.new()
	clock.wait_time = 0.5
	clock.autostart = true
	clock.timeout.connect(_announce)
	add_child(clock)
	account.returned.connect(_act_over)
	add_child(sync)
	deck_sync.changed.connect(_decks_changed)
	add_child(deck_sync)
	Tuning.start(account)
	add_child(Pulse.new(account, where))
	sync.lost.connect(_story_lost)
	var cfg := ConfigFile.new()
	if cfg.load(profile) == OK:
		nick = str(cfg.get_value("online", "nome", ""))
		three = cfg.get_value("schermo", "3d", false) == true
	learned = cfg.get_value("tutorial", "fatto", false) == true
	expert = Expert.clean(cfg.get_value("esperto", "valori", {}))
	free = FreeDuel.clean(cfg.get_value("libero", "regole", {}))
	modes = FreeDuel.clean_modes(cfg.get_value("libero", "modalita", []))
	updater.changed.connect(_show_news)
	add_child(updater)
	if Intro.wanted(get_tree()):
		intro = Intro.new(_title_at())
	show_menu()
	if intro != null:  # il menu si prepara sotto, nascosto, e la musica parte quando si vede
		screen.hide()
		add_child(intro)
		intro.reveal.connect(func():
			intro = null
			screen.show()
			Audio.music("menu")
			if Admin.asked():
				show_admin()
			elif fresh:
				offer_tutorial())
	updater.check()


## Telefoni: niente bande nere. Il gioco resta 1920x1080 al centro e lo spazio in piu' ai lati e' "Style.margin".
func _fit() -> void:
	var win := Vector2(get_window().size)
	var k := minf(win.x / Style.SIZE.x, win.y / Style.SIZE.y)
	if k <= 0.0:
		return
	Style.margin = ((win / k - Style.SIZE) / 2.0).max(Vector2.ZERO)
	Style.notch = Vector2.ZERO
	if OS.has_feature("android"):
		var safe := Rect2(DisplayServer.get_display_safe_area())
		if safe.size.x > 0.0:
			Style.notch = (Vector2(safe.position.x, win.x - safe.end.x) / k).clamp(Vector2.ZERO, Vector2(200, 200))
	offset_left = Style.margin.x
	offset_top = Style.margin.y
	offset_right = Style.margin.x + Style.SIZE.x
	offset_bottom = Style.margin.y + Style.SIZE.y
	for n in get_tree().get_nodes_in_group("pieno"):
		n.position = Style.full().position
		n.size = Style.full().size
	if screen != null and screen.has_method("fit"):
		screen.fit()


func _title_at() -> Vector2:
	return Vector2(1070, 40) if not Style.touch() else Vector2(600, 14)


## Quattro carte a caso per il menu, una per colore, in ordine sparso.
static func random_fan() -> Array:
	var by := {"BLUE": [], "RED": [], "GREEN": [], "WHITE": []}
	for id in DB.cards():
		if by.has(DB.cards()[id].colore):
			by[DB.cards()[id].colore].append(id)
	var fan := by.values().map(func(ids): return ids.pick_random())
	fan.shuffle()
	return fan


## Siamo la versione nuova, avviata da quella vecchia: ne prendiamo il posto e ripartiamo da li'.
func _install() -> void:
	add_child(Style.bleed(Style.shader_rect("nebula", Style.full())))
	var l := Style.label("Installo la nuova versione...", 60, Color.WHITE, true)
	l.size = Vector2(1920, 1080)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	add_child(l)
	var to := Updater.installing()
	if await Updater.replace(OS.get_executable_path(), to, get_tree()):
		OS.create_process(to, [])
	else:
		l.text = "Non riesco a sostituire la versione vecchia."
		OS.shell_open(updater.page())
		await get_tree().create_timer(5.0).timeout
	get_tree().quit()


## Avviso in alto a sinistra nel menu, quando c'e' una versione nuova.
func _show_news() -> void:
	if news == null or not is_instance_valid(news):
		return
	news.visible = updater.state != ""
	if not news.visible:
		return
	var name: String = updater.found.get("name", "")
	news_btn.disabled = updater.state == "loading"
	match updater.state:
		"found":
			news_text.text = "È pronta la versione %s!\n%s" % [name, updater.found.notes]
			news_btn.text = "Aggiorna"
		"loading":
			news_text.text = "Scarico la versione %s...\nPuoi continuare a giocare." % name
			news_btn.text = "%d%%" % roundi(updater.progress() * 100.0)
		"ready":
			news_text.text = "La versione %s è pronta.\nI tuoi mazzi e le opzioni restano." % name
			news_btn.text = "Installa e riavvia"
		"error":
			news_text.text = "Aggiornamento non riuscito.\n" + updater.problem
			news_btn.text = "Scarica a mano"


func _process(_dt: float) -> void:
	if updater.state == "loading":
		_show_news()


func _build_news(root: Control) -> void:
	var tiny := Style.label("Versione " + str(Updater.current().name), 18, Color(1, 1, 1, 0.5))
	tiny.position = Vector2(24, 1044)
	root.add_child(tiny)
	news = PanelContainer.new()
	news.position = Vector2(60, 40) if not Style.touch() else Vector2(20, 14)
	news.custom_minimum_size.x = Style.px(860, 560)
	news.add_theme_stylebox_override("panel", Style.box(Color(0.04, 0.045, 0.13, 0.96), Style.GOLD, 2, 14, 14))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	news_text = Label.new()
	news_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	news_text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	news_text.add_theme_font_size_override("font_size", 20)
	news_text.max_lines_visible = 4
	row.add_child(news_text)
	news_btn = _button(row, "", updater.act)
	news_btn.custom_minimum_size.x = Style.px(230, 210)
	news_btn.size_flags_horizontal = Control.SIZE_SHRINK_END
	news_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	news.add_child(row)
	root.add_child(news)
	_show_news()


## In basso a destra nel menu: termini, dati e crediti, come i collegamenti di una pagina web.
func _build_links(root: Control) -> void:
	if account.acting():   # li' c'e' gia' il pulsante per tornare amministratore
		return
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", int(Style.px(28, 50)))
	for m in [["Termini di servizio", func(): AccountScreen.launch.call(Account.SITE + "termini.html")],
			["I tuoi dati", func(): AccountScreen.launch.call(Account.SITE + "privacy.html")],
			["Crediti", func(): Options.show_credits(self)]]:
		var l := LinkButton.new()
		l.text = m[0]
		l.underline = LinkButton.UNDERLINE_MODE_ALWAYS
		l.focus_mode = Control.FOCUS_NONE
		l.custom_minimum_size.y = Style.px(30, 74)
		l.add_theme_font_size_override("font_size", int(Style.px(18, 28)))
		l.add_theme_color_override("font_color", Color("8fc7ff", 0.8))
		l.add_theme_color_override("font_hover_color", Color.WHITE)
		l.pressed.connect(func():
			Audio.play("ui_click")
			m[1].call())
		row.add_child(l)
	root.add_child(row)
	row.size = row.get_combined_minimum_size()
	row.position = Vector2(Style.px(1790, 1860) - row.size.x, 1076 - row.size.y)


## Tasto Indietro di Android.
func _notification(what: int) -> void:
	if what != NOTIFICATION_WM_GO_BACK_REQUEST or screen == null:
		return
	for c in screen.get_children() + get_children():
		if c is Options:
			if not c.is_queued_for_deletion():
				c.close()
				return
			continue
		if c is Inspector:
			if c.reading:
				c.close()
			else:
				c.done.emit(false)
			return
	if screen is DuelScreen:
		if not screen.back():
			screen._give_up()
	elif screen is DeckEditor:
		if screen.overlay.visible:
			screen.chosen.emit(2)  # Annulla
		elif not screen.back():
			screen._quit()
	elif in_lobby:
		screen.back()
	elif in_expert:
		show_free()
	else:
		get_tree().quit()


## Un premio nuovo si annuncia appena non disturba: mai in duello, nella Ban Phase, aprendo una bustina o sopra a un'altra finestra.
func _announce() -> void:
	if prizes.is_empty() or intro != null or screen == null or screen is DuelScreen or screen is LadderPrep or screen is Admin or climb_wait > 0:
		return
	if screen.get("shade") != null or screen.get("seek_from") is int and screen.seek_from > 0 or not get_tree().get_nodes_in_group("bustina").is_empty():
		return
	if (get_children() + screen.get_children()).any(func(c): return (c is Inspector or c is Options) and not c.is_queued_for_deletion()):
		return
	var now := prizes
	prizes = []
	for k in now:
		told[k] = Time.get_ticks_msec()
	Prize.show_all(self, now)
	account.ask("news_seen", {"keys": now})


func _swap(to: Control) -> void:
	for c in get_children():
		if c is Prize:
			c.close()   # una partita che comincia ha la precedenza
	in_lobby = false
	in_expert = false
	doing = ""
	if screen is Admin:
		Tuning.apply()   # le modifiche in prova valgono solo dentro il pannello
	if not (to is StoryScreen or (to is DuelScreen and to.story)):
		sync.close()   # uscito dalla Storia: si puo' aprire altrove
	if screen != null:
		screen.queue_free()
	screen = to
	_act_badge()
	to.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(to)
	if Style.touch() and to is ColorRect and to.material != null:  # lo sfondo arriva fino ai bordi
		var back := Style.shader_rect("nebula", Style.full())
		to.material = null
		to.color = Color.TRANSPARENT
		to.add_child(Style.bleed(back), false, Node.INTERNAL_MODE_FRONT)


func show_menu() -> void:
	net.leave()
	deck_sync.check()
	if intro == null:
		Audio.music("menu")
	var root := Style.shader_rect("nebula", Rect2(0, 0, 1920, 1080))
	_swap(root)
	var dust := Fx.particles(Style.VOID, 70, 9.0)
	dust.position = Vector2(960, 1100)
	dust.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	dust.emission_rect_extents = Vector2(1000, 10)
	dust.direction = Vector2.UP
	dust.gravity = Vector2.ZERO
	dust.initial_velocity_min = 50.0
	dust.initial_velocity_max = 150.0
	dust.preprocess = 9.0
	dust.add_to_group("sfondo")  # si spegne dalle Opzioni
	dust.visible = Settings.on("sfondo")
	root.add_child(dust)
	var fan := random_fan()
	for i in (0 if Style.touch() else fan.size()):
		var v := CardView.new(350)
		v.show_face(fan[i])
		v.outline(Style.BY_COLOUR[DB.cards()[fan[i]].colore], 3)
		v.mat.set_shader_parameter("foil", 0.4)
		v.pivot_offset = Vector2(175, 760)
		v.position = Vector2(330, 280)
		v.rotation = deg_to_rad(-24 + i * 16)
		root.add_child(v)
		var sway := v.create_tween().set_loops().set_trans(Tween.TRANS_SINE)
		sway.tween_property(v, "rotation", v.rotation + 0.025, 2.4 + i * 0.3)
		sway.tween_property(v, "rotation", v.rotation - 0.025, 2.4 + i * 0.3)
	var title := Style.label("Treasure Rush", 124, Color.WHITE, true)
	title.add_theme_constant_override("outline_size", 0)
	title.position = _title_at()
	title.material = Style.shader("title")
	title.material.set_shader_parameter("height", 150.0)
	root.add_child(title)
	if intro != null:  # finche' vola quello dell'intro, questo non si vede
		title.hide()
		intro.tree_exited.connect(func():
			if is_instance_valid(title):
				title.show())
	if Style.touch():
		_touch_menu(root)
		_build_news(root)
		_build_links(root)
		return
	var panel := VBoxContainer.new()
	panel.position = Vector2(1070, 205)
	panel.custom_minimum_size.x = 720
	panel.add_theme_constant_override("separation", 14)
	root.add_child(panel)
	_modes_to_play(panel, 102)
	panel.add_child(HSeparator.new())
	var more := _more()
	for i in range(0, more.size(), 2):   # due per riga; se avanza "Esci", sta con l'ultima
		var row: Container = _row(panel) if more.size() - i > 1 else panel.get_child(-1)
		for m in more.slice(i, i + 2):
			var b := _button(row, m[0], m[1])
			b.custom_minimum_size.y = 64
			b.add_theme_font_size_override("font_size", 24)
			_invite(b)
	_build_news(root)
	_build_links(root)


## Cosa si gioca: i pulsanti grandi, in ordine.
func _modes_to_play(where: Control, tall: float) -> void:
	for m in [["Storia", "Una sfida dopo l'altra", show_story],
			["Duello Libero", "Contro il computer, a modo tuo", show_free],
			["Gioca online", "Contro altri giocatori", show_online],
			["Scalata", "Classificata: sali di rank", show_ladder]]:
		if m[0] == "Scalata" and not account.on():
			continue
		var b := _golden(_button(where, m[0], m[2]))
		b.custom_minimum_size.y = tall
		for k in ["normal", "hover", "pressed"]:   # spazio per la scritta sotto
			var box: StyleBoxFlat = b.get_theme_stylebox("hover" if k == "pressed" else k).duplicate()
			box.content_margin_bottom = 44
			b.add_theme_stylebox_override(k, box)
		var hint := Style.label(m[1], int(Style.px(22, 27)), Color(1, 0.94, 0.8, 0.75))
		hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		b.add_child(hint)
		hint.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
		hint.offset_top = -Style.px(46, 62)
		hint.offset_bottom = -Style.px(14, 22)


## Tutto il resto del menu: testo e azione.
func _more() -> Array:
	var out := [["Editor mazzi", func(): _open_editor()], ["Tutte le carte", show_gallery],
		["Gioca il tutorial", start_tutorial], ["Come si gioca", func(): Rules.show_in(self)]]
	if account.on():
		out.append(["Il tuo account" if account.inside() else "Entra o registrati", show_account])
	out.append(["Opzioni", func(): Options.open(self, three, _set_three)])
	if not OS.has_feature("web"):   # nel browser si chiude la scheda
		out.append(["Esci", func(): get_tree().quit()])
	return out


## "Gioca il tutorial" resta illuminato finche' il tutorial non e' stato fatto su questo dispositivo.
func _invite(b: Button) -> void:
	if b.text != "Gioca il tutorial" or learned:
		return
	Style.glow(b)


## I pulsanti piu' importanti del menu.
func _golden(b: Button) -> Button:
	b.add_theme_font_size_override("font_size", 60)
	b.add_theme_color_override("font_color", Color("ffe9b0"))
	b.add_theme_stylebox_override("normal", Style.box(Color(0.25, 0.18, 0.08, 0.95), Style.GOLD, 3, 10, 12))
	b.add_theme_stylebox_override("hover", Style.box(Color(0.42, 0.3, 0.1, 0.98), Color("ffe9b0"), 3, 10, 26))
	return b


func _row(col: Control) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", int(Style.px(10, 24)))
	col.add_child(row)
	return row


## Menu del telefono: poche cose, grandi.
func _touch_menu(root: Control) -> void:
	var col := VBoxContainer.new()
	col.position = Vector2(60, 200)
	col.custom_minimum_size.x = 1800
	col.add_theme_constant_override("separation", 40)
	root.add_child(col)
	_modes_to_play(_row(col), 290)
	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 24)
	grid.add_theme_constant_override("v_separation", 24)
	col.add_child(grid)
	for m in _more():
		var b := _button(grid, m[0], m[1])
		b.custom_minimum_size.y = 150
		b.add_theme_font_size_override("font_size", 38)
		_invite(b)


## Duello Libero: mazzi, avversario, regole e modalita' salvate.
func show_free() -> void:
	var f := FreeDuel.new()
	_swap(f)
	in_lobby = true   # il tasto Indietro chiama back()
	f.setup(self)


func show_expert() -> void:
	var e := Expert.new()
	_swap(e)
	in_expert = true
	e.setup(self)


func start_expert() -> void:
	start_duel(true)


## "expert_": con le regole della Modalita' esperto invece di quelle del Duello Libero.
func start_duel(expert_ := false) -> void:
	var decks := DB.all_decks()
	var names := deck_names()
	for k in [opts.mine, opts.foe]:
		var deck: Array = decks[names[k]]
		var many := DB.over_limit(deck)
		if deck.is_empty() or many != "":
			Inspector.confirm(self, "\"%s\" %s\nSistemalo nell'Editor mazzi." % [names[k],
				"è vuoto." if deck.is_empty() else "ha più di %s." % many], "OK", "")
			return
	var s := DuelScreen.new()
	s.decks = [decks[names[opts.mine]], decks[names[opts.foe]]]
	s.brain = opts.brain
	s.declared = true
	s.rules = Expert.rules_of(expert) if expert_ else free.duplicate()
	if expert_:
		s.debug = expert.debug
		s.seed_number = expert.number if expert.number > 0 else -1
	s.quit_to_menu.connect(show_expert if expert_ else show_free)
	s.rematch.connect(start_duel.bind(expert_))
	_open_table(s, "Esperto" if expert_ else "Duello Libero", "Computer " + Thinker.LEVELS[s.brain])


## Al primissimo avvio, una volta sola.
func offer_tutorial() -> void:
	save_setting("tutorial", "proposto", true)
	if await Inspector.confirm(self, "È la prima volta che giochi?\nCinque minuti di partita guidata e sai tutto.", "Gioca il tutorial", "Non ora"):
		start_tutorial()


func start_tutorial() -> void:
	var s := DuelScreen.new()
	s.guide = Tutorial.new()
	s.decks = [Tutorial.MINE, Tutorial.FOE]
	s.rules = Tutorial.RULES
	s.guide.learned.connect(func():
		learned = true
		save_setting("tutorial", "fatto", true))
	var end := {"winner": -1}
	s.ended.connect(func(w: int): end.winner = w)
	s.quit_to_menu.connect(show_menu)
	s.rematch.connect(func():
		if end.winner == 0:
			show_story()
		else:
			start_tutorial())
	_open_table(s, "Tutorial", "Computer")


## Modalita' Storia: campagne e scala delle sfide stanno in ui/story.gd, qui si apre solo il tavolo.
## "direct": dopo un duello si torna dov'eri, senza passare dalla scelta della campagna.
func show_story(direct := false) -> void:
	Tuning.fetch(account)   # senza aspettare: i valori nuovi valgono dalla prossima bustina o sfida
	var s := StoryScreen.new()
	_swap(s)
	in_lobby = true   # il tasto Indietro chiama back()
	s.direct = direct
	s.setup(self)


## La Storia e' stata aperta su un altro dispositivo mentre si giocava qui.
func _story_lost(label: String) -> void:
	if screen is StoryScreen or (screen is DuelScreen and screen.story):
		var s := StoryScreen.new()
		s.direct = screen is DuelScreen or screen.playing   # "Continua qui" riporta dov'era
		_swap(s)
		in_lobby = true
		s.main = self
		s.show_lost(label)


func start_story_duel(story: StoryScreen.Story) -> void:
	var foe: Dictionary = story.stages()[story.here()]
	var s := DuelScreen.new()
	var game := story.fight()
	var bout := story.bout()
	s.decks = [story.deck, bout.deck]
	s.rules = bout.rules
	s.foe_name = foe.name
	s.story = true
	s.seed_number = int(game.seed)
	s.moves = game.moves
	s.foe_moves = game.foe_moves
	s.theme_song = _story_song(story.here())
	s.dark = story.dark
	s.slips = bout.slips
	s.brain = bout.brain
	s.moved.connect(story.save)
	s.ended.connect(func(winner: int):  # si salva subito, anche se il gioco si chiude durante la festa
		if winner == 0:
			story.win()
		elif winner == 1:
			story.lose()
		else:
			story.draw())
	s.quit_to_menu.connect(show_story.bind(true))
	s.rematch.connect(start_story_duel.bind(story))
	_open_table(s, "Storia Segreta" if story.dark else "Storia", str(foe.name))


func _story_song(n: int) -> String:
	if StoryScreen.Story.is_dark(n):
		return "dark_final" if n == StoryScreen.Story.stages().size() - 1 else ("dark_boss" if StoryScreen.Story.is_boss(n) else "dark_battle")
	return "story_final" if n == 20 else ("story_boss" if StoryScreen.Story.is_boss(n) else ("story_battle_a" if n < 7 else "story_battle_b"))


## Pannello amministratore: ui/admin.gd.
func show_admin() -> void:
	var a := Admin.new()
	_swap(a)
	in_lobby = true
	a.setup(self)


## L'amministratore entra nei panni di un giocatore. Mazzi e Storia finiscono in file a parte, cancellati alla fine:
## sul dispositivo quelli dell'amministratore non si toccano.
func impersonate(key: String, them: Dictionary) -> void:
	usual_files = [DB.user_file, Story.file, StorySync.file]
	_act_clean()
	DirAccess.make_dir_recursive_absolute(ACT_DIR)
	DB.user_file = ACT_DIR + "/mazzi.json"
	Story.file = ACT_DIR + "/storia.json"
	StorySync.file = ACT_DIR + "/storia_account.cfg"
	climb = {}
	climb_subs = {}
	account.act(key, them)
	show_menu()


func _act_clean() -> void:
	for f in DirAccess.get_files_at(ACT_DIR) if DirAccess.dir_exists_absolute(ACT_DIR) else PackedStringArray():
		DirAccess.remove_absolute(ACT_DIR + "/" + f)


## "Torna amministratore".
func stop_acting() -> void:
	show_menu()
	await sync.close()
	if account.acting():
		await account.leave()
		show_admin()


func _act_over() -> void:
	DB.user_file = usual_files[0]
	Story.file = usual_files[1]
	StorySync.file = usual_files[2]
	sync.guest()
	_act_clean()
	climb = {}
	climb_subs = {}
	_act_badge()
	_decks_changed.call_deferred()


## La scritta che ricorda di chi si sta usando l'account. In duello si toglie di mezzo.
func _act_badge() -> void:
	if badge != null:
		badge.queue_free()
		badge = null
	if not account.acting() or screen is DuelScreen or screen is LadderPrep:
		return
	badge = CanvasLayer.new()
	add_child(badge)
	var b := Button.new()
	b.text = "Sei %s. Torna amministratore" % account.known
	b.add_theme_font_size_override("font_size", int(Style.px(20, 28)))
	Style.glow(b, Style.DANGER)
	b.pressed.connect(func():
		b.disabled = true
		Audio.play("ui_click")
		stop_acting())
	badge.add_child(b)
	b.size = b.get_combined_minimum_size()
	b.position = get_viewport_rect().size - b.size - Vector2(12, 8)   # il livello non segue i margini del telefono


## Una sfida della Storia provata dal pannello: non tocca nessun salvataggio.
func start_trial(n: int, deck: Array, bout: Dictionary, peek: bool) -> void:
	var s := DuelScreen.new()
	s.decks = [deck, bout.deck]
	s.rules = bout.rules
	s.slips = bout.slips
	s.brain = bout.brain
	s.foe_name = StoryScreen.Story.stages()[n].name
	s.theme_song = _story_song(n)
	s.dark = StoryScreen.Story.is_dark(n)
	s.debug = peek
	s.quit_to_menu.connect(show_admin)
	s.rematch.connect(start_trial.bind(n, deck, bout, peek))
	_open_table(s)


func _set_three(on: bool) -> void:
	three = on
	save_setting("schermo", "3d", on)


## "mode": che tipo di partita contro il computer e', per lo storico. Vuoto: non si racconta (prove, online).
func _open_table(s: DuelScreen, mode := "", foe := "") -> void:
	if mode != "":
		var t0 := Time.get_ticks_msec()
		s.ended.connect(func(w: int): account.played(mode, foe, w, s.duel.turn, int((Time.get_ticks_msec() - t0) / 1000.0)))
	s.three = three
	s.view_changed.connect(_set_three)
	_swap(s)
	doing = mode


## In che parte del gioco si e', per il pannello amministratore (net/pulse.gd).
func where() -> String:
	if doing != "":
		return doing
	if screen is DuelScreen:   # online: il server di gioco lo sa meglio
		return "Pannello" if screen.net == null else "Stanze online"
	if screen is StoryScreen:
		return "Storia"
	if screen is Ladder or screen is LadderPrep or screen is LadderDeck or screen is Ladder.Forge:
		return "Scalata"
	for x in [[Online, "Stanze online"], [FreeDuel, "Duello Libero"], [Expert, "Esperto"], [Admin, "Pannello"], [DeckEditor, "Mazzi e carte"]]:
		if is_instance_of(screen, x[0]):
			return x[1]
	return "Menu"


## Le regole di una stanza online, tra quelle che il server accetta.
func _rules() -> Dictionary:
	return {"goal": GOALS[opts.goal], "escalate": ESCALATE[opts.grow], "tokens": TOKENS[opts.tokens],
		"advantage": "costo" if opts.adv == 0 else "doppio", "open_slot_hits": opts.open == 0, "pace": P.PACES.keys()[opts.pace]}


## Partite online: elenco, stanze e richieste stanno in ui/online.gd.
func show_online() -> void:
	net.leave()
	if account.on():
		if account.inside() and account.me.is_empty():
			await account.ask("me")
		if not account.inside():
			show_account(show_online, "Per giocare online serve un account: bastano un nome, un'email e una password.")
			return
	var o := Online.new()
	_swap(o)
	in_lobby = true
	o.setup(self)


## La Scalata: serve sempre un account, perche' carte e Token stanno sul server.
func show_ladder(page := "home") -> void:
	net.leave()
	if account.inside() and account.me.is_empty():
		await account.ask("me")
	if not account.inside():
		show_account(show_ladder, "Per giocare la Scalata serve un account: bastano un nome, un'email e una password.")
		return
	Audio.music(Audio.Playlist.or_else("ranked_lobby", "menu"))
	var s := Ladder.new()
	_swap(s)
	in_lobby = true
	s.setup(self, page)


## Una richiesta della Scalata fatta da Officina ed editor. Restituisce lo stato nuovo, o {"error"}.
func _climb_ask(what: String, data: Dictionary) -> Dictionary:
	var r := await account.ask(what, data)
	if r.has("error") or not r.has("pool"):
		return r
	climb = Ladder.clean(r)
	return climb


func open_forge() -> void:
	var f := Ladder.Forge.new()
	f.climb = climb
	f.ask = _climb_ask
	f.closed.connect(func(_n): show_ladder())
	_swap(f)
	Ladder.Awards.sky_behind(f, climb.points)


var climb_subs := {}   # mazzo -> carte entrate al posto delle bannate, finche' non lo si salva o si chiude il gioco

## Apre l'editor su un mazzo della Scalata, o su uno nuovo se il nome e' vuoto.
func edit_ladder(name_: String) -> void:
	var s := climb
	var e := LadderDeck.new()
	e.pool = s.pool
	e.usable = Ladder.usable(s)
	e.first_name = name_ if name_ != "" else DB.free_name("Nuovo mazzo", s.decks.keys())
	e.first_deck = s.decks.get(name_, [])
	if s.get("fixed", {}).has(name_):
		climb_subs[name_] = s.fixed[name_].in + s.fixed[name_].gift
	e.subs = climb_subs.get(name_, [])
	e.taken = s.decks.keys().filter(func(k): return k != name_)
	e.closed.connect(func(_n): show_ladder("decks"))
	e.done.connect(func(new_name: String, cards: Array):
		var decks := {}
		for k in s.decks:   # l'ordine resta quello
			if k == name_:
				decks[new_name] = cards
			else:
				decks[k] = s.decks[k]
		decks[new_name] = cards
		var r := await _climb_ask("ladder_decks", {"decks": decks, "chosen": new_name if s.chosen == name_ else s.chosen})
		if screen != e:
			return
		if r.has("error"):
			e.dirty = true
			e._refresh()
			e._say(r.error, true)
		else:
			climb_subs.erase(name_)   # mazzo rivisto: niente piu' "SUB"
			show_ladder("decks"))
	_swap(e)
	Ladder.Awards.sky_behind(e, climb.points)
	if s.get("fixed", {}).has(name_):   # aprendo il mazzo l'avviso e' letto
		e._say(Ladder.fix_text(s.fixed[name_]))
		s.fixed.erase(name_)
		if not account.acting():
			account.ask("ladder_seen", {"deck": name_})


## Trovato l'avversario: prima si banna e si ritocca il mazzo.
func _prepare_ladder() -> void:
	if screen is LadderPrep:
		return   # ci pensa lei
	Audio.music(Audio.Playlist.or_else("ranked_ban", "deck"))
	var s := LadderPrep.new()
	_swap(s)
	in_lobby = true
	s.setup(self)


func show_account(then := Callable(), why := "") -> void:
	var a := AccountScreen.new()
	_swap(a)
	in_lobby = true   # il tasto Indietro chiama back(), come nella schermata online
	a.setup(self, then, why)


func save_nick(text: String) -> void:
	nick = text
	save_setting("online", "nome", nick)


func save_setting(section: String, key: String, value: Variant) -> void:
	var cfg := ConfigFile.new()
	cfg.load(profile)  # per non perdere le altre voci
	cfg.set_value(section, key, value)
	cfg.save(profile)


func _field(col: Control, text: String, hint: String, longest: int) -> LineEdit:
	var row := HBoxContainer.new()
	var l := Label.new()
	l.text = text
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var e := LineEdit.new()
	e.placeholder_text = hint
	e.max_length = longest
	e.custom_minimum_size = Vector2(Style.px(320, 420), Style.px(44, 72))
	row.add_child(l)
	row.add_child(e)
	col.add_child(row)
	return e


func _start_online(info: Dictionary) -> void:
	var s := DuelScreen.new()
	s.net = net
	s.info = info
	s.quit_to_menu.connect(show_menu if not info.has("ladder") else func():
		climb_wait = 1
		show_ladder())
	_open_table(s)


## Tutte le carte, solo da guardare.
func show_gallery() -> void:
	Audio.music("deck")
	var g := Gallery.new()
	g.closed.connect(func(_n): show_menu())
	_swap(g)


func _open_editor() -> void:
	Audio.music("deck")
	var e := DeckEditor.new()
	e.start_with = deck_names()[opts.mine]
	e.closed.connect(func(last: String):  # il mazzo appena preparato diventa il tuo
		opts.mine = maxi(0, deck_names().find(last))
		show_menu())
	_swap(e)


func _option(col: Control, text: String, key: String, items: Array) -> void:
	_labelled(col, text, _choice(key, items))


func _labelled(col: Control, text: String, box: Control) -> void:
	var row := HBoxContainer.new()
	var l := Label.new()
	l.text = text
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(l)
	row.add_child(box)
	col.add_child(row)


## I nomi dei mazzi, prima quelli del giocatore. Se l'elenco e' cambiato, i mazzi scelti restano gli stessi.
func deck_names() -> Array:
	var now := DB.all_decks().keys()
	if now != deck_list:
		for k in ["mine", "foe"]:
			var i := now.find(deck_list[opts[k]]) if opts[k] < deck_list.size() else -1
			opts[k] = i if i >= 0 else (0 if k == "mine" else DB.user_decks().size())
		deck_list = now
	return now


func _deck_option(col: Control, text: String, key: String) -> void:
	var box := _deck_choice(key)
	_labelled(col, text, box)
	if key == "mine":   # si deve capire subito che e' il mazzo con cui giochi
		box.get_parent().get_child(0).add_theme_color_override("font_color", Style.GOLD)
		box.add_theme_stylebox_override("normal", Style.box(Color(0.25, 0.18, 0.08, 0.95), Style.GOLD, 2, 10))
		Style.glow(box)


## La tendina di un mazzo: prima "I tuoi mazzi", con la linguetta TUO, poi quelli di base.
func _deck_choice(key: String) -> OptionButton:
	var o := OptionButton.new()
	o.custom_minimum_size = Vector2(Style.px(320, 520), Style.px(44, 90))
	o.clip_text = true
	var wide := int(Style.px(46, 72))
	o.add_theme_constant_override("icon_max_width", wide)
	var list := o.get_popup()
	list.add_theme_constant_override("icon_max_width", wide)
	list.add_theme_color_override("font_separator_color", Style.GOLD)
	list.add_theme_font_override("font_separator", Style.BOLD_FONT)
	o.item_selected.connect(func(i): opts[key] = o.get_item_id(i))
	_fill_decks(o, key)
	deck_boxes.append([o, key])
	return o


func _fill_decks(o: OptionButton, key: String) -> void:
	var names := deck_names()
	var mine := DB.user_decks().size()
	o.clear()
	for i in names.size():
		if mine > 0 and i in [0, mine]:
			o.add_separator("I tuoi mazzi" if i == 0 else "Mazzi di base")
		if i < mine:
			o.add_icon_item(TUO, names[i], i)
		else:
			o.add_item(names[i], i)
	o.select(o.get_item_index(opts[key]))


## Dall'account sono arrivati mazzi: si aggiorna quello che e' sullo schermo.
func _decks_changed() -> void:
	deck_boxes = deck_boxes.filter(func(b): return is_instance_valid(b[0]))
	for b in deck_boxes:
		b[0].get_popup().hide()
		_fill_decks(b[0], b[1])
	if screen is DeckEditor and not screen is Gallery:
		var now: Variant = DB.user_decks().get(screen.current)
		if now != null and not screen.dirty and now != screen.deck:
			screen._open(screen.current)   # cambiato altrove mentre era aperto qui, senza modifiche
		else:
			screen._refresh_list()


func _choice(key: String, items: Array) -> OptionButton:
	var o := OptionButton.new()
	o.custom_minimum_size = Vector2(Style.px(320, 520), Style.px(44, 90))
	o.clip_text = true
	for x in items:
		o.add_item(str(x))
	o.select(opts[key])
	o.item_selected.connect(func(i): opts[key] = i)
	return o


func _button(col: Control, text: String, action: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size.y = Style.px(48, 84)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.pressed.connect(func():
		Audio.play("ui_click")
		action.call())
	col.add_child(b)
	return Style.back_glow(b)
