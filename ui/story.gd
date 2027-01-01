## Modalita' Storia: presentazione, bustine, scelta delle carte, scala delle sfide e finale.
## Le regole e il salvataggio stanno in core/story.gd. Il duello lo apre ui/main.gd.
extends ColorRect

const Story := preload("res://core/story.gd")
const DB := preload("res://core/card_db.gd")
const Style := preload("res://ui/style.gd")
const Audio := preload("res://ui/audio.gd")
const CardView := preload("res://ui/card_view.gd")
const Inspector := preload("res://ui/inspector.gd")
const Awards := preload("res://ui/awards.gd")
const StoryDeck := preload("res://ui/story_deck.gd")
const Fx := preload("res://ui/fx.gd")
const Settings := preload("res://ui/settings.gd")
const Playlist := preload("res://ui/playlist.gd")
const BY_RARITY := {"Comune": Color("c9d3ee"), "Non Comune": Style.CYAN, "Rara": Style.GOLD, "Segreta": Style.PINK}
const NIGHT := Color("a24bff")     # il viola della Storia Segreta
const ORDER := ["BLUE", "RED", "GREEN", "WHITE", "PURPLE", "BLACK"]

var main: Node
var story := Story.new()
var page: Control             # la schermata di adesso
var fx: Fx
var draft: Array = []         # posti scelti tra le carte delle bustine
var passed := false          # carta nera lasciata dov'era
var opening := false         # una bustina si sta aprendo: tenendo premuto va al doppio
var direct := false          # si torna da un duello: si salta la scelta della campagna
var playing := false         # dentro una campagna
var composer: StoryDeck       # l'editor del mazzo, se e' aperto


func _init() -> void:
	material = Style.shader("nebula")
	size = Style.SIZE


func setup(m: Node) -> void:
	main = m
	Story.dark_open = open_to_all()
	if main.sync.on():
		if main.sync.active():
			_begin()
		else:
			_connect_account()
	elif main.sync.offline:   # l'accesso e' scaduto mentre si giocava senza connessione
		_ask_login()
	else:
		main.sync.guest()
		_begin()


## Tenendo premuto lo schermo (o il mouse) la bustina si apre al doppio della velocita': attese, carte ed effetti insieme.
func _process(_delta: float) -> void:
	Engine.time_scale = 2.0 if opening and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) else 1.0


func _exit_tree() -> void:
	Engine.time_scale = 1.0


func _begin() -> void:
	story.restore()
	if direct:
		show_phase()
	else:
		show_campaigns()


## Il pannello amministratore puo' aprire la Storia Segreta su questo dispositivo, per provarla senza aver vinto.
static func open_to_all() -> bool:
	var cfg := ConfigFile.new()
	cfg.load(Settings.file)
	return cfg.get_value("storia", "segreta", false) == true


# ---------------------------------------------------------------- Storia nell'account

## Prende la Storia dell'account. "take": anche se e' aperta altrove, perche' il giocatore ha letto l'avviso.
func _connect_account(take := false) -> void:
	_notice("Storia", "Cerco la tua storia nell'account...", [["Torna al menu", main.show_menu]])
	var r: Dictionary = await main.sync.open(take)
	if not is_inside_tree():   # nel frattempo e' tornato al menu
		main.sync.close()
		return
	if r.has("login"):
		_ask_login()
	elif r.has("newer"):
		_notice("Aggiorna il gioco", "La tua storia è stata salvata da una versione più nuova di Treasure Rush.\nAggiorna il gioco su questo dispositivo per continuarla.", [["Torna al menu", main.show_menu]])
	elif r.has("offline"):
		if main.sync.offline and r.copy:
			_begin()
			return
		var ways: Array = [["Riprova", _connect_account], ["Torna al menu", main.show_menu]]
		if r.copy:
			ways.insert(1, ["Gioca senza connessione", func():
				main.sync.offline = true
				_begin()])
		_notice("Account irraggiungibile", "%s\n\n%s" % [r.offline, "Puoi continuare con la copia di questo dispositivo: i progressi andranno nell'account appena torna la connessione." if r.copy else "La tua storia è salvata nell'account: per aprirla qui la prima volta serve la connessione."], ways)
	elif r.has("busy"):
		_notice("Storia già aperta", "Stai già giocando la Storia su %s.\n\nSe continui qui, lì si interrompe. Riparti dall'ultimo salvataggio." % _where(r.busy),
			[["Continua qui", _connect_account.bind(true)], ["Torna al menu", main.show_menu]])
	elif r.has("guest"):
		_notice("Una storia senza account", "Su questo dispositivo c'è una storia cominciata senza account: %s.\n\nVuoi portarla nell'account di %s?" % [_describe(r.guest), main.account.known],
			[["Portala nell'account", func():
				main.sync.adopt(r.guest)
				_begin()], ["Comincia da capo", _begin], ["Torna al menu", main.show_menu]])
	elif r.has("conflict"):
		_notice("Due storie diverse", "Hai giocato qui senza connessione, e intanto anche su un altro dispositivo.\n\nNell'account: %s.\nQui: %s.\n\nQuale vuoi tenere? L'altra si perde." % [_describe(r.conflict[0]), _describe(r.conflict[1])],
			[["Quella dell'account", func():
				main.sync.keep(r.conflict[0], r.rev)
				_begin()], ["Quella di qui", func():
				main.sync.push(r.conflict[1])
				_begin()], ["Torna al menu", main.show_menu]])
	else:
		_begin()


func _ask_login() -> void:
	main.sync.offline = false
	_notice("Accesso scaduto", "Entra di nuovo nel tuo account per ritrovare la tua storia.",
		[["Entra", func(): main.show_account(main.show_story)], ["Torna al menu", main.show_menu]])


func show_lost(label: String) -> void:
	_notice("Storia aperta altrove", "Hai aperto la Storia su %s, quindi qui si è interrotta.\n\nI progressi sono nel tuo account." % _where(label),
		[["Continua qui", _connect_account.bind(true)], ["Torna al menu", main.show_menu]])


static func _where(label: String) -> String:
	return label if label != "" else "un altro dispositivo"


static func _describe(d: Dictionary) -> String:
	var now: String = d.phase.trim_prefix(Story.MORE)
	var more := "" if d.get("parked", {}).is_empty() else ", più un'altra campagna in corso"
	if now.begins_with(Story.DARK):
		return Story.CAMPAIGNS.segreta + ", " + ("completata" if now.ends_with("end") else "ombra %d%s" % [int(d.step) + 1, " (persa)" if now.ends_with("over") else ""]) + more
	if now in ["intro", "packs", "draft"]:
		return "caccia n. %d, appena cominciata" % maxi(1, int(d.get("tries", 1))) + more
	if now == "end":
		return "caccia n. %d, completata" % int(d.get("tries", 1)) + more
	return "caccia n. %d, sfida %d%s" % [int(d.get("tries", 1)), int(d.step) + 1, " (persa)" if now == "over" else ""] + more


## Un messaggio con i pulsanti, uno sotto l'altro. Il primo e' quello consigliato.
func _notice(title: String, text: String, ways: Array) -> void:
	playing = false
	_new_page(title)
	var l := _text(text, int(Style.px(38, 44)), Rect2(260, 170, 1400, 470))
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	for i in ways.size():
		_button(ways[i][0], Rect2(660, 680 + i * 122, 600, 106), ways[i][1], i == 0 and ways.size() > 1)


# ---------------------------------------------------------------- scelta della campagna

func show_campaigns() -> void:
	playing = false
	_new_page("Scegli la campagna")
	var names: Array = Story.CAMPAIGNS.keys()
	var wide := 560.0
	var gap := 80.0
	var x := (Style.SIZE.x - names.size() * wide - (names.size() - 1) * gap) / 2.0
	for k in names:
		_campaign(k, Rect2(x, 160, wide, 770))
		x += wide + gap
	_button("Torna al menu", Rect2(60, 965, 340, 84), main.show_menu)


## Il riquadro di una campagna: tutto cliccabile. Finche' non si puo' giocare non dice nemmeno come si chiama.
func _campaign(key: String, r: Rect2) -> void:
	var free := story.can_play(key)
	var below := key == "segreta"
	var tint: Color = NIGHT.lightened(0.2) if below else Style.GOLD
	var b := _button("", r, func():
		if story.select(key):
			show_phase())
	b.name = "Campagna_" + key
	b.disabled = not free
	for s in ["normal", "hover", "pressed", "disabled", "focus"]:
		var on: bool = s in ["hover", "pressed"]
		b.add_theme_stylebox_override(s, Style.box(Style.INK, Color(tint, (1.0 if on else 0.55) if free else 0.18), 4 if on else 2, 18, 14))
	var inside := func(n: Control, at: Vector2) -> void:
		n.mouse_filter = Control.MOUSE_FILTER_IGNORE
		n.position = at
		b.add_child(n)
	var line := func(t: String, px: int, y: float, h: float, c: Color, title := false) -> void:
		var l := Style.label(t, px, c, title)
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.size = Vector2(r.size.x - 40, h)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		inside.call(l, Vector2(20, y))
	if not free:
		var black := Panel.new()
		black.add_theme_stylebox_override("panel", Style.box(Color.BLACK, Color(NIGHT, 0.3), 3, 14, 0))
		black.size = Vector2(300, 437)
		inside.call(black, Vector2((r.size.x - 300) / 2.0, 40))
		line.call("?", 200, 130, 250, Color(NIGHT, 0.55), true)
		line.call("???", 58, 500, 80, Color(1, 1, 1, 0.6), true)
		line.call("Qualcosa che non si trova alla luce.", int(Style.px(28, 34)), 600, 100, Color(1, 1, 1, 0.5))
		return
	var total := Story.stages().size() - Story.main_count() if below else Story.main_count()
	var best := story.dark_best if below else story.best
	var v := CardView.new(300)
	# L'avversario piu' lontano che si e' gia' incontrato
	v.show_face(Story.stages()[(Story.main_count() if below else 0) + mini(best, total - 1)].face)
	v.outline(tint, 4)
	inside.call(v, Vector2((r.size.x - 300) / 2.0, 40))
	if best >= total:
		inside.call(Awards.star("dark" if below else "story", 150), Vector2(r.size.x / 2.0 + 75, 10))
	line.call(Story.CAMPAIGNS[key], 50, 496, 80, Color.WHITE, true)
	line.call(_progress(story.peek(key)), int(Style.px(32, 38)), 590, 60, tint)
	line.call("Record: %d %s su %d" % [best, "ombre" if below else "sfide", total], int(Style.px(26, 32)), 664, 50, Color(1, 1, 1, 0.75))


## A che punto e' una campagna, in due parole.
static func _progress(run: Dictionary) -> String:
	if run.is_empty():
		return "Da cominciare"
	var now: String = run.phase
	var below := now.begins_with(Story.DARK)
	now = now.trim_prefix(Story.DARK)
	match now:
		"packs", "draft":
			return "Scelta delle carte"
		"over":
			return "Persa: si ricomincia"
		"end":
			return "Completata"
	return "%s %d di %d%s" % ["Ombra" if below else "Sfida", int(run.step) + 1, Story.stages().size() - Story.main_count() if below else Story.main_count(),
		"" if run.duel.is_empty() else ", in pausa"]


func show_phase() -> void:
	playing = true
	if story.phase in ["packs", "reward"] and story.opened >= story.packs.size():
		story.packs_done()   # il gioco si era chiuso dopo l'ultima bustina
	match story.phase:
		"intro" when story.dark:
			_tale(Story.CAMPAIGNS.segreta, Story.tale("dark_intro"), "Apri le bustine", func():
				story.begin()
				show_phase(), "story_intro", story.dark_tries > 0)
		"intro":
			_tale("La caccia comincia", Story.tale("intro"), "Apri le bustine", func():
				story.begin()
				show_phase(), "story_intro", story.tries > 0)
		"packs", "reward":
			_show_pack()
		"draft":
			draft = []
			if story.dark or passed or not story.dark_unlocked():
				_show_draft()
			else:
				_show_black_card()
		"ladder":
			_show_ladder()
		"over":
			_show_over()
		"end":
			if story.dark:
				_tale("Sotto il trono", Story.tale("dark_ending"), "Fine", _show_end, "story_ending", true)
			else:
				_tale("Il tesoro", Story.tale("ending"), "Fine", _show_end, "story_ending", true)


## Tasto Indietro di Android.
func back() -> void:
	if composer != null:
		for c in composer.get_children():
			if c is Inspector:
				c.close()
				return
		if composer.overlay.visible:
			composer.chosen.emit(2)   # Annulla
		elif not composer.back():
			composer._quit()
	elif playing:
		show_campaigns()
	else:
		main.show_menu()


## Lo schermo del telefono ha cambiato misura: l'editor si riadatta.
func fit() -> void:
	if composer != null:
		composer.fit()


# ---------------------------------------------------------------- pezzi comuni

func _new_page(title: String, music := "story_map") -> void:
	var below := story.dark and playing
	if below:   # la Storia Segreta ha le sue canzoni
		music = music.replace("story_", "dark_")
	Audio.music(Playlist.or_else(music, "menu"))
	_night(1.0 if below else 0.0)
	composer = null
	opening = false
	if page != null:   # mai free(): puo' contenere il pulsante appena premuto
		page.hide()
		page.queue_free()
	page = Control.new()
	page.size = Style.SIZE
	page.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(page)
	var l := _text(title, 72, Rect2(0, 14, 1920, 96), Color.WHITE, true)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	fx = Fx.new()
	page.add_child(fx)
	page.modulate.a = 0.0
	page.create_tween().tween_property(page, "modulate:a", 1.0, 0.25)


## Quanto e' scuro lo sfondo. Sui telefoni lo disegna un nodo a parte, messo da ui/main.gd.
func _night(to: float, time := 1.5) -> void:
	var sky: ShaderMaterial = material if material != null else get_child(0, true).material
	var from: Variant = sky.get_shader_parameter("dark")
	if from == null:
		from = 0.0
	if from != to:
		create_tween().tween_method(func(x: float): sky.set_shader_parameter("dark", x), from, to, time)


func _text(t: String, px: int, r: Rect2, c := Color.WHITE, title := false) -> Label:
	var l := Style.label(t, px, c, title)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.position = r.position
	l.size = r.size
	page.add_child(l)
	return l


## Un testo che l'amministratore puo' allungare: se non ci sta si rimpicciolisce.
func _words(t: String, px: int, r: Rect2, c := Color.WHITE) -> Label:
	var l := _text(t, px, r, c)
	while px > 14 and l.get_theme_font("font").get_multiline_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, r.size.x, px).y + l.get_theme_constant("line_spacing") * l.get_line_count() > r.size.y:
		px -= 1
		l.add_theme_font_size_override("font_size", px)
	l.size = r.size
	return l


func _button(t: String, r: Rect2, action: Callable, golden := false) -> Button:
	var b := Button.new()
	b.text = t
	b.position = r.position
	b.size = r.size
	b.add_theme_font_size_override("font_size", int(Style.px(28, 36)))
	if golden:
		main._golden(b)
		b.add_theme_font_size_override("font_size", 44)
	b.pressed.connect(func():
		Audio.play("ui_click")
		action.call())
	page.add_child(b)
	return b if golden else Style.back_glow(b)


func _card(id: String, width: float) -> CardView:
	var v := CardView.new(width)
	v.small = width < 260
	v.holdable = true
	v.show_face(id)
	v.outline(Style.BY_COLOUR[DB.cards()[id].colore], 2)
	v.inspected.connect(func(): Inspector.zoom(self, id, v))
	return v


static func _before(a: String, b: String) -> bool:
	var x: Dictionary = DB.cards()[a]
	var y: Dictionary = DB.cards()[b]
	if x.colore != y.colore:
		return ORDER.find(x.colore) < ORDER.find(y.colore)
	return x.costo < y.costo if x.costo != y.costo else a < b


# ---------------------------------------------------------------- racconto

## "skip": si puo' saltare. La presentazione solo se e' gia' stata vista in una caccia di prima.
func _tale(title: String, lines: Array, last: String, then: Callable, music: String, skip: bool, at := 0) -> void:
	_new_page(title, music)
	var l := _words(lines[at], int(Style.px(46, 54)), Rect2(260, 220, 1400, 560))
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.modulate.a = 0.0
	l.create_tween().tween_property(l, "modulate:a", 1.0, 1.4).set_trans(Tween.TRANS_SINE)
	var ends: bool = at == lines.size() - 1
	_button(last if ends else "Avanti", Rect2(710, 850, 500, 110), func():
		if ends:
			then.call()
		else:
			_tale(title, lines, last, then, music, skip, at + 1), true)
	if skip and not ends:
		_button("Salta", Rect2(1640, 980, 220, 72), then)
	_button("Menu", Rect2(60, 980, 220, 72), main.show_menu)


# ---------------------------------------------------------------- la carta nera

## Dopo le bustine, nella caccia che segue una vittoria: una carta tutta nera. Chi la tocca entra nella Storia Segreta,
## chi la lascia gioca la Storia normale. In ogni caso per rivederla bisogna vincere di nuovo.
func _show_black_card() -> void:
	_new_page("", "story_packs")
	_night(0.7, 3.0)
	var here := page
	var l := _text("Le bustine sono finite.\nSul tavolo, però, è rimasta una carta.", int(Style.px(36, 42)), Rect2(260, 70, 1400, 120), Color("cbbfe0"))
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var middle := Vector2(960, 530)
	var table := Control.new()
	table.mouse_filter = Control.MOUSE_FILTER_IGNORE
	page.add_child(table)
	_aura(middle, NIGHT, 0.0, table)
	var card := Button.new()
	card.name = "CartaNera"
	for k in ["normal", "hover", "pressed", "disabled", "focus"]:
		var box := StyleBoxFlat.new()
		box.bg_color = Color.BLACK
		box.set_corner_radius_all(18)
		box.set_border_width_all(3)
		box.border_color = Color(NIGHT, 0.75 if k in ["hover", "pressed"] else 0.16)
		card.add_theme_stylebox_override(k, box)
	card.size = Vector2(400, 583)
	card.pivot_offset = card.size / 2.0
	card.position = middle - card.size / 2.0
	page.add_child(card)
	var float_ := card.create_tween().set_loops().set_trans(Tween.TRANS_SINE)
	float_.tween_property(card, "position:y", card.position.y - 10.0, 1.8)
	float_.tween_property(card, "position:y", card.position.y + 10.0, 1.8)
	var leave := _button("Lasciala dov'è", Rect2(760, 930, 400, 90), func():
		if await Inspector.confirm(self, "Lasci la carta sul tavolo e giochi la Storia normale?\nPer rivederla dovrai vincerla di nuovo.", "Lasciala", "Annulla") and here == page and not card.disabled:
			passed = true
			story.skip_dark()
			show_phase())
	card.pressed.connect(func():
		card.disabled = true
		leave.hide()
		l.hide()
		_night(1.0, 1.6)
		Audio.play("attack_cosmic_charge")
		fx.gather(middle, NIGHT, 130, 460.0, 1.6)
		fx.cosmic(middle, 3.2)
		card.create_tween().tween_property(card, "scale", Vector2.ONE * 1.18, 1.6).set_trans(Tween.TRANS_SINE)
		await _pause(1.76)
		if not is_instance_valid(here) or here != page or not story.enter_dark():
			return
		Audio.play("attack_cosmic")
		_tale(Story.CAMPAIGNS.segreta, Story.tale("dark_intro"), "Scegli le carte", show_phase, "story_intro", story.dark_tries > 1))


# ---------------------------------------------------------------- bustine

func _show_pack() -> void:
	var first := story.phase == "packs"
	_new_page("Bustina %d di %d" % [story.opened + 1, story.packs.size()] if first else ("Un dono dal buio" if story.dark and story.step == 0 else "Il tuo premio"), "story_packs")
	var note := _text("Tocca la bustina per aprirla" if Style.touch() else "Clicca la bustina per aprirla", 32, Rect2(0, 900, 1920, 60), Style.GOLD)
	note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if not first:
		var gift: bool = story.dark and story.step == 0
		_words(Story.tale("dark_gift")[0] if gift else story.stages()[story.here() - 1].after, int(Style.px(30, 34)), Rect2(260, 118, 1400, 130), Color("dfe8ff")).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var pack := CardView.new(400)
	var tint: Color = NIGHT if story.dark else Style.GOLD
	pack.show_back(tint)
	pack.outline(tint, 5)
	pack.position = Vector2(760, 285)
	page.add_child(pack)
	var name := Style.label("5 carte", 54, Color("dcc4ff") if story.dark else Color("ffe9b0"), true)
	name.size = Vector2(400, 90)
	name.position = Vector2(0, 470)
	name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pack.body.add_child(name)
	if first:
		_button("Salta le bustine", Rect2(1520, 980, 340, 72), _skip_packs).name = "Salta"
	var float_ := pack.create_tween().set_loops().set_trans(Tween.TRANS_SINE)
	float_.tween_property(pack, "position:y", 273.0, 1.2)
	float_.tween_property(pack, "position:y", 297.0, 1.2)
	pack.clicked.connect(func():
		if not pack.visible:
			return
		pack.hide()
		note.hide()
		_open_pack(first), CONNECT_ONE_SHOT)


## Apre in un colpo solo le bustine iniziali rimaste: le carte si vedono tutte nella pagina della scelta.
func _skip_packs() -> void:
	while not story.open_pack().is_empty():
		pass
	story.packs_done()
	show_phase()


func _open_pack(first: bool) -> void:
	opening = true
	var hint := _text("Tieni premuto per andare più veloce", int(Style.px(28, 34)), Rect2(360, 920, 1200, 50), Color("dfe8ff"))
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var had := story.owned.duplicate()
	var ids := story.open_pack()
	var here := page
	var table := Control.new()    # tutto cio' che trema
	table.mouse_filter = Control.MOUSE_FILTER_IGNORE
	here.add_child(table)
	fx.shaken = [table]
	# La luce che esce dalla bustina ha il colore della carta piu' rara: chi guarda bene lo capisce prima
	var top := 0
	for id in ids:
		top = maxi(top, BY_RARITY.keys().find(Story.rarity(id)))
	var light: Color = BY_RARITY.values()[top]
	var middle := Vector2(960, 580)
	Audio.play("card_draw")
	fx.impact(middle, light, 900.0 + top * 200.0)
	fx.burst(middle, light, 70 + top * 40, 700.0)
	fx.shockwave(middle, 0.015 + top * 0.01)
	fx.shake = 3.0 + top * 4.0
	var views: Array = []
	for i in ids.size():
		var v := _card(ids[i], 340)
		v.show_back(NIGHT if story.dark else Style.GOLD)
		v.outline(Color.TRANSPARENT)
		v.mouse_filter = Control.MOUSE_FILTER_IGNORE   # si leggono alla fine: adesso tenere premuto accelera
		v.place(middle, 0.6)
		v.go(Vector2(222 + i * 369, 550), 1.0, 0.45)
		v.clicked.connect(func():
			if v.face:
				Inspector.zoom(self, ids[i], v))
		table.add_child(v)
		views.append(v)
	await _pause(0.6)
	for i in ids.size():
		if not is_instance_valid(here) or here != page:
			return
		var r := Story.rarity(ids[i])
		await _reveal(views[i], ids[i], r, table)
		if not is_instance_valid(here) or here != page:
			return
		var l := _text(r + ("" if had.get(ids[i], 0) > 0 else "  ·  NUOVA"), 28, Rect2(52 + i * 369, 822, 340, 44), BY_RARITY[r])
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		had[ids[i]] = 1
		await _pause(0.3)
	if not is_instance_valid(here) or here != page:
		return
	opening = false
	hint.hide()
	for v in views:
		v.mouse_filter = Control.MOUSE_FILTER_STOP
	var more := story.opened < story.packs.size()
	if first and not more:
		page.find_child("Salta", false, false).hide()
	_button("Prossima bustina" if more else ("Scegli le carte" if first else "Continua"), Rect2(710, 910, 500, 110), func():
		if not more:
			story.packs_done()
		show_phase(), true)


func _pause(time: float) -> void:
	await get_tree().create_timer(time).timeout


## Scopre una carta. Piu' e' rara, piu' lo spettacolo e' grande.
func _reveal(v: CardView, id: String, r: String, table: Control) -> void:
	var c: Color = BY_RARITY[r]
	var here := page
	var at := v.goal_pos + v.size / 2.0
	match r:
		"Comune":
			v.flip_to(id, 0.3)
			v.outline(c, 3)
			Audio.play("card_flip")
			await _pause(0.14)
			if here != page:
				return
			fx.impact(at, Color(c, 0.6), 420.0)
		"Non Comune":
			fx.gather(at, c, 30, 240.0, 0.3)
			await _pause(0.3)
			if here != page:
				return
			v.flip_to(id, 0.32)
			v.outline(c, 4)
			Audio.play("advantage", "card_flip")
			await _pause(0.15)
			if here != page:
				return
			v.flash(c, 0.5)
			fx.impact(at, c, 720.0)
			fx.burst(at, c, 50, 420.0)
			fx.embers(at + Vector2(0, 200), Vector2(160, 10), c)
		"Rara":
			# Buio, energia che si raccoglie, poi una colonna d'oro dal cielo
			v.z_index = 61
			fx.dim(0.6, 0.3, 1.2)
			Audio.play("attack_charge")
			v.charge(1.12, 0.8)
			fx.gather(at, c, 90, 320.0, 0.85)
			await _pause(0.85)
			if here != page:
				return
			fx.beam(at + Vector2(0, 260), Vector2(at.x, -80), 420.0, c, 0.7, 0.4)
			v.flip_to(id, 0.4)
			v.outline(c, 6)
			Audio.play("attack_medium", "effect")
			await _pause(0.18)
			if here != page:
				return
			_aura(at, c, 0.0, table)
			v.flash(c, 0.8)
			fx.shake = 14.0
			fx.shockwave(at, 0.04)
			fx.impact(at, c, 1100.0)
			fx.burst(at, c, 150, 760.0)
			await _pause(0.8)
			if here != page:
				return
			v.z_index = 0
		"Segreta":
			# Buco nero e supernova: la carta si gira nel mezzo dell'esplosione
			Audio.play("attack_cosmic_charge")
			v.charge(1.18, 1.7)
			fx.gather(at, c, 130, 420.0, 1.6)
			fx.cosmic(at, 3.2)
			await _pause(1.76)
			if here != page:
				return
			v.flip_to(id, 0.4)
			v.outline(c, 7)
			Audio.play("attack_cosmic")
			fx.shake = 26.0
			_aura(at, c, 1.0, table)
			v.flash(Color.WHITE, 1.2)
			for k in 3:
				fx.burst(at, [Style.GOLD, Style.CYAN, Style.PINK][k], 90, 600.0 + k * 200.0)
			await _pause(1.2)
			if here != page:
				return
			fx.banner("Carta Segreta!", c, 1.0)
			await _pause(1.0)


## Luce che resta a girare dietro la carta.
func _aura(at: Vector2, c: Color, rainbow: float, table: Control) -> void:
	var a := Style.shader_rect("aura", Rect2(at - Vector2(480, 480), Vector2(960, 960)))
	a.material.set_shader_parameter("tint", c)
	a.material.set_shader_parameter("rainbow", rainbow)
	table.add_child(a)
	table.move_child(a, 0)
	a.create_tween().tween_method(func(x: float): a.material.set_shader_parameter("power", x), 0.0, 0.9, 0.6)


# ---------------------------------------------------------------- prima scelta

func _show_draft() -> void:
	_new_page("Scegli %d carte" % Story.DRAFT_PICKS, "story_packs")
	var ids := story.draft_cards()
	ids.sort_custom(_before)
	var hint := _text("Si aggiungono alle tue 15 di partenza. Quelle che lasci restano nella collezione. Tieni premuta una carta per leggerla.",
		int(Style.px(24, 28)), Rect2(60, 108, 1800, 44), Color("dfe8ff"))
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var ok := _button("", Rect2(1360, 975, 500, 90), func():
		if story.draft(draft.map(func(i): return ids[i])):
			show_phase(), true)
	var update := func():
		ok.text = "Conferma  %d/%d" % [draft.size(), Story.DRAFT_PICKS]
		ok.disabled = draft.size() != Story.DRAFT_PICKS
	update.call()
	# 25 carte in tre file
	for i in ids.size():
		var v := _card(ids[i], 176)
		v.position = Vector2(70 + (i % 9) * 201, 164 + (i / 9) * 267)
		v.set_meta("n", i)
		v.clicked.connect(func():
			if i in draft:
				draft.erase(i)
			elif draft.size() < Story.DRAFT_PICKS:
				draft.append(i)
			else:
				Audio.play("ui_click")
				return
			Audio.play("card_place", "ui_click")
			var on := i in draft
			v.outline(Style.GOLD if on else Style.BY_COLOUR[DB.cards()[ids[i]].colore], 6 if on else 2)
			v.show_tag("SCELTA" if on else "")
			update.call())
		page.add_child(v)
	_button("Le tue 15 carte", Rect2(60, 975, 400, 90), func(): _show_cards("Le tue 15 carte di partenza", story.deck))
	_button("Menu", Rect2(490, 975, 220, 90), main.show_menu)


## Finestra con un elenco di carte da guardare.
func _show_cards(title: String, ids: Array) -> void:
	var w := ColorRect.new()
	w.color = Color(0.01, 0.01, 0.04, 0.94)
	w.size = Style.SIZE
	w.z_index = 200
	Style.cover(w)
	page.add_child(w)
	var l := Style.label(title, 60, Color.WHITE, true)
	l.position = Vector2(60, 20)
	w.add_child(l)
	var list := ids.duplicate()
	list.sort_custom(_before)
	for i in list.size():
		var v := _card(list[i], 200)
		v.position = Vector2(100 + (i % 8) * 218, 150 + (i / 8) * 310)
		v.clicked.connect(func(): Inspector.zoom(self, list[i], v))
		w.add_child(v)
	var b := _button("Chiudi", Rect2(760, 950, 400, 90), func():
		w.hide()
		w.queue_free())
	b.reparent(w)


# ---------------------------------------------------------------- la scala

func _show_ladder() -> void:
	var n := story.here()
	var all := story.stages()
	var first := n - story.step   # la scala di adesso: da qui, per count() sfide
	var foe: Dictionary = all[n]
	var rules: Dictionary = story.bout().rules   # di un duello in pausa valgono quelle di quando e' cominciato
	if story.dark:
		_new_page("L'ultima ombra" if story.step == story.count() - 1 else "Ombra %d di %d" % [story.step + 1, story.count()])
	else:
		_new_page("Boss finale" if n == story.count() - 1 else ("Boss %d di 6" % (n - story.count() + 7) if story.is_boss(n) else "Sfida %d di %d" % [n + 1, story.count()]))
	# Il cammino: battuti, quello di adesso, ancora coperti
	var veiled: Color = Color("5a4a72") if story.dark else Style.CYAN
	for k in story.count():
		var i := first + k
		var now := i == n
		var v := CardView.new(118 if story.dark else 78)
		v.small = true
		v.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if i <= n:
			v.show_face(all[i].face)
			v.set_look(0.0 if now else 1.0, 1.0 if now else 0.55)
			v.show_tag("" if now else "VINTA")
		else:
			v.show_back(Style.PINK if story.is_boss(i) and not story.dark else (NIGHT if story.is_boss(i) else veiled))
		v.outline(Style.GOLD if now else (Color(NIGHT if story.dark else Style.PINK, 0.7) if story.is_boss(i) else Color(1, 1, 1, 0.2)), 4 if now else 2)
		v.place(Vector2(150 + k * 180, 232) if story.dark else Vector2(60 + k * 90, 236 - k * 2), 1.2 if now else 0.95)
		v.z_index = 1 if now else 0
		page.add_child(v)
	var hot := (NIGHT.lightened(0.25) if story.dark else Style.PINK) if story.is_boss(n) else (Color("b9a6d8") if story.dark else Style.CYAN)
	var panel := Panel.new()
	panel.add_theme_stylebox_override("panel", Style.box(Style.INK, Color(hot, 0.6), 2, 14, 14))
	panel.position = Vector2(60, 350)
	panel.size = Vector2(1270, 690)
	page.add_child(panel)
	var big := _card(foe.face, 420)
	big.position = Vector2(90, 388)
	big.outline(hot, 4)
	if story.dark and not story.is_boss(n):   # ombre di qualcuno gia' incontrato: colori spenti
		big.set_look(0.75, 0.7)
	big.clicked.connect(func(): Inspector.zoom(self, foe.face, big))
	page.add_child(big)
	_words(foe.place, int(Style.px(28, 32)), Rect2(550, 380, 750, 44), hot)
	var name := _text(foe.name, 66, Rect2(550, 420, 750, 90), Color.WHITE, true)
	name.autowrap_mode = TextServer.AUTOWRAP_OFF
	while Style.TITLE_FONT.get_string_size(foe.name, HORIZONTAL_ALIGNMENT_LEFT, -1, name.get_theme_font_size("font_size")).x > 750.0:
		name.add_theme_font_size_override("font_size", name.get_theme_font_size("font_size") - 2)
	_words(foe.before, int(Style.px(32, 36)), Rect2(550, 520, 750, 300), Color("dfe8ff"))
	var grow: int = rules.escalate
	var foe_tokens: int = rules.get("foe_tokens", -1)
	_text("%s   ·   %d passi per vincere\nIl passo %s" % ["%d Token a testa" % rules.tokens if foe_tokens in [-1, rules.tokens] else "%d Token, lui %d" % [rules.tokens, foe_tokens], rules.goal,
		"non cresce" if grow == 0 else ("cresce a ogni turno" if grow == 1 else "cresce ogni %d turni" % grow)], int(Style.px(30, 34)), Rect2(550, 880, 750, 120), Style.GOLD)
	var x := 1370.0
	var paused := not story.duel.is_empty()
	_button("Riprendi" if paused else "Combatti", Rect2(x, 350, 490, 150), func(): main.start_story_duel(story), true).add_theme_font_size_override("font_size", 64)
	_button("Il tuo mazzo", Rect2(x, 530, 490, 100), _show_composer).disabled = paused
	_button("Campagne", Rect2(x, 655, 240, 100), show_campaigns)
	_button("Menu", Rect2(x + 250, 655, 240, 100), main.show_menu)
	_button("Ricomincia la storia", Rect2(x, 780, 490, 100), _restart)
	var total := 0
	for k in story.owned.values():
		total += k
	_text(("%s\nLe tue carte: %d\n" + ("Discesa" if story.dark else "Caccia") + " n. %d   ·   Record: %d vinte\n%s") % ["Duello in pausa: mazzo bloccato" if paused else "Se perdi, ricominci da capo",
		total, story.dark_tries if story.dark else story.tries, story.dark_best if story.dark else story.best, "Salvata nel tuo account" if main.sync.active() else ("Senza connessione: da mandare all'account" if main.sync.offline else "Salvata su questo dispositivo")],
		int(Style.px(26, 28)), Rect2(x, 896, 520, 150), Color(1, 1, 1, 0.75))


func _restart() -> void:
	if await Inspector.confirm(self, "Vuoi ricominciare da capo?\nPerdi le carte trovate e le sfide vinte." + ("\nPer tornare qui dovrai vincere di nuovo la Storia." if story.dark and story.campaign == "forte" and story.phase != "end" else ""), "Ricomincia", "Annulla"):
		_again()


## Una caccia nuova, dalla presentazione: altre bustine, altro mazzo. Il record resta.
func _again() -> void:
	passed = false
	story.restart()
	show_phase()


func _show_over() -> void:
	var foe: Dictionary = story.stages()[story.here()]
	var best := story.dark_best if story.dark else story.best
	_new_page("Il buio ti rimanda su" if story.dark else "La caccia finisce qui")
	var again := "Nuova discesa" if story.campaign == "segreta" else "Nuova caccia"
	var lost := "%s ti ha fermato all'ombra %d di %d.\n\nTi risvegli nel bosco, con le tasche vuote.\n" + ("" if story.campaign == "segreta" or story.dark_won() else "Per ritrovare la carta nera dovrai vincere di nuovo la Storia.\n") + "Il tuo record: %s."
	var l := _text((lost if story.dark else
		"%s ti ha fermato alla sfida %d di %d.\n\nLe carte tornano nella busta, ma la mappa la ricordi ancora.\nIl tuo record: %s.") % [
		foe.name, story.step + 1, story.count(), "1 sfida vinta" if best == 1 else "%d sfide vinte" % best],
		int(Style.px(42, 48)), Rect2(200, 150, 1520, 420))
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_keep_deck(600.0)
	_button(again, Rect2(460, 880, 480, 110), _again, true)
	_button("Torna al menu", Rect2(980, 880, 480, 110), main.show_menu)


## Il mazzo con cui si e' perso: il codice da copiare, o direttamente tra i propri mazzi per i duelli liberi.
func _keep_deck(y: float) -> void:
	var deck: Array = story.deck.duplicate()
	if deck.is_empty() or DB.over_limit(deck) != "":
		return
	var name_ := "%s %d, %s %d" % (["Discesa", story.dark_tries, "ombra", story.step + 1] if story.dark else ["Caccia", story.tries, "sfida", story.step + 1])
	var code := DB.deck_to_code(name_, deck)
	var top := _text("Il tuo mazzo puoi riusarlo nei duelli liberi. Questo è il suo codice:", int(Style.px(28, 34)), Rect2(200, y, 1520, 50), Style.GOLD)
	var line := _text(code, int(Style.px(18, 22)), Rect2(160, y + 54, 1600, 70), Color("9aa4c8"))
	line.name = "Codice"
	line.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY
	for t in [top, line]:
		t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var copy := _button("Copia il codice", Rect2(460, y + 140, 480, 84), func(): DisplayServer.clipboard_set(code))
	copy.pressed.connect(func(): copy.text = "Copiato")
	var keep := _button("Salva nei miei mazzi", Rect2(980, y + 140, 480, 84), func(): pass)
	keep.pressed.connect(func():
		var mine := DB.user_decks()
		mine[DB.free_name(name_, DB.all_decks().keys())] = deck
		if DB.save_user_decks(mine):
			keep.text = "Salvato"
			keep.disabled = true
		else:
			keep.text = "Non riesco a salvarlo")


# ---------------------------------------------------------------- mazzo

func _show_composer() -> void:
	_new_page("")
	composer = StoryDeck.new()
	composer.story = story
	composer.color = Color.TRANSPARENT
	composer.size = Style.SIZE
	composer.closed.connect(func(_last): _show_ladder())
	page.add_child(composer)
	composer.material = null   # lo sfondo c'e' gia'


# ---------------------------------------------------------------- finale

func _show_end() -> void:
	_new_page("%s: completata" % Story.CAMPAIGNS["segreta" if story.dark else "forte"], "story_ending")
	for i in 5:
		fx.burst(Vector2(400 + i * 280, 420), [NIGHT if story.dark else Style.GOLD, Style.CYAN, Style.VOID][i % 3], 90, 700.0)
	var l := _text("Hai vinto tutti i %d duelli nel buio.\nCi sei riuscito alla discesa n. %d.%s" % [story.count(), story.dark_tries, "" if story.campaign == "segreta" else "\n\nOra la trovi tra le campagne: puoi rigiocarla quando vuoi."] if story.dark else
		"Hai vinto tutti i %d duelli.\nCi sei riuscito alla caccia n. %d.%s" % [story.count(), story.tries, "" if story.dark_won() else "\n\nNella prossima caccia, guarda bene cosa resta sul tavolo dopo le bustine."], 46, Rect2(260, 300, 1400, 300))
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var won := "dark" if story.dark else "story"
	var star := Awards.star(won, 230)
	star.position = Vector2(845, 96)
	page.add_child(star)
	var here: bool = main.account.on() and main.account.inside()
	var prize := _text("Hai conquistato la %s!%s" % [Awards.ALL[won].name, " È nella bacheca del tuo account." if here else " Con un account resta in bacheca e la vedono gli altri giocatori."],
		int(Style.px(28, 32)), Rect2(260, 640, 1400, 60), Style.VOID if story.dark else Style.GOLD)
	prize.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_button("Torna al menu", Rect2(460, 760, 480, 110), main.show_menu, true)
	_button("Ricomincia la storia", Rect2(980, 760, 480, 110), _restart)
