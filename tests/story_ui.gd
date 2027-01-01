## Modalita' Storia dall'inizio alla fine, con clic o tocchi veri.
## godot --path . --audio-driver Dummy --script res://tests/story_ui.gd -- [--touch] [cartella schermate]
extends SceneTree

const Style := preload("res://ui/style.gd")
const DB := preload("res://core/card_db.gd")
const Story := preload("res://core/story.gd")
const Inspector := preload("res://ui/inspector.gd")
const Settings := preload("res://ui/settings.gd")
var dir := ""
var fails := 0
var checks := 0
var main: Control

func ok(c: bool, what: String) -> void:
	checks += 1
	if not c:
		fails += 1
		print("FALLITO: ", what)

func _initialize() -> void:
	DB.user_file = "user://mazzi_test_storia.json"
	Story.file = "user://storia_test_%s.json" % ("touch" if Style.touch() else "pc")
	Settings.file = "user://impostazioni_test_storia.cfg"
	if "--dark" in OS.get_cmdline_user_args():   # solo la Storia Segreta: gira insieme all'altra prova
		Story.file = Story.file.replace("test_", "test_segreta_")
		Settings.file = "user://impostazioni_test_segreta.cfg"
	load("res://net/account.gd").file = "user://account_test_storia.cfg"   # mai l'account vero: qui si gioca senza
	_go()

func wait(t: float) -> void:
	await create_timer(t).timeout

func shot(name: String) -> void:
	if dir != "":
		for i in 4:
			await process_frame
		root.get_texture().get_image().save_png("%s/%s%s.png" % [dir, "touch_" if Style.touch() else "pc_", name])

func press(c: Control, down: bool) -> void:
	var at: Vector2 = root.get_final_transform() * c.get_global_rect().get_center()
	if Style.touch():
		var t := InputEventScreenTouch.new()
		t.position = at
		t.pressed = down
		Input.parse_input_event(t)
	else:
		var m := InputEventMouseMotion.new()
		m.position = at
		m.global_position = at
		Input.parse_input_event(m)
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.position = at
		e.global_position = at
		e.pressed = down
		Input.parse_input_event(e)
	await process_frame
	await process_frame

func swipe(c: Control, dy: float) -> void:
	var at: Vector2 = root.get_final_transform() * c.get_global_rect().get_center()
	await press(c, true)
	for i in 10:
		var to := at + Vector2(0, dy * (i + 1) / 10.0) * root.get_final_transform().get_scale()
		if Style.touch():
			var t := InputEventScreenDrag.new()
			t.position = to
			t.relative = Vector2(0, dy / 10.0) * root.get_final_transform().get_scale()
			Input.parse_input_event(t)
		else:
			var m := InputEventMouseMotion.new()
			m.position = to
			m.global_position = to
			m.button_mask = MOUSE_BUTTON_MASK_LEFT
			Input.parse_input_event(m)
		await process_frame
	var up = InputEventScreenTouch.new() if Style.touch() else InputEventMouseButton.new()
	if not Style.touch():
		up.button_index = MOUSE_BUTTON_LEFT
		up.global_position = at + Vector2(0, dy) * root.get_final_transform().get_scale()
	up.position = at + Vector2(0, dy) * root.get_final_transform().get_scale()
	up.pressed = false
	Input.parse_input_event(up)
	await wait(0.15)


func tap(c: Control) -> void:
	await press(c, true)
	await press(c, false)
	await wait(0.12)

func find(text: String, from: Node = null) -> Button:
	for b in main.screen.find_children("*", "Button", true, false):
		if b.text == text and b.is_visible_in_tree():
			return b
	for b in (from if from != null else main.screen).find_children("*", "Button", true, false):
		if b.text.begins_with(text) and b.is_visible_in_tree():
			return b
	return null

func click(text: String) -> void:
	var b := find(text)
	ok(b != null and not b.disabled, "pulsante \"%s\"" % text)
	if b != null:
		await tap(b)

func until(text: String, most := 15.0) -> void:
	while find(text) == null and most > 0.0:
		await wait(0.1)
		most -= 0.1
	await wait(0.3)

func cards(side := -1) -> Array:
	return main.screen.page.find_children("*", "Control", true, false).filter(func(c):
		return c.has_method("flip_to") and c.is_visible_in_tree() and not c.is_queued_for_deletion() and (side < 0 or c.get_meta("side", -1) == side))

func open_one() -> void:
	await wait(0.3)
	await tap(cards()[0])

## Dopo la vittoria: la carta nera, la discesa, un duello e il finale segreto.
func _dark() -> void:
	var s = main.screen.story
	while not s.open_pack().is_empty():
		pass
	s.packs_done()
	main.show_story(true)
	await wait(2.0)
	var black: Button = main.screen.page.find_child("CartaNera", true, false)
	ok(black != null, "compare la carta nera")
	if black == null:
		return
	await shot("nera")
	await click("Lasciala dov'è")
	await wait(0.3)
	await shot("nera_lascia")
	await click("Annulla")
	await wait(0.3)
	ok(main.screen.page.find_child("CartaNera", true, false) != null, "ci si puo' ripensare")
	await click("Lasciala dov'è")
	await wait(0.3)
	await click("Lasciala")
	await wait(0.3)
	ok(cards().size() == 25 and not main.screen.story.dark, "si puo' ignorare")
	main.show_story(true)
	await wait(0.4)
	ok(main.screen.page.find_child("CartaNera", true, false) == null, "lasciata, non torna")
	main.screen.story.dark_key = true   # come dopo un'altra vittoria
	main.screen.story.save()
	main.show_story(true)
	await wait(0.4)
	await tap(main.screen.page.find_child("CartaNera", true, false))
	await wait(0.9)
	await shot("nera_scelta")
	await until("Avanti")
	await wait(1.2)
	await shot("segreta_intro")
	ok(main.screen.story.dark and find("Salta") == null and load("res://ui/audio.gd").me.now.begins_with("Dark_Intro"), "si entra nella Storia Segreta")
	await click("Avanti")
	await wait(0.2)
	await click("Avanti")
	await wait(0.2)
	await click("Scegli le carte")
	await wait(0.3)
	for i in 10:
		await tap(cards()[i * 2])
	await shot("segreta_scelta")
	await click("Conferma")
	await wait(0.4)
	await shot("segreta_dono")
	await open_one()
	await until("Continua", 14.0)
	await shot("segreta_bustina")
	await click("Continua")
	await wait(0.5)
	await shot("segreta_scala")
	await click("Combatti")
	await wait(1.2)
	var d = main.screen
	ok(d.dark and d.foe_name == Story.stages()[21].name and load("res://ui/audio.gd").me.now.begins_with("Dark_Battle"), "duello segreto: " + load("res://ui/audio.gd").me.now)
	await shot("segreta_duello")
	d._finish(0)
	await until("Continua")
	await click("Continua")
	await wait(0.4)
	s = main.screen.story
	ok(s.step == 1 and s.phase == "reward" and s.dark, "ombra vinta")
	while s.step < 9:
		s.open_pack()
		s.packs_done()
		s.win()
	s.open_pack()
	s.packs_done()
	main.show_story(true)
	await wait(1.8)
	await shot("segreta_ultima")
	s = main.screen.story
	s.lose()
	main.show_story(true)
	await wait(0.4)
	await shot("segreta_persa")
	s = main.screen.story
	s.phase = "ladder"
	s.win()
	main.show_story(true)
	await wait(0.4)
	await click("Salta")
	await wait(1.8)
	await shot("segreta_fine")
	await click("Ricomincia la storia")
	await click("Ricomincia")
	await wait(0.4)
	ok(not main.screen.story.dark and main.screen.story.dark_best == 10, "di nuovo alla luce")
	# Vinta la Segreta: le due campagne si giocano separate
	await click("Salta")
	s = main.screen.story
	while not s.open_pack().is_empty():
		pass
	main.show_story(true)
	await wait(0.4)
	s = main.screen.story
	ok(s.phase == "draft" and main.screen.page.find_child("CartaNera", true, false) == null, "chi l'ha vinta non trova piu' la carta nera")
	s.draft(s.draft_cards().slice(0, 10))
	main.screen.show_phase()
	await wait(0.3)
	await shot("scala_campagne")
	await click("Campagne")
	await wait(0.4)
	await shot("campagne_aperte")
	await tap(main.screen.page.find_child("Campagna_segreta", true, false))
	await wait(1.6)
	await shot("discesa_intro")
	ok(s.campaign == "segreta" and s.dark and s.phase == "intro" and s.parked.has("forte"), "la Segreta si rigioca dall'inizio")
	await click("Salta")
	await wait(0.3)
	ok(s.phase == "packs" and s.packs.size() == 5, "con le sue bustine")
	await click("Salta le bustine")
	await wait(0.3)
	for i in 10:
		await tap(cards()[i * 2])
	await click("Conferma")
	await wait(0.3)
	ok(s.phase == "reward" and s.packs[0].any(func(id): return id.ends_with("BLACK")), "poi il dono")
	s.open_pack()
	main.screen.show_phase()
	await wait(0.3)
	await click("Combatti")
	await wait(0.8)
	main.screen._finish(1)
	await until("Continua")
	await click("Continua")
	await wait(0.4)
	await shot("discesa_persa")
	await click("Nuova discesa")
	await wait(0.4)
	s = main.screen.story
	ok(s.campaign == "segreta" and s.dark and s.phase == "intro", "chi perde ricomincia la discesa, senza rivincere la Scalata")
	main.screen.back()
	await wait(0.3)
	ok(main.screen.page.find_child("Campagna_forte", true, false) != null, "Indietro porta alle campagne")
	await tap(main.screen.page.find_child("Campagna_forte", true, false))
	ok(s.campaign == "forte" and s.phase == "ladder" and s.step == 0 and s.deck.size() == 25 and not s.dark, "la Scalata e' rimasta dov'era")


func _go() -> void:
	for a in OS.get_cmdline_user_args():
		if not a.begins_with("--"):
			dir = a
	await preload("res://tests/window.gd").fit(root, Vector2i(1560, 720) if Style.touch() else Vector2i(1600, 900))
	Story.erase()
	var m = load("res://ui/main.gd")
	m.profile = "user://online_test_storia.cfg"
	main = load("res://ui/main.tscn").instantiate()
	main.updater.source = "no"
	root.add_child(main)
	await wait(0.5)
	if "--dark" in OS.get_cmdline_user_args():
		var won := Story.new()   # come chi ha appena vinto la Storia e comincia una caccia nuova
		won.begin()
		won.best = Story.main_count()
		won.dark_key = true
		won.save()
		main.show_story(true)
		await wait(0.4)
		await _dark()
		await _end()
		return
	await shot("menu")
	await click("Storia")
	await wait(0.4)
	await shot("campagne")
	ok(main.screen.page.find_child("Campagna_segreta", true, false).disabled and main.screen.page.find_children("*", "Label", true, false).any(func(l): return l.text == "???"), "la seconda campagna e' coperta")
	await tap(main.screen.page.find_child("Campagna_segreta", true, false))
	ok(main.screen.story.campaign == "forte" and not main.screen.playing, "e non si apre")
	await tap(main.screen.page.find_child("Campagna_forte", true, false))
	await wait(0.4)
	await shot("intro")
	ok(find("Salta") == null, "la prima volta la presentazione non si salta")
	await click("Avanti")
	await wait(0.3)
	await click("Avanti")
	await wait(0.3)
	await click("Apri le bustine")
	ok(main.screen.story.phase == "packs", "bustine iniziali")
	await wait(0.4)
	await shot("bustina")
	for i in 5:
		ok(find("Salta le bustine") != null, "le bustine iniziali si possono saltare")
		await open_one()
		if i == 1:   # tenendo premuto, anche sopra una carta, va al doppio
			while cards().size() != 5:   # la bustina si e' caricata ed e' scoppiata
				await wait(0.05)
			await press(cards()[2], true)
			await wait(1.0)
			ok(Engine.time_scale == 2.0, "tenendo premuto va al doppio")
			await shot("veloce")
			await press(cards()[2], false)
			ok(Engine.time_scale == 1.0, "lasciando torna normale")
			ok(main.screen.get_children().filter(func(c): return c is Inspector).is_empty(), "mentre si apre non si ingrandisce nulla")
		await until("Prossima bustina" if i < 4 else "Scegli le carte")
		if i == 0:
			await shot("aperta")
			await tap(cards()[2])
			await wait(0.5)
			var big: Array = main.screen.get_children().filter(func(c): return c is Inspector)
			ok(big.size() == 1, "carta in grande")
			if not big.is_empty():
				big[0].close()
			await wait(0.4)
			main.show_story(true)   # come chiudere e riaprire il gioco
			ok(main.screen.story.opened == 1, "riprende dalla seconda bustina")
			continue
		await click("Prossima bustina" if i < 4 else "Scegli le carte")
	ok(main.screen.story.phase == "draft" and cards().size() == 25, "25 carte tra cui scegliere")
	# Saltare a meta' di un'apertura: stesse carte, e l'animazione interrotta non lascia niente
	var tale = main.screen.story
	var all: Array = tale.draft_cards()
	var had: Dictionary = tale.owned.duplicate()
	for p in tale.packs.slice(2):
		for id in p:
			tale.owned[id] -= 1
			if tale.owned[id] == 0:
				tale.owned.erase(id)
	tale.phase = "packs"
	tale.opened = 2
	main.screen.show_phase()
	await open_one()
	await wait(0.9)
	await click("Salta le bustine")
	ok(tale.phase == "draft" and cards().size() == 25 and tale.draft_cards() == all and tale.owned == had, "saltando si hanno le stesse carte")
	await wait(3.0)
	ok(tale.phase == "draft" and cards().size() == 25 and find("Prossima bustina") == null and Engine.time_scale == 1.0, "l'apertura interrotta si ferma")
	await shot("saltate")
	ok(find("Conferma").disabled, "prima servono 10 carte")
	for i in 11:                # l'undicesima non entra
		await tap(cards()[i * 2])
	ok(main.screen.draft.size() == 10, "dieci scelte, non di piu'")
	await shot("scelta")
	await click("Le tue 15 carte")
	await shot("quindici")
	await click("Chiudi")
	await click("Conferma")
	var s = main.screen.story
	ok(s.phase == "ladder" and s.deck.size() == 25, "mazzo da 25")
	await wait(0.4)
	await shot("scala")
	# Mazzo: togli una carta, mettine un'altra, salva
	await click("Il tuo mazzo")
	await wait(0.4)
	await shot("mazzo")
	var was: Array = s.deck.duplicate()
	var c = main.screen.composer
	ok(c.deck == was and c.save_btn.disabled, "l'editor parte dal mazzo della Storia")
	if Style.touch():
		await swipe(c.tiles[was[0]].card, -300.0)
	await click("Aggiungi carte")
	await wait(0.6)
	await shot("elenco")
	# Si apre su NEW: solo carte trovate, le ultime in cima
	var newest: Array = c.grid.get_children().filter(func(v): return v.visible).map(func(v): return c.views.find_key(v))
	ok(c.filter_btns["NEW"].button_pressed and newest.size() == s.owned.size() and s.packs.is_empty(), "si apre su NEW")
	var firsts: int = s.owned.keys().filter(func(id): return id in s.fresh).size()
	ok(newest.slice(0, firsts).all(func(id): return id in s.fresh), "le nuove in cima")
	await tap(c.filter_btns[""])
	# Carte trovate prima, le altre in fondo e oscurate
	var order: Array = c.grid.get_children().map(func(v): return c.views.find_key(v))
	var found: Array = order.filter(func(id): return s.owned.has(id))
	ok(order.slice(0, found.size()) == found and order.size() == DB.cards().keys().filter(func(id): return not id.ends_with("VOID")).size(), "trovate in cima (%d)" % order.size())
	ok(order.all(func(id): return c.views[id].body.has_node("New") == (id in s.fresh)) and s.fresh.size() == 25, "NEW solo sulle carte appena trovate")
	# Si scorre trascinando su una carta, senza aggiungerla
	var shelf: ScrollContainer = c.grid.get_parent()
	await swipe(c.views[found[1]], -260.0)
	ok(shelf.scroll_vertical >= 120, "l'elenco si scorre dalle carte (%d)" % shelf.scroll_vertical)
	ok(c.deck == was, "scorrere non sposta carte")
	await wait(0.6)
	shelf.scroll_vertical = 0
	await wait(0.2)
	# Ricerca e colori
	c.colour = "GREEN"
	c._apply_filter()
	ok(found.any(func(id): return c.views[id].visible) and order.all(func(id): return not c.views[id].visible or id.ends_with("GREEN")), "filtro per colore")
	c.colour = ""
	c.search.text = DB.cards()[found[0]].nome
	c._apply_filter()
	ok(c.views[found[0]].visible and order.filter(func(id): return c.views[id].visible).size() < 5, "ricerca per nome")
	await wait(0.2)
	await shot("ricerca")
	c.search.text = ""
	c._apply_filter()
	# Limiti: mazzo pieno, carta mai trovata, copie possedute
	var extra: String = found.filter(func(id): return s.spare(id, was) > 0 and s.owned[id] <= DB.max_copies(id)).front()
	c._add(extra)
	ok(c.deck.size() == 25, "a mazzo pieno non se ne aggiungono")
	c._pick(was[0])
	await wait(0.1)
	await tap(c.minus_btn)
	ok(c.deck.size() == 24 and c.save_btn.disabled, "con 24 non si salva")
	c._pick(order.back())
	ok(c.plus_btn.disabled, "carta mai trovata: Aggiungi spento")
	c._add(order.back())
	ok(c.deck.size() == 24, "una carta mai trovata non entra")
	for id in found:
		if s.spare(id, c.deck) == 0:
			c._add(id)
			break
	ok(c.deck.size() == 24, "non piu' copie di quelle trovate")
	c._pick(extra)
	await wait(0.1)
	await tap(c.plus_btn)
	ok(c.deck.size() == 25 and extra in c.deck, "di nuovo 25")
	await wait(0.3)
	await shot("mazzo_pronto")
	# Uscire con modifiche non salvate: si puo' annullare
	main.screen.back()          # chiude l'elenco
	await wait(0.5)
	main.screen.back()
	await wait(0.2)
	ok(c.overlay.visible, "chiede se salvare")
	main.screen.back()
	await wait(0.2)
	ok(main.screen.composer == c and not c.overlay.visible, "Annulla resta nell'editor")
	await click("Salva")
	ok(s.deck.size() == 25 and s.problem(s.deck) == "", "mazzo salvato")
	# Duello: sconfitta, riprova, vittoria
	await wait(0.4)
	# Mazzo e partita sempre uguali: con quelli a caso il duello puo' finire prima di quattro risposte
	s.deck = Story.data().start + ["14_BLUE", "14_BLUE", "14_BLUE", "09_RED", "09_RED", "09_RED", "12_GREEN", "12_GREEN", "28_GREEN", "28_GREEN"]
	s.rng.seed = 5
	await click("Combatti")
	await wait(1.0)
	var d = main.screen
	ok(d.story and d.foe_name == Story.stages()[0].name and int(d.duel.rules.tokens) == 10, "duello della Storia")
	await shot("duello")
	# Si perde a -3: tensione da -2, e resta finche' non si torna al centro. Mai quella di quasi vittoria.
	for pair in [[-1, "story_battle_a"], [-2, "losing"], [-1, "losing"], [0, "story_battle_a"], [-2, "losing"], [1, "story_battle_a"], [2, "story_battle_a"]]:
		d.duel.marker = pair[0]
		d._pick_mood(d.mood)
		ok(d.mood == pair[1], "musica a %d: %s" % [pair[0], d.mood])
	d.duel.marker = 0
	# La velocita' scelta resta anche nei duelli dopo e riaprendo il gioco
	Settings.set_speed(1.0)
	d._set_speed(1.0)
	d._toggle_speed()
	Settings.speed = 1.0
	Settings.load_all()
	ok(Settings.speed == 2.0, "velocita' salvata")
	# Pausa a meta' duello: si riprende dallo stesso punto, anche riaprendo il gioco
	Settings.confirm = false
	d.speed = 4.0
	var n := 0
	while s.duel.moves.size() < 4 and n < 200:
		n += 1
		await wait(0.1)
		if d.placing:
			var plays: Array = d.duel.legal_plays(0)
			d.answered.emit(plays[0] if not plays.is_empty() else null)
		elif d.modal.visible:
			d.answered.emit(0)
	ok(s.duel.moves.size() >= 4, "risposte salvate")
	var moves := JSON.stringify(s.duel.moves)
	if Style.touch():
		await click("Menu")
		await wait(0.5)
	await click("Pausa")
	await wait(0.4)
	await shot("pausa")
	ok(find("Il tuo mazzo").disabled, "mazzo bloccato durante la pausa")
	await click("Riprendi")
	await wait(1.5)
	d = main.screen
	ok(d.speed == 2.0 and d.fx.speed == 2.0 and d.speed_btn.text == "Velocità x2", "il duello dopo parte a x2")
	ok(not Style.touch() or d.speed_btn.get_parent() == d.menu_box, "velocita' nel menu del telefono anche a x2")
	ok(JSON.stringify(main.screen.moves.slice(0, 4)) == JSON.stringify(JSON.parse_string(moves).slice(0, 4)) and d.duel.turn >= 1 and d.duel.watcher == d, "duello ripreso")
	await shot("ripreso")
	d.duel.aborted = true
	d._finish(1)
	await until("Continua")
	await shot("sconfitta")
	await click("Continua")
	await wait(0.4)
	s = main.screen.story
	ok(s.phase == "over", "la sconfitta chiude la caccia")
	await shot("fine_caccia")
	await click("Nuova caccia")
	await wait(0.4)
	await shot("intro_di_nuovo")
	var reread := Story.new()
	ok(reread.restore() and reread.phase == "intro" and reread.tries == 1, "si rilegge la presentazione, anche riaprendo il gioco")
	await click("Salta")
	s = main.screen.story
	ok(s.phase == "packs" and s.deck.size() == 15 and s.tries == 2, "caccia nuova")
	while not s.open_pack().is_empty():
		pass
	s.packs_done()
	s.draft(s.draft_cards().slice(0, 10))
	main.show_story(true)
	await wait(0.4)
	await click("Combatti")
	await wait(0.6)
	d = main.screen
	d._finish(0)
	var again := Story.new()
	ok(again.restore() and again.step == 1 and again.phase == "reward", "vittoria salvata subito")
	await until("Continua")
	await shot("vittoria")
	await click("Continua")
	await wait(0.4)
	await shot("premio")
	await open_one()
	await until("Continua")
	await click("Continua")
	s = main.screen.story
	var total := 0
	for k in s.owned.values():
		total += k
	ok(s.phase == "ladder" and s.step == 1 and total == 45 and s.deck.size() == 25, "cinque carte in piu', mazzo sempre da 25")
	var again2 := Story.new()
	ok(again2.restore() and again2.fresh.size() == 5, "dopo la vittoria sono nuove solo le ultime cinque, anche riaprendo")
	await click("Il tuo mazzo")
	await click("Aggiungi carte")
	await wait(0.6)
	c = main.screen.composer
	ok(c.views.keys().all(func(id): return c.views[id].body.has_node("New") == (id in s.fresh)), "NEW sulle cinque della bustina")
	var top: Array = c.grid.get_children().slice(0, 5).map(func(v): return c.views.find_key(v))
	ok(top.all(func(id): return id in s.fresh) and again2.found == s.found, "le ultime cinque in cima, anche riaprendo")
	await shot("nuove")
	# Ultima sfida e finale
	while s.step < 20:
		s.win()
		s.open_pack()
		s.packs_done()
	main.show_story(true)
	await wait(0.4)
	await shot("finale")
	await click("Combatti")
	await wait(1.0)
	ok(int(main.screen.duel.rules.tokens) == 30, "30 Token all'ultima sfida")
	var song: String = load("res://ui/audio.gd").me.now
	main.screen.duel.marker = -8
	main.screen._pick_mood("story_final")
	ok(song == "Story_FinalBoss" and main.screen.mood == "story_final", "il boss finale tiene la sua musica: " + song)
	main.screen.duel.marker = 0
	await shot("duello_finale")
	main.screen._finish(0)
	await until("Continua")
	await click("Continua")
	await wait(0.3)
	await click("Salta")
	await wait(0.4)
	await shot("completata")
	ok(main.screen.story.phase == "end", "storia finita")
	await click("Ricomincia la storia")
	await click("Ricomincia")
	await wait(0.3)
	await click("Salta")
	await wait(0.3)
	ok(main.screen.story.phase == "packs" and main.screen.story.best == 21, "da capo, col record")
	await _end()

func _end() -> void:
	main.screen.back()
	await wait(0.3)
	ok(find("Torna al menu") != null, "Indietro torna alle campagne")
	main.screen.back()
	await wait(0.3)
	ok(find("Storia") != null, "Indietro torna al menu")
	Story.erase()
	print("OK" if fails == 0 else "ERRORI", ": %d controlli, %d falliti" % [checks, fails])
	quit(1 if fails > 0 else 0)
