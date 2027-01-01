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
const AccountScreen := preload("res://ui/account.gd")
const P := preload("res://net/protocol.gd")
static var profile := "user://online.cfg"   # i test usano un altro file

const TUO := preload("res://assets/ui/tuo.png")
const Thinker := preload("res://core/thinker.gd")
const FOES := ["Facile (mosse casuali)", "Normale", "Spietata (pensa in avanti)", "Cheater (vede le tue carte)"]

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
var in_expert := false
var opts := {"mine": 0, "foe": 0, "brain": 1, "goal": 1, "grow": 0, "tokens": 0, "adv": 0, "open": 0, "vis": 0}
var admin := {}             # pannello amministratore: accesso e modifiche, solo finche' il gioco e' aperto
var expert := {}            # valori della Modalita' esperto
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
	add_child(net)
	add_child(account)
	add_child(sync)
	deck_sync.changed.connect(_decks_changed)
	add_child(deck_sync)
	Tuning.start(account)
	sync.lost.connect(_story_lost)
	var cfg := ConfigFile.new()
	if cfg.load(profile) == OK:
		nick = str(cfg.get_value("online", "nome", ""))
		three = cfg.get_value("schermo", "3d", false) == true
	expert = Expert.clean(cfg.get_value("esperto", "valori", {}))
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
		show_menu()
	else:
		get_tree().quit()


func _swap(to: Control) -> void:
	in_lobby = false
	in_expert = false
	if screen is Admin:
		Tuning.apply()   # le modifiche in prova valgono solo dentro il pannello
	if not (to is StoryScreen or (to is DuelScreen and to.story)):
		sync.close()   # uscito dalla Storia: si puo' aprire altrove
	if screen != null:
		screen.queue_free()
	screen = to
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
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 10)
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
		return
	var panel := PanelContainer.new()
	panel.position = Vector2(1070, 215)
	panel.custom_minimum_size.x = 720
	var pbox := Style.box(Style.INK, Color(Style.CYAN, 0.5), 2, 14, 14)
	pbox.set_content_margin_all(26)
	panel.add_theme_stylebox_override("panel", pbox)
	panel.add_child(col)
	root.add_child(panel)
	_deck_option(col, "Il tuo mazzo", "mine")
	_deck_option(col, "Mazzo avversario", "foe")
	_option(col, "Avversario", "brain", FOES)
	_rule_options(col)
	_button(col, "Inizia duello", start_duel).custom_minimum_size.y = 64
	var line: Container = col
	if account.on():
		line = _row(col)
	_button(line, "Gioca online", show_online)
	if account.on():
		_button(line, "Il tuo account" if account.inside() else "Entra o registrati", show_account)
	var pair := _row(col)
	_button(pair, "Modalità esperto", show_expert)
	_button(pair, "Editor mazzi", func(): _open_editor())
	_button(pair, "Tutte le carte", show_gallery)
	var last := _row(col)
	_button(last, "Gioca il tutorial", start_tutorial)
	_button(last, "Come si gioca", func(): Rules.show_in(self))
	_button(last, "Opzioni", func(): Options.open(self, three, _set_three))
	if not OS.has_feature("web"):  # nel browser si chiude la scheda
		_button(last, "Esci", func(): get_tree().quit())
	var tale := _golden(_button(root, "Storia", show_story))
	tale.position = Vector2(250, 905)
	tale.size = Vector2(560, 104)
	_build_news(root)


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


## Le regole del duello che si possono cambiare dal menu.
func _rule_options(col: Control) -> void:
	_option(col, "Passi del segnalino per vincere", "goal", GOALS)
	_option(col, "Il passo aumenta di 1", "grow", ["Ogni 10 turni", "Ogni 5 turni", "Mai"])
	_option(col, "Token iniziali", "tokens", TOKENS)
	_option(col, "Vantaggio di colore", "adv", ["Valore + costo", "Valore raddoppiato"])
	_option(col, "Mostro senza avversario di fronte", "open", ["Muove il segnalino", "Non succede nulla"])


## Menu del telefono: poche cose, grandi. Le regole del duello stanno in una finestra a parte.
func _touch_menu(root: Control) -> void:
	var col := VBoxContainer.new()
	col.position = Vector2(60, 190)
	col.custom_minimum_size.x = 1800
	col.add_theme_constant_override("separation", 26)
	root.add_child(col)
	var top := _row(col)
	for b in [_button(top, "Storia", show_story), _button(top, "Inizia duello", start_duel), _button(top, "Gioca online", show_online)]:
		_golden(b).custom_minimum_size.y = 190
	var picks := _row(col)
	for o in [["Il tuo mazzo", "mine"], ["Mazzo avversario", "foe"], ["Avversario", "brain"]]:
		var side := VBoxContainer.new()
		side.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		side.add_child(Style.label(o[0], 32, Style.GOLD))
		var b := _choice(o[1], Thinker.LEVELS) if o[1] == "brain" else _deck_choice(o[1])
		b.custom_minimum_size = Vector2(0, 100)
		b.add_theme_font_size_override("font_size", 36)
		side.add_child(b)
		picks.add_child(side)
	var grid := GridContainer.new()
	grid.columns = 5
	grid.add_theme_constant_override("h_separation", 24)
	grid.add_theme_constant_override("v_separation", 24)
	col.add_child(grid)
	var more := [["Editor mazzi", func(): _open_editor()], ["Tutte le carte", show_gallery], ["Regole del duello", _show_duel_rules]]
	if account.on():
		more.append(["Il tuo account" if account.inside() else "Entra o registrati", show_account])
	more.append_array([["Modalità esperto", show_expert], ["Gioca il tutorial", start_tutorial], ["Come si gioca", func(): Rules.show_in(self)],
		["Opzioni", func(): Options.open(self, three, _set_three)]])
	if not OS.has_feature("web"):
		more.append(["Esci", func(): get_tree().quit()])
	for m in more:
		var b := _button(grid, m[0], m[1])
		b.custom_minimum_size.y = 124
		b.add_theme_font_size_override("font_size", 33)


func _show_duel_rules() -> void:
	var page := Options.new()
	add_child(page)
	var col := page.window("Regole del duello")
	_rule_options(col)
	page._button(col, Button.new(), page.close).text = "Fatto"


func show_expert() -> void:
	var e := Expert.new()
	_swap(e)
	in_expert = true
	e.setup(self)


func start_expert() -> void:
	start_duel(true)


func start_duel(free := false) -> void:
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
	s.rules = Expert.rules_of(expert) if free else _rules()
	if free:
		s.debug = expert.debug
		s.seed_number = expert.number if expert.number > 0 else -1
	s.quit_to_menu.connect(show_expert if free else show_menu)
	s.rematch.connect(start_duel.bind(free))
	_open_table(s)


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
	var end := {"winner": -1}
	s.ended.connect(func(w: int): end.winner = w)
	s.quit_to_menu.connect(show_menu)
	s.rematch.connect(func():
		if end.winner == 0:
			show_story()
		else:
			start_tutorial())
	_open_table(s)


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
	_open_table(s)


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


func _open_table(s: DuelScreen) -> void:
	s.three = three
	s.view_changed.connect(_set_three)
	_swap(s)


func _rules() -> Dictionary:
	return {"goal": GOALS[opts.goal], "escalate": ESCALATE[opts.grow], "tokens": TOKENS[opts.tokens],
		"advantage": "costo" if opts.adv == 0 else "doppio", "open_slot_hits": opts.open == 0}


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
	s.quit_to_menu.connect(show_menu)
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
	_labelled(col, text, _deck_choice(key))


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
	return b
