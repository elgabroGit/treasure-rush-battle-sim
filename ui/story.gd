## Modalita' Storia: presentazione, bustine, scelta delle carte, scala delle sfide e finale.
## Le regole e il salvataggio stanno in core/story.gd. Il duello lo apre ui/main.gd.
extends ColorRect

const Story := preload("res://core/story.gd")
const DB := preload("res://core/card_db.gd")
const Style := preload("res://ui/style.gd")
const Audio := preload("res://ui/audio.gd")
const CardView := preload("res://ui/card_view.gd")
const Inspector := preload("res://ui/inspector.gd")
const Fx := preload("res://ui/fx.gd")
const Playlist := preload("res://ui/playlist.gd")
const BY_RARITY := {"Comune": Color("c9d3ee"), "Non Comune": Style.CYAN, "Rara": Style.GOLD, "Segreta": Style.PINK}
const ORDER := ["BLUE", "RED", "GREEN", "WHITE"]

var main: Node
var story := Story.new()
var page: Control             # la schermata di adesso
var fx: Fx
var draft: Array = []         # posti scelti tra le carte delle bustine
var trial: Array = []         # mazzo che si sta componendo
var composing := false


func _init() -> void:
	material = Style.shader("nebula")
	size = Style.SIZE


func setup(m: Node) -> void:
	main = m
	if story.restore():
		if story.opened >= story.packs.size():
			story.packs_done()   # il gioco si era chiuso dopo l'ultima bustina
	show_phase()


func show_phase() -> void:
	match story.phase:
		"intro":
			_tale("La caccia comincia", story.data().intro, "Apri le bustine", func():
				story.begin()
				show_phase(), "story_intro")
		"packs", "reward":
			_show_pack()
		"draft":
			draft = []
			_show_draft()
		"ladder":
			_show_ladder()
		"over":
			_show_over()
		"end":
			_tale("Il tesoro", story.data().ending, "Fine", _show_end, "story_ending")


## Tasto Indietro di Android.
func back() -> void:
	if composing:
		_show_ladder()
	else:
		main.show_menu()


# ---------------------------------------------------------------- pezzi comuni

func _new_page(title: String, music := "story_map") -> void:
	Audio.music(Playlist.or_else(music, "menu"))
	composing = false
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


func _text(t: String, px: int, r: Rect2, c := Color.WHITE, title := false) -> Label:
	var l := Style.label(t, px, c, title)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.position = r.position
	l.size = r.size
	page.add_child(l)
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
	return b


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

func _tale(title: String, lines: Array, last: String, then: Callable, music: String, at := 0) -> void:
	_new_page(title, music)
	var l := _text(lines[at], int(Style.px(46, 54)), Rect2(260, 220, 1400, 560))
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.modulate.a = 0.0
	l.create_tween().tween_property(l, "modulate:a", 1.0, 1.4).set_trans(Tween.TRANS_SINE)
	var ends: bool = at == lines.size() - 1
	_button(last if ends else "Avanti", Rect2(710, 850, 500, 110), func():
		if ends:
			then.call()
		else:
			_tale(title, lines, last, then, music, at + 1), true)
	if not ends:
		_button("Salta", Rect2(1640, 980, 220, 72), then)
	_button("Menu", Rect2(60, 980, 220, 72), main.show_menu)


# ---------------------------------------------------------------- bustine

func _show_pack() -> void:
	var first := story.phase == "packs"
	_new_page("Bustina %d di %d" % [story.opened + 1, story.packs.size()] if first else "Il tuo premio", "story_packs")
	var note := _text("Tocca la bustina per aprirla" if Style.touch() else "Clicca la bustina per aprirla", 32, Rect2(0, 900, 1920, 60), Style.GOLD)
	note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if not first:
		var won: Dictionary = story.stages()[story.step - 1]
		_text(won.after, int(Style.px(30, 34)), Rect2(260, 118, 1400, 130), Color("dfe8ff")).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var pack := CardView.new(400)
	pack.show_back(Style.GOLD)
	pack.outline(Style.GOLD, 5)
	pack.position = Vector2(760, 285)
	page.add_child(pack)
	var name := Style.label("5 carte", 54, Color("ffe9b0"), true)
	name.size = Vector2(400, 90)
	name.position = Vector2(0, 470)
	name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pack.body.add_child(name)
	var float_ := pack.create_tween().set_loops().set_trans(Tween.TRANS_SINE)
	float_.tween_property(pack, "position:y", 273.0, 1.2)
	float_.tween_property(pack, "position:y", 297.0, 1.2)
	pack.clicked.connect(func():
		if not pack.visible:
			return
		pack.hide()
		note.hide()
		_open_pack(first), CONNECT_ONE_SHOT)


func _open_pack(first: bool) -> void:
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
		v.show_back(Style.GOLD)
		v.outline(Color.TRANSPARENT)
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
	var more := story.opened < story.packs.size()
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
			_aura(at, c, 0.0, table)
			v.flash(c, 0.8)
			fx.shake = 14.0
			fx.shockwave(at, 0.04)
			fx.impact(at, c, 1100.0)
			fx.burst(at, c, 150, 760.0)
			await _pause(0.8)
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
	var n := story.step
	var all := story.stages()
	var foe: Dictionary = all[n]
	var rules := story.rules(n)
	_new_page("Boss finale" if n == all.size() - 1 else ("Boss %d di 6" % (n - all.size() + 7) if story.is_boss(n) else "Sfida %d di %d" % [n + 1, all.size()]))
	# Il cammino: battuti, quello di adesso, ancora coperti
	for i in all.size():
		var now := i == n
		var v := CardView.new(78)
		v.small = true
		v.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if i <= n:
			v.show_face(all[i].face)
			v.set_look(0.0 if now else 1.0, 1.0 if now else 0.55)
			v.show_tag("" if now else "VINTA")
		else:
			v.show_back(Style.PINK if story.is_boss(i) else Style.CYAN)
		v.outline(Style.GOLD if now else (Color(Style.PINK, 0.7) if story.is_boss(i) else Color(1, 1, 1, 0.2)), 4 if now else 2)
		v.place(Vector2(60 + i * 90, 236 - i * 2), 1.2 if now else 0.95)
		v.z_index = 1 if now else 0
		page.add_child(v)
	var hot := Style.PINK if story.is_boss(n) else Style.CYAN
	var panel := Panel.new()
	panel.add_theme_stylebox_override("panel", Style.box(Style.INK, Color(hot, 0.6), 2, 14, 14))
	panel.position = Vector2(60, 350)
	panel.size = Vector2(1270, 690)
	page.add_child(panel)
	var big := _card(foe.face, 420)
	big.position = Vector2(90, 388)
	big.outline(hot, 4)
	big.clicked.connect(func(): Inspector.zoom(self, foe.face, big))
	page.add_child(big)
	_text(foe.place, int(Style.px(28, 32)), Rect2(550, 380, 750, 44), hot)
	var name := _text(foe.name, 66, Rect2(550, 420, 750, 90), Color.WHITE, true)
	name.autowrap_mode = TextServer.AUTOWRAP_OFF
	while Style.TITLE_FONT.get_string_size(foe.name, HORIZONTAL_ALIGNMENT_LEFT, -1, name.get_theme_font_size("font_size")).x > 750.0:
		name.add_theme_font_size_override("font_size", name.get_theme_font_size("font_size") - 2)
	_text(foe.before, int(Style.px(32, 36)), Rect2(550, 520, 750, 300), Color("dfe8ff"))
	var grow: int = rules.escalate
	_text("%d Token a testa   ·   %d passi per vincere\nIl passo cresce %s" % [rules.tokens, rules.goal,
		"a ogni turno" if grow == 1 else "ogni %d turni" % grow], int(Style.px(30, 34)), Rect2(550, 880, 750, 120), Style.GOLD)
	var x := 1370.0
	var paused := not story.duel.is_empty()
	_button("Riprendi" if paused else "Combatti", Rect2(x, 350, 490, 150), func(): main.start_story_duel(story), true).add_theme_font_size_override("font_size", 64)
	_button("Il tuo mazzo", Rect2(x, 530, 490, 100), func():
		trial = story.deck.duplicate()
		_show_composer()).disabled = paused
	_button("Torna al menu", Rect2(x, 655, 490, 100), main.show_menu)
	_button("Ricomincia la storia", Rect2(x, 780, 490, 100), _restart)
	var total := 0
	for k in story.owned.values():
		total += k
	_text("%s\nLe tue carte: %d\nCaccia n. %d   ·   Record: %d vinte" % ["Duello in pausa: mazzo bloccato" if paused else "Se perdi, ricominci da capo",
		total, story.tries, story.best], int(Style.px(26, 30)), Rect2(x, 900, 490, 130), Color(1, 1, 1, 0.75))


func _restart() -> void:
	if await Inspector.confirm(self, "Vuoi ricominciare da capo?\nPerdi le carte trovate e le sfide vinte.", "Ricomincia", "Annulla"):
		_again()


## Una caccia nuova: altre bustine, altro mazzo. Il record resta.
func _again() -> void:
	story.begin()
	show_phase()


func _show_over() -> void:
	var foe: Dictionary = story.stages()[story.step]
	_new_page("La caccia finisce qui")
	var l := _text("%s ti ha fermato alla sfida %d di %d.\n\nLe carte tornano nella busta, ma la mappa la ricordi ancora.\nIl tuo record: %s." % [
		foe.name, story.step + 1, story.stages().size(), "1 sfida vinta" if story.best == 1 else "%d sfide vinte" % story.best],
		int(Style.px(44, 50)), Rect2(200, 200, 1520, 520))
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_button("Nuova caccia", Rect2(460, 800, 480, 110), _again, true)
	_button("Torna al menu", Rect2(980, 800, 480, 110), main.show_menu)


# ---------------------------------------------------------------- mazzo

func _show_composer() -> void:
	_new_page("Il tuo mazzo")
	composing = true
	_text("Tocca una carta per spostarla, tienila premuta per leggerla." if Style.touch() else "Clicca una carta per spostarla, tieni premuto per leggerla.",
		int(Style.px(24, 28)), Rect2(60, 108, 1800, 44), Color("dfe8ff")).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var count := _text("", 34, Rect2(60, 156, 880, 50), Style.GOLD)
	var out := _text("", 34, Rect2(980, 156, 880, 50), Style.CYAN)
	var flows := [_shelf(60, Style.GOLD), _shelf(980, Style.CYAN)]
	var save := _button("Salva il mazzo", Rect2(1360, 975, 500, 90), func():
		if story.set_deck(trial):
			_show_ladder(), true)
	_button("Annulla", Rect2(60, 975, 300, 90), _show_ladder)
	var why := _text("", int(Style.px(26, 30)), Rect2(390, 975, 940, 90), Color("ff9f6b"))
	why.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	why.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var fill := {}   # la lambda deve poter richiamare se stessa
	fill.go = func():
		var ids: Array = story.owned.keys()
		ids.sort_custom(_before)
		var left := 0
		for side in 2:
			for c in flows[side].get_children():
				c.hide()
				c.queue_free()
			for id in ids:
				var many: int = trial.count(id) if side == 0 else story.spare(id, trial)
				if many <= 0:
					continue
				if side == 1:
					left += many
				var v := _card(id, Style.px(156, 196))
				v.set_meta("side", side)
				if many > 1:
					var l := Style.label("×%d" % many, int(Style.px(34, 44)), Style.GOLD)
					l.position = Vector2(v.size.x - Style.px(52, 66), 2)
					v.body.add_child(l)
				v.clicked.connect(func():
					if side == 0:
						trial.erase(id)
					elif trial.size() >= Story.DECK_SIZE:
						why.text = "Il mazzo è pieno: prima togli una carta."
						Audio.play("ui_click")
						return
					elif trial.count(id) >= DB.max_copies(id):
						why.text = "Hai già tutte le copie permesse di questa carta."
						Audio.play("ui_click")
						return
					else:
						trial.append(id)
					Audio.play("card_place", "ui_click")
					fill.go.call())
				flows[side].add_child(v)
		count.text = "Nel mazzo: %d/%d" % [trial.size(), Story.DECK_SIZE]
		out.text = "Fuori dal mazzo: %d" % left
		why.text = story.problem(trial)
		save.disabled = why.text != ""
	fill.go.call()


func _shelf(x: float, c: Color) -> HFlowContainer:
	var box := PanelContainer.new()
	box.add_theme_stylebox_override("panel", Style.box(Style.INK, Color(c, 0.45), 2, 12))
	box.position = Vector2(x, 208)
	box.size = Vector2(880, 745)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var flow := HFlowContainer.new()
	flow.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	flow.add_theme_constant_override("h_separation", 12)
	flow.add_theme_constant_override("v_separation", 12)
	scroll.add_child(flow)
	box.add_child(scroll)
	page.add_child(box)
	return flow


# ---------------------------------------------------------------- finale

func _show_end() -> void:
	_new_page("Storia completata", "story_ending")
	for i in 5:
		fx.burst(Vector2(400 + i * 280, 420), [Style.GOLD, Style.CYAN, Style.VOID][i % 3], 90, 700.0)
	var l := _text("Hai vinto tutti i %d duelli.\nCi sei riuscito alla caccia n. %d." % [story.stages().size(), story.tries], 46, Rect2(260, 300, 1400, 300))
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_button("Torna al menu", Rect2(460, 760, 480, 110), main.show_menu, true)
	_button("Ricomincia la storia", Rect2(980, 760, 480, 110), _restart)
